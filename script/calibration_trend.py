#!/usr/bin/env python3
"""Compare two `calibration-observatory-v1` records (plan §7).

The observatory keeps Fuel and wall-clock observations together but never
derives a cost rule from them. This comparator pairs workloads by id, refuses
to compare across hosts, runtimes, rule identities or sampling settings, and
classifies Fuel, wall-clock and overhead-ratio changes separately.

Usage: python3 script/calibration_trend.py --previous FILE --current FILE
       [--root DIR] [--tolerance FRACTION] [--out FILE]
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

BASELINE_SCHEMA = "calibration-observatory-v1"
TREND_SCHEMA = "calibration-trend-v1"
ENVIRONMENT_FIELDS = ("os", "arch", "cpu", "node", "python")
SETTINGS_FIELDS = ("samples", "runtime", "observation", "invoke", "warmup")
RULE_FIELDS = ("cost_model", "rule_id", "rule_sha256")
UNCHANGED = ("fuel-stable", "wall-within-noise", "overhead-within-noise")


class TrendError(Exception):
    """A malformed or unusable observatory record."""

    def __init__(self, message: str) -> None:
        super().__init__(message)
        self.message = message


def display_path(path: Path, root: Path) -> str:
    try:
        return path.resolve().relative_to(root.resolve()).as_posix()
    except ValueError:
        return "<external>/" + path.name


def require_object(document: dict[str, Any], key: str, label: str) -> dict[str, Any]:
    value = document.get(key)
    if not isinstance(value, dict):
        raise TrendError(f"{label} has no {key} object")
    return value


def load_record(path: Path, label: str, root: Path) -> dict[str, Any]:
    try:
        raw = path.read_bytes()
    except OSError as exc:
        raise TrendError(f"cannot read {label} record: {exc}") from exc
    try:
        document = json.loads(raw.decode("utf-8"))
    except (UnicodeDecodeError, json.JSONDecodeError) as exc:
        raise TrendError(f"{label} record is not valid JSON: {exc}") from exc
    if not isinstance(document, dict):
        raise TrendError(f"{label} record must be a JSON object")
    if document.get("schema_version") != BASELINE_SCHEMA:
        raise TrendError(f"{label} schema_version must be {BASELINE_SCHEMA}")

    environment = require_object(document, "environment", label)
    for field in ENVIRONMENT_FIELDS:
        if field not in environment or not isinstance(environment[field], (str, type(None))):
            raise TrendError(f"{label} environment.{field} must be a string or null")
    tool = require_object(document, "tool", label)
    if not isinstance(tool.get("version"), str) or not tool["version"]:
        raise TrendError(f"{label} tool.version must be a non-empty string")
    if not isinstance(tool.get("sha256"), str):
        raise TrendError(f"{label} tool.sha256 must be a string")
    if not isinstance(tool.get("build_target"), str):
        raise TrendError(f"{label} tool.build_target must be a string")
    settings = require_object(document, "settings", label)
    if not isinstance(settings.get("samples"), int) or settings["samples"] < 1:
        raise TrendError(f"{label} settings.samples must be a positive integer")
    for field in SETTINGS_FIELDS:
        if field not in settings:
            raise TrendError(f"{label} settings has no {field}")
    rule = require_object(document, "rule", label)
    for field in RULE_FIELDS:
        if not isinstance(rule.get(field), str) or not rule[field]:
            raise TrendError(f"{label} rule.{field} must be a non-empty string")

    workloads = document.get("workloads")
    if not isinstance(workloads, list) or not workloads:
        raise TrendError(f"{label} must contain a non-empty workloads array")
    by_id: dict[str, dict[str, Any]] = {}
    for index, workload in enumerate(workloads):
        if not isinstance(workload, dict):
            raise TrendError(f"{label} workload {index} must be an object")
        workload_id = workload.get("id")
        if not isinstance(workload_id, str) or not workload_id:
            raise TrendError(f"{label} workload {index} has no string id")
        if workload_id in by_id:
            raise TrendError(f"{label} repeats workload id {workload_id}")
        if not isinstance(workload.get("category"), str) or not workload["category"]:
            raise TrendError(f"{label} workload {workload_id} has no category")
        sizes = workload.get("bytes")
        if not isinstance(sizes, dict):
            raise TrendError(f"{label} workload {workload_id} has no bytes object")
        for field in ("original", "instrumented"):
            if not isinstance(sizes.get(field), int) or sizes[field] <= 0:
                raise TrendError(f"{label} workload {workload_id} bytes.{field} must be positive")
        if not isinstance(workload.get("fuel"), int) or workload["fuel"] < 0:
            raise TrendError(f"{label} workload {workload_id} fuel must be a non-negative integer")
        for field in ("original_ns", "instrumented_ns"):
            timing = workload.get(field)
            if not isinstance(timing, dict) or not isinstance(timing.get("p50"), int):
                raise TrendError(f"{label} workload {workload_id} {field}.p50 must be an integer")
            if timing["p50"] < 0:
                raise TrendError(f"{label} workload {workload_id} {field}.p50 must be non-negative")
        ratios = workload.get("ratios")
        if not isinstance(ratios, dict):
            raise TrendError(f"{label} workload {workload_id} has no ratios object")
        for field in ("overhead_p50", "fuel_per_ms"):
            value = ratios.get(field)
            if not isinstance(value, (int, float)) or value <= 0:
                raise TrendError(f"{label} workload {workload_id} ratios.{field} must be positive")
        by_id[workload_id] = workload
    return {
        "path": display_path(path, root),
        "sha256": hashlib.sha256(raw).hexdigest(),
        "schema_version": BASELINE_SCHEMA,
        "generated_at": document.get("generated_at"),
        "spec": document.get("spec"),
        "environment": environment,
        "tool": {
            "version": tool["version"],
            "sha256": tool["sha256"],
            "build_target": tool["build_target"],
        },
        "settings": settings,
        "rule": rule,
        "workloads": by_id,
        "workload_count": len(by_id),
    }


def percent_change(previous: float, current: float) -> float:
    return round((current - previous) / previous * 100.0, 1)


def classify(previous: float, current: float, tolerance: float, blocked: str | None, faster: str, slower: str, within: str) -> str:
    if blocked:
        return blocked
    if previous <= 0 or current <= 0:
        return "unmeasured"
    if abs((current - previous) / previous) <= tolerance:
        return within
    return faster if current < previous else slower


def global_differences(previous: dict[str, Any], current: dict[str, Any]) -> list[dict[str, Any]]:
    differences: list[dict[str, Any]] = []
    for section, fields in (
        ("environment", ENVIRONMENT_FIELDS),
        ("settings", SETTINGS_FIELDS),
        ("rule", RULE_FIELDS),
    ):
        for field in fields:
            before = previous[section].get(field)
            after = current[section].get(field)
            if before != after:
                differences.append(
                    {"field": f"{section}.{field}", "previous": before, "current": after}
                )
    for field in ("sha256", "build_target"):
        before = previous["tool"].get(field)
        after = current["tool"].get(field)
        if before != after:
            differences.append(
                {"field": "tool." + field, "previous": before, "current": after}
            )
    return differences


def compare_workload(
    previous: dict[str, Any],
    current: dict[str, Any],
    tolerance: float,
    blocked: str | None,
) -> dict[str, Any]:
    artifact_changed = (
        previous["bytes"]["original"] != current["bytes"]["original"]
        or previous["bytes"]["instrumented"] != current["bytes"]["instrumented"]
    )
    workload_block = "artifact-changed" if artifact_changed else blocked
    fuel_category = (
        workload_block
        if workload_block
        else ("fuel-stable" if previous["fuel"] == current["fuel"] else "fuel-changed")
    )
    wall_category = classify(
        previous["instrumented_ns"]["p50"],
        current["instrumented_ns"]["p50"],
        tolerance,
        workload_block,
        "wall-faster",
        "wall-slower",
        "wall-within-noise",
    )
    overhead_category = classify(
        previous["ratios"]["overhead_p50"],
        current["ratios"]["overhead_p50"],
        tolerance,
        workload_block,
        "overhead-decrease",
        "overhead-increase",
        "overhead-within-noise",
    )
    return {
        "id": previous["id"],
        "categories": sorted(
            {fuel_category, wall_category, overhead_category} - set(UNCHANGED)
        ),
        "fuel": {
            "previous": previous["fuel"],
            "current": current["fuel"],
            "delta": current["fuel"] - previous["fuel"],
            "category": fuel_category,
        },
        "wall_clock": {
            "previous_p50_ns": previous["instrumented_ns"]["p50"],
            "current_p50_ns": current["instrumented_ns"]["p50"],
            "delta_percent": percent_change(
                previous["instrumented_ns"]["p50"], current["instrumented_ns"]["p50"]
            )
            if previous["instrumented_ns"]["p50"] > 0
            else None,
            "category": wall_category,
        },
        "overhead": {
            "previous": previous["ratios"]["overhead_p50"],
            "current": current["ratios"]["overhead_p50"],
            "delta_percent": percent_change(
                previous["ratios"]["overhead_p50"], current["ratios"]["overhead_p50"]
            ),
            "category": overhead_category,
        },
        "artifact": {
            "previous_bytes": previous["bytes"],
            "current_bytes": current["bytes"],
            "changed": artifact_changed,
        },
    }


def trend_record(previous: dict[str, Any], current: dict[str, Any], tolerance: float) -> dict[str, Any]:
    differences = global_differences(previous, current)
    blocked = "incomparable" if differences else None
    previous_workloads = previous["workloads"]
    current_workloads = current["workloads"]
    added = sorted(set(current_workloads) - set(previous_workloads))
    removed = sorted(set(previous_workloads) - set(current_workloads))
    category_counts: collections.Counter[str] = collections.Counter()
    unchanged: list[str] = []
    changed: list[dict[str, Any]] = []
    comparisons = 0
    unchanged_count = 0
    changed_count = 0
    for workload_id in sorted(set(previous_workloads) & set(current_workloads)):
        workload = compare_workload(
            previous_workloads[workload_id], current_workloads[workload_id], tolerance, blocked
        )
        comparisons += 3
        unchanged_count += sum(
            1
            for field in ("fuel", "wall_clock", "overhead")
            if workload[field]["category"] in UNCHANGED
        )
        changed_count += sum(
            1
            for field in ("fuel", "wall_clock", "overhead")
            if workload[field]["category"] not in UNCHANGED
        )
        category_counts.update(workload["categories"])
        if workload["categories"]:
            changed.append(workload)
        else:
            unchanged.append(workload_id)
    summary = {
        "workload_count": len(current_workloads),
        "comparisons": comparisons,
        "unchanged": unchanged_count,
        "changed": changed_count,
        "changed_workloads": len(changed),
        "added": len(added),
        "removed": len(removed),
        "by_category": {name: category_counts[name] for name in sorted(category_counts)},
    }

    def snapshot(record: dict[str, Any]) -> dict[str, Any]:
        return {
            "path": record["path"],
            "sha256": record["sha256"],
            "generated_at": record["generated_at"],
            "spec": record["spec"],
            "tool": record["tool"],
            "environment": record["environment"],
            "settings": record["settings"],
            "rule": record["rule"],
            "workload_count": record["workload_count"],
        }

    return {
        "schema_version": TREND_SCHEMA,
        "spec": "LFS-1",
        "tolerance": tolerance,
        "previous": snapshot(previous),
        "current": snapshot(current),
        "comparability": {"comparable": not differences, "differences": differences},
        "summary": summary,
        "unchanged": unchanged,
        "added": added,
        "removed": removed,
        "workloads": changed,
    }


def atomic_write(path: Path, text: str) -> None:
    directory = path.parent
    if not directory.is_dir():
        raise TrendError(f"output directory does not exist: {directory}")
    handle = tempfile.NamedTemporaryFile(
        "w", encoding="utf-8", dir=directory, prefix=path.name + ".", suffix=".tmp", delete=False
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
        f"calibration-trend: {summary['workload_count']} workload(s), "
        f"{summary['comparisons']} comparison(s), {summary['unchanged']} unchanged, "
        f"{summary['changed']} changed, {summary['added']} added, "
        f"{summary['removed']} removed; {comparable}; categories: {categories}"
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
        print("calibration-trend: --tolerance must be non-negative", file=sys.stderr)
        return 2
    root = Path(args.root)
    try:
        previous = load_record(Path(args.previous), "previous", root)
        current = load_record(Path(args.current), "current", root)
        record = trend_record(previous, current, args.tolerance)
    except TrendError as exc:
        print(f"calibration-trend: {exc.message}", file=sys.stderr)
        return 2
    text = json.dumps(record, ensure_ascii=False, indent=2) + "\n"
    if args.out:
        try:
            atomic_write(Path(args.out), text)
        except (TrendError, OSError) as exc:
            message = getattr(exc, "message", f"cannot write output: {exc}")
            print(f"calibration-trend: {message}", file=sys.stderr)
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
