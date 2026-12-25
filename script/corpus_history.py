#!/usr/bin/env python3
"""Compare two MWCBS corpus reports and classify every compatibility change.

The comparator reads two `mwcb-report-v1` documents produced by
`script/corpus_report.py`, matches cases by `id`, and records only the fields
that carry a compatibility meaning: source/artifact identity, disposition,
the pinned rejection diagnostic, and the metered runtime projection. Every
field change is assigned one of six causes so a version bump can be explained
instead of merely observed. The inputs are never rewritten.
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


REPORT_SCHEMA = "mwcb-report-v1"
HISTORY_SCHEMA = "corpus-history-v1"
DISPOSITIONS = ("ok", "declared-unsupported", "regression")
CATEGORIES = (
    "upstream-evolution",
    "unsupported",
    "verification-regression",
    "runtime-difference",
    "diagnostic-change",
    "case-identity",
)
UPSTREAM_FIELDS = ("source_sha256", "original_sha256", "bytes", "feature_profile")
RUNTIME_FIELDS = ("ok", "result", "trapped", "status", "fuelUsed", "class")
ENVIRONMENT_FIELDS = (
    "platform",
    "machine",
    "python",
    "cli.version",
    "cli.sha256",
    "cli.cost_model",
    "cli.rule_id",
    "cli.rule_sha256",
    "tools.moon",
    "tools.wat2wasm",
    "tools.wasm-tools",
    "tools.node",
    "tools.v8",
    "tools.wasm5",
)


class HistoryError(Exception):
    """A malformed or unusable input report."""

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


def load_report(path: Path, label: str, root: Path) -> dict[str, Any]:
    try:
        raw = path.read_bytes()
    except OSError as exc:
        raise HistoryError(f"cannot read {label} report: {exc}") from exc
    try:
        document = json.loads(raw.decode("utf-8"))
    except (UnicodeDecodeError, json.JSONDecodeError) as exc:
        raise HistoryError(f"{label} report is not valid JSON: {exc}") from exc
    if not isinstance(document, dict):
        raise HistoryError(f"{label} report must be a JSON object")
    if document.get("schema_version") != REPORT_SCHEMA:
        raise HistoryError(
            f"{label} report schema_version must be {REPORT_SCHEMA}"
        )
    cases = document.get("cases")
    if not isinstance(cases, list) or not cases:
        raise HistoryError(f"{label} report must contain a non-empty cases array")
    by_id: dict[str, dict[str, Any]] = {}
    for index, case in enumerate(cases):
        if not isinstance(case, dict):
            raise HistoryError(f"{label} case {index} must be an object")
        case_id = case.get("id")
        if not isinstance(case_id, str) or not case_id:
            raise HistoryError(f"{label} case {index} has no string id")
        if case_id in by_id:
            raise HistoryError(f"{label} report repeats case id {case_id}")
        disposition = case.get("disposition")
        if disposition not in DISPOSITIONS:
            raise HistoryError(
                f"{label} case {case_id} has unknown disposition {disposition!r}"
            )
        by_id[case_id] = case
    summary = document.get("summary")
    stdout = summary.get("stdout") if isinstance(summary, dict) else None
    generated_at = document.get("generated_at")
    environment = document.get("environment")
    return {
        "path": display_path(path, root),
        "sha256": hashlib.sha256(raw).hexdigest(),
        "schema_version": REPORT_SCHEMA,
        "generated_at": generated_at if isinstance(generated_at, str) else None,
        "case_count": len(by_id),
        "summary": stdout if isinstance(stdout, str) else None,
        "environment": environment if isinstance(environment, dict) else {},
        "cases": by_id,
    }


def environment_value(environment: dict[str, Any], field: str) -> Any:
    current: Any = environment
    for part in field.split("."):
        if not isinstance(current, dict) or part not in current:
            return None
        current = current[part]
    return current


def compare_environment(
    previous: dict[str, Any], current: dict[str, Any]
) -> list[dict[str, Any]]:
    differences: list[dict[str, Any]] = []
    for field in ENVIRONMENT_FIELDS:
        before = environment_value(previous, field)
        after = environment_value(current, field)
        if before != after:
            differences.append(
                {"field": field, "previous": before, "current": after}
            )
    return differences


def disposition_category(previous: str, current: str) -> str:
    if previous == "regression" or current == "regression":
        return "verification-regression"
    if previous == "declared-unsupported" or current == "declared-unsupported":
        return "unsupported"
    return "verification-regression"


def runtime_projection(case: dict[str, Any]) -> dict[str, dict[str, Any]]:
    observations = case.get("observations")
    if not isinstance(observations, dict):
        return {}
    projection: dict[str, dict[str, Any]] = {}
    for runtime in sorted(observations):
        entry = observations[runtime]
        if not isinstance(entry, dict):
            continue
        metered = entry.get("metered")
        if isinstance(metered, dict):
            projection[runtime] = metered
    return projection


def compare_case(previous: dict[str, Any], current: dict[str, Any]) -> list[dict[str, Any]]:
    changes: list[dict[str, Any]] = []

    def add(field: str, before: Any, after: Any, category: str) -> None:
        changes.append(
            {
                "field": field,
                "category": category,
                "previous": before,
                "current": after,
            }
        )

    if previous.get("source_path") != current.get("source_path"):
        add(
            "source_path",
            previous.get("source_path"),
            current.get("source_path"),
            "case-identity",
        )
    for field in UPSTREAM_FIELDS:
        if previous.get(field) != current.get(field):
            add(field, previous.get(field), current.get(field), "upstream-evolution")

    before_disposition = previous["disposition"]
    after_disposition = current["disposition"]
    disposition_change: str | None = None
    if before_disposition != after_disposition:
        disposition_change = disposition_category(before_disposition, after_disposition)
        add(
            "disposition",
            before_disposition,
            after_disposition,
            disposition_change,
        )
    for field in ("error_code", "error"):
        if previous.get(field) != current.get(field):
            category = disposition_change or "diagnostic-change"
            add(field, previous.get(field), current.get(field), category)

    before_runtime = runtime_projection(previous)
    after_runtime = runtime_projection(current)
    for runtime in sorted(set(before_runtime) & set(after_runtime)):
        before_metered = before_runtime[runtime]
        after_metered = after_runtime[runtime]
        for field in RUNTIME_FIELDS:
            if before_metered.get(field) != after_metered.get(field):
                add(
                    f"observations.{runtime}.metered.{field}",
                    before_metered.get(field),
                    after_metered.get(field),
                    "runtime-difference",
                )
    return changes


def compare_reports(
    previous: dict[str, Any], current: dict[str, Any]
) -> dict[str, Any]:
    previous_cases = previous["cases"]
    current_cases = current["cases"]
    added = sorted(set(current_cases) - set(previous_cases))
    removed = sorted(set(previous_cases) - set(current_cases))
    changed: list[dict[str, Any]] = []
    unchanged: list[str] = []
    category_counts: collections.Counter[str] = collections.Counter()
    for case_id in sorted(set(previous_cases) & set(current_cases)):
        changes = compare_case(previous_cases[case_id], current_cases[case_id])
        if not changes:
            unchanged.append(case_id)
            continue
        categories = sorted({change["category"] for change in changes})
        category_counts.update(categories)
        changed.append(
            {
                "id": case_id,
                "kind": "changed",
                "categories": categories,
                "changes": sorted(changes, key=lambda item: item["field"]),
            }
        )
    summary = {
        "case_count": len(current_cases),
        "unchanged": len(unchanged),
        "changed": len(changed),
        "added": len(added),
        "removed": len(removed),
        "by_category": {
            category: category_counts[category]
            for category in CATEGORIES
            if category_counts[category]
        },
    }
    return {
        "schema_version": HISTORY_SCHEMA,
        "spec": "LFS-1",
        "previous": {
            key: previous[key]
            for key in (
                "path",
                "sha256",
                "schema_version",
                "generated_at",
                "case_count",
                "summary",
            )
        },
        "current": {
            key: current[key]
            for key in (
                "path",
                "sha256",
                "schema_version",
                "generated_at",
                "case_count",
                "summary",
            )
        },
        "summary": summary,
        "environment": {
            "differences": compare_environment(
                previous["environment"], current["environment"]
            )
        },
        "unchanged": unchanged,
        "added": added,
        "removed": removed,
        "cases": changed,
    }


def atomic_write(path: Path, text: str) -> None:
    directory = path.parent
    if not directory.is_dir():
        raise HistoryError(f"output directory does not exist: {directory}")
    handle = tempfile.NamedTemporaryFile(
        "w",
        encoding="utf-8",
        newline="\n",
        dir=directory,
        prefix=path.name + ".",
        suffix=".tmp",
        delete=False,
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
    environment = len(record["environment"]["differences"])
    return (
        f"corpus-history: {summary['case_count']} case(s), "
        f"{summary['unchanged']} unchanged, {summary['changed']} changed, "
        f"{summary['added']} added, {summary['removed']} removed; "
        f"environment changes: {environment}; categories: {categories}"
    )


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--previous", required=True)
    parser.add_argument("--current", required=True)
    parser.add_argument("--root", default=".")
    parser.add_argument("--out")
    args = parser.parse_args(argv)
    root = Path(args.root)
    try:
        previous = load_report(Path(args.previous), "previous", root)
        current = load_report(Path(args.current), "current", root)
        record = compare_reports(previous, current)
    except HistoryError as exc:
        print(f"corpus-history: {exc.message}", file=sys.stderr)
        return 2
    text = json.dumps(record, ensure_ascii=False, indent=2) + "\n"
    if args.out:
        try:
            atomic_write(Path(args.out), text)
        except HistoryError as exc:
            print(f"corpus-history: {exc.message}", file=sys.stderr)
            return 2
        except OSError as exc:
            print(f"corpus-history: cannot write output: {exc}", file=sys.stderr)
            return 2
        print(summarize(record), file=sys.stderr)
    else:
        print(text, end="")
        print(summarize(record), file=sys.stderr)
    changed = (
        record["summary"]["changed"]
        + record["summary"]["added"]
        + record["summary"]["removed"]
        + len(record["environment"]["differences"])
    )
    return 1 if changed else 0


if __name__ == "__main__":
    raise SystemExit(main())
