#!/usr/bin/env python3
"""Replay the frozen cost-v1 baseline (long-term plan §6.2).

The baseline in tests/vectors/cost/baseline-v1.json records the rule identity,
fuel declaration, dynamic formulas and the per-opcode static/segment cost table
of cost-v1. This script is read-only: it runs `spec --json` and
`cost-table --json`, validates the outputs against their schemas when
jsonschema is available, and compares every declared value with the baseline.

On drift it prints the mechanical cause (which identity field moved) and the
concrete opcode differences, so a budget change can be reviewed before the
baseline is regenerated with script/gen_cost_baseline.py.

Usage: python3 script/cost_baseline_test.py [--cli PATH] [--baseline PATH]
"""
import argparse
import hashlib
import json
import subprocess
from pathlib import Path

try:
    import jsonschema
except ImportError:  # recorded as a skip; the replay still runs
    jsonschema = None

ROOT = Path(__file__).resolve().parent.parent
SCHEMA_VERSION = "cost-baseline-v1"
BASELINE_KEYS = {
    "schema_version",
    "spec",
    "cost_model",
    "rule_id",
    "rule_sha256",
    "fuel",
    "opcodes_covered",
    "import_call_cost",
    "dynamic",
    "entries",
    "baseline_sha256",
}
ENTRY_KEYS = {"opcode", "name", "cost", "segment_cost"}
FUEL_KEYS = {"signed", "bits", "fuel_max", "exhausted_when"}
CHECKS = 0


def check(label, condition, detail=""):
    global CHECKS
    if not condition:
        raise AssertionError(f"{label}: {detail}" if detail else label)
    CHECKS += 1


def schema_validator(name):
    if jsonschema is None:
        return None
    path = ROOT / "contracts/schemas" / name
    schema = json.loads(path.read_text())
    jsonschema.Draft202012Validator.check_schema(schema)
    return jsonschema.Draft202012Validator(schema)


def validate(validator, value, label):
    if validator is None:
        return
    errors = sorted(validator.iter_errors(value), key=lambda e: list(e.path))
    if errors:
        detail = "\n".join(f"  {list(e.path)}: {e.message}" for e in errors[:5])
        raise AssertionError(f"{label} violates its schema:\n{detail}")


def canonical(body):
    return json.dumps(body, sort_keys=True, separators=(",", ":"), ensure_ascii=False).encode()


def run(cli, *argv):
    proc = subprocess.run([str(cli), *argv], capture_output=True, text=True, check=False)
    if proc.returncode != 0:
        raise AssertionError(
            f"{' '.join(argv)}: exit {proc.returncode}\n{proc.stdout}{proc.stderr}"
        )
    return json.loads(proc.stdout)


def is_hex(value, length):
    return isinstance(value, str) and len(value) == length and all(c in "0123456789abcdef" for c in value)


def validate_baseline(document):
    check("baseline is an object", isinstance(document, dict), type(document).__name__)
    check("baseline fields are closed", set(document) == BASELINE_KEYS, str(sorted(set(document) ^ BASELINE_KEYS)))
    check("baseline schema version", document.get("schema_version") == SCHEMA_VERSION, str(document.get("schema_version")))
    check("baseline spec", isinstance(document.get("spec"), str) and document["spec"], str(document.get("spec")))
    check("baseline cost model", isinstance(document.get("cost_model"), str) and document["cost_model"], str(document.get("cost_model")))
    check("baseline rule id", is_hex(document.get("rule_id"), 16), str(document.get("rule_id")))
    check("baseline rule sha256", is_hex(document.get("rule_sha256"), 64), str(document.get("rule_sha256")))
    fuel = document.get("fuel")
    check("baseline fuel keys", isinstance(fuel, dict) and set(fuel) == FUEL_KEYS, str(fuel))
    check("baseline fuel values",
          isinstance(fuel["signed"], bool) and isinstance(fuel["bits"], int)
          and isinstance(fuel["fuel_max"], int) and isinstance(fuel["exhausted_when"], str))
    check("baseline opcode count", isinstance(document.get("opcodes_covered"), int) and document["opcodes_covered"] > 0)
    check("baseline import call cost", isinstance(document.get("import_call_cost"), int) and document["import_call_cost"] >= 0)
    dynamic = document.get("dynamic")
    check("baseline dynamic list", isinstance(dynamic, list) and len(dynamic) > 0, str(type(dynamic)))
    entries = document.get("entries")
    check("baseline entries list", isinstance(entries, list), str(type(entries)))
    check("baseline entry count matches opcodes_covered", len(entries) == document["opcodes_covered"], f"{len(entries)} != {document['opcodes_covered']}")
    opcodes = []
    for index, entry in enumerate(entries):
        check(f"baseline entry {index} keys", isinstance(entry, dict) and set(entry) == ENTRY_KEYS, str(entry)[:80])
        check(f"baseline entry {index} types",
              isinstance(entry["opcode"], int) and isinstance(entry["name"], str)
              and isinstance(entry["cost"], int) and isinstance(entry["segment_cost"], int))
        opcodes.append(entry["opcode"])
    check("baseline opcodes are unique", len(set(opcodes)) == len(opcodes))
    check("baseline opcodes are sorted", opcodes == sorted(opcodes))
    body = {key: value for key, value in document.items() if key != "baseline_sha256"}
    digest = hashlib.sha256(canonical(body)).hexdigest()
    check("baseline digest", document.get("baseline_sha256") == digest, f"{document.get('baseline_sha256')} != {digest}")


