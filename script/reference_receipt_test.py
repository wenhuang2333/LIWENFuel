#!/usr/bin/env python3
"""Contract test for the independent gc-receipt-v1 reference checker.

Generates one real receipt with the CLI, then runs
`examples/reference_checker/receipt_check.py` on the valid receipt and on
field-level tampers. The checker is stdlib-only and imports nothing from
LIWENFuel, so these checks exercise a second implementation of the receipt
invariants rather than the MoonBit verifier.

Exit 0 on success, 1 on mismatch, 77 when the CLI is missing.
"""
import argparse
import json
import pathlib
import subprocess
import sys
import tempfile

ROOT = pathlib.Path.cwd()
DEFAULT_CLI = ROOT / "_build/native/debug/build/cmd/liwenfuel/liwenfuel.exe"
CHECKER = ROOT / "examples/reference_checker/receipt_check.py"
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


def reference(receipt, original, metered, *extra):
    proc = subprocess.run(
        [sys.executable, "-B", str(CHECKER), str(receipt), str(original),
         str(metered), "--json", *map(str, extra)],
        capture_output=True, text=True, check=False,
    )
    try:
        report = json.loads(proc.stdout)
    except json.JSONDecodeError:
        report = {}
    return proc.returncode, report, proc.stderr


def mutate(source, target, field, value):
    document = json.loads(source.read_text())
    document[field] = value
    target.write_text(json.dumps(document, indent=2) + "\n")


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--cli", default=str(DEFAULT_CLI))
    args = parser.parse_args()
    cli = pathlib.Path(args.cli).resolve()
    if not cli.is_file():
        print("reference-receipt: not executed (CLI missing)")
        return 77
    if not CHECKER.is_file():
        print("reference-receipt: not executed (reference checker missing)")
        return 77

    with tempfile.TemporaryDirectory(prefix="liwenfuel_refreceipt_") as tmp:
        work = pathlib.Path(tmp)
        original = ROOT / "examples/moonbit_gc/probe.wasm"
        metered = work / "probe.metered.wasm"
        receipt = work / "probe.receipt.json"
        code, _, err = run(cli, "gc-instrument", original, "--profile",
                           "gc-restricted-2", "-o", metered)
        check("instrument probe", code == 0, err.strip())
        if code != 0:
            return finish()
        code, _, err = run(cli, "gc-run", original, metered, "--export", "_start",
                           "--profile", "gc-restricted-2", "--fuel", "10",
                           "--engine", "v8", "--receipt", receipt)
        check("issue receipt", code == 0 and receipt.is_file(), err.strip())
        if code != 0 or not receipt.is_file():
            return finish()

        code, report, err = reference(receipt, original, metered)
        check("valid receipt accepted", code == 0, err.strip())
        check("valid receipt status", report.get("status") == "verified",
              str(report.get("status")))
        check("valid receipt checks", len(report.get("checks", [])) >= 30,
              str(len(report.get("checks", []))))
        check("no replay claim",
              report.get("replay", "").startswith("not-executed"),
              str(report.get("replay")))

        document = json.loads(receipt.read_text())
        tampers = (
            ("charged", document["charged"] + 1),
            ("result", document["result"] + "x"),
            ("printed", document["printed"] + "x"),
            ("fuel_after", document["fuel_after"] - 1),
            ("metered_sha256", "0" * 64),
            ("erased_sha256", "1" * 64),
            ("receipt_sha256", "0" * 64),
        )
        for field, value in tampers:
            bad = work / ("tampered-" + field + ".json")
            mutate(receipt, bad, field, value)
            code, report, err = reference(bad, original, metered)
            check("tampered " + field + " rejected", code == 3, err.strip())
            check("tampered " + field + " has mismatch",
                  bool(report.get("mismatches")), str(report.get("mismatches")))

        extra = work / "tampered-extra.json"
        document["unexpected"] = True
        extra.write_text(json.dumps(document, indent=2) + "\n")
        code, report, _ = reference(extra, original, metered)
        check("extra field rejected", code == 3, str(code))

        wrong_module = work / "wrong.wasm"
        wrong_module.write_bytes(original.read_bytes() + b"\0")
        code, _, err = reference(receipt, wrong_module, metered)
        check("wrong original rejected", code == 3, err.strip())

        model_sha = document["cost_model_sha256"]
        code, report, _ = reference(
            receipt, original, metered, "--cost-model-sha256", "0" * 64,
        )
        check("cost model pin mismatch rejected", code == 3, str(code))
        code, report, _ = reference(
            receipt, original, metered, "--cost-model-sha256", model_sha,
        )
        check("cost model pin match accepted", code == 0,
              json.dumps(report.get("mismatches", [])))

    return finish()


def finish():
    for item in FAILURES:
        print("  FAIL " + item)
    if FAILURES:
        print("reference-receipt: " + str(CHECKS - len(FAILURES)) + "/" +
              str(CHECKS) + " cases passed")
        return 1
    print("reference-receipt: " + str(CHECKS) + "/" + str(CHECKS) +
          " cases passed")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
