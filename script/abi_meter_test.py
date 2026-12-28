#!/usr/bin/env python3
"""Canonical ABI metering attribution (C1) contract test.

Builds a guest core module shaped like a canonical ABI binding, labels its
functions with an external function map, instruments and verifies it, then
checks the per-role reports. Negative controls cover unlabeled functions,
identity mismatches, swapped artifacts, malformed maps and import labels.

Usage: python3 script/abi_meter_test.py [--cli PATH]
"""
import argparse
import copy
import hashlib
import json
import subprocess
import tempfile
from pathlib import Path

try:
    import jsonschema
except ImportError:  # recorded as a skip; the checks still run
    jsonschema = None

ROOT = Path(__file__).resolve().parent.parent
CASES = 0


def schema_validator(name):
    if jsonschema is None:
        return None
    schema = json.loads((ROOT / "contracts/schemas" / name).read_text())
    jsonschema.Draft202012Validator.check_schema(schema)
    return jsonschema.Draft202012Validator(schema)


def validate(validator, value, label):
    if validator is None:
        return
    errors = sorted(validator.iter_errors(value), key=lambda e: list(e.path))
    if errors:
        detail = "\n".join(f"  {list(e.path)}: {e.message}" for e in errors[:5])
        raise AssertionError(f"{label} violates its schema:\n{detail}")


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


def module(func_types, exports, bodies, memory=False):
    types = section(
        1,
        vec(
            [
                bytes([0x60, len(params), *params, len(results), *results])
                for params, results in func_types
            ]
        ),
    )
    funcs = section(3, vec([bytes([0x00]) for _ in bodies]))
    mem = section(5, bytes([0x01, 0x00, 0x01])) if memory else b""
    exps = section(
        7,
        vec([name(n) + bytes([0x00]) + uleb(index) for n, index in exports]),
    )
    code = section(10, vec([uleb(len(b)) + b for b in bodies]))
    return b"\0asm\x01\0\0\0" + types + funcs + mem + exps + code


def abi_module():
    # 0 realloc(i32,i32,i32,i32)->i32, 1 copy_lower(i32,i32,i32)->(),
    # 2 echo(i32,i32)->i32, 3 post_return(i32)->()
    return module(
        [
            ([0x7F, 0x7F, 0x7F, 0x7F], [0x7F]),
            ([0x7F, 0x7F, 0x7F], []),
            ([0x7F, 0x7F], [0x7F]),
            ([0x7F], []),
        ],
        [("echo", 2)],
        [
            bytes([0x00, 0x20, 0x03, 0x0B]),
            bytes([0x00, 0x41, 0x01, 0x40, 0x00, 0x1A, 0x0B]),
            bytes([0x00, 0x41, 0x00, 0x41, 0x00, 0x41, 0x00, 0x20, 0x01, 0x10, 0x00, 0x0B]),
            bytes([0x00, 0x20, 0x00, 0x1A, 0x0B]),
        ],
        memory=True,
    )


def imported_module():
    # One host import at function index 0 and one defined function at index 1.
    types = section(
        1,
        vec([bytes([0x60, 0x00, 0x00])]),
    )
    imports = section(
        2,
        vec([name("env") + name("host") + bytes([0x00]) + uleb(0)]),
    )
    funcs = section(3, vec([bytes([0x00])]))
    exps = section(7, vec([name("run") + bytes([0x00]) + uleb(1)]))
    code = section(10, vec([uleb(4) + bytes([0x00, 0x10, 0x00, 0x0B])]))
    return b"\0asm\x01\0\0\0" + types + imports + funcs + exps + code


def contract_json():
    return {
        "schema_version": "contract-description-v1",
        "canonicalization": "wit-canonical-v1",
        "package": {"namespace": "test", "name": "abi", "version": "0.1.0"},
        "types": [{"name": "blob", "definition": "list<u8>"}],
        "dependencies": [],
        "worlds": [
            {
                "name": "echo-world",
                "imports": [],
                "exports": [{"name": "echo", "signature": "func(blob) -> blob"}],
            }
        ],
    }


def run(cli, *args):
    proc = subprocess.run(
        [str(cli), *map(str, args)], capture_output=True, text=True, check=False
    )
    return proc.returncode, proc.stdout, proc.stderr


