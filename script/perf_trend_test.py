#!/usr/bin/env python3
"""Contract tests for script/perf_trend.py and script/perf_baseline.py.

Fixtures cover every trend category, added and removed modules, comparability
blockers, malformed inputs, determinism, read-only inputs, path normalization
and the checked-in record when present. When a CLI is available the producer
is exercised end to end on one small module.
"""

from __future__ import annotations

import argparse
import hashlib
import json
import subprocess
import sys
import tempfile
from pathlib import Path
from typing import Any


ROOT = Path(__file__).resolve().parent.parent
TREND = ROOT / "script/perf_trend.py"
BASELINE = ROOT / "script/perf_baseline.py"
BASELINE_SCHEMA = ROOT / "contracts/schemas/perf-baseline.schema.json"
TREND_SCHEMA = ROOT / "contracts/schemas/perf-trend.schema.json"
EVIDENCE = ROOT / "_build/evidence/perf-trend.json"
CURRENT = ROOT / "_build/evidence/perf-baseline.json"
PREVIOUS = ROOT / "tests/baselines/perf-baseline-first.json"
DEFAULT_CLI = ROOT / "_build/native/debug/build/cmd/liwenfuel/liwenfuel.exe"
CHECKS = 0
FAILURES: list[str] = []
STAGES = ("instrument", "verify", "bound")


def case(name: str, condition: bool, detail: str = "") -> None:
    global CHECKS
    CHECKS += 1
    if condition:
        print(f"  ok: {name}")
    else:
        FAILURES.append(name)
        print(f"  FAIL: {name}")
        if detail:
            print(f"        {detail}")


def validate(schema_path: Path, document: Any, label: str) -> None:
    try:
        from jsonschema import Draft202012Validator
    except ImportError:
        return
    schema = json.loads(schema_path.read_text(encoding="utf-8"))
    Draft202012Validator.check_schema(schema)
    errors = list(Draft202012Validator(schema).iter_errors(document))
    case(f"{label} matches its schema", not errors, str(errors[:1]))


