#!/usr/bin/env python3
"""Canonical ABI invocation boundary checkpoint (C2) contract test.

Builds Core modules with direct calls, a reachable indirect call, an
unreachable indirect call and an imported function, then checks the static
boundary checkpoint: reachable attribution, indirect-call rejection, budget
coverage and invocation-id binding.

Usage: python3 script/abi_boundary_test.py [--cli PATH]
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


def module(func_types, exports, bodies, memory=False, table=False, imports=()):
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
                [name(mod) + name(field) + bytes([0x00]) + uleb(type_index)
                 for mod, field, type_index in imports]
            ),
        )
    funcs = section(3, vec([bytes([0x00]) for _ in bodies]))
    mem = section(5, bytes([0x01, 0x00, 0x01])) if memory else b""
    tab = section(4, vec([bytes([0x70, 0x00, 0x01])])) if table else b""
    exps = section(
        7,
        vec([name(n) + bytes([0x00]) + uleb(index) for n, index in exports]),
    )
    code = section(10, vec([uleb(len(b)) + b for b in bodies]))
    return b"\0asm\x01\0\0\0" + types + imp + funcs + mem + tab + exps + code


def guest_module():
    # 0 alloc, 1 lower, 2 echo (exported, calls 0), 3 post-return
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
            bytes([0x00, 0x41, 0x00, 0x41, 0x00, 0x41, 0x00, 0x20, 0x01,
                   0x10, 0x00, 0x0B]),
            bytes([0x00, 0x20, 0x00, 0x1A, 0x0B]),
        ],
        memory=True,
    )


def indirect_module():
    # run() { call_indirect (type 0) }
    return module(
        [([], [])],
        [("run", 0)],
        [bytes([0x00, 0x41, 0x00, 0x11, 0x00, 0x00, 0x0B])],
        table=True,
    )


def unreachable_indirect_module():
    # run -> func 1; func 2 contains call_indirect but is unreachable
    return module(
        [([], [])],
        [("run", 0)],
        [
            bytes([0x00, 0x10, 0x01, 0x0B]),
            bytes([0x00, 0x41, 0x01, 0x1A, 0x0B]),
            bytes([0x00, 0x41, 0x00, 0x11, 0x00, 0x00, 0x0B]),
        ],
        table=True,
    )


def imported_module():
    # one env.host import at global index 0; run at index 1 calls the import
    return module(
        [([], [])],
        [("run", 1)],
        [bytes([0x00, 0x10, 0x00, 0x0B])],
        imports=[("env", "host", 0)],
    )


def contract_json(exports):
    return {
        "schema_version": "contract-description-v1",
        "canonicalization": "wit-canonical-v1",
        "package": {"namespace": "test", "name": "boundary", "version": "0.1.0"},
        "types": [{"name": "blob", "definition": "list<u8>"}],
        "dependencies": [],
        "worlds": [
            {
                "name": "echo-world",
                "imports": [],
                "exports": [{"name": n, "signature": s} for n, s in exports],
            }
        ],
    }


def run(cli, *argv):
    proc = subprocess.run(
        [str(cli), *map(str, argv)], capture_output=True, text=True, check=False
    )
    return proc.returncode, proc.stdout, proc.stderr


def sha(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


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
    parser.add_argument(
        "--cli",
        default=str(ROOT / "_build/native/debug/build/cmd/liwenfuel/liwenfuel.exe"),
    )
    args = parser.parse_args()
    cli = Path(args.cli).resolve()
    if not cli.exists():
        raise SystemExit(f"CLI not found: {cli}")

    report_validator = schema_validator("canonical-abi-boundary.schema.json")
    error_validator = schema_validator("canonical-abi-error.schema.json")

    def case(label, condition):
        global CASES
        if not condition:
            raise AssertionError(label)
        CASES += 1

    def gate(*argv):
        rc, out, err = run(cli, "abi-boundary", *argv, "--json")
        try:
            document = json.loads(out)
        except json.JSONDecodeError as exc:
            raise AssertionError(
                f"abi-boundary did not emit JSON: {exc}\n{out}{err}"
            )
        return rc, document

    with tempfile.TemporaryDirectory(prefix="liwenfuel-boundary-") as directory:
        work = Path(directory)
        contract = work / "contract.json"
        contract.write_text(json.dumps(contract_json([
            ("echo", "func(blob) -> blob"),
            ("run", "func()"),
        ]), indent=2) + "\n")
        rc, out, err = run(cli, "contract-id", contract)
        case("contract-id succeeds", rc == 0)
        contract_sha = out.strip().split("contract_sha256=", 1)[1]

        original = work / "guest.wasm"
        original.write_bytes(guest_module())
        metered = work / "guest.metered.wasm"
        rc, out, err = run(cli, "instrument", original, "-o", metered)
        case("guest instruments", rc == 0)

        functions = [
            {"index": 0, "role": "guest-alloc", "label": "cabi_realloc"},
            {"index": 1, "role": "guest-lower", "label": "copy_lower"},
            {"index": 2, "role": "guest-business", "label": "echo"},
            {"index": 3, "role": "guest-post-return", "label": "post_return"},
        ]
        map_document = build_map(contract_sha, sha(original), functions)
        map_path = work / "map.json"
        map_path.write_text(json.dumps(map_document, indent=2) + "\n")

        rc, report = gate(original, metered, contract, map_path, "--export", "echo",
                          "--fuel", "100")
        case("full map is admitted", rc == 0)
        validate(report_validator, report, "admitted boundary report")
        case("admitted result", report["result"] == "admitted")
        case(
            "all boundary checks pass",
            [c["status"] for c in report["checks"]] == ["pass"] * 5,
        )
        case("two reachable functions", report["totals"]["reachable_functions"] == 2)
        case("reachable indices are global", [f["index"] for f in report["functions"]] == [0, 2])
        case("only the allocator is an ABI conversion", [c["index"] for c in report["conversions"]] == [0])
        case("invocation id is a digest", len(report["invocation_id"]) == 64)
        case(
            "function fuel sums to the total",
            sum(f["precharged_fuel"] for f in report["functions"])
            == report["totals"]["precharged_fuel"],
        )
        case(
            "attributed plus unattributed equals reachable",
            report["totals"]["attributed_functions"]
            + report["totals"]["unattributed_functions"]
            == report["totals"]["reachable_functions"],
        )
        expected_id = hashlib.sha256(
            (
                "canonical-abi-boundary-v1\n"
                + report["artifact"]["abi_report_sha256"]
                + "\n4:echo\n100"
            ).encode()
        ).hexdigest()
        case("invocation id recomputes from the report", report["invocation_id"] == expected_id)

        rc2, report2 = gate(original, metered, contract, map_path, "--export", "echo",
                            "--fuel", "100")
        case(
            "boundary decision is deterministic",
            rc2 == 0 and report2["invocation_id"] == report["invocation_id"],
        )
        rc3, report3 = gate(original, metered, contract, map_path, "--export", "echo",
                            "--fuel", "101")
        case(
            "invocation id binds the budget",
            rc3 == 0 and report3["invocation_id"] != report["invocation_id"],
        )

        out_file = work / "boundary.json"
        rc, out, err = run(cli, "abi-boundary", original, metered, contract, map_path,
                           "--export", "echo", "--fuel", "100", "-o", out_file)
        case("boundary report file is written", rc == 0 and out_file.exists())
        validate(report_validator, json.loads(out_file.read_text()), "boundary report file")

        # Budget boundary: exactly the pre-charge is admitted, one less is not.
        precharge = report["totals"]["precharged_fuel"]
        rc, exactly = gate(original, metered, contract, map_path, "--export", "echo",
                           "--fuel", str(precharge))
        case("budget equal to the pre-charge is admitted", rc == 0)
        rc, below = gate(original, metered, contract, map_path, "--export", "echo",
                         "--fuel", str(precharge - 1))
        case("budget below the pre-charge is rejected", rc == 3)
        case(
            "low budget fails BC-204",
            any(c["id"] == "BC-204" and c["status"] == "fail" for c in below["checks"]),
        )
        validate(report_validator, below, "low budget report")

        # Negative: unattributed reachable function.
        partial = copy.deepcopy(map_document)
        partial["functions"] = [f for f in partial["functions"] if f["index"] != 0]
        partial_path = work / "map-partial.json"
        partial_path.write_text(json.dumps(partial, indent=2) + "\n")
        rc, report = gate(original, metered, contract, partial_path, "--export", "echo",
                          "--fuel", "100")
        case("unattributed reachable function is rejected", rc == 3)
        case("unattributed count is reported", report["totals"]["unattributed_functions"] == 1)
        case(
            "unattributed function is the allocator",
            [f["index"] for f in report["functions"]] == [2],
        )
        case(
            "missing attribution fails BC-202",
            any(c["id"] == "BC-202" and c["status"] == "fail" for c in report["checks"]),
        )
        validate(report_validator, report, "unattributed report")

        # Negative: missing export in the module and in the contract.
        rc, report = gate(original, metered, contract, map_path, "--export", "absent",
                          "--fuel", "100")
        case("missing module export is rejected", rc == 3)
        case(
            "missing export fails BC-201",
            any(c["id"] == "BC-201" and c["status"] == "fail" for c in report["checks"]),
        )
        contract_without_echo = work / "contract-run-only.json"
        contract_without_echo.write_text(json.dumps(contract_json([
            ("run", "func()"),
        ]), indent=2) + "\n")
        rc, out, err = run(cli, "contract-id", contract_without_echo)
        case("run-only contract id succeeds", rc == 0)
        run_contract_sha = out.strip().split("contract_sha256=", 1)[1]
        map_with_run_contract = build_map(run_contract_sha, sha(original), functions)
        map_with_run_contract_path = work / "map-run-contract.json"
        map_with_run_contract_path.write_text(json.dumps(map_with_run_contract, indent=2) + "\n")
        rc, report = gate(original, metered, contract_without_echo,
                          map_with_run_contract_path, "--export", "echo", "--fuel", "100")
        case("export missing from the contract is rejected", rc == 3)
        case(
            "contract export mismatch fails BC-201",
            any(c["id"] == "BC-201" and c["status"] == "fail" for c in report["checks"]),
        )

        # Negative: reachable indirect call.
        indirect = work / "indirect.wasm"
        indirect.write_bytes(indirect_module())
        indirect_metered = work / "indirect.metered.wasm"
        rc, out, err = run(cli, "instrument", indirect, "-o", indirect_metered)
        case("indirect module instruments", rc == 0)
        indirect_map = build_map(contract_sha, sha(indirect), [
            {"index": 0, "role": "guest-business", "label": "run"},
        ])
        indirect_map_path = work / "map-indirect.json"
        indirect_map_path.write_text(json.dumps(indirect_map, indent=2) + "\n")
        rc, report = gate(indirect, indirect_metered, contract, indirect_map_path,
                          "--export", "run", "--fuel", "100")
        case("reachable indirect call is rejected", rc == 3)
        case(
            "indirect call fails BC-203",
            any(c["id"] == "BC-203" and c["status"] == "fail" for c in report["checks"]),
        )
        validate(report_validator, report, "indirect report")

        # An indirect call outside the reachable set does not poison the checkpoint.
        unreachable = work / "unreachable.wasm"
        unreachable.write_bytes(unreachable_indirect_module())
        unreachable_metered = work / "unreachable.metered.wasm"
        rc, out, err = run(cli, "instrument", unreachable, "-o", unreachable_metered)
        case("unreachable-indirect module instruments", rc == 0)
        unreachable_map = build_map(contract_sha, sha(unreachable), [
            {"index": 0, "role": "guest-business", "label": "run"},
            {"index": 1, "role": "guest-lower", "label": "lower"},
            {"index": 2, "role": "guest-alloc", "label": "alloc"},
        ])
        unreachable_map_path = work / "map-unreachable.json"
        unreachable_map_path.write_text(json.dumps(unreachable_map, indent=2) + "\n")
        rc, report = gate(unreachable, unreachable_metered, contract, unreachable_map_path,
                          "--export", "run", "--fuel", "100")
        case("unreachable indirect call is admitted", rc == 0)
        case(
            "unreachable indirect function is not listed",
            [f["index"] for f in report["functions"]] == [0, 1],
        )

        # An imported function shifts global indices; the boundary must use them.
        imported = work / "imported.wasm"
        imported.write_bytes(imported_module())
        imported_metered = work / "imported.metered.wasm"
        rc, out, err = run(cli, "instrument", imported, "-o", imported_metered)
        case("imported module instruments", rc == 0)
        imported_map = build_map(contract_sha, sha(imported), [
            {"index": 1, "role": "guest-business", "label": "run"},
        ])
        imported_map_path = work / "map-imported.json"
        imported_map_path.write_text(json.dumps(imported_map, indent=2) + "\n")
        rc, report = gate(imported, imported_metered, contract, imported_map_path,
                          "--export", "run", "--fuel", "100")
        case("imported-function module is admitted", rc == 0)
        case("global index includes the import", [f["index"] for f in report["functions"]] == [1])
        case("imported call has pre-charge", report["totals"]["precharged_fuel"] > 0)

        # Negative: C1 identity failures propagate to BC-200.
        rc, report = gate(original, original, contract, map_path, "--export", "echo",
                          "--fuel", "100")
        case("original as metered is rejected", rc == 3)
        case(
            "verification mismatch fails BC-200",
            any(c["id"] == "BC-200" and c["status"] == "fail" for c in report["checks"]),
        )
        wrong_module = copy.deepcopy(map_document)
        wrong_module["module_sha256"] = "0" * 64
        wrong_module_path = work / "map-wrong-module.json"
        wrong_module_path.write_text(json.dumps(wrong_module) + "\n")
        rc, report = gate(original, metered, contract, wrong_module_path,
                          "--export", "echo", "--fuel", "100")
        case("module digest mismatch is rejected", rc == 3)
        wrong_contract = copy.deepcopy(map_document)
        wrong_contract["contract_sha256"] = "1" * 64
        wrong_contract_path = work / "map-wrong-contract.json"
        wrong_contract_path.write_text(json.dumps(wrong_contract) + "\n")
        rc, report = gate(original, metered, contract, wrong_contract_path,
                          "--export", "echo", "--fuel", "100")
        case("contract digest mismatch is rejected", rc == 3)

        # Negative: malformed inputs and usage.
        malformed_map = work / "map-broken.json"
        malformed_map.write_text("{not json")
        rc, out, err = run(cli, "abi-boundary", original, metered, contract,
                           malformed_map, "--export", "echo", "--fuel", "100", "--json")
        case("malformed map is rejected", rc == 2)
        validate(error_validator, json.loads(out), "malformed map error")

        unknown_role = copy.deepcopy(map_document)
        unknown_role["functions"][0]["role"] = "guest-unknown"
        unknown_role_path = work / "map-role.json"
        unknown_role_path.write_text(json.dumps(unknown_role))
        rc, out, err = run(cli, "abi-boundary", original, metered, contract,
                           unknown_role_path, "--export", "echo", "--fuel", "100", "--json")
        case("unknown role is unknown-format", rc == 6)
        validate(error_validator, json.loads(out), "unknown role error")

        unsupported = copy.deepcopy(map_document)
        unsupported["abi_version"] = "canonical-abi-v2"
        unsupported_path = work / "map-version.json"
        unsupported_path.write_text(json.dumps(unsupported))
        rc, out, err = run(cli, "abi-boundary", original, metered, contract,
                           unsupported_path, "--export", "echo", "--fuel", "100", "--json")
        case("unsupported ABI version is unknown-format", rc == 6)

        malformed_contract = work / "contract-broken.json"
        malformed_contract.write_text("{not json")
        rc, out, err = run(cli, "abi-boundary", original, metered, malformed_contract,
                           map_path, "--export", "echo", "--fuel", "100", "--json")
        case("malformed contract is rejected", rc == 2)
        validate(error_validator, json.loads(out), "malformed contract error")

        rc, out, err = run(cli, "abi-boundary", original, metered, contract, map_path,
                           "--fuel", "100")
        case("missing --export is a usage error", rc == 1)
        rc, out, err = run(cli, "abi-boundary", original, metered, contract, map_path,
                           "--export", "echo")
        case("missing --fuel is a usage error", rc == 1)
        rc, out, err = run(cli, "abi-boundary", original, metered, contract, map_path,
                           "--export", "echo", "--fuel", "-1")
        case("negative fuel is a usage error", rc == 1)

        print(f"abi-boundary: {CASES} cases passed (C2 checkpoint and rejection controls)")


if __name__ == "__main__":
    main()