def sha(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def report_digest(text):
    cut = text.rfind(',\n  "report_sha256":')
    body = text[:cut] + "\n}"
    return hashlib.sha256(body.encode("utf-8")).hexdigest()


def build_map(contract_sha, module_sha, functions):
    return {
        "schema_version": "canonical-abi-map-v1",
        "canonicalization": "canonical-abi-map-v1",
        "contract_sha256": contract_sha,
        "abi_version": "canonical-abi-v1",
        "module_sha256": module_sha,
        "functions": functions,
    }


def main():
    global CASES
    parser = argparse.ArgumentParser()
    parser.add_argument("--cli", default=str(ROOT / "_build/native/debug/build/cmd/liwenfuel/liwenfuel.exe"))
    args = parser.parse_args()
    cli = Path(args.cli).resolve()
    if not cli.exists():
        raise SystemExit(f"CLI not found: {cli}")

    report_validator = schema_validator("canonical-abi-report.schema.json")
    map_validator = schema_validator("canonical-abi-map.schema.json")
    error_validator = schema_validator("canonical-abi-error.schema.json")

    def case(label, condition):
        global CASES
        if not condition:
            raise AssertionError(label)
        CASES += 1

    with tempfile.TemporaryDirectory(prefix="liwenfuel-abi-") as directory:
        work = Path(directory)
        original = work / "guest.wasm"
        original.write_bytes(abi_module())
        metered = work / "guest.metered.wasm"

        rc, out, err = run(cli, "instrument", original, "-o", metered, "--json")
        case("instrument succeeds", rc == 0)
        instrument = json.loads(out)
        case("instrument reports four functions", instrument["input"]["functions"] == 4)

        rc, out, err = run(cli, "verify", metered, "--original", original, "--json")
        case("verify succeeds", rc == 0)
        verification = json.loads(out)
        case("verify reaches original-bound", verification["verification_level"] == "original-bound")
        case(
            "verify charge points match instrument",
            verification["stats"]["charge_points"] == instrument["plan"]["charge_points"],
        )

        contract = work / "contract.json"
        contract.write_text(json.dumps(contract_json(), indent=2) + "\n")
        rc, out, err = run(cli, "contract-id", contract)
        case("contract-id succeeds", rc == 0)
        contract_sha = out.strip().removeprefix("contract_sha256=")
        case("contract id is a digest", len(contract_sha) == 64)

        functions = [
            {"index": 0, "role": "guest-alloc", "label": "cabi_realloc"},
            {"index": 1, "role": "guest-lower", "label": "copy_lower"},
            {"index": 2, "role": "guest-business", "label": "echo"},
            {"index": 3, "role": "guest-post-return", "label": "post_return"},
        ]
        map_document = build_map(contract_sha, sha(original), functions)
        validate(map_validator, map_document, "map")
        map_path = work / "map.json"
        map_path.write_text(json.dumps(map_document, indent=2) + "\n")

        rc, out, err = run(cli, "abi-meter", original, metered, contract, map_path, "--json")
        case("abi-meter completes", rc == 0)
        report = json.loads(out)
        validate(report_validator, report, "report")
        case("complete result", report["result"] == "complete")
        case("all checks pass", all(c["status"] == "pass" for c in report["checks"]))
        case("four functions attributed", report["totals"]["attributed_functions"] == 4)
        case("no unattributed functions", report["totals"]["unattributed_functions"] == 0)
        case("dynamic site is listed", report["totals"]["dynamic_sites"] == 1)
        case(
            "ledger fuel is positive",
            sum(l["precharged_fuel"] for l in report["ledgers"]) > 0,
        )
        case(
            "ledger fuel equals totals",
            sum(l["precharged_fuel"] for l in report["ledgers"])
            == report["totals"]["precharged_fuel"],
        )
        case(
            "ledger charge points equal totals",
            sum(l["charge_points"] for l in report["ledgers"])
            == report["totals"]["charge_points"],
        )
        case(
            "charge points match verify",
            report["totals"]["charge_points"] == verification["stats"]["charge_points"],
        )
        case(
            "role ledgers expose ABI glue",
            {l["role"] for l in report["ledgers"]}
            == {"guest-alloc", "guest-lower", "guest-business", "guest-post-return"},
        )
        case("report digest present", len(report["report_sha256"]) == 64)
        case("report digest recomputes from the emitted text", report_digest(out) == report["report_sha256"])

        rc2, out2, err2 = run(cli, "abi-meter", original, metered, contract, map_path, "--json")
        case("report is deterministic", rc2 == 0 and json.loads(out2)["report_sha256"] == report["report_sha256"])

        out_file = work / "report.json"
        rc, out, err = run(cli, "abi-meter", original, metered, contract, map_path, "-o", out_file)
        case("report file is written", rc == 0 and out_file.exists())
        validate(report_validator, json.loads(out_file.read_text()), "report file")

        # Negative: one function stays outside the attributed ledgers.
        partial = copy.deepcopy(map_document)
        partial["functions"] = partial["functions"][:3]
        partial_path = work / "map-partial.json"
        partial_path.write_text(json.dumps(partial, indent=2) + "\n")
        rc, out, err = run(cli, "abi-meter", original, metered, contract, partial_path, "--json")
        case("partial map is incomplete", rc == 3)
        partial_report = json.loads(out)
        case("partial result is incomplete", partial_report["result"] == "incomplete")
        case(
            "partial map lists function 3",
            [f["index"] for f in partial_report["unattributed_functions"]] == [3],
        )
        validate(report_validator, partial_report, "partial report")

        # Negative: swapped artifacts and identity mismatches.
        rc, out, err = run(cli, "abi-meter", original, original, contract, map_path, "--json")
        case("original as metered is rejected", rc == 3)
        case(
            "rejection names the failed verification check",
            any(c["id"] == "AB-104" and c["status"] == "fail" for c in json.loads(out)["checks"]),
        )

        wrong_module = copy.deepcopy(map_document)
        wrong_module["module_sha256"] = "0" * 64
        wrong_module_path = work / "map-module.json"
        wrong_module_path.write_text(json.dumps(wrong_module, indent=2) + "\n")
        rc, out, err = run(cli, "abi-meter", original, metered, contract, wrong_module_path, "--json")
        case("module digest mismatch is rejected", rc == 3)
        case(
            "module mismatch hits AB-101",
            any(c["id"] == "AB-101" and c["status"] == "fail" for c in json.loads(out)["checks"]),
        )

        wrong_contract = copy.deepcopy(map_document)
        wrong_contract["contract_sha256"] = "1" * 64
        wrong_contract_path = work / "map-contract.json"
        wrong_contract_path.write_text(json.dumps(wrong_contract, indent=2) + "\n")
        rc, out, err = run(cli, "abi-meter", original, metered, contract, wrong_contract_path, "--json")
        case("contract digest mismatch is rejected", rc == 3)
        case(
            "contract mismatch hits AB-102",
            any(c["id"] == "AB-102" and c["status"] == "fail" for c in json.loads(out)["checks"]),
        )

        # Negative: malformed and unsupported maps.
        duplicate = copy.deepcopy(map_document)
        duplicate["functions"][1]["index"] = 0
        duplicate_path = work / "map-duplicate.json"
        duplicate_path.write_text(json.dumps(duplicate) + "\n")
        rc, out, err = run(cli, "abi-meter", original, metered, contract, duplicate_path, "--json")
        case("duplicate label is malformed", rc == 2)
        case("malformed result is reported", json.loads(out)["code"] == "AB-E001")
        validate(error_validator, json.loads(out), "malformed error")

        host_work = copy.deepcopy(map_document)
        host_work["functions"][0]["role"] = "host-work"
        host_work_path = work / "map-host-work.json"
        host_work_path.write_text(json.dumps(host_work) + "\n")
        rc, out, err = run(cli, "abi-meter", original, metered, contract, host_work_path, "--json")
        case("host-work on a guest function is malformed", rc == 2)
        validate(error_validator, json.loads(out), "host-work error")

        unknown_role = copy.deepcopy(map_document)
        unknown_role["functions"][0]["role"] = "guest-unknown"
        unknown_role_path = work / "map-role.json"
        unknown_role_path.write_text(json.dumps(unknown_role) + "\n")
        rc, out, err = run(cli, "abi-meter", original, metered, contract, unknown_role_path, "--json")
        case("unknown role is unknown-format", rc == 6)
        case("unknown-format code is reported", json.loads(out)["code"] == "AB-E002")
        validate(error_validator, json.loads(out), "unknown-format error")

        unsupported = copy.deepcopy(map_document)
        unsupported["abi_version"] = "canonical-abi-v2"
        unsupported_path = work / "map-version.json"
        unsupported_path.write_text(json.dumps(unsupported) + "\n")
        rc, out, err = run(cli, "abi-meter", original, metered, contract, unsupported_path, "--json")
        case("unsupported ABI version is unknown-format", rc == 6)
        validate(error_validator, json.loads(out), "unsupported ABI error")

        malformed_path = work / "map-broken.json"
        malformed_path.write_text("{not json")
        rc, out, err = run(cli, "abi-meter", original, metered, contract, malformed_path, "--json")
        case("malformed JSON is rejected", rc == 2)
        validate(error_validator, json.loads(out), "malformed JSON error")

        # Negative: an import cannot receive a guest function role.
        imported = work / "imported.wasm"
        imported.write_bytes(imported_module())
        imported_metered = work / "imported.metered.wasm"
        rc, out, err = run(cli, "instrument", imported, "-o", imported_metered)
        case("imported module instruments", rc == 0)
        import_map = build_map(contract_sha, sha(imported), [
            {"index": 0, "role": "host-work", "label": "host"},
        ])
        import_map_path = work / "map-import.json"
        import_map_path.write_text(json.dumps(import_map) + "\n")
        rc, out, err = run(cli, "abi-meter", imported, imported_metered, contract, import_map_path, "--json")
        case("import function index is malformed", rc == 2)
        validate(error_validator, json.loads(out), "import label error")

        positive_import_map = build_map(contract_sha, sha(imported), [
            {"index": 1, "role": "guest-business", "label": "run"},
        ])
        positive_import_path = work / "map-import-positive.json"
        positive_import_path.write_text(json.dumps(positive_import_map) + "\n")
        rc, out, err = run(cli, "abi-meter", imported, imported_metered, contract, positive_import_path, "--json")
        case("defined function with an import completes", rc == 0)
        imported_report = json.loads(out)
        case("host import is listed", imported_report["host_imports"] == [{"module": "env", "field": "host"}])
        case("host import is counted", imported_report["totals"]["host_imports"] == 1)
        case(
            "host call cost stays in the caller ledger",
            imported_report["totals"]["precharged_fuel"] == imported_report["ledgers"][0]["precharged_fuel"],
        )

        print(f"abi-meter: {CASES} cases passed (C1 attribution and rejection controls)")


if __name__ == "__main__":
    main()
