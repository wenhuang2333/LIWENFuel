#!/usr/bin/env python3
"""Replay the public Coverage/Bound proof vector pack.

`tests/vectors/proof/vector-pack-v1.json` fixes small modules, proof objects,
and expected check results. This runner is read-only with respect to the
repository: it materialises the pack's modules and proofs in a temporary
directory and asks the independent checker to replay each case. A positive
case must be `verified`; negative cases pin the counterexample or
unknown-format class, the checks passed before the failure, the declared
proof digest, and the checker assumption set.

Exit: 0 all checks passed; 1 pack or replay mismatch.
"""

import argparse
import hashlib
import json
import subprocess
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
PACK_PATH = ROOT / "tests/vectors/proof/vector-pack-v1.json"
CHECKER_CHECKS = 0


def check(condition, label):
    global CHECKER_CHECKS
    if not condition:
        raise AssertionError(label)
    CHECKER_CHECKS += 1


def hex_bytes(value, label):
    check(isinstance(value, str), f"{label}.hex.type")
    check(len(value) % 2 == 0, f"{label}.hex.even")
    check(all(c in "0123456789abcdef" for c in value), f"{label}.hex.lower")
    try:
        data = bytes.fromhex(value)
    except ValueError:
        raise AssertionError(f"{label}.hex.decode")
    return data


def sha256(data):
    return hashlib.sha256(data).hexdigest()


def module_bytes(pack, name, slot, label):
    check(name in pack["modules"], f"{label}.module.exists")
    entry = pack["modules"][name]
    check(isinstance(entry, dict), f"{label}.module.object")
    check(slot in entry, f"{label}.module.slot")
    part = entry[slot]
    check(isinstance(part, dict), f"{label}.module.part")
    check(set(part) == {"sha256", "hex"}, f"{label}.module.part.keys")
    check(
        isinstance(part["sha256"], str) and len(part["sha256"]) == 64,
        f"{label}.module.sha",
    )
    data = hex_bytes(part["hex"], f"{label}.module")
    check(sha256(data) == part["sha256"], f"{label}.module.digest")
    return data


def run(cli, argv):
    return subprocess.run(
        [str(cli), *map(str, argv)], text=True, capture_output=True,
        check=False, timeout=60,
    )


def check_assumptions(value, label):
    check(isinstance(value, dict), f"{label}.assumptions.object")
    check(set(value) == {"parser", "integer_arithmetic", "host"}, f"{label}.assumptions.keys")
    for group in ("parser", "integer_arithmetic", "host"):
        items = value[group]
        check(isinstance(items, list) and len(items) >= 1, f"{label}.assumptions.{group}")
        check(all(isinstance(s, str) and 1 <= len(s) <= 64 for s in items),
              f"{label}.assumptions.{group}.items")


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument(
        "--cli",
        default=str(ROOT / "_build/native/debug/build/cmd/liwenfuel/liwenfuel.exe"),
    )
    args = parser.parse_args()
    cli = Path(args.cli).resolve()
    if not cli.is_file():
        raise SystemExit(f"CLI not found: {cli}")
    pack = json.loads(PACK_PATH.read_text())
    check(pack.get("schema_version") == "proof-vector-pack-v1", "pack.schema")
    check(isinstance(pack.get("cases"), list) and len(pack["cases"]) >= 6, "pack.cases")
    check(isinstance(pack.get("modules"), dict) and len(pack["modules"]) >= 2, "pack.modules")
    names = [c.get("name") for c in pack["cases"]]
    check(len(set(names)) == len(names), "pack.case.names.unique")

    verified = 0
    counterexample = 0
    unknown = 0
    other = 0
    work = Path(tempfile.mkdtemp(prefix="lf_proofvec_"))
    for case in pack["cases"]:
        label = case["name"]
        check(set(case) == {
            "name", "proposition", "original_module", "proof", "expected",
        } | ({"metered_module"} if case["proposition"] == "coverage" else set()),
              f"{label}.keys")
        proposition = case["proposition"]
        check(proposition in ("coverage", "bound"), f"{label}.proposition")
        original = module_bytes(pack, case["original_module"], "original", label)
        original_path = work / f"{label}.orig.wasm"
        original_path.write_bytes(original)
        proof_obj = case["proof"]
        check(isinstance(proof_obj, dict), f"{label}.proof.object")
        check(proof_obj.get("proposition") == proposition, f"{label}.proof.proposition")
        expected = case["expected"]
        check(set(expected) == {
            "exit", "result", "checks", "counterexample_code",
            "proof_sha256", "assumptions",
        }, f"{label}.expected.keys")
        proof_path = work / f"{label}.proof.json"
        proof_path.write_text(json.dumps(proof_obj, indent=2) + "\n")
        if proposition == "coverage":
            check("metered_module" in case, f"{label}.metered.missing")
            metered = module_bytes(pack, case["metered_module"], "metered", label)
            metered_path = work / f"{label}.metered.wasm"
            metered_path.write_bytes(metered)
            proc = run(cli, ["check-proof", proof_path, original_path, metered_path])
        else:
            proc = run(cli, ["check-bound-proof", proof_path, original_path])
        rc, out, err = proc.returncode, proc.stdout, proc.stderr
        try:
            report = json.loads(out)
        except json.JSONDecodeError:
            raise AssertionError(
                f"{label}: checker did not emit JSON: rc={rc} out={out[:160]!r} "
                f"err={err[:160]!r}"
            )
        check(rc == expected["exit"], f"{label}.exit")
        check(report.get("result") == expected["result"], f"{label}.result")
        check(report.get("checks") == expected["checks"], f"{label}.checks")
        got_code = (
            report.get("counterexample", {}).get("code")
            if report.get("counterexample") else None
        )
        check(got_code == expected["counterexample_code"], f"{label}.counterexample")
        check(report.get("proof_sha256") == expected["proof_sha256"], f"{label}.proof_sha")
        if expected["proof_sha256"] is not None:
            check(
                expected["proof_sha256"] == proof_obj.get("proof_sha256"),
                f"{label}.proof_sha.binding",
            )
        check_assumptions(expected["assumptions"], label)
        check(report.get("assumptions") == expected["assumptions"], f"{label}.assumptions.replay")
        if expected["result"] == "verified":
            verified += 1
        elif expected["result"] == "counterexample":
            counterexample += 1
        elif expected["result"] == "unknown-format":
            unknown += 1
        else:
            other += 1

    check(verified >= 2, "pack.has.verified")
    check(counterexample >= 3, "pack.has.counterexample")
    check(unknown >= 2, "pack.has.unknown")
    check(other == 0, "pack.has.unexpected.class")
    print(
        f"proof-vector: {CHECKER_CHECKS}/{CHECKER_CHECKS} checks passed "
        f"({len(pack['cases'])} cases, verified {verified}, "
        f"counterexample {counterexample}, unknown-format {unknown})"
    )
    return 0


if __name__ == "__main__":
    try:
        raise SystemExit(main())
    except AssertionError as error:
        raise SystemExit(f"proof-vector: FAILED: {error}")
