#!/usr/bin/env python3
"""Contract test for calibration-observatory-v1 and calibration-trend-v1 (plan §7).

Covers the producer record, environment/rule/settings comparability gating,
Fuel/wall/overhead classification, artifact changes, added and removed
workloads, malformed inputs, deterministic trend output and a real V8 replay.

Usage: python3 script/calibration_trend_test.py [--cli PATH]
"""
import argparse
import copy
import json
import math
import os
import subprocess
import sys
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
CALIBRATE = ROOT / "script/calibrate.py"
TREND = ROOT / "script/calibration_trend.py"
OBSERVATORY_SCHEMA = ROOT / "contracts/schemas/calibration-observatory.schema.json"
TREND_SCHEMA = ROOT / "contracts/schemas/calibration-trend.schema.json"
EVIDENCE = ROOT / "_build/evidence"
OBSERVATORY = EVIDENCE / "calibration-observatory.json"
PREVIOUS = EVIDENCE / "calibration-observatory-first.json"
TREND_RECORD = EVIDENCE / "calibration-trend.json"
CHECKS = 0


def case(label, condition, detail=""):
    global CHECKS
    if not condition:
        raise AssertionError(f"{label}: {detail}" if detail else label)
    CHECKS += 1


def check_schema(schema_path, document, label):
    try:
        from jsonschema import Draft202012Validator
    except ImportError:
        return
    schema = json.loads(schema_path.read_text(encoding="utf-8"))
    Draft202012Validator.check_schema(schema)
    errors = list(Draft202012Validator(schema).iter_errors(document))
    case(f"{label} matches its schema", not errors, str(errors[:1]))


def timing(p50, count=3):
    return {
        "count": count,
        "samples_ns": [p50] * count,
        "min": p50,
        "p50": p50,
        "p95": p50,
        "p99": p50,
        "max": p50,
    }


def workload(workload_id="alpha", fuel=700, orig_p50=2000, met_p50=3000, overhead=1.5):
    return {
        "id": workload_id,
        "category": "arithmetic",
        "bytes": {"original": 57, "instrumented": 382},
        "fuel": fuel,
        "original_ns": timing(orig_p50),
        "instrumented_ns": timing(met_p50),
        "ratios": {
            "overhead_p50": overhead,
            "fuel_per_ms": round(fuel / met_p50 * 1_000_000.0, 3),
        },
    }


def record(workloads=None):
    return {
        "schema_version": "calibration-observatory-v1",
        "spec": "LFS-1",
        "generated_at": "2026-12-03T00:00:00Z",
        "environment": {
            "os": "Darwin 25.5.0",
            "arch": "arm64",
            "cpu": "Apple M4",
            "node": "v24.15.0",
            "python": "3.13.0",
        },
        "tool": {
            "version": "liwenfuel 0.2.0 (LFS-1)",
            "sha256": "efde4fd6b4fc7c339ec6679a6e2e2c94ae31751c2cf6b0d31d863cd023f0fd8c",
            "build_target": "debug",
        },
        "settings": {
            "samples": 3,
            "runtime": "node-v8",
            "observation": "same-instance",
            "invoke": "run",
            "warmup": 0,
        },
        "rule": {
            "cost_model": "cost-v1",
            "rule_id": "29c4f2e4f979920a",
            "rule_sha256": "29c4f2e4f979920a1ea6f38ee4a2006b3bbed27e9aff6fe7ecf1e13c75fd1055",
        },
        "workloads": workloads if workloads is not None else [workload()],
    }


