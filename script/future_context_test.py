#!/usr/bin/env python3
"""C5 Future/Stream continuation budget contract test.

Builds a metered outer module exporting start()/resume(i32) and a metered
inner module exporting poll() -> i32 with a mutable counter. Runs
`liwenfuel run-future` through the embedded V8 executor and checks shared
budget propagation across start, pending polls and resume, zero-charged host
waits, one ready poll and one resume, exhaustion classification and the
report schema.

Usage: python3 script/future_context_test.py [--cli PATH]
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


def outer_module(start_cost=2, resume_cost=4, start_trap=False, resume_trap=False):
    # start() -> () and resume(i32) -> (); each burns a fixed instruction count.
    def body(repeats, has_param, trap):
        if trap:
            return bytes([0x00, 0x00, 0x0B])
        out = [0x00]
        if has_param:
            out += [0x20, 0x00, 0x1A]
        out += list(BURN * repeats)
        out += [0x0B]
        return bytes(out)

    return module(
        [([], []), ([0x7F], [])],
        [("start", 0), ("resume", 1)],
        [
            body(start_cost, False, start_trap),
            body(resume_cost, True, resume_trap),
        ],
        type_indices=[0, 1],
    )


def inner_module(ready_at=3, trap=False, status_value=None, always_pending=False):
    if trap:
        body = bytes([0x00, 0x00, 0x0B])
    elif status_value is not None:
        body = bytes([0x00, 0x41, *sleb(status_value), 0x0B])
    else:
        target = 100 if always_pending else ready_at
        body = bytes(
            [
                0x00,
                0x23,
                0x00,
                0x41,
                *sleb(1),
                0x6A,
                0x24,
                0x00,
                0x23,
                0x00,
                0x41,
                *sleb(target),
                0x4E,
                0x0B,
            ]
        )
    return module([([], [0x7F])], [("poll", 0)], [body], globals_=[bytes([0x41, 0])])


def plain_module():
    # A valid Core module exporting the expected names but without the metering ABI.
    return module(
        [([], []), ([0x7F], [])],
        [("start", 0), ("resume", 1)],
        [bytes([0x00, 0x0B]), bytes([0x00, 0x0B])],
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
        print("future-context: not executed (node unavailable)")
        return 77

    report_schema = None
    error_schema = None
    if jsonschema is not None:
        report_schema = jsonschema.Draft202012Validator(
            json.loads((ROOT / "contracts/schemas/future-context-report.schema.json").read_text())
        )
        error_schema = jsonschema.Draft202012Validator(
            json.loads((ROOT / "contracts/schemas/future-context-error.schema.json").read_text())
        )

    work = Path(tempfile.mkdtemp(prefix="lf_future_"))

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

    def write_raw(label, payload):
        path = work / f"{label}.wasm"
        path.write_bytes(payload)
        metered = work / f"{label}.m.wasm"
        instrument(path, metered)
        return path, metered

    outer_raw, outer = write_raw("outer", outer_module())
    start_trap_raw, start_trap = write_raw("start-trap", outer_module(start_trap=True))
    resume_trap_raw, resume_trap = write_raw("resume-trap", outer_module(resume_trap=True))
    plain_raw, plain = write_raw("plain", plain_module())
    inner_raw, inner = write_raw("inner", inner_module(ready_at=3))
    once_raw, once = write_raw("inner-once", inner_module(ready_at=1))
    trap_raw, trap = write_raw("inner-trap", inner_module(trap=True))
    pending_raw, pending = write_raw("inner-pending", inner_module(always_pending=True))
    bad_status_raw, bad_status = write_raw("inner-bad-status", inner_module(status_value=2))

    def job(
        label,
        budget,
        outer_module,
        inner_module,
        *,
        originals=False,
        schema="future-context-v1",
        max_polls=8,
        outer_start="start",
        outer_resume="resume",
        inner_poll="poll",
        directory=None,
        absolute=False,
        prefix="",
        cancel_after_pending=None,
        release=None,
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
                "resume": outer_resume,
            },
            "inner": {
                "module": (str(inner_module) if absolute else prefix + inner_module.name),
                "poll": inner_poll,
            },
        }
        if release is not None:
            document["release"] = release
        if cancel_after_pending is not None:
            document["cancel_after_pending"] = cancel_after_pending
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

    def future(path, *extra):
        rc, out, err = run(cli, "run-future", path, "--json", *extra)
        try:
            document = json.loads(out)
        except json.JSONDecodeError:
            raise AssertionError(
                f"run-future did not emit JSON for {path.name}: "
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

    # 1. Generous budget: start, three polls (two pending), resume.
    probe_job = job("probe", 100000, outer, inner)
    rc, doc, _ = future(probe_job)
    validate(report_schema, doc, "probe")
    case("generous run completes", rc == 0 and doc["result"] == "completed")
    case("three polls execute", len(doc["frames"]) == 5)
    case("two pending waits are recorded", len(doc["waits"]) == 2)
    case("waiting charges no fuel", doc["wait_fuel"] == 0)
    case("all CV checks pass", all_pass(doc))
    case("claim is total-consumption", doc["claim"] == "total-consumption")
    case("continuation id is hex64", len(doc["continuation_id"]) == 64)
    case(
        "frame ownership follows roles",
        [f["owner"] for f in doc["frames"]] == ["outer", "future", "future", "future", "outer"],
    )
    case(
        "ready poll is last and resume follows",
        doc["frames"][3]["ready"] == 1 and doc["frames"][4]["role"] == "resume",
    )

    start_cost = doc["frames"][0]["fuel_used"]
    poll_cost = doc["frames"][1]["fuel_used"]
    resume_cost = doc["frames"][4]["fuel_used"]
    total = start_cost + 3 * poll_cost + resume_cost
    case("consumption equals frame usage", doc["consumed"] == total)

    # 2. Context and continuation ids bind the inputs.
    job_sha = hashlib.sha256(probe_job.read_bytes()).hexdigest()
    outer_sha = hashlib.sha256(outer.read_bytes()).hexdigest()
    inner_sha = hashlib.sha256(inner.read_bytes()).hexdigest()
    context_id = hashlib.sha256(
        (
            "future-context-v1\n"
            + job_sha + "\n"
            + outer_sha + "\n"
            + "100000\n"
            + "start\n"
            + "resume\n"
            + inner_sha + "\n"
            + "poll\n"
            + "8"
        ).encode()
    ).hexdigest()
    continuation_id = hashlib.sha256(
        (
            "future-continuation-v1\n"
            + context_id + "\n"
            + inner_sha + "\n"
            + "poll\n"
            + "start.resume"
        ).encode()
    ).hexdigest()
    case("context id recomputes", doc["context_id"] == context_id)
    case("continuation id recomputes", doc["continuation_id"] == continuation_id)

    # 3. Exact budget: every frame is paid, nothing overruns.
    exact_job = job("exact", total, outer, inner)
    rc, doc, _ = future(exact_job)
    case("exact budget completes", rc == 0 and doc["result"] == "completed")
    case("exact budget leaves zero", doc["remaining"] == 0 and doc["consumed"] == total)

    # 4. One fuel short at resume: the resume frame exhausts, polls do not.
    rc, doc, _ = future(job("short-resume", total - 1, outer, inner))
    validate(report_schema, doc, "short-resume")
    case(
        "resume exhaustion is classified",
        rc == 20
        and doc["class"] == "resume_fuel_exhausted"
        and doc["result"] == "exhausted",
    )
    case("resume exhaustion still closes the ledger", all_pass(doc))
    case("resume exhaustion does not reset polls", len(doc["frames"]) == 5)

    # 5. Budget enough for start but not the first poll.
    rc, doc, _ = future(job("short-poll", start_cost + poll_cost - 1, outer, inner))
    case(
        "poll exhaustion is classified",
        rc == 20
        and doc["class"] == "poll_fuel_exhausted"
        and len(doc["frames"]) == 2,
    )
    case("poll exhaustion keeps wait ledger empty", doc["wait_fuel"] == 0)

    # 6. Budget enough for exactly one poll: the second begins from zero.
    rc, doc, _ = future(job("second-poll", start_cost + poll_cost, outer, inner))
    case(
        "second poll starts from the settled balance",
        rc == 20
        and doc["class"] == "poll_fuel_exhausted"
        and len(doc["frames"]) == 3,
    )
    case(
        "a wait follows the first pending poll without charging",
        len(doc["waits"]) == 1 and doc["frames"][1]["ready"] == 0,
    )

    # 7. Budget below start.
    rc, doc, _ = future(job("short-start", start_cost - 1, outer, inner))
    case(
        "start exhaustion is classified",
        rc == 20
        and doc["class"] == "start_fuel_exhausted"
        and len(doc["frames"]) == 1,
    )
    rc, doc, _ = future(job("zero", 0, outer, inner))
    case("zero budget exhausts at start", rc == 20 and doc["class"] == "start_fuel_exhausted")

    # 8. A poll that is ready immediately.
    rc, doc, _ = future(job("once", 100000, outer, once))
    case("immediate ready skips waits", rc == 0 and doc["waits"] == [])
    case(
        "immediate ready has one poll",
        len(doc["frames"]) == 3 and doc["frames"][1]["ready"] == 1,
    )

    # 9. Guest traps at each stage.
    rc, doc, _ = future(job("trap-poll", 100000, outer, trap))
    validate(report_schema, doc, "trap-poll")
    case(
        "poll trap is classified",
        rc == 21 and doc["class"] == "poll_guest_trap" and len(doc["frames"]) == 2,
    )
    rc, doc, _ = future(job("trap-start", 100000, start_trap, inner))
    case("start trap is classified", rc == 21 and doc["class"] == "start_guest_trap")
    rc, doc, _ = future(job("trap-resume", 100000, resume_trap, inner))
    case(
        "resume trap is classified",
        rc == 21
        and doc["class"] == "resume_guest_trap"
        and doc["frames"][-1]["role"] == "resume",
    )

    # 10. A future that never becomes ready hits the poll limit.
    rc, doc, _ = future(job("poll-limit", 100000, outer, pending, max_polls=2))

    validate(report_schema, doc, "poll-limit")
    case(
        "poll limit fails closed",
        rc == 4 and doc["result"] == "incomplete" and doc["claim"] == "none",
    )
    case("poll limit records no total consumption", doc["consumed"] is None)

    # 11. A poll status other than 0/1 is rejected.
    rc, doc, _ = future(job("bad-status", 100000, outer, bad_status))
    case("invalid poll status fails closed", rc == 4 and doc["result"] == "incomplete")

    # 12. Original-bound verification.
    rc, doc, _ = future(job("originals", 100000, outer, inner, originals=True))
    case("originals verify", rc == 0 and doc["result"] == "completed")
    case(
        "artifact records original-bound",
        doc["artifact"]["outer_verification"] == "original-bound"
        and doc["artifact"]["inner_original_sha256"] == hashlib.sha256(inner_raw.read_bytes()).hexdigest(),
    )
    # Build a job whose outer original is not the outer module's original.
    wrong = work / "wrong-original.json"
    document = json.loads((work / "probe.json").read_text())
    document["outer"]["original"] = inner_raw.name
    wrong.write_text(json.dumps(document, indent=2) + "\n")
    rc, doc, _ = future(wrong)
    case("wrong original is rejected", rc == 4 and doc["code"] == "FC-E004")

    # 13. Absolute paths and nested job directories.
    rc, doc, _ = future(job("absolute", 100000, outer, inner, absolute=True))
    case("absolute module paths work", rc == 0 and doc["result"] == "completed")
    nested = work / "nested"
    nested_job = job(
        "job", 100000, outer, inner, directory=nested, prefix="../",
    )
    rc, doc, _ = future(nested_job)
    case("nested job directory works", rc == 0 and doc["result"] == "completed")

    # 14. Deterministic output.
    out_path = work / "deterministic.json"
    rc, doc, out = future(exact_job, "-o", out_path)
    case("output file matches stdout", json.loads(out_path.read_text()) == doc)
    rc2, doc2, out2 = future(exact_job)
    case("repeated runs are deterministic", rc2 == 0 and out2 == out)

    # 15. Input and verification failures.
    malformed = work / "malformed.json"
    malformed.write_text("{not json")
    rc, doc, _ = future(malformed)
    validate(error_schema, doc, "malformed")
    case("malformed job is rejected", rc == 2 and doc["code"] == "FC-E001")

    rc, doc, _ = future(job("unknown-schema", 100, outer, inner, schema="future-context-v2"))
    validate(error_schema, doc, "unknown-schema")
    case("unknown schema is rejected", rc == 6 and doc["code"] == "FC-E002")

    duplicate = work / "duplicate.json"
    duplicate.write_text(
        '{"schema_version":"future-context-v1","budget":"100","budget":"200",'
        '"outer":{"module":"outer.m.wasm","start":"start","resume":"resume"},'
        '"inner":{"module":"inner.m.wasm","poll":"poll"}}'
    )
    rc, doc, _ = future(duplicate)
    case("duplicate key is rejected", rc == 2 and doc["code"] == "FC-E001")

    unknown_field = work / "unknown-field.json"
    document = json.loads((work / "probe.json").read_text())
    document["extra"] = 1
    unknown_field.write_text(json.dumps(document))
    rc, doc, _ = future(unknown_field)
    case("unknown job field is rejected", rc == 2 and doc["code"] == "FC-E001")

    missing = work / "missing.json"
    document = json.loads((work / "probe.json").read_text())
    document["outer"]["module"] = "absent.wasm"
    missing.write_text(json.dumps(document))
    rc, doc, _ = future(missing)
    case("missing module is rejected", rc == 2 and doc["code"] == "FC-E005")

    rc, doc, _ = future(job("no-start", 100000, outer, inner, outer_start="begin"))
    case("missing start export is rejected", rc == 4 and doc["code"] == "FC-E004")

    rc, doc, _ = future(job("no-resume", 100000, outer, inner, outer_resume="finish"))
    case("missing resume export is rejected", rc == 4 and doc["code"] == "FC-E004")

    rc, doc, _ = future(job("no-poll", 100000, outer, inner, inner_poll="next"))
    case("missing poll export is rejected", rc == 4 and doc["code"] == "FC-E004")

    raw_outer_job = work / "raw-outer.json"
    document = json.loads((work / "probe.json").read_text())
    document["outer"]["module"] = plain_raw.name
    raw_outer_job.write_text(json.dumps(document, indent=2) + "\n")
    rc, doc, _ = future(raw_outer_job)
    case("unmetered outer is rejected", rc == 4 and doc["code"] == "FC-E004")

    rc, doc, _ = future(job("zero-polls", 100000, outer, inner, max_polls=0))
    case("max_polls zero is rejected", rc == 2 and doc["code"] == "FC-E001")

    # 16. A JSON integer budget is accepted.
    integer = work / "integer-budget.json"
    document = json.loads((work / "probe.json").read_text())
    document["budget"] = total
    integer.write_text(json.dumps(document))
    rc, doc, _ = future(integer)
    case("JSON integer budget works", rc == 0 and doc["consumed"] == total)

    # 17. Host cancellation and release.
    rc, doc, _ = future(
        job("cancel-one", 100000, outer, inner,
            cancel_after_pending=1, release=True)
    )
    validate(report_schema, doc, "cancel-one")
    case(
        "cancel after the first pending poll is classified",
        rc == 0 and doc["result"] == "cancelled" and doc["class"] == "cancelled",
    )
    case("cancelled future records both flags", doc["cancelled"] is True and doc["released"] is True)
    case(
        "cancelled future stops before resume",
        [f["role"] for f in doc["frames"]] == ["start", "poll"],
    )
    case(
        "cancelled future records cancel then release",
        [(e["kind"], e["after_frame"]) for e in doc["events"]]
        == [("cancel", 1), ("release", 1)],
    )
    case(
        "cancelled future claims only executed frames",
        doc["claim"] == "total-consumption" and doc["consumed"] == start_cost + poll_cost,
    )
    case("cancelled future charges no lifecycle fuel", doc["wait_fuel"] == 0 and all_pass(doc))

    rc, doc, _ = future(
        job("cancel-two", 100000, outer, inner,
            cancel_after_pending=2, release=True)
    )
    validate(report_schema, doc, "cancel-two")
    case(
        "cancel after the second pending poll keeps the earlier wait",
        rc == 0
        and doc["result"] == "cancelled"
        and len(doc["frames"]) == 3
        and len(doc["waits"]) == 1,
    )
    case(
        "second-pending cancel is final",
        doc["events"] == [
            {"after_frame": 2, "kind": "cancel", "charged_fuel": 0},
            {"after_frame": 2, "kind": "release", "charged_fuel": 0},
        ],
    )

    rc, doc, _ = future(job("release-only", 100000, outer, inner, release=True))
    validate(report_schema, doc, "release-only")
    case(
        "release without cancel follows ordinary completion",
        rc == 0 and doc["result"] == "completed" and doc["released"] is True,
    )
    case(
        "release attaches to the final resume",
        doc["events"] == [{"after_frame": 4, "kind": "release", "charged_fuel": 0}],
    )

    rc, doc, _ = future(job("cancel-too-late", start_cost + poll_cost - 1, outer, inner,
                            cancel_after_pending=1, release=True))
    validate(report_schema, doc, "cancel-too-late")
    case(
        "a future that exhausts before the requested pending poll is not cancelled",
        rc == 20 and doc["class"] == "poll_fuel_exhausted"
        and doc["cancelled"] is False and check_status(doc, "CV-506") == "pass",
    )
    case(
        "the requested release is still recorded once",
        doc["claim"] == "total-consumption"
        and [e["kind"] for e in doc["events"]] == ["release"],
    )

    rc, doc, _ = future(job("cancel-no-release", 100000, outer, inner,
                            cancel_after_pending=1))
    validate(error_schema, doc, "cancel-no-release")
    case("cancel without release is rejected", rc == 2 and doc["code"] == "FC-E001")

    rc, doc, _ = future(job("cancel-zero", 100000, outer, inner,
                            cancel_after_pending=0, release=True))
    case("cancel after zero pending polls is rejected", rc == 2 and doc["code"] == "FC-E001")

    rc, doc, _ = future(job("cancel-beyond", 100000, outer, inner, max_polls=2,
                            cancel_after_pending=3, release=True))
    case("cancel beyond max_polls is rejected", rc == 2 and doc["code"] == "FC-E001")

    print(f"future-context: {CASES}/{CASES} cases passed")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