def entry_differences(baseline, current):
    base_by = {entry["opcode"]: entry for entry in baseline}
    cur_by = {entry["opcode"]: entry for entry in current}
    missing = sorted(set(base_by) - set(cur_by))
    extra = sorted(set(cur_by) - set(base_by))
    changed = []
    for opcode in sorted(set(base_by) & set(cur_by)):
        base = base_by[opcode]
        cur = cur_by[opcode]
        for field in ("name", "cost", "segment_cost"):
            if base[field] != cur[field]:
                changed.append((opcode, base["name"], field, base[field], cur[field]))
    return missing, extra, changed


def main():
    global CHECKS
    parser = argparse.ArgumentParser()
    parser.add_argument(
        "--cli",
        default=str(ROOT / "_build/native/debug/build/cmd/liwenfuel/liwenfuel.exe"),
    )
    parser.add_argument(
        "--baseline", default=str(ROOT / "tests/vectors/cost/baseline-v1.json")
    )
    args = parser.parse_args()
    cli = Path(args.cli).resolve()
    if not cli.is_file():
        raise SystemExit(f"CLI not found: {cli}")
    baseline_path = Path(args.baseline)
    try:
        baseline = json.loads(baseline_path.read_text())
    except (OSError, UnicodeError, json.JSONDecodeError) as exc:
        print(f"cost-baseline: FAIL cannot read baseline: {exc}")
        return 1
    try:
        validate_baseline(baseline)
        spec = run(cli, "spec", "--json")
        table = run(cli, "cost-table", "--json")
    except AssertionError as exc:
        print(f"cost-baseline: FAIL {exc}")
        return 1
    if jsonschema is None:
        print("cost-baseline: note: jsonschema is unavailable; schema validation skipped")
    validate(schema_validator("spec.schema.json"), spec, "spec report")
    validate(schema_validator("cost-table.schema.json"), table, "cost-table report")

    check("cost-table name matches baseline", table.get("name") == baseline["cost_model"], f"{table.get('name')} != {baseline['cost_model']}")
    check("cost-table rule id matches baseline", table.get("rule_id") == baseline["rule_id"], f"{table.get('rule_id')} != {baseline['rule_id']}")
    check("cost-table entry count matches spec", len(table.get("entries", [])) == spec.get("opcodes_covered"))
    for key in ("spec", "cost_model", "rule_id", "rule_sha256", "fuel", "opcodes_covered", "import_call_cost", "dynamic"):
        check(f"spec {key} matches baseline", spec.get(key) == baseline[key], f"{spec.get(key)} != {baseline[key]}")

    current = table["entries"]
    opcodes = [entry.get("opcode") for entry in current]
    check("cost-table opcodes are unique", len(set(opcodes)) == len(opcodes))
    check("cost-table opcodes are sorted", opcodes == sorted(opcodes))
    missing, extra, changed = entry_differences(baseline["entries"], current)
    if missing or extra or changed:
        reasons = []
        for key in ("cost_model", "rule_id", "rule_sha256"):
            if spec.get(key) != baseline[key]:
                reasons.append(f"{key} changed {baseline[key]} -> {spec.get(key)}")
        if not reasons:
            reasons.append("rule identity is unchanged but declared cost values differ")
        print(f"cost-baseline: DRIFT against {baseline_path}")
        for reason in reasons:
            print(f"  reason: {reason}")
        print(f"  entries: {len(current)} current, {len(baseline['entries'])} baselined; "
              f"missing {len(missing)}, extra {len(extra)}, changed {len(changed)}")
        for opcode in missing[:10]:
            print(f"  missing opcode {opcode}")
        for opcode in extra[:10]:
            print(f"  extra opcode {opcode}")
        for opcode, name, field, old, new in changed[:20]:
            print(f"  opcode {opcode} {name} {field}: {old} -> {new}")
        remaining = max(0, len(missing) - 10) + max(0, len(extra) - 10) + max(0, len(changed) - 20)
        if remaining:
            print(f"  {remaining} more difference(s) not shown")
        return 1

    probe = json.loads(json.dumps(current))
    first_opcode = probe[0]["opcode"]
    probe[0]["cost"] = probe[0]["cost"] + 1
    dropped_opcode = probe.pop()["opcode"]
    missing_probe, extra_probe, changed_probe = entry_differences(
        baseline["entries"], probe
    )
    check(
        "drift probe reports one missing and one changed entry",
        missing_probe == [dropped_opcode]
        and not extra_probe
        and len(changed_probe) == 1
        and changed_probe[0][0] == first_opcode,
        f"{missing_probe} {extra_probe} {changed_probe}",
    )
    CHECKS += len(current)
    print(
        f"cost-baseline: {CHECKS}/{CHECKS} checks passed "
        f"({len(current)} entries, rule {baseline['rule_id']}, "
        f"{len(baseline['dynamic'])} dynamic formulas)"
    )
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
