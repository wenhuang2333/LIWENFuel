#!/usr/bin/env python3
"""C3 invocation budget context contract test.

Builds a metered outer module with a declared host import and a metered inner
module, then runs `liwenfuel run-context` through the embedded V8 executor.
Checks budget propagation across the boundary, nested exhaustion and trap
classification, attribution, ledger completeness and the report schema.

Usage: python3 script/invocation_context_test.py [--cli PATH]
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


def section(sid, payload):
    return bytes([sid]) + uleb(len(payload)) + payload


def vec(items):
    return uleb(len(items)) + b"".join(items)


def name(s):
    raw = s.encode()
    return uleb(len(raw)) + raw


def module(func_types, exports, bodies, imports=()):
    types = section(
        1,
        vec(
            [
                bytes([0x60, len(params), *params, len(results), *results])
                for params, results in func_types
            ]
        ),
    )
    imp = b""
    if imports:
        imp = section(
            2,
            vec(
                [
                    name(mod) + name(field) + bytes([0x00]) + uleb(type_index)
                    for mod, field, type_index in imports
                ]
            ),
        )
    funcs = section(3, vec([bytes([0x00]) for _ in bodies]))
    exps = section(
        7,
        vec([name(n) + bytes([0x00]) + uleb(index) for n, index in exports]),
    )
    code = section(10, vec([uleb(len(b)) + b for b in bodies]))
    return b"\0asm\x01\0\0\0" + types + imp + funcs + exps + code


def outer_with_calls(calls):
    # One function import env.call_b at index 0; run at index 1 calls it.
    body = bytes([0x00] + [0x10, 0x00] * calls + [0x0B])
    return module(
        [([], [])],
        [("run", 1)],
        [body],
        imports=[("env", "call_b", 0)],
    )


def inner_ok():
    # run() -> i32 { 1 + 2 }, cost 3 under cost-v1.
    return module(
        [([], [0x7F])],
        [("run", 0)],
        [bytes([0x00, 0x41, 0x01, 0x41, 0x02, 0x6A, 0x0B])],
    )


def inner_trap():
    return module([([], [])], [("run", 0)], [bytes([0x00, 0x00, 0x0B])])


def plain_module():
    return module(
        [([], [0x7F])],
        [("run", 0)],
        [bytes([0x00, 0x41, 0x01, 0x41, 0x02, 0x6A, 0x0B])],
    )


def trap_module():
    return module([([], [])], [("run", 0)], [bytes([0x00, 0x00, 0x0B])])


def run(cli, *argv):
    proc = subprocess.run(
        [str(cli), *map(str, argv)], capture_output=True, text=True, check=False
    )
    return proc.returncode, proc.stdout, proc.stderr


def sha256(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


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
        print("invocation-context: not executed (node unavailable)")
        return 77

    report_schema = None
    error_schema = None
    if jsonschema is not None:
        report_schema = jsonschema.Draft202012Validator(
            json.loads((ROOT / "contracts/schemas/invocation-context-report.schema.json").read_text())
        )
        error_schema = jsonschema.Draft202012Validator(
            json.loads((ROOT / "contracts/schemas/invocation-context-error.schema.json").read_text())
        )

    work = Path(tempfile.mkdtemp(prefix="lf_context_"))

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

    outer1_raw, outer1 = write_raw("outer1", outer_with_calls(1))
    outer2_raw, outer2 = write_raw("outer2", outer_with_calls(2))
    plain_raw, plain = write_raw("plain", plain_module())
    trap_raw, trap = write_raw("trap", trap_module())
    inner_raw, inner = write_raw("inner", inner_ok())
    trap_inner_raw, trap_inner = write_raw("inner-trap", inner_trap())

    def job(
        label,
        budget,
        outer,
        inner_module=None,
        import_field="call_b",
        originals=False,
        schema="invocation-context-v1",
    ):
        path = work / f"{label}.json"
        document = {
            "schema_version": schema,
            "budget": str(budget),
            "outer": {"module": outer.name, "export": "run"},
        }
        if originals:
            document["outer"]["original"] = outer.name.replace(".m.wasm", ".wasm")
        if inner_module is not None:
            document["inner"] = {
                "module": inner_module.name,
                "export": "run",
                "import_module": "env",
                "import_field": import_field,
            }
            if originals:
                document["inner"]["original"] = inner_module.name.replace(".m.wasm", ".wasm")
        path.write_text(json.dumps(document, indent=2) + "\n")
        return path

    def context(path, *extra):
        rc, out, err = run(cli, "run-context", path, "--json", *extra)
        try:
            document = json.loads(out)
        except json.JSONDecodeError:
            raise AssertionError(
                f"run-context did not emit JSON for {path.name}: "
                f"rc={rc} stdout={out[:200]!r} stderr={err[:200]!r}"
            )
        return rc, document, out

    def check_status(document, check_id):
        for item in document["checks"]:
            if item["id"] == check_id:
                return item["status"]
        return "missing"

    # 1. Completed context: outer pre-charges 20, inner uses 3.
    completed_job = job("completed", 100, outer1, inner)
    rc, doc, _ = context(completed_job)
    completed_doc = doc
    validate(report_schema, doc, "completed")
    case("completed exit", rc == 0)
    case("completed result", doc["result"] == "completed" and doc["class"] == "completed")
    case("completed ledger", doc["ledger"] == "complete" and doc["claim"] == "total-consumption")
    case("completed consumption", doc["consumed"] == 23 and doc["remaining"] == 77 and doc["overrun"] == 0)
    case("completed frames", len(doc["frames"]) == 2)
    outer_frame = doc["frames"][0]
    inner_frame = doc["frames"][1]
    case(
        "outer balances",
        outer_frame["entry_balance"] == 100
        and outer_frame["exit_balance"] == 77
        and outer_frame["self_fuel"] == 20,
    )
    case(
        "inner balances",
        inner_frame["entry_balance"] == 80
        and inner_frame["exit_balance"] == 77
        and inner_frame["boundary_balance"] == 80
        and inner_frame["self_fuel"] == 3,
    )
    case("completed checks", all(item["status"] == "pass" for item in doc["checks"]))
    case("job digest", doc["job_sha256"] == sha256(completed_job))
    case("context id length", len(doc["context_id"]) == 64)

    # 2. Exact budget: the context completes with zero remaining.
    rc, doc, _ = context(job("exact", 23, outer1, inner))
    validate(report_schema, doc, "exact")
    case("exact budget", rc == 0 and doc["consumed"] == 23 and doc["remaining"] == 0)

    # 3. Nested exhaustion at the boundary.
    rc, doc, _ = context(job("nested-exhaust", 22, outer1, inner))
    validate(report_schema, doc, "nested exhaust")
    case("nested exhaustion exit", rc == 20)
    case("nested exhaustion class", doc["result"] == "exhausted" and doc["class"] == "nested_fuel_exhausted")
    case(
        "nested exhaustion readings",
        doc["consumed"] == 22
        and doc["remaining"] == 0
        and doc["overrun"] == 1
        and doc["frames"][1]["exit_balance"] == -1
        and doc["frames"][1]["status"] == 1,
    )
    case("nested exhaustion claim", doc["claim"] == "total-consumption" and doc["ledger"] == "complete")
    case("nested exhaustion checks", all(item["status"] == "pass" for item in doc["checks"]))

    # 4. Outer exhaustion before the boundary.
    rc, doc, _ = context(job("outer-exhaust", 19, outer1, inner))
    validate(report_schema, doc, "outer exhaust")
    case("outer exhaustion exit", rc == 20)
    case("outer exhaustion class", doc["class"] == "outer_fuel_exhausted" and len(doc["frames"]) == 1)
    case("outer exhaustion readings", doc["consumed"] == 19 and doc["overrun"] == 1)
    case("outer exhaustion checks", all(item["status"] == "pass" for item in doc["checks"]))

    # 5. Zero budget: the pre-charge overdraws by 20 and traps before the import.
    rc, doc, _ = context(job("zero", 0, outer1, inner))
    validate(report_schema, doc, "zero")
    case(
        "zero budget",
        rc == 20
        and doc["class"] == "outer_fuel_exhausted"
        and doc["consumed"] == 0
        and doc["overrun"] == 20
        and doc["frames"][0]["exit_balance"] == -20,
    )

    # 6. Nested guest trap.
    rc, doc, _ = context(job("inner-trap", 100, outer1, trap_inner))
    validate(report_schema, doc, "nested trap")
    case("nested trap exit", rc == 21)
    case("nested trap class", doc["result"] == "trapped" and doc["class"] == "nested_guest_trap")
    case(
        "nested trap frames",
        len(doc["frames"]) == 2
        and doc["frames"][0]["class"] == "aborted_at_boundary"
        and doc["frames"][1]["class"] == "guest_trap"
        and doc["frames"][1]["status"] == 0,
    )
    case("nested trap checks", all(item["status"] == "pass" for item in doc["checks"]))

    # 7. Outer guest trap without a nested call.
    rc, doc, _ = context(job("outer-trap", 100, trap))
    validate(report_schema, doc, "outer trap")
    case("outer trap", rc == 21 and doc["class"] == "outer_guest_trap" and len(doc["frames"]) == 1)

    # 8. Two nested calls carry the balance twice.
    rc, doc, _ = context(job("two-calls", 100, outer2, inner))
    validate(report_schema, doc, "two calls")
    case("two calls exit", rc == 0 and doc["result"] == "completed")
    case("two calls frames", len(doc["frames"]) == 3)
    case(
        "two calls chain",
        doc["frames"][1]["entry_balance"] == 60
        and doc["frames"][1]["exit_balance"] == 57
        and doc["frames"][2]["entry_balance"] == 57
        and doc["frames"][2]["exit_balance"] == 54,
    )
    case("two calls consumption", doc["consumed"] == 46 and doc["remaining"] == 54)
    case("two calls attribution", doc["frames"][0]["self_fuel"] == 40)

    # 9. No nested call at all.
    rc, doc, _ = context(job("plain", 100, plain))
    validate(report_schema, doc, "plain")
    case("plain context", rc == 0 and doc["consumed"] == 3 and len(doc["frames"]) == 1)

    # 10. Determinism and context-id binding.
    _, again, _ = context(completed_job)
    case("determinism", again == completed_doc)
    _, different_budget, _ = context(job("completed-101", 101, outer1, inner))
    case(
        "context id budget binding",
        different_budget["context_id"] != completed_doc["context_id"],
    )

    # 11. Original-bound verification.
    rc, doc, _ = context(job("original", 100, outer1, inner, originals=True))
    validate(report_schema, doc, "original")
    case(
        "original-bound",
        rc == 0
        and doc["artifact"]["outer_verification"] == "original-bound"
        and doc["artifact"]["inner_verification"] == "original-bound",
    )

    # 12. Output file.
    out_path = work / "report.json"
    rc, doc, stdout = context(completed_job, "-o", str(out_path))
    case("output file", rc == 0 and out_path.exists())
    case("output file equals stdout", json.loads(out_path.read_text()) == doc)

    # 13. Rejections and malformed inputs.
    rc, doc, _ = context(job("raw-outer", 100, outer1_raw))
    validate(error_schema, doc, "unmetered")
    case("unmetered outer", rc == 4 and doc["code"] == "IC-E004")

    rc, doc, _ = context(job("bad-import", 100, outer1, inner, import_field="nope"))
    validate(error_schema, doc, "bad import")
    case("missing import", rc == 4 and doc["code"] == "IC-E004")

    bad_original = job("bad-original", 100, outer1, originals=False)
    bad_doc = json.loads(bad_original.read_text())
    bad_doc["outer"]["original"] = inner_raw.name
    bad_original.write_text(json.dumps(bad_doc, indent=2) + "\n")
    rc, doc, _ = context(bad_original)
    validate(error_schema, doc, "bad original")
    case("bad original", rc == 4 and doc["code"] == "IC-E004")

    broken = work / "broken.json"
    broken.write_text("{not json")
    rc, doc, _ = context(broken)
    validate(error_schema, doc, "malformed job")
    case("malformed job", rc == 2 and doc["code"] == "IC-E001")

    rc, doc, _ = context(job("unknown-schema", 100, outer1, schema="invocation-context-v9"))
    validate(error_schema, doc, "unknown schema")
    case("unknown schema", rc == 6 and doc["code"] == "IC-E002")

    duplicate = work / "duplicate.json"
    duplicate.write_text(
        '{"schema_version":"invocation-context-v1","budget":"100","budget":"200",'
        '"outer":{"module":"outer1.m.wasm","export":"run"}}'
    )
    rc, doc, _ = context(duplicate)
    validate(error_schema, doc, "duplicate")
    case("duplicate key", rc == 2 and doc["code"] == "IC-E001")

    missing_file = work / "missing-file.json"
    missing_file.write_text(
        json.dumps(
            {
                "schema_version": "invocation-context-v1",
                "budget": "100",
                "outer": {"module": "does-not-exist.wasm", "export": "run"},
            }
        )
    )
    rc, out, err = run(cli, "run-context", missing_file, "--json")
    try:
        missing_doc = json.loads(out)
    except json.JSONDecodeError:
        raise AssertionError(f"missing module did not emit a JSON error: {out!r}")
    validate(error_schema, missing_doc, "missing module")
    case(
        "missing module",
        rc == 2 and missing_doc["code"] == "IC-E005",
    )

    absolute = work / "absolute.json"
    absolute.write_text(
        json.dumps(
            {
                "schema_version": "invocation-context-v1",
                "budget": "100",
                "outer": {"module": str(outer1), "export": "run", "original": str(outer1_raw)},
                "inner": {
                    "module": str(inner),
                    "export": "run",
                    "original": str(inner_raw),
                    "import_module": "env",
                    "import_field": "call_b",
                },
            }
        )
        + "\n"
    )
    rc, doc, _ = context(absolute)
    validate(report_schema, doc, "absolute module paths")
    case(
        "absolute module paths",
        rc == 0 and doc["result"] == "completed" and doc["consumed"] == 23,
    )

    nested_dir = work / "nested"
    nested_dir.mkdir()
    nested_job = nested_dir / "nested.json"
    nested_job.write_text(
        json.dumps(
            {
                "schema_version": "invocation-context-v1",
                "budget": "100",
                "outer": {"module": "../outer1.m.wasm", "export": "run"},
                "inner": {
                    "module": "../inner.m.wasm",
                    "export": "run",
                    "import_module": "env",
                    "import_field": "call_b",
                },
            }
        )
        + "\n"
    )
    rc, doc, _ = context(nested_job)
    validate(report_schema, doc, "nested job directory")
    case(
        "nested job directory",
        rc == 0 and doc["result"] == "completed" and doc["consumed"] == 23,
    )

    print(f"invocation-context: {CASES} cases passed")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
