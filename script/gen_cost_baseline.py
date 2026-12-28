#!/usr/bin/env python3
"""Rebuild tests/vectors/cost/baseline-v1.json from the CLI cost model.

Maintenance tool. The Gate runs script/cost_baseline_test.py, which is
read-only; this generator is only for a deliberate cost-model version change.
It refuses inconsistent inputs: the cost table name, rule id and opcode count
must agree with the spec report before anything is written.

Usage: python3 script/gen_cost_baseline.py [--cli PATH] [--output PATH]
"""
import argparse
import hashlib
import json
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
SCHEMA_VERSION = "cost-baseline-v1"


def run(cli, *argv):
    proc = subprocess.run([str(cli), *argv], capture_output=True, text=True, check=False)
    if proc.returncode != 0:
        raise SystemExit(f"{' '.join(argv)}: exit {proc.returncode}\n{proc.stdout}{proc.stderr}")
    try:
        return json.loads(proc.stdout)
    except json.JSONDecodeError as exc:
        raise SystemExit(f"{' '.join(argv)} did not emit JSON: {exc}")


def canonical(body):
    return json.dumps(body, sort_keys=True, separators=(",", ":"), ensure_ascii=False).encode()


def build(cli):
    spec = run(cli, "spec", "--json")
    table = run(cli, "cost-table", "--json")
    entries = table.get("entries")
    if not isinstance(entries, list) or not entries:
        raise SystemExit("cost-table has no entries")
    if table.get("name") != spec.get("cost_model"):
        raise SystemExit("cost-table name does not match the spec cost model")
    if table.get("rule_id") != spec.get("rule_id"):
        raise SystemExit("cost-table rule id does not match the spec rule id")
    if len(entries) != spec.get("opcodes_covered"):
        raise SystemExit("cost-table entry count does not match opcodes_covered")
    opcodes = [entry.get("opcode") for entry in entries]
    if opcodes != sorted(opcodes) or len(set(opcodes)) != len(opcodes):
        raise SystemExit("cost-table opcodes are not unique and sorted")
    for entry in entries:
        if set(entry) != {"opcode", "name", "cost", "segment_cost"}:
            raise SystemExit("cost-table entry fields do not match cost-baseline-v1")
        if not isinstance(entry["opcode"], int) or not isinstance(entry["cost"], int):
            raise SystemExit("cost-table entry values must be integers")
    body = {
        "schema_version": SCHEMA_VERSION,
        "spec": spec.get("spec"),
        "cost_model": spec.get("cost_model"),
        "rule_id": spec.get("rule_id"),
        "rule_sha256": spec.get("rule_sha256"),
        "fuel": spec.get("fuel"),
        "opcodes_covered": spec.get("opcodes_covered"),
        "import_call_cost": spec.get("import_call_cost"),
        "dynamic": spec.get("dynamic"),
        "entries": entries,
    }
    digest = hashlib.sha256(canonical(body)).hexdigest()
    return {**body, "baseline_sha256": digest}


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument(
        "--cli",
        default=str(ROOT / "_build/native/debug/build/cmd/liwenfuel/liwenfuel.exe"),
    )
    parser.add_argument(
        "--output", default=str(ROOT / "tests/vectors/cost/baseline-v1.json")
    )
    args = parser.parse_args()
    cli = Path(args.cli).resolve()
    if not cli.is_file():
        raise SystemExit(f"CLI not found: {cli}")
    document = build(cli)
    output = Path(args.output)
    output.parent.mkdir(parents=True, exist_ok=True)
    output.write_text(json.dumps(document, indent=2, ensure_ascii=False) + "\n")
    print(f"cost-baseline: wrote {len(document['entries'])} entries to {output}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
