#!/usr/bin/env python3
"""Compare two `perf-baseline-v1` snapshots and classify every observed change.

Wall clock and peak RSS are host observations, not part of `cost-v1`. The
comparator therefore refuses to call two records comparable when the host,
toolchain, build target or sampling settings differ, and records artifact
changes per module. Fuel stays out of this record; it is deterministic and is
compared by the version-replay and corpus-history tools instead.
"""

from __future__ import annotations

import argparse
import collections
import hashlib
import json
import os
import sys
import tempfile
from pathlib import Path
from typing import Any


BASELINE_SCHEMA = "perf-baseline-v1"
TREND_SCHEMA = "perf-trend-v1"
ENVIRONMENT_FIELDS = ("os", "arch", "cpu", "moon", "python")
SETTINGS_FIELDS = ("samples", "warmup", "stages")
WALL_CATEGORIES = ("faster", "slower", "artifact-changed", "incomparable")
RSS_CATEGORIES = (
    "rss-decrease",
    "rss-increase",
    "artifact-changed",
    "incomparable",
    "unmeasured",
)


class TrendError(Exception):
    """A malformed or unusable baseline."""

    def __init__(self, message: str) -> None:
        super().__init__(message)
        self.message = message


def sha256_file(path: Path) -> str:
    digest = hashlib.sha256()
    with path.open("rb") as handle:
        for chunk in iter(lambda: handle.read(1 << 20), b""):
            digest.update(chunk)
    return digest.hexdigest()


def display_path(path: Path, root: Path) -> str:
    try:
        return path.resolve().relative_to(root.resolve()).as_posix()
    except ValueError:
        return "<external>/" + path.name


def load_baseline(path: Path, label: str, root: Path) -> dict[str, Any]:
    try:
        raw = path.read_bytes()
    except OSError as exc:
        raise TrendError(f"cannot read {label} baseline: {exc}") from exc
    try:
        document = json.loads(raw.decode("utf-8"))
    except (UnicodeDecodeError, json.JSONDecodeError) as exc:
        raise TrendError(f"{label} baseline is not valid JSON: {exc}") from exc
    if not isinstance(document, dict):
        raise TrendError(f"{label} baseline must be a JSON object")
    if document.get("schema_version") != BASELINE_SCHEMA:
        raise TrendError(f"{label} baseline schema_version must be {BASELINE_SCHEMA}")
    environment = document.get("environment")
    if not isinstance(environment, dict):
        raise TrendError(f"{label} baseline has no environment object")
    for field in ENVIRONMENT_FIELDS:
        if field not in environment or not isinstance(environment[field], (str, type(None))):
            raise TrendError(f"{label} baseline environment.{field} must be a string or null")
    tool = document.get("tool")
    if not isinstance(tool, dict) or not isinstance(tool.get("build_target"), str):
        raise TrendError(f"{label} baseline has no tool.build_target")
    settings = document.get("settings")
    if not isinstance(settings, dict):
        raise TrendError(f"{label} baseline has no settings object")
    if not isinstance(settings.get("samples"), int) or settings["samples"] < 1:
        raise TrendError(f"{label} baseline settings.samples must be a positive integer")
    if not isinstance(settings.get("warmup"), int) or settings["warmup"] < 0:
        raise TrendError(f"{label} baseline settings.warmup must be a non-negative integer")
    stages = settings.get("stages")
    if not isinstance(stages, list) or not stages or not all(isinstance(stage, str) for stage in stages):
        raise TrendError(f"{label} baseline settings.stages must be a non-empty string array")
    modules = document.get("modules")
    if not isinstance(modules, list) or not modules:
        raise TrendError(f"{label} baseline must contain a non-empty modules array")
    by_id: dict[str, dict[str, Any]] = {}
    for index, module in enumerate(modules):
        if not isinstance(module, dict):
            raise TrendError(f"{label} module {index} must be an object")
        module_id = module.get("id")
        if not isinstance(module_id, str) or not module_id:
            raise TrendError(f"{label} module {index} has no string id")
        if module_id in by_id:
            raise TrendError(f"{label} baseline repeats module id {module_id}")
        if not isinstance(module.get("bytes"), int) or module["bytes"] <= 0:
            raise TrendError(f"{label} module {module_id} bytes must be a positive integer")
        if not isinstance(module.get("sha256"), str):
            raise TrendError(f"{label} module {module_id} sha256 must be a string")
        stage_data = module.get("stages")
        if not isinstance(stage_data, dict):
            raise TrendError(f"{label} module {module_id} has no stages object")
        for stage in stages:
            entry = stage_data.get(stage)
            if not isinstance(entry, dict):
                raise TrendError(f"{label} module {module_id} has no {stage} stage")
            for field in ("p50_ms", "p95_ms"):
                value = entry.get(field)
                if not isinstance(value, (int, float)) or value <= 0:
                    raise TrendError(
                        f"{label} module {module_id} {stage} {field} must be positive"
                    )
        rss = module.get("peak_rss")
        if not isinstance(rss, dict):
            raise TrendError(f"{label} module {module_id} has no peak_rss object")
        by_id[module_id] = module
    return {
        "path": display_path(path, root),
        "sha256": hashlib.sha256(raw).hexdigest(),
        "schema_version": BASELINE_SCHEMA,
        "generated_at": document.get("generated_at"),
        "environment": environment,
        "tool": {
            "version": tool.get("version"),
            "sha256": tool.get("sha256"),
            "build_target": tool["build_target"],
        },
        "settings": settings,
        "modules": by_id,
        "module_count": len(by_id),
        "long_run": document.get("long_run"),
    }


