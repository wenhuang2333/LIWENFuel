#!/usr/bin/env python3
"""C5 Future/Stream continuation budget contract test: Stream half.

Builds a metered outer module exporting start() and a metered inner module
exporting poll() -> i32 whose mutable counter scripts pending (0), item (1) and
closed (2) results. Runs `liwenfuel run-stream` through the embedded V8 executor
and checks shared budget propagation across start and repeated polls,
zero-charged host waits after pending polls, item counting, exactly one close,
exhaustion classification and the report schema.

Usage: python3 script/stream_context_test.py [--cli PATH]
Exit: 0 all cases passed; 1 failure; 77 node unavailable (not executed).
"""
import argparse
import hashlib
import json
import shutil
import subprocess
import tempfile
from pathlib import Path

try:
    import jsonschema
except ImportError:  # schema validation is skipped, execution checks still run
    jsonschema = None

ROOT = Path(__file__).resolve().parent.parent
CASES = 0


def uleb(n):
    out = bytearray()
    while True:
        b = n & 0x7F
        n >>= 7
        if n:
            out.append(b | 0x80)
        else:
            out.append(b)
            return bytes(out)


def sleb(n):
    out = bytearray()
    more = True
    while more:
        b = n & 0x7F
        n >>= 7
        if (n == 0 and b & 0x40 == 0) or (n == -1 and b & 0x40 != 0):
            more = False
        else:
            b |= 0x80
        out.append(b & 0xFF)
    return bytes(out)


def section(sid, payload):
    return bytes([sid]) + uleb(len(payload)) + payload


def vec(items):
    return uleb(len(items)) + b"".join(items)


def name(s):
    raw = s.encode()
    return uleb(len(raw)) + raw


def module(func_types, exports, bodies, globals_=(), type_indices=None):
    types = section(
        1,
        vec(
            [
                bytes([0x60, len(params), *params, len(results), *results])
                for params, results in func_types
            ]
        ),
    )
    glob = b""
    if globals_:
        glob = section(
            6, vec([bytes([0x7F, 1]) + init + b"\x0b" for init in globals_])
        )
    if type_indices is None:
        type_indices = [0] * len(bodies)
    funcs = section(3, vec([bytes([index]) for index in type_indices]))
    exps = section(
        7,
        vec([name(n) + bytes([0x00]) + uleb(index) for n, index in exports]),
    )
    code = section(10, vec([uleb(len(b)) + b for b in bodies]))
    return b"\0asm\x01\0\0\0" + types + funcs + glob + exps + code


BURN = bytes([0x41, 0x01, 0x41, 0x02, 0x6A, 0x1A])


def outer_module(start_cost=2, start_trap=False):
    # start() -> (); burns a fixed instruction count unless it traps.
    if start_trap:
        body = bytes([0x00, 0x00, 0x0B])
    else:
        body = bytes([0x00]) + BURN * start_cost + bytes([0x0B])
    return module([([], [])], [("start", 0)], [body])


def scripted_poll_body(values, fallback=2):
    """increment counter; return values[i] at counter i+1, else fallback."""
    inc = bytes([0x23, 0x00, 0x41, 0x01, 0x6A, 0x24, 0x00])

    def chain(index):
        if index >= len(values):
            return bytes([0x41, *sleb(fallback)])
        return (
            bytes([0x23, 0x00, 0x41, *sleb(index + 1), 0x46, 0x04, 0x7F])
            + bytes([0x41, *sleb(values[index])])
            + b"\x05"
            + chain(index + 1)
            + b"\x0b"
        )

    return bytes([0x00]) + inc + chain(0) + bytes([0x0B])


def inner_module(values, fallback=2):
    return module(
        [([], [0x7F])],
        [("poll", 0)],
        [scripted_poll_body(values, fallback)],
        globals_=[bytes([0x41, 0x00])],
    )


def constant_inner(value):
    return module(
        [([], [0x7F])],
        [("poll", 0)],
        [bytes([0x00, 0x41, *sleb(value), 0x0B])],
    )


