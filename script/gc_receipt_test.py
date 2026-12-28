#!/usr/bin/env python3
"""Contract test for gc-receipt-v1 and gc-check-receipt.

Covers: valid receipt, deterministic re-emission, exhausted-run overrun,
tampered charged / result / module digest / receipt digest, and a wrong
metered module. Exit 0 on success, 1 on failure, 77 when the CLI is missing.
"""

import argparse
import hashlib
import json
import pathlib
import subprocess
import sys
import tempfile

ROOT = pathlib.Path.cwd()
DEFAULT_CLI = ROOT / "_build/native/debug/build/cmd/liwenfuel/liwenfuel.exe"
CHECKS = 0
FAILURES = []


def check(label, condition, detail=""):
    global CHECKS
    CHECKS += 1
    if not condition:
        FAILURES.append(label + (": " + detail if detail else ""))


def run(cli, *argv):
    proc = subprocess.run(
        [str(cli), *map(str, argv)], capture_output=True, text=True, check=False
    )
    return proc.returncode, proc.stdout, proc.stderr


def sha256(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def schema_ok(document, schema_name):
    try:
        import jsonschema
    except ImportError:
        return True
    schema = json.loads((ROOT / "contracts/schemas" / schema_name).read_text())
    try:
        jsonschema.validate(document, schema)
        return True
    except jsonschema.ValidationError:
        return False


def checked(cli, receipt, original, metered):
    code, out, err = run(cli, "gc-check-receipt", receipt, original, metered, "--json")
    try:
        report = json.loads(out)
    except json.JSONDecodeError:
        report = {}
    return code, report, err


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--cli", default=str(DEFAULT_CLI))
    args = parser.parse_args()
    cli = pathlib.Path(args.cli).resolve()
    if not cli.is_file():
        print("gc-receipt: not executed (CLI missing)")
        return 77

    with tempfile.TemporaryDirectory(prefix="liwenfuel_receipt_") as tmp:
        work = pathlib.Path(tmp)
        original = ROOT / "examples/moonbit_gc/probe.wasm"
        metered = work / "probe.metered.wasm"
        code, _, err = run(cli, "gc-instrument", original, "--profile",
                           "gc-restricted-2", "-o", metered)
        check("instrument probe", code == 0, err.strip())
        if code != 0:
            return finish()

        receipt = work / "probe.receipt.json"
        code, out, err = run(cli, "gc-run", original, metered, "--profile",
                             "gc-restricted-2", "--export", "_start",
                             "--engine", "v8", "--receipt", receipt, "--json")
        check("gc-run emits a receipt", code == 0 and receipt.is_file(), err.strip())
        if not receipt.is_file():
            return finish()
        document = json.loads(receipt.read_text())
        check("receipt schema", schema_ok(document, "gc-receipt.schema.json"))
        check("receipt profile", document["profile_version"] == "gc-restricted-2")
        check("receipt cost model", document["cost_model"] == "gc-cost-v2")
        check("receipt original digest", document["original_sha256"] == sha256(original))
        check("receipt metered digest", document["metered_sha256"] == sha256(metered))
        check("receipt erasure", document["erased_sha256"] == sha256(original)
              and document["erased_bytes_equal"] is True)
        check("receipt ledger", document["charged"] == 595
              and document["fuel_after"] == document["fuel_before"] - 595)
        check("receipt observation", document["class"] == "completed"
              and document["result"] == "5\\n6\\n"
              and document["printed"] == "5\n6\n"
              and document["run_status"] == "passed")
        check("receipt digest length", len(document["receipt_sha256"]) == 64)

        code, report, err = checked(cli, receipt, original, metered)
        check("valid receipt verifies", code == 0 and report.get("status") == "verified",
              err.strip() or json.dumps(report.get("mismatches", [])))
        check("valid receipt check schema", schema_ok(report, "gc-receipt-check.schema.json"))
        check("valid receipt all categories",
              report.get("checks") == {"identity": True, "modules": True,
                                       "ledger": True, "replay": True})

        again = work / "probe.receipt.2.json"
        code, _, err = run(cli, "gc-run", original, metered, "--profile",
                           "gc-restricted-2", "--export", "_start",
                           "--engine", "v8", "--receipt", again, "--json")
        check("receipt is deterministic", code == 0 and receipt.read_bytes() == again.read_bytes())

        exhausted = work / "exhausted.receipt.json"
        code, _, err = run(cli, "gc-run", original, metered, "--profile",
                           "gc-restricted-2", "--export", "_start",
                           "--engine", "v8", "--fuel", "10",
                           "--receipt", exhausted, "--json")
        check("exhausted run emits a receipt", code == 0 and exhausted.is_file(), err.strip())
        if exhausted.is_file():
            exhaust = json.loads(exhausted.read_text())
            check("exhausted ledger records the overrun",
                  exhaust["class"] == "fuel_exhausted" and exhaust["charged"] == 31
                  and exhaust["fuel_before"] == 10 and exhaust["fuel_after"] == -21)
            code, report, err = checked(cli, exhausted, original, metered)
            check("exhausted receipt verifies",
                  code == 0 and report.get("status") == "verified",
                  json.dumps(report.get("mismatches", [])))

        for field, value, needle in (
            ("charged", 600, "ledger"),
            ("result", "tampered", "result changed"),
            ("printed", "tampered", "printed changed"),
            ("metered_sha256", "0" * 64, "metered module digest"),
            ("receipt_sha256", "0" * 64, "receipt_sha256"),
        ):
            bad = work / ("tampered-" + field + ".json")
            doc = json.loads(receipt.read_text())
            doc[field] = value
            bad.write_text(json.dumps(doc, indent=2) + "\n")
            code, report, err = checked(cli, bad, original, metered)
            joined = " ".join(report.get("mismatches", []))
            check("tampered " + field + " is rejected",
                  code == 3 and report.get("status") == "rejected" and needle in joined,
                  err.strip() or joined)

        wrong = ROOT / "examples/moonbit_gc/corpus.wasm"
        code, report, err = checked(cli, receipt, original, wrong)
        check("wrong metered module is rejected",
              code == 3 and report.get("status") == "rejected",
              err.strip() or json.dumps(report.get("mismatches", [])))

    return finish()


def finish():
    if FAILURES:
        print("gc-receipt: %d/%d cases passed" % (CHECKS - len(FAILURES), CHECKS))
        for failure in FAILURES:
            print("  FAIL " + failure)
        return 1
    print("gc-receipt: %d/%d cases passed" % (CHECKS, CHECKS))
    return 0


if __name__ == "__main__":
    sys.exit(main())