def digest(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


def module(
    module_id: str,
    *,
    p50: float = 10.0,
    p95: float = 12.0,
    rss: int | None = 1000,
    sha: str = "a" * 64,
    size: int = 100,
) -> dict[str, Any]:
    stages = {
        stage: {
            "samples_ms": [p50] * 3,
            "p50_ms": p50,
            "p95_ms": p95,
        }
        for stage in STAGES
    }
    return {
        "id": module_id,
        "path": f"assets/{module_id}.wasm",
        "sha256": sha,
        "bytes": size,
        "bucket": "small",
        "generation": None,
        "stages": stages,
        "peak_rss": {"method": "time-l-bytes", **{stage: rss for stage in STAGES}},
    }


def baseline(
    modules: list[dict[str, Any]],
    *,
    environment: dict[str, Any] | None = None,
    tool: dict[str, Any] | None = None,
    settings: dict[str, Any] | None = None,
    long_run: dict[str, Any] | None = None,
) -> dict[str, Any]:
    return {
        "schema_version": "perf-baseline-v1",
        "generated_at": "2026-01-01T00:00:00Z",
        "environment": environment or {
            "os": "TestOS 1.0",
            "arch": "arm64",
            "cpu": "Test CPU",
            "moon": "moon 0.1.test",
            "python": "3.12.0",
        },
        "tool": tool or {
            "version": "liwenfuel 0.2.0 (LFS-1)",
            "sha256": "b" * 64,
            "build_target": "debug",
        },
        "settings": settings or {
            "samples": 3,
            "warmup": 0,
            "stages": list(STAGES),
            "long_run": 0,
        },
        "modules": modules,
        "long_run": long_run,
    }


def write(path: Path, document: Any) -> None:
    path.write_text(json.dumps(document, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")


def run_tool(
    root: Path,
    previous: Path,
    current: Path,
    *extra: str,
    out: str | None = "trend.json",
) -> subprocess.CompletedProcess[str]:
    argv = [
        sys.executable,
        "-B",
        str(TREND),
        "--previous", str(previous),
        "--current", str(current),
        "--root", str(root),
    ]
    if out is not None:
        argv.extend(["--out", out])
    argv.extend(extra)
    return subprocess.run(argv, cwd=root, capture_output=True, text=True, check=False)


def load(path: Path) -> Any:
    return json.loads(path.read_text(encoding="utf-8"))


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--cli", default=str(DEFAULT_CLI))
    args = parser.parse_args()
    for tool in (TREND, BASELINE):
        if not tool.is_file():
            raise SystemExit(f"tool not found: {tool}")

    with tempfile.TemporaryDirectory(prefix="liwenfuel-perf-trend-") as directory:
        work = Path(directory)

        # 1. Identical baselines.
        previous = work / "same-a.json"
        current = work / "same-b.json"
        document = baseline([module("case:same")])
        write(previous, document)
        write(current, document)
        result = run_tool(work, previous, current)
        case("identical baselines exit zero", result.returncode == 0, result.stderr)
        record = load(work / "trend.json")
        case("identical baselines leave every comparison unchanged", record["summary"] == {
            "module_count": 1,
            "comparisons": 6,
            "unchanged": 6,
            "changed": 0,
            "changed_modules": 0,
            "added": 0,
            "removed": 0,
            "by_category": {},
        })
        case("identical baselines have no changed modules", record["modules"] == [])
        validate(TREND_SCHEMA, record, "identical record")

        # 2. Slower and faster wall-clock stages.
        slower = baseline([module("case:wall", p50=13.0, p95=15.0)])
        write(previous, baseline([module("case:wall")]))
        write(current, slower)
        result = run_tool(work, previous, current)
        record = load(work / "trend.json")
        case("slower stage exits one", result.returncode == 1, result.stderr)
        entry = record["modules"][0]["wall_clock"][0]
        case("slower stage is classified by p50", entry["category"] == "slower")
        case("slower stage records the ratio", entry["p50_delta_percent"] == 30.0)
        case("slower stage keeps p95 for context", entry["p95_delta_percent"] == 25.0)
        case("slower counts one comparison", record["summary"]["by_category"] == {"slower": 1})
        validate(TREND_SCHEMA, record, "slower record")

        faster = baseline([module("case:wall", p50=7.0, p95=8.4)])
        write(current, faster)
        run_tool(work, previous, current)
        record = load(work / "trend.json")
        case("faster stage is classified by p50",
             record["modules"][0]["wall_clock"][0]["category"] == "faster")
        case("faster records a negative ratio",
             record["modules"][0]["wall_clock"][0]["p50_delta_percent"] == -30.0)

        # 3. Within-noise keeps the baseline unchanged.
        write(current, baseline([module("case:wall", p50=10.5, p95=12.0)]))
        result = run_tool(work, previous, current)
        record = load(work / "trend.json")
        case("five percent stays within the default tolerance", result.returncode == 0)
        case("within-noise does not create a changed module", record["modules"] == [])

        # 4. Peak RSS changes.
        write(current, baseline([module("case:wall", rss=1200)]))
        result = run_tool(work, previous, current)
        record = load(work / "trend.json")
        case("peak RSS growth is memory increase", result.returncode == 1 and
             record["modules"][0]["categories"] == ["rss-increase"])
        case("peak RSS delta is recorded",
             record["modules"][0]["memory"][0]["delta_percent"] == 20.0)
        validate(TREND_SCHEMA, record, "memory record")

        write(current, baseline([module("case:wall", rss=800)]))
        run_tool(work, previous, current)
        record = load(work / "trend.json")
        case("peak RSS decline is memory decrease",
             record["modules"][0]["categories"] == ["rss-decrease"])

        # 5. Unmeasured memory is explicit.
        write(current, baseline([module("case:wall", rss=None)]))
        result = run_tool(work, previous, current)
        record = load(work / "trend.json")
        case("missing RSS is unmeasured, not quiet", result.returncode == 1 and
             record["modules"][0]["memory"][0]["category"] == "unmeasured")

        # 6. Artifact changes block wall-clock comparison for that module.
        write(current, baseline([module("case:wall", p50=20.0, sha="c" * 64, size=120)]))
        run_tool(work, previous, current)
        record = load(work / "trend.json")
        case("artifact change covers wall clock and memory",
             record["modules"][0]["categories"] == ["artifact-changed"])
        case("artifact change counts the affected module once",
             record["summary"]["by_category"] == {"artifact-changed": 1})
        validate(TREND_SCHEMA, record, "artifact record")

        # 7. Added and removed modules.
        write(previous, baseline([module("case:kept"), module("case:removed")]))
        write(current, baseline([module("case:kept"), module("case:added")]))
        result = run_tool(work, previous, current)
        record = load(work / "trend.json")
        case("added and removed modules exit one", result.returncode == 1)
        case("added module is listed once", record["added"] == ["case:added"])
        case("removed module is listed once", record["removed"] == ["case:removed"])
        case("membership changes are not marked changed",
             record["summary"]["changed"] == 0 and record["modules"] == [])
        validate(TREND_SCHEMA, record, "membership record")

        # 8. Comparability blockers.
        write(previous, baseline([module("case:env")]))
        write(current, baseline([module("case:env")], environment={
            "os": "TestOS 1.0",
            "arch": "arm64",
            "cpu": "Other CPU",
            "moon": "moon 0.1.test",
            "python": "3.12.0",
        }))
        result = run_tool(work, previous, current)
        record = load(work / "trend.json")
        case("environment change is incomparable", result.returncode == 1 and
             record["comparability"]["comparable"] is False)
        case("environment difference names the CPU",
             record["comparability"]["differences"][0]["field"] == "environment.cpu")
        case("incomparable applies to every comparison",
             record["summary"]["changed"] == 6 and
             record["summary"]["by_category"] == {"incomparable": 1})
        validate(TREND_SCHEMA, record, "environment record")

        write(previous, baseline([module("case:env")]))
        write(current, baseline([module("case:env")], settings={
            "samples": 5,
            "warmup": 0,
            "stages": list(STAGES),
            "long_run": 0,
        }))
        result = run_tool(work, previous, current)
        record = load(work / "trend.json")
        case("sampling change is incomparable", result.returncode == 1 and
             record["comparability"]["comparable"] is False)
        case("sampling difference is named",
             record["comparability"]["differences"][0]["field"] == "settings.samples")

        write(previous, baseline([module("case:env")]))
        write(current, baseline([module("case:env")], tool={
            "version": "liwenfuel 0.2.0 (LFS-1)",
            "sha256": "d" * 64,
            "build_target": "release",
        }))
        run_tool(work, previous, current)
        record = load(work / "trend.json")
        case("build target change is incomparable",
             record["comparability"]["comparable"] is False and
             record["comparability"]["differences"][0]["field"] == "tool.build_target")

        # 9. Malformed inputs exit two with a diagnostic.
        bad_json = work / "bad.json"
        bad_json.write_text("{not json", encoding="utf-8")
        result = run_tool(work, bad_json, current)
        case("invalid JSON exits two", result.returncode == 2 and "not valid JSON" in result.stderr, result.stderr)
        wrong_schema = work / "wrong-schema.json"
        write(wrong_schema, {"schema_version": "other", "modules": [module("case:x")]})
        result = run_tool(work, wrong_schema, current)
        case("wrong baseline schema exits two",
             result.returncode == 2 and "schema_version" in result.stderr, result.stderr)
        empty = work / "empty.json"
        write(empty, baseline([]))
        result = run_tool(work, previous, empty)
        case("empty modules exit two", result.returncode == 2 and "modules array" in result.stderr, result.stderr)
        duplicate = work / "duplicate.json"
        write(duplicate, baseline([module("case:dup"), module("case:dup")]))
        result = run_tool(work, previous, duplicate)
        case("duplicate ids exit two", result.returncode == 2 and "repeats module id" in result.stderr, result.stderr)
        missing = baseline([module("case:missing")])
        del missing["modules"][0]["stages"]["verify"]
        missing_path = work / "missing-stage.json"
        write(missing_path, missing)
        result = run_tool(work, previous, missing_path)
        case("missing stage exits two", result.returncode == 2 and "no verify stage" in result.stderr, result.stderr)
        zero = baseline([module("case:zero", p50=0.0)])
        zero_path = work / "zero.json"
        write(zero_path, zero)
        result = run_tool(work, previous, zero_path)
        case("zero p50 exits two", result.returncode == 2 and "p50_ms" in result.stderr, result.stderr)

        # 10. Determinism and input integrity.
        write(previous, baseline([module("case:a"), module("case:b", p50=12.0)]))
        write(current, baseline([module("case:a", rss=1200), module("case:b")]))
        before_previous = digest(previous)
        before_current = digest(current)
        result = run_tool(work, previous, current, out="one.json")
        first = (work / "one.json").read_bytes()
        result2 = run_tool(work, previous, current, out="two.json")
        second = (work / "two.json").read_bytes()
        case("repeated comparisons are byte-identical", first == second)
        case("inputs stay byte-identical",
             digest(previous) == before_previous and digest(current) == before_current)
        record = json.loads(first)
        case("record binds both baseline digests",
             record["previous"]["sha256"] == before_previous and record["current"]["sha256"] == before_current)

        # 11. Stdout mode and external paths.
        result = run_tool(work, previous, current, out=None)
        case("stdout mode prints JSON", result.returncode == 1 and
             json.loads(result.stdout)["schema_version"] == "perf-trend-v1")
        case("stdout mode keeps the summary on stderr", "perf-trend:" in result.stderr)
        outside_dir = Path(tempfile.mkdtemp(prefix="liwenfuel-perf-trend-outside-"))
        outside = outside_dir / "baseline.json"
        write(outside, baseline([module("case:outside")]))
        try:
            run_tool(work, outside, current)
            record = load(work / "trend.json")
            case("outside baselines are labelled external", record["previous"]["path"].startswith("<external>/"))
        finally:
            outside.unlink(missing_ok=True)
            outside_dir.rmdir()

        # 12. Producer and comparator integration on a real module.
        cli = Path(args.cli)
        if cli.is_file():
            first = work / "real-a.json"
            second = work / "real-b.json"
            for target in (first, second):
                result = subprocess.run(
                    [
                        sys.executable, "-B", str(BASELINE),
                        "--cli", str(cli), "--root", str(ROOT),
                        "--module", "vector:add=examples/add.wasm",
                        "--no-scale", "--samples", "3", "--warmup", "0",
                        "--long-run", "0", "--out", str(target),
                    ],
                    cwd=ROOT, capture_output=True, text=True, check=False,
                )
                case(f"producer writes {target.name}", result.returncode == 0, result.stderr)
            if first.is_file() and second.is_file():
                produced = load(first)
                validate(BASELINE_SCHEMA, produced, "produced baseline")
                case("producer binds the executable digest",
                     produced["tool"]["sha256"] == digest(cli))
                case("producer records the module digest",
                     produced["modules"][0]["sha256"] == digest(ROOT / "examples/add.wasm"))
                result = run_tool(work, first, second, "--tolerance", "2.0")
                case("produced baselines are comparable", result.returncode == 0, result.stderr)
                record = load(work / "trend.json")
                case("produced baselines keep six comparisons",
                     record["summary"]["comparisons"] == 6)
            duplicate = subprocess.run(
                [
                    sys.executable, "-B", str(BASELINE),
                    "--cli", str(cli), "--root", str(ROOT),
                    "--module", "dup=examples/add.wasm",
                    "--module", "dup=examples/add.wasm",
                    "--no-scale", "--samples", "1", "--warmup", "0", "--long-run", "0",
                ],
                cwd=ROOT, capture_output=True, text=True, check=False,
            )
            case("producer rejects duplicate module ids",
                 duplicate.returncode == 2 and "unique" in duplicate.stderr,
                 duplicate.stderr)
        else:
            print("skip: CLI is absent; producer integration not exercised")

        # 13. Checked-in real record.
        if EVIDENCE.is_file() and PREVIOUS.is_file() and CURRENT.is_file():
            checked = load(EVIDENCE)
            validate(BASELINE_SCHEMA, load(PREVIOUS), "checked-in previous baseline")
            validate(BASELINE_SCHEMA, load(CURRENT), "checked-in current baseline")
            validate(TREND_SCHEMA, checked, "checked-in perf trend")
            case("checked-in trend matches the current baseline digest",
                 checked["current"]["sha256"] == digest(CURRENT))
            case("checked-in trend matches the previous baseline digest",
                 checked["previous"]["sha256"] == digest(PREVIOUS))
            case("checked-in trend has no membership changes",
                 checked["summary"]["added"] == 0 and checked["summary"]["removed"] == 0)
            case("checked-in trend covers every module and stage pair",
                 checked["summary"]["comparisons"] == checked["summary"]["module_count"] * 6)
            with tempfile.TemporaryDirectory(prefix="liwenfuel-perf-trend-real-") as real_dir:
                result = run_tool(ROOT, PREVIOUS, CURRENT, out=str(Path(real_dir) / "trend.json"))
                case("checked-in trend is reproducible", result.returncode in (0, 1), result.stderr)
                rebuilt = (Path(real_dir) / "trend.json").read_bytes()
                expected = json.dumps(checked, ensure_ascii=False, indent=2).encode("utf-8") + b"\n"
                case("rebuilt trend is byte-identical", rebuilt == expected)
        else:
            print("skip: checked-in perf trend is absent")

    print(f"perf-trend: {CHECKS - len(FAILURES)}/{CHECKS} checks passed")
    return 1 if FAILURES else 0


if __name__ == "__main__":
    raise SystemExit(main())