def trap_inner():
    return module(
        [([], [0x7F])],
        [("poll", 0)],
        [bytes([0x00, 0x00, 0x0B])],
    )


def plain_module():
    # A valid Core module exporting the expected names but no metering ABI.
    return module(
        [([], []), ([], [0x7F])],
        [("start", 0), ("poll", 1)],
        [bytes([0x00, 0x0B]), bytes([0x00, 0x41, 0x02, 0x0B])],
        type_indices=[0, 1],
    )


def run(cli, *argv):
    proc = subprocess.run(
        [str(cli), *map(str, argv)], capture_output=True, text=True, check=False
    )
    return proc.returncode, proc.stdout, proc.stderr


def main():
    global CASES
    parser = argparse.ArgumentParser()
    parser.add_argument(
        "--cli",
        default=str(ROOT / "_build/native/debug/build/cmd/liwenfuel/liwenfuel.exe"),
    )
    args = parser.parse_args()
    cli = Path(args.cli).resolve()
    if not cli.exists():
        raise SystemExit(f"CLI not found: {cli}")
    if shutil.which("node") is None:
        print("stream-context: not executed (node unavailable)")
        return 77

    report_schema = None
    error_schema = None
    if jsonschema is not None:
        report_schema = jsonschema.Draft202012Validator(
            json.loads((ROOT / "contracts/schemas/stream-context-report.schema.json").read_text())
        )
        error_schema = jsonschema.Draft202012Validator(
            json.loads((ROOT / "contracts/schemas/stream-context-error.schema.json").read_text())
        )

    work = Path(tempfile.mkdtemp(prefix="lf_stream_"))

    def case(label, condition):
        global CASES
        if not condition:
            raise AssertionError(label)
        CASES += 1

    def validate(validator, document, label):
        if validator is None:
            return
        errors = sorted(validator.iter_errors(document), key=lambda e: list(e.path))
        if errors:
            detail = "; ".join(f"{list(e.path)}: {e.message}" for e in errors[:4])
            raise AssertionError(f"{label} violates its schema: {detail}")

    def instrument(source, target):
        rc, out, err = run(cli, "instrument", source, "-o", target)
        if rc != 0:
            raise AssertionError(f"instrument failed for {source}: {err.strip()[:160]}")

    def write_raw(label, payload, *, checked=True):
        path = work / f"{label}.wasm"
        path.write_bytes(payload)
        if not checked:
            return path, path
        metered = work / f"{label}.m.wasm"
        instrument(path, metered)
        return path, metered

    # Probe script: pending, item, pending, item, closed.
    outer_raw, outer = write_raw("outer", outer_module())
    start_trap_raw, start_trap = write_raw("start-trap", outer_module(start_trap=True))
    plain_raw, _plain = write_raw("plain", plain_module(), checked=False)
    inner_raw, inner = write_raw("inner", inner_module([0, 1, 0, 1]))
    once_raw, once = write_raw("inner-once", inner_module([], fallback=2))
    trap_raw, trap = write_raw("inner-trap", trap_inner())
    pending_raw, pending = write_raw("inner-pending", inner_module([], fallback=0))
    bad_status_raw, bad_status = write_raw("inner-bad-status", constant_inner(3))

    def job(
        label,
        budget,
        outer_module,
        inner_module,
        *,
        originals=False,
        schema="stream-context-v1",
        max_polls=8,
        outer_start="start",
        inner_poll="poll",
        directory=None,
        absolute=False,
        prefix="",
        cancel_after_pending=None,
        release=False,
    ):
        base = directory or work
        path = base / f"{label}.json"
        document = {
            "schema_version": schema,
            "budget": str(budget),
            "max_polls": max_polls,
            "outer": {
                "module": (str(outer_module) if absolute else prefix + outer_module.name),
                "start": outer_start,
            },
            "inner": {
                "module": (str(inner_module) if absolute else prefix + inner_module.name),
                "poll": inner_poll,
            },
        }
        if cancel_after_pending is not None:
            document["cancel_after_pending"] = cancel_after_pending
        if release:
            document["release"] = True
        if originals:
            document["outer"]["original"] = (
                str(outer_module).replace(".m.wasm", ".wasm")
                if absolute
                else prefix + outer_module.name.replace(".m.wasm", ".wasm")
            )
            document["inner"]["original"] = (
                str(inner_module).replace(".m.wasm", ".wasm")
                if absolute
                else prefix + inner_module.name.replace(".m.wasm", ".wasm")
            )
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_text(json.dumps(document, indent=2) + "\n")
        return path

    def stream(path, *extra):
        rc, out, err = run(cli, "run-stream", path, "--json", *extra)
        try:
            document = json.loads(out)
        except json.JSONDecodeError:
            raise AssertionError(
                f"run-stream did not emit JSON for {path.name}: "
                f"rc={rc} stdout={out[:200]!r} stderr={err[:200]!r}"
            )
        return rc, document, out

    def check_status(document, check_id):
        for item in document["checks"]:
            if item["id"] == check_id:
                return item["status"]
        return "missing"

    def all_pass(document):
        return all(item["status"] == "pass" for item in document["checks"])

    # 1. Generous budget: start, five polls (two pending, two items, close).
    probe_job = job("probe", 1000000, outer, inner)
    rc, doc, _ = stream(probe_job)
    validate(report_schema, doc, "probe")
    case("generous run completes", rc == 0 and doc["result"] == "completed")
    case("six frames execute", len(doc["frames"]) == 6)
    case("two pending waits are recorded", len(doc["waits"]) == 2)
    case("waiting charges no fuel", doc["wait_fuel"] == 0)
    case("all SV checks pass", all_pass(doc))
    case("claim is total-consumption", doc["claim"] == "total-consumption")
    case("continuation id is hex64", len(doc["continuation_id"]) == 64)
    case(
        "frame ownership follows roles",
        [f["owner"] for f in doc["frames"]]
        == ["outer", "stream", "stream", "stream", "stream", "stream"],
    )
    case(
        "poll results follow the script",
        [f["poll_result"] for f in doc["frames"]] == [None, 0, 1, 0, 1, 2],
    )
    case("two items are counted", doc["items"] == 2 and doc["closed"] is True)
    case(
        "waits follow pending polls",
        [w["after_frame"] for w in doc["waits"]] == [1, 3],
    )

    frame_used = [f["fuel_used"] for f in doc["frames"]]
    start_cost = frame_used[0]
    first_poll_cost = frame_used[1]
    total = sum(frame_used)
    case("consumption equals frame usage", doc["consumed"] == total)

    # 2. Context and continuation ids bind the inputs.
    job_sha = hashlib.sha256(probe_job.read_bytes()).hexdigest()
    outer_sha = hashlib.sha256(outer.read_bytes()).hexdigest()
    inner_sha = hashlib.sha256(inner.read_bytes()).hexdigest()
    context_id = hashlib.sha256(
        (
            "stream-context-v1\n"
            + job_sha + "\n"
            + outer_sha + "\n"
            + "1000000\n"
            + "start\n"
            + inner_sha + "\n"
            + "poll\n"
            + "8"
        ).encode()
    ).hexdigest()
    continuation_id = hashlib.sha256(
        (
            "stream-continuation-v1\n"
            + context_id + "\n"
            + inner_sha + "\n"
            + "poll\n"
            + "start"
        ).encode()
    ).hexdigest()
    case("context id recomputes", doc["context_id"] == context_id)
    case("continuation id recomputes", doc["continuation_id"] == continuation_id)

    # 3. Exact budget: every frame is paid, nothing overruns.
    exact_job = job("exact", total, outer, inner)
    rc, doc, _ = stream(exact_job)
    case("exact budget completes", rc == 0 and doc["result"] == "completed")
    case("exact budget leaves zero", doc["remaining"] == 0 and doc["consumed"] == total)

    # 4. One fuel short at the closing poll: it exhausts, earlier items stand.
    rc, doc, _ = stream(job("short-close", total - 1, outer, inner))
    validate(report_schema, doc, "short-close")
    case(
        "closing poll exhaustion is classified",
        rc == 20 and doc["class"] == "poll_fuel_exhausted" and doc["result"] == "exhausted",
    )
    case("closing exhaustion still closes the ledger", all_pass(doc))
    case("closing exhaustion keeps the two delivered items", doc["items"] == 2)
    case("closing exhaustion reports the stream open", doc["closed"] is False)
    case("closing exhaustion keeps six frames", len(doc["frames"]) == 6)

    # 5. Budget enough for start but not the first poll.
    rc, doc, _ = stream(job("short-poll", start_cost + first_poll_cost - 1, outer, inner))
    case(
        "first poll exhaustion is classified",
        rc == 20
        and doc["class"] == "poll_fuel_exhausted"
        and len(doc["frames"]) == 2,
    )
    case("first poll exhaustion keeps wait ledger empty", doc["wait_fuel"] == 0)

    # 6. Budget enough for exactly one poll: the next begins from zero.
    rc, doc, _ = stream(job("second-poll", start_cost + first_poll_cost, outer, inner))
    case(
        "second poll starts from the settled balance",
        rc == 20 and doc["class"] == "poll_fuel_exhausted" and len(doc["frames"]) == 3,
    )
    case(
        "a wait follows the first pending poll without charging",
        len(doc["waits"]) == 1 and doc["frames"][1]["poll_result"] == 0,
    )

    # 7. Budget below start.
    rc, doc, _ = stream(job("short-start", start_cost - 1, outer, inner))
    case(
        "start exhaustion is classified",
        rc == 20 and doc["class"] == "start_fuel_exhausted" and len(doc["frames"]) == 1,
    )
    rc, doc, _ = stream(job("zero", 0, outer, inner))
    case("zero budget exhausts at start", rc == 20 and doc["class"] == "start_fuel_exhausted")

    # 8. A stream that closes on the first poll.
    rc, doc, _ = stream(job("once", 1000000, outer, once))
    case("immediate close skips waits", rc == 0 and doc["waits"] == [])
    case(
        "immediate close has one poll",
        len(doc["frames"]) == 2
        and doc["frames"][1]["poll_result"] == 2
        and doc["items"] == 0
        and doc["closed"] is True,
    )

    # 9. Guest traps at start and poll.
    rc, doc, _ = stream(job("trap-poll", 1000000, outer, trap))
    validate(report_schema, doc, "trap-poll")
    case(
        "poll trap is classified",
        rc == 21 and doc["class"] == "poll_guest_trap" and len(doc["frames"]) == 2,
    )
    rc, doc, _ = stream(job("trap-start", 1000000, start_trap, inner))
    case("start trap is classified", rc == 21 and doc["class"] == "start_guest_trap")

    # 10. A stream that never closes hits the poll limit.
    rc, doc, _ = stream(job("poll-limit", 1000000, outer, pending, max_polls=3))
    validate(report_schema, doc, "poll-limit")
    case(
        "poll limit fails closed",
        rc == 4 and doc["result"] == "incomplete" and doc["claim"] == "none",
    )
    case("poll limit records no total consumption", doc["consumed"] is None)

    # 11. A poll result other than 0/1/2 is rejected.
    rc, doc, _ = stream(job("bad-status", 1000000, outer, bad_status))
    case("invalid poll result fails closed", rc == 4 and doc["result"] == "incomplete")

    # 12. Original-bound verification.
    rc, doc, _ = stream(job("originals", 1000000, outer, inner, originals=True))
    case("originals verify", rc == 0 and doc["result"] == "completed")
    case(
        "artifact records original-bound",
        doc["artifact"]["outer_verification"] == "original-bound"
        and doc["artifact"]["inner_original_sha256"]
        == hashlib.sha256(inner_raw.read_bytes()).hexdigest(),
    )
    wrong = work / "wrong-original.json"
    document = json.loads((work / "probe.json").read_text())
    document["outer"]["original"] = inner_raw.name
    wrong.write_text(json.dumps(document, indent=2) + "\n")
    rc, doc, _ = stream(wrong)
    case("wrong original is rejected", rc == 4 and doc["code"] == "SC-E004")

    # 13. Absolute paths and nested job directories.
    rc, doc, _ = stream(job("absolute", 1000000, outer, inner, absolute=True))
    case("absolute module paths work", rc == 0 and doc["result"] == "completed")
    nested = work / "nested"
    nested_job = job("job", 1000000, outer, inner, directory=nested, prefix="../")
    rc, doc, _ = stream(nested_job)
    case("nested job directory works", rc == 0 and doc["result"] == "completed")

    # 14. Deterministic output.
    out_path = work / "deterministic.json"
    rc, doc, out = stream(exact_job, "-o", out_path)
    case("output file matches stdout", json.loads(out_path.read_text()) == doc)
    rc2, doc2, out2 = stream(exact_job)
    case("repeated runs are deterministic", rc2 == 0 and out2 == out)

    # 15. Input and verification failures.
    malformed = work / "malformed.json"
    malformed.write_text("{not json")
    rc, doc, _ = stream(malformed)
    validate(error_schema, doc, "malformed")
    case("malformed job is rejected", rc == 2 and doc["code"] == "SC-E001")

    rc, doc, _ = stream(job("unknown-schema", 100, outer, inner, schema="stream-context-v2"))
    validate(error_schema, doc, "unknown-schema")
    case("unknown schema is rejected", rc == 6 and doc["code"] == "SC-E002")

    duplicate = work / "duplicate.json"
    duplicate.write_text(
        '{"schema_version":"stream-context-v1","budget":"100","budget":"200",'
        '"outer":{"module":"outer.m.wasm","start":"start"},'
        '"inner":{"module":"inner.m.wasm","poll":"poll"}}'
    )
    rc, doc, _ = stream(duplicate)
    case("duplicate key is rejected", rc == 2 and doc["code"] == "SC-E001")

    unknown_field = work / "unknown-field.json"
    document = json.loads((work / "probe.json").read_text())
    document["extra"] = 1
    unknown_field.write_text(json.dumps(document))
    rc, doc, _ = stream(unknown_field)
    case("unknown job field is rejected", rc == 2 and doc["code"] == "SC-E001")

    missing = work / "missing.json"
    document = json.loads((work / "probe.json").read_text())
    document["outer"]["module"] = "absent.wasm"
    missing.write_text(json.dumps(document))
    rc, doc, _ = stream(missing)
    case("missing module is rejected", rc == 2 and doc["code"] == "SC-E005")

    rc, doc, _ = stream(job("no-start", 1000000, outer, inner, outer_start="begin"))
    case("missing start export is rejected", rc == 4 and doc["code"] == "SC-E004")

    rc, doc, _ = stream(job("no-poll", 1000000, outer, inner, inner_poll="next"))
    case("missing poll export is rejected", rc == 4 and doc["code"] == "SC-E004")

    raw_outer_job = work / "raw-outer.json"
    document = json.loads((work / "probe.json").read_text())
    document["outer"]["module"] = plain_raw.name
    raw_outer_job.write_text(json.dumps(document, indent=2) + "\n")
    rc, doc, _ = stream(raw_outer_job)
    case("unmetered outer is rejected", rc == 4 and doc["code"] == "SC-E004")

    rc, doc, _ = stream(job("zero-polls", 1000000, outer, inner, max_polls=0))
    case("max_polls zero is rejected", rc == 2 and doc["code"] == "SC-E001")

    # 16. Host cancellation after the requested pending poll, then one release.
    rc, doc, _ = stream(
        job(
            "cancel-second",
            1000000,
            outer,
            inner,
            cancel_after_pending=2,
            release=True,
        )
    )
    validate(report_schema, doc, "cancel-second")
    case(
        "cancellation terminates the stream",
        rc == 0 and doc["result"] == "cancelled" and doc["class"] == "cancelled",
    )
    case("cancellation leaves the stream open", doc["closed"] is False)
    case(
        "cancellation is bound to the second pending poll",
        doc["cancelled"] is True
        and [e["kind"] for e in doc["events"]] == ["cancel", "release"]
        and [e["after_frame"] for e in doc["events"]] == [3, 3],
    )
    case(
        "cancellation stops before the next poll",
        len(doc["frames"]) == 4
        and [f["poll_result"] for f in doc["frames"]] == [None, 0, 1, 0],
    )
    case(
        "only the first pending poll waits",
        [w["after_frame"] for w in doc["waits"]] == [1],
    )
    case(
        "cancellation keeps the delivered item",
        doc["items"] == 1 and doc["claim"] == "total-consumption",
    )
    case("cancellation records zero event fuel", all(e["charged_fuel"] == 0 for e in doc["events"]))
    case("cancellation passes all checks", all_pass(doc))

    # 17. Cancellation at the first pending poll.
    rc, doc, _ = stream(
        job(
            "cancel-first",
            1000000,
            outer,
            inner,
            cancel_after_pending=1,
            release=True,
        )
    )
    case(
        "first pending poll cancels",
        rc == 0
        and doc["result"] == "cancelled"
        and len(doc["frames"]) == 2
        and doc["items"] == 0
        and doc["waits"] == [],
    )
    case(
        "first pending cancellation releases once",
        doc["released"] is True
        and [e["kind"] for e in doc["events"]] == ["cancel", "release"],
    )

    # 18. Release without cancellation follows a normal close.
    rc, doc, _ = stream(job("release-only", 1000000, outer, inner, release=True))
    validate(report_schema, doc, "release-only")
    case(
        "release-only close remains completed",
        rc == 0 and doc["result"] == "completed" and doc["cancelled"] is False,
    )
    case(
        "release-only records one final release",
        doc["released"] is True
        and doc["events"] == [{"after_frame": 5, "kind": "release", "charged_fuel": 0}],
    )

    # 19. A stream may close before the requested pending poll; no cancel occurs.
    rc, doc, _ = stream(
        job(
            "close-before-cancel",
            1000000,
            outer,
            once,
            cancel_after_pending=2,
            release=True,
        )
    )
    validate(report_schema, doc, "close-before-cancel")
    case(
        "early close keeps the completed result",
        rc == 0 and doc["result"] == "completed" and doc["cancelled"] is False,
    )
    case(
        "early close still releases once",
        doc["released"] is True
        and [e["kind"] for e in doc["events"]] == ["release"],
    )

    # 20. Invalid lifecycle jobs fail closed before execution.
    rc, doc, _ = stream(
        job("cancel-no-release", 1000000, outer, inner, cancel_after_pending=1)
    )
    case("cancel without release is rejected", rc == 2 and doc["code"] == "SC-E001")
    rc, doc, _ = stream(
        job(
            "cancel-zero",
            1000000,
            outer,
            inner,
            cancel_after_pending=0,
            release=True,
        )
    )
    case("zero cancellation index is rejected", rc == 2 and doc["code"] == "SC-E001")
    rc, doc, _ = stream(
        job(
            "cancel-beyond-limit",
            1000000,
            outer,
            inner,
            max_polls=2,
            cancel_after_pending=3,
            release=True,
        )
    )
    case("cancellation beyond max_polls is rejected", rc == 2 and doc["code"] == "SC-E001")

    # 21. A JSON integer budget is accepted.
    integer = work / "integer-budget.json"
    document = json.loads((work / "probe.json").read_text())
    document["budget"] = total
    integer.write_text(json.dumps(document))
    rc, doc, _ = stream(integer)
    case("JSON integer budget works", rc == 0 and doc["consumed"] == total)

    print(f"stream-context: {CASES}/{CASES} cases passed")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