def percent_change(previous: float, current: float) -> float:
    return round((current - previous) / previous * 100.0, 1)


def classify_wall(
    previous: float, current: float, tolerance: float, blocked: str | None
) -> str:
    if blocked:
        return blocked
    change = abs((current - previous) / previous)
    if change <= tolerance:
        return "within-noise"
    return "slower" if current > previous else "faster"


def classify_rss(
    previous: int | None, current: int | None, tolerance: float, blocked: str | None
) -> str:
    if blocked:
        return blocked
    if previous is None or current is None or previous <= 0:
        return "unmeasured"
    change = (current - previous) / previous
    if abs(change) <= tolerance:
        return "within-noise"
    return "rss-increase" if change > 0 else "rss-decrease"


def global_blockers(previous: dict[str, Any], current: dict[str, Any]) -> list[dict[str, Any]]:
    differences: list[dict[str, Any]] = []
    for field in ENVIRONMENT_FIELDS:
        before = previous["environment"].get(field)
        after = current["environment"].get(field)
        if before != after:
            differences.append({"field": "environment." + field, "previous": before, "current": after})
    before_target = previous["tool"]["build_target"]
    after_target = current["tool"]["build_target"]
    if before_target != after_target:
        differences.append(
            {"field": "tool.build_target", "previous": before_target, "current": after_target}
        )
    for field in SETTINGS_FIELDS:
        before = previous["settings"].get(field)
        after = current["settings"].get(field)
        if before != after:
            differences.append({"field": "settings." + field, "previous": before, "current": after})
    return differences


def blocked_reason(differences: list[dict[str, Any]]) -> str | None:
    return "incomparable" if differences else None


def compare_module(
    previous: dict[str, Any],
    current: dict[str, Any],
    stages: list[str],
    tolerance: float,
    blocked: str | None,
) -> tuple[list[dict[str, Any]], list[dict[str, Any]]]:
    artifact_changed = (
        previous["sha256"] != current["sha256"] or previous["bytes"] != current["bytes"]
    )
    module_block = "artifact-changed" if artifact_changed else blocked
    wall: list[dict[str, Any]] = []
    memory: list[dict[str, Any]] = []
    for stage in stages:
        before = previous["stages"][stage]
        after = current["stages"][stage]
        category = classify_wall(before["p50_ms"], after["p50_ms"], tolerance, module_block)
        wall.append(
            {
                "stage": stage,
                "previous": {"p50_ms": before["p50_ms"], "p95_ms": before["p95_ms"]},
                "current": {"p50_ms": after["p50_ms"], "p95_ms": after["p95_ms"]},
                "p50_delta_percent": percent_change(before["p50_ms"], after["p50_ms"]),
                "p95_delta_percent": percent_change(before["p95_ms"], after["p95_ms"]),
                "category": category,
            }
        )
        before_rss = previous["peak_rss"].get(stage)
        after_rss = current["peak_rss"].get(stage)
        memory.append(
            {
                "stage": stage,
                "previous_bytes": before_rss,
                "current_bytes": after_rss,
                "delta_percent": (
                    percent_change(before_rss, after_rss)
                    if isinstance(before_rss, int) and isinstance(after_rss, int) and before_rss > 0
                    else None
                ),
                "category": classify_rss(before_rss, after_rss, tolerance, module_block),
            }
        )
    return wall, memory


def compare_long_run(previous: Any, current: Any) -> dict[str, Any] | None:
    if not isinstance(previous, dict) and not isinstance(current, dict):
        return None
    if not isinstance(previous, dict) or not isinstance(current, dict):
        return {"status": "incomparable", "reason": "one side has no long-run record"}
    if previous.get("runs") != current.get("runs"):
        return {
            "status": "incomparable",
            "reason": "long-run sample count changed",
            "previous": previous,
            "current": current,
        }
    before = previous.get("drift_percent")
    after = current.get("drift_percent")
    return {
        "status": "compared",
        "previous": previous,
        "current": current,
        "drift_delta_points": (
            round(after - before, 1)
            if isinstance(before, (int, float)) and isinstance(after, (int, float))
            else None
        ),
    }