def write(path, document):
    path.write_text(json.dumps(document, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")


def trend(*argv):
    return subprocess.run(
        [sys.executable, "-B", str(TREND), *map(str, argv)],
        capture_output=True,
        text=True,
        check=False,
    )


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
    for path in (CALIBRATE, TREND, OBSERVATORY_SCHEMA, TREND_SCHEMA):
        if not path.is_file():
            raise SystemExit(f"missing component: {path}")

    with tempfile.TemporaryDirectory(prefix="liwenfuel-calibration-") as directory:
        work = Path(directory)
        base = work / "base.json"
        write(base, record())

        result = trend("--previous", base, "--current", base, "--out", work / "same.json")
        case("identical records compare", result.returncode == 0, result.stderr)
        same = json.loads((work / "same.json").read_text(encoding="utf-8"))
        check_schema(TREND_SCHEMA, same, "identical trend")
        case(
            "identical summary counts three unchanged dimensions",
            same["summary"]["comparisons"] == 3
            and same["summary"]["unchanged"] == 3
            and same["summary"]["changed"] == 0
            and same["summary"]["by_category"] == {},
            str(same["summary"]),
        )
        case("identical record lists the workload", same["unchanged"] == ["alpha"])

        result = trend("--previous", base, "--current", base)
        case("stdout mode emits the record", result.returncode == 0 and '"schema_version"' in result.stdout)
        case("stdout summary names the comparison", "calibration-trend:" in result.stderr)

        slower = copy.deepcopy(record())
        slower["workloads"][0]["instrumented_ns"] = timing(3600)
        slow_path = work / "slower.json"
        write(slow_path, slower)
        result = trend("--previous", base, "--current", slow_path, "--out", work / "slower-trend.json")
        case("slower wall clock is reported", result.returncode == 1, result.stderr)
        slower_trend = json.loads((work / "slower-trend.json").read_text(encoding="utf-8"))
        check_schema(TREND_SCHEMA, slower_trend, "slower trend")
        entry = slower_trend["workloads"][0]
        case("wall change is classified", entry["wall_clock"]["category"] == "wall-slower")
        case("wall delta is recorded", entry["wall_clock"]["delta_percent"] == 20.0)
        case(
            "wall change leaves fuel and overhead unchanged",
            slower_trend["summary"]["unchanged"] == 2
            and slower_trend["summary"]["changed"] == 1,
            str(slower_trend["summary"]),
        )

        fuel = copy.deepcopy(record())
        fuel["workloads"][0]["fuel"] = 800
        fuel_path = work / "fuel.json"
        write(fuel_path, fuel)
        result = trend("--previous", base, "--current", fuel_path, "--out", work / "fuel-trend.json")
        fuel_trend = json.loads((work / "fuel-trend.json").read_text(encoding="utf-8"))
        case("fuel change exits non-zero", result.returncode == 1)
        case("fuel change is classified", fuel_trend["workloads"][0]["fuel"]["category"] == "fuel-changed")
        case("fuel delta is recorded", fuel_trend["workloads"][0]["fuel"]["delta"] == 100)

        overhead = copy.deepcopy(record())
        overhead["workloads"][0]["ratios"]["overhead_p50"] = 1.8
        overhead_path = work / "overhead.json"
        write(overhead_path, overhead)
        result = trend("--previous", base, "--current", overhead_path, "--out", work / "overhead-trend.json")
        overhead_trend = json.loads((work / "overhead-trend.json").read_text(encoding="utf-8"))
        case("overhead change exits non-zero", result.returncode == 1)
        case(
            "overhead change is classified",
            overhead_trend["workloads"][0]["overhead"]["category"] == "overhead-increase",
        )

        artifact = copy.deepcopy(record())
        artifact["workloads"][0]["bytes"]["original"] = 58
        artifact_path = work / "artifact.json"
        write(artifact_path, artifact)
        result = trend("--previous", base, "--current", artifact_path, "--out", work / "artifact-trend.json")
        artifact_trend = json.loads((work / "artifact-trend.json").read_text(encoding="utf-8"))
        case("artifact change exits non-zero", result.returncode == 1)
        case(
            "artifact change blocks all three dimensions",
            artifact_trend["summary"]["changed"] == 3
            and artifact_trend["summary"]["by_category"] == {"artifact-changed": 1},
            str(artifact_trend["summary"]),
        )
        case(
            "artifact change is marked on the workload",
            artifact_trend["workloads"][0]["artifact"]["changed"] is True,
        )

        added_removed = record([workload(), workload("beta", fuel=100, met_p50=1000)])
        added_path = work / "added.json"
        write(added_path, added_removed)
        previous_pair = record([
            workload("alpha"),
            workload("gamma", fuel=200, met_p50=1500),
        ])
        pair_path = work / "pair.json"
        write(pair_path, previous_pair)
        result = trend("--previous", pair_path, "--current", added_path, "--out", work / "pair-trend.json")
        pair_trend = json.loads((work / "pair-trend.json").read_text(encoding="utf-8"))
        case("added workload is recorded", pair_trend["added"] == ["beta"] and pair_trend["summary"]["added"] == 1)
        case("removed workload is recorded", pair_trend["removed"] == ["gamma"] and pair_trend["summary"]["removed"] == 1)
        case("shared workload stays unchanged", pair_trend["unchanged"] == ["alpha"])

        for label, mutate, field in (
            ("environment", lambda doc: doc["environment"].__setitem__("os", "Linux 6.0"), "environment.os"),
            ("rule", lambda doc: doc["rule"].__setitem__("rule_id", "ffffffffffffffff"), "rule.rule_id"),
            ("settings", lambda doc: doc["settings"].__setitem__("samples", 5), "settings.samples"),
        ):
            changed_record = copy.deepcopy(record())
            mutate(changed_record)
            path = work / f"{label}.json"
            write(path, changed_record)
            result = trend("--previous", base, "--current", path, "--out", work / f"{label}-trend.json")
            trend_record = json.loads((work / f"{label}-trend.json").read_text(encoding="utf-8"))
            case(f"{label} drift is incomparable", result.returncode == 1 and not trend_record["comparability"]["comparable"], result.stderr)
            case(
                f"{label} drift names the field",
                any(item["field"] == field for item in trend_record["comparability"]["differences"]),
            )
            case(
                f"{label} drift blocks every dimension",
                trend_record["summary"]["by_category"] == {"incomparable": 1},
                str(trend_record["summary"]),
            )

        zero = copy.deepcopy(record())
        zero["workloads"][0]["instrumented_ns"] = timing(0)
        zero_path = work / "zero.json"
        write(zero_path, zero)
        result = trend("--previous", base, "--current", zero_path, "--out", work / "zero-trend.json")
        zero_trend = json.loads((work / "zero-trend.json").read_text(encoding="utf-8"))
        case("zero wall time is unmeasured", result.returncode == 1 and zero_trend["workloads"][0]["wall_clock"]["category"] == "unmeasured")

        malformed = work / "malformed.json"
        malformed.write_text("{not json\n", encoding="utf-8")
        result = trend("--previous", malformed, "--current", base)
        case("malformed record is rejected", result.returncode == 2, result.stderr)
        case("malformed record does not compare", "calibration-trend:" in result.stderr)

        wrong = copy.deepcopy(record())
        wrong["schema_version"] = "calibration-observatory-v2"
        wrong_path = work / "wrong.json"
        write(wrong_path, wrong)
        result = trend("--previous", wrong_path, "--current", base)
        case("wrong schema version is rejected", result.returncode == 2)

        empty = record([])
        empty_path = work / "empty.json"
        write(empty_path, empty)
        result = trend("--previous", empty_path, "--current", base)
        case("empty workload list is rejected", result.returncode == 2)

        duplicate = record([workload("alpha"), workload("alpha", fuel=800)])
        duplicate_path = work / "duplicate.json"
        write(duplicate_path, duplicate)
        result = trend("--previous", duplicate_path, "--current", base)
        case("duplicate workload id is rejected", result.returncode == 2)

        missing_ratio = copy.deepcopy(record())
        del missing_ratio["workloads"][0]["ratios"]["fuel_per_ms"]
        missing_path = work / "missing-ratio.json"
        write(missing_path, missing_ratio)
        result = trend("--previous", missing_path, "--current", base)
        case("missing ratio is rejected", result.returncode == 2)

        result = trend("--previous", base, "--current", base, "--out", work / "absent/trend.json")
        case("missing output directory is rejected", result.returncode == 2)

        previous_digest = base.read_bytes()
        result = trend("--previous", base, "--current", base, "--out", work / "readonly.json")
        case("comparison leaves the record unchanged", base.read_bytes() == previous_digest)

        result = trend("--previous", base, "--current", base, "--root", work, "--out", work / "relative.json")
        case("record under the root is named relatively", result.returncode == 0, result.stderr)
        relative = json.loads((work / "relative.json").read_text(encoding="utf-8"))
        case("relative path is kept inside the root", relative["previous"]["path"] == "base.json")

        result = trend("--previous", base, "--current", base, "--root", work / "elsewhere", "--out", work / "external.json")
        external = json.loads((work / "external.json").read_text(encoding="utf-8"))
        case("external record is marked", external["previous"]["path"] == "<external>/base.json")

        # Real producer on the candidate CLI.
        first = work / "producer-first.json"
        second = work / "producer-second.json"
        producer = [
            sys.executable, "-B", str(CALIBRATE),
            "--cli", str(cli), "--samples", "1",
            "--out", str(work / "producer.md"),
        ]
        result = subprocess.run(producer + ["--json", str(first)], capture_output=True, text=True, check=False)
        case("observatory producer runs", result.returncode == 0, result.stderr)
        first_record = json.loads(first.read_text(encoding="utf-8"))
        check_schema(OBSERVATORY_SCHEMA, first_record, "producer record")
        case(
            "producer records eleven workloads",
            len(first_record["workloads"]) == 11,
            str(len(first_record["workloads"])),
        )
        case(
            "producer records the rule identity",
            first_record["rule"]["rule_id"] == "29c4f2e4f979920a"
            and first_record["rule"]["cost_model"] == "cost-v1",
        )
        case(
            "producer keeps raw times and ratios apart",
            first_record["workloads"][0]["original_ns"]["samples_ns"]
            and first_record["workloads"][0]["ratios"]["overhead_p50"] > 0,
        )
        case(
            "producer temperature is not a rule change",
            first_record["settings"]["runtime"] == "node-v8",
        )
        result = subprocess.run(producer + ["--json", str(second)], capture_output=True, text=True, check=False)
        case("observatory producer reruns", result.returncode == 0, result.stderr)
        second_record = json.loads(second.read_text(encoding="utf-8"))
        check_schema(OBSERVATORY_SCHEMA, second_record, "second producer record")
        result = trend("--previous", first, "--current", second, "--out", work / "producer-trend.json")
        case("producer records compare", result.returncode in (0, 1), result.stderr)
        producer_trend = json.loads((work / "producer-trend.json").read_text(encoding="utf-8"))
        check_schema(TREND_SCHEMA, producer_trend, "producer trend")
        case(
            "producer trend compares every workload dimension",
            producer_trend["summary"]["comparisons"] == 33,
            str(producer_trend["summary"]),
        )
        case(
            "fuel repeats across producer runs",
            producer_trend["summary"]["by_category"].get("fuel-changed", 0) == 0,
            str(producer_trend["summary"]["by_category"]),
        )

        fake_cli = work / "fake-liwenfuel"
        fake_cli.write_text("#!/bin/sh\nexit 1\n", encoding="utf-8")
        fake_cli.chmod(0o755)
        result = subprocess.run(
            [sys.executable, "-B", str(CALIBRATE), "--cli", str(fake_cli),
             "--samples", "1", "--json", str(work / "fake.json")],
            capture_output=True, text=True, check=False,
        )
        case("unusable CLI fails the producer", result.returncode == 1 and "unmeasured" in result.stderr, result.stderr)

    # Checked-in evidence, when present, must agree with a fresh comparison.
    if OBSERVATORY.is_file() and PREVIOUS.is_file() and TREND_RECORD.is_file():
        for path, schema, label in (
            (OBSERVATORY, OBSERVATORY_SCHEMA, "checked-in observatory"),
            (PREVIOUS, OBSERVATORY_SCHEMA, "checked-in first observatory"),
            (TREND_RECORD, TREND_SCHEMA, "checked-in trend"),
        ):
            check_schema(schema, json.loads(path.read_text(encoding="utf-8")), label)
        with tempfile.TemporaryDirectory(prefix="liwenfuel-calibration-rebuild-") as directory:
            rebuilt = Path(directory) / "trend.json"
            result = trend("--previous", PREVIOUS, "--current", OBSERVATORY, "--root", ROOT, "--out", rebuilt)
            case("checked-in trend rebuild succeeds", result.returncode in (0, 1), result.stderr)
            case(
                "checked-in trend is byte-identical",
                rebuilt.read_bytes() == TREND_RECORD.read_bytes(),
            )

    print(f"calibration-trend: {CHECKS} checks passed")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