def trend_record(previous: dict[str, Any], current: dict[str, Any], tolerance: float) -> dict[str, Any]:
    differences = global_blockers(previous, current)
    blocked = blocked_reason(differences) if differences else None
    stages = previous["settings"]["stages"]
    previous_modules = previous["modules"]
    current_modules = current["modules"]
    added = sorted(set(current_modules) - set(previous_modules))
    removed = sorted(set(previous_modules) - set(current_modules))
    category_counts: collections.Counter[str] = collections.Counter()
    unchanged: list[str] = []
    changed: list[dict[str, Any]] = []
    comparisons = 0
    unchanged_count = 0
    changed_count = 0
    for module_id in sorted(set(previous_modules) & set(current_modules)):
        wall, memory = compare_module(
            previous_modules[module_id],
            current_modules[module_id],
            stages,
            tolerance,
            blocked,
        )
        comparisons += len(wall) + len(memory)
        categories = sorted(
            {entry["category"] for entry in wall + memory if entry["category"] != "within-noise"}
        )
        unchanged_count += sum(
            1 for entry in wall + memory if entry["category"] == "within-noise"
        )
        changed_count += sum(
            1 for entry in wall + memory if entry["category"] != "within-noise"
        )
        category_counts.update(categories)
        if categories:
            changed.append(
                {"id": module_id, "kind": "changed", "categories": categories, "wall_clock": wall, "memory": memory}
            )
        else:
            unchanged.append(module_id)
    summary = {
        "module_count": len(current_modules),
        "comparisons": comparisons,
        "unchanged": unchanged_count,
        "changed": changed_count,
        "changed_modules": len(changed),
        "added": len(added),
        "removed": len(removed),
        "by_category": {
            category: category_counts[category]
            for category in sorted(category_counts)
        },
    }
    def snapshot(document: dict[str, Any]) -> dict[str, Any]:
        return {
            "path": document["path"],
            "sha256": document["sha256"],
            "generated_at": document["generated_at"],
            "tool": document["tool"],
            "environment": document["environment"],
            "settings": document["settings"],
            "module_count": document["module_count"],
        }
    return {
        "schema_version": TREND_SCHEMA,
        "spec": "LFS-1",
        "tolerance": tolerance,
        "previous": snapshot(previous),
        "current": snapshot(current),
        "comparability": {
            "comparable": not differences,
            "differences": differences,
        },
        "summary": summary,
        "unchanged": unchanged,
        "added": added,
        "removed": removed,
        "modules": changed,
        "long_run": compare_long_run(previous.get("long_run"), current.get("long_run")),
    }


def atomic_write(path: Path, text: str) -> None:
    directory = path.parent
    if not directory.is_dir():
        raise TrendError(f"output directory does not exist: {directory}")
    handle = tempfile.NamedTemporaryFile(
        "w", encoding="utf-8", newline="\n", dir=directory, prefix=path.name + ".", suffix=".tmp", delete=False
    )
    try:
        handle.write(text)
        handle.flush()
        os.fsync(handle.fileno())
        handle.close()
        os.replace(handle.name, path)
    except OSError:
        try:
            os.unlink(handle.name)
        except OSError:
            pass
        raise


def summarize(record: dict[str, Any]) -> str:
    summary = record["summary"]
    categories = ", ".join(
        f"{name}={count}" for name, count in summary["by_category"].items()
    ) or "none"
    comparable = "comparable" if record["comparability"]["comparable"] else "incomparable"
    return (
        f"perf-trend: {summary['module_count']} module(s), {summary['comparisons']} comparison(s), "
        f"{summary['unchanged']} unchanged, {summary['changed']} changed, "
        f"{summary['added']} added, {summary['removed']} removed; "
        f"{comparable}; categories: {categories}"
    )


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--previous", required=True)
    parser.add_argument("--current", required=True)
    parser.add_argument("--root", default=".")
    parser.add_argument("--tolerance", type=float, default=0.10)
    parser.add_argument("--out")
    args = parser.parse_args(argv)
    if args.tolerance < 0:
        print("perf-trend: --tolerance must be non-negative", file=sys.stderr)
        return 2
    root = Path(args.root)
    try:
        previous = load_baseline(Path(args.previous), "previous", root)
        current = load_baseline(Path(args.current), "current", root)
        if previous["settings"]["stages"] != current["settings"]["stages"]:
            raise TrendError("baseline stage lists differ; cannot pair stage records")
        record = trend_record(previous, current, args.tolerance)
    except TrendError as exc:
        print(f"perf-trend: {exc.message}", file=sys.stderr)
        return 2
    text = json.dumps(record, ensure_ascii=False, indent=2) + "\n"
    if args.out:
        try:
            atomic_write(Path(args.out), text)
        except (TrendError, OSError) as exc:
            message = getattr(exc, "message", f"cannot write output: {exc}")
            print(f"perf-trend: {message}", file=sys.stderr)
            return 2
        print(summarize(record), file=sys.stderr)
    else:
        print(text, end="")
        print(summarize(record), file=sys.stderr)
    summary = record["summary"]
    changed = summary["changed"] + summary["added"] + summary["removed"]
    if not record["comparability"]["comparable"]:
        changed += 1
    return 1 if changed else 0


if __name__ == "__main__":
    raise SystemExit(main())
