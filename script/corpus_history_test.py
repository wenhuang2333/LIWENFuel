#!/usr/bin/env python3
"""Contract tests for script/corpus_history.py.

The tests build small mwcb-report-v1 fixtures and drive the comparator through
its CLI. They cover every compatibility category, added and removed cases,
malformed inputs, duplicate ids, determinism, read-only inputs, path
normalization, and the checked-in real record when it is present.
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
TOOL = ROOT / "script/corpus_history.py"
SCHEMA = ROOT / "contracts/schemas/corpus-history.schema.json"
EVIDENCE = ROOT / "_build/evidence/corpus-history.json"
CURRENT_REPORT = ROOT / "_build/evidence/corpus.json"
PREVIOUS_REPORT = ROOT / "tests/baselines/corpus-0.2.0.json"
CHECKS = 0
FAILURES: list[str] = []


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


def sample_case(
    case_id: str,
    disposition: str = "ok",
    *,
    error: str | None = None,
    error_code: str | None = None,
    observations: dict[str, Any] | None = None,
    source_sha: str = "a" * 64,
    original_sha: str = "b" * 64,
    size: int = 10,
    profile: str = "core-mvp",
    source_path: str | None = None,
) -> dict[str, Any]:
    return {
        "id": case_id,
        "source_path": source_path or f"assets/{case_id}.wasm",
        "source_sha256": source_sha,
        "original_sha256": original_sha,
        "bytes": size,
        "feature_profile": profile,
        "disposition": disposition,
        "error_code": error_code,
        "error": error,
        "observations": observations or {},
    }


def report(cases: list[dict[str, Any]], generated_at: str = "2026-01-01T00:00:00Z") -> dict[str, Any]:
    ok = sum(item["disposition"] == "ok" for item in cases)
    declared = sum(item["disposition"] == "declared-unsupported" for item in cases)
    regression = sum(item["disposition"] == "regression" for item in cases)
    return {
        "schema_version": "mwcb-report-v1",
        "spec": "LFS-1",
        "generated_at": generated_at,
        "summary": {
            "stdout": (
                f"corpus: {ok} ok, {declared} declared-unsupported, "
                f"{regression} regression (total {len(cases)}, floor 1)"
            )
        },
        "environment": {
            "platform": "macOS-test",
            "machine": "arm64",
            "python": "3.12.0",
            "cli": {
                "version": "liwenfuel 0.2.0 (LFS-1)",
                "sha256": "c" * 64,
                "cost_model": "cost-v1",
                "rule_id": "29c4f2e4f979920a",
                "rule_sha256": "d" * 64,
            },
            "tools": {
                "moon": "moon test",
                "wat2wasm": "1.0.42",
                "wasm-tools": "wasm-tools 1.263.0",
                "node": "v24.15.0",
                "v8": "13.6.233.17-node.48",
                "wasm5": "not configured",
            },
        },
        "cases": cases,
    }


def write(path: Path, document: Any) -> None:
    path.write_text(json.dumps(document, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")


def run_tool(
    root: Path,
    previous: Path,
    current: Path,
    *extra: str,
    out: str | None = "history.json",
) -> subprocess.CompletedProcess[str]:
    argv = [
        sys.executable,
        "-B",
        str(TOOL),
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
    parser.add_argument("--cli", help="accepted for Gate compatibility; unused")
    args = parser.parse_args()
    if not TOOL.is_file():
        raise SystemExit(f"comparator not found: {TOOL}")

    with tempfile.TemporaryDirectory(prefix="liwenfuel-corpus-history-") as directory:
        work = Path(directory)

        # 1. Identical reports.
        previous = work / "same-a.json"
        current = work / "same-b.json"
        document = report([sample_case("wasm5:smith:simple_add")])
        write(previous, document)
        write(current, document)
        result = run_tool(work, previous, current)
        case("identical reports exit zero", result.returncode == 0, result.stderr)
        record = load(work / "history.json")
        case("identical reports keep every case unchanged", record["summary"] == {
            "case_count": 1,
            "unchanged": 1,
            "changed": 0,
            "added": 0,
            "removed": 0,
            "by_category": {},
        })
        case("identical reports have no changed cases", record["cases"] == [])
        validate(SCHEMA, record, "identical record")

        # 2. Disposition changes.
        previous_doc = report([
            sample_case("case:ok-to-declared"),
            sample_case("case:ok-to-regression"),
            sample_case("case:declared-to-ok", "declared-unsupported", error_code="LF-E002", error="LF-E002 GC (ref type)"),
        ])
        current_doc = report([
            sample_case("case:ok-to-declared", "declared-unsupported", error_code="LF-E002", error="LF-E002 GC (any heap type)"),
            sample_case("case:ok-to-regression", "regression", error_code="LF-E001", error="LF-E001 malformed"),
            sample_case("case:declared-to-ok"),
        ])
        write(previous, previous_doc)
        write(current, current_doc)
        result = run_tool(work, previous, current)
        case("disposition changes exit one", result.returncode == 1, result.stderr)
        record = load(work / "history.json")
        by_id = {item["id"]: item for item in record["cases"]}
        case("ok to declared is unsupported", by_id["case:ok-to-declared"]["categories"] == ["unsupported"])
        case("ok to regression is a verification regression",
             by_id["case:ok-to-regression"]["categories"] == ["verification-regression"])
        case("declared to ok is an unsupported boundary change",
             by_id["case:declared-to-ok"]["categories"] == ["unsupported"])
        case("disposition changes carry the failing diagnostic",
             any(change["field"] == "error_code" for change in by_id["case:ok-to-regression"]["changes"]))
        case("summary counts categories per case",
             record["summary"]["by_category"] == {
                 "unsupported": 2,
                 "verification-regression": 1,
             })
        validate(SCHEMA, record, "disposition record")

        # 3. Upstream artifact evolution.
        previous_doc = report([sample_case("case:artifact", source_sha="1" * 64, original_sha="2" * 64, size=10, profile="core-mvp")])
        current_doc = report([sample_case("case:artifact", source_sha="3" * 64, original_sha="4" * 64, size=12, profile="core-mvp+bulk-memory")])
        write(previous, previous_doc)
        write(current, current_doc)
        result = run_tool(work, previous, current)
        record = load(work / "history.json")
        changes = record["cases"][0]["changes"]
        case("artifact changes are upstream evolution", record["cases"][0]["categories"] == ["upstream-evolution"])
        case("artifact changes name every field", {change["field"] for change in changes} == {
            "source_sha256", "original_sha256", "bytes", "feature_profile",
        })
        validate(SCHEMA, record, "upstream record")

        # 4. Diagnostic-only changes.
        previous_doc = report([sample_case("case:diagnostic", "declared-unsupported", error_code="LF-E002", error="LF-E002 value type 0x64 (at byte 0x3)")])
        current_doc = report([sample_case("case:diagnostic", "declared-unsupported", error_code="LF-E002", error="LF-E002 GC (ref type) (at byte 0xd)")])
        write(previous, previous_doc)
        write(current, current_doc)
        run_tool(work, previous, current)
        record = load(work / "history.json")
        case("same disposition and code is a diagnostic change",
             record["cases"][0]["categories"] == ["diagnostic-change"])
        case("diagnostic change records text only",
             [change["field"] for change in record["cases"][0]["changes"]] == ["error"])
        validate(SCHEMA, record, "diagnostic record")

        # 5. Runtime projection changes.
        before_obs = {"v8": {"metered": {"ok": True, "result": "8", "trapped": False, "status": 0, "fuelUsed": "5", "class": "completed", "engineVersion": "old"}}}
        after_obs = {"v8": {"metered": {"ok": True, "result": "9", "trapped": False, "status": 0, "fuelUsed": "6", "class": "completed", "engineVersion": "new"}}}
        previous_doc = report([sample_case("case:runtime", observations=before_obs)])
        current_doc = report([sample_case("case:runtime", observations=after_obs)])
        write(previous, previous_doc)
        write(current, current_doc)
        run_tool(work, previous, current)
        record = load(work / "history.json")
        fields = {change["field"] for change in record["cases"][0]["changes"]}
        case("runtime changes are runtime differences", record["cases"][0]["categories"] == ["runtime-difference"])
        case("runtime projection ignores engine versions and records fuel/result",
             fields == {"observations.v8.metered.fuelUsed", "observations.v8.metered.result"})
        validate(SCHEMA, record, "runtime record")

        # 6. Case identity.
        previous_doc = report([sample_case("case:identity", source_path="assets/old.wasm")])
        current_doc = report([sample_case("case:identity", source_path="assets/new.wasm")])
        write(previous, previous_doc)
        write(current, current_doc)
        run_tool(work, previous, current)
        record = load(work / "history.json")
        case("source path changes are case identity changes",
             record["cases"][0]["categories"] == ["case-identity"])
        validate(SCHEMA, record, "identity record")

        # 7. Added and removed cases.
        previous_doc = report([sample_case("case:kept"), sample_case("case:removed")])
        current_doc = report([sample_case("case:kept"), sample_case("case:added")])
        write(previous, previous_doc)
        write(current, current_doc)
        result = run_tool(work, previous, current)
        record = load(work / "history.json")
        case("added and removed cases exit one", result.returncode == 1)
        case("added case is listed once", record["added"] == ["case:added"])
        case("removed case is listed once", record["removed"] == ["case:removed"])
        case("added and removed cases are not marked changed",
             record["summary"]["changed"] == 0 and record["cases"] == [])
        validate(SCHEMA, record, "membership record")

        # 8. One case can carry several categories without double counting.
        previous_doc = report([sample_case("case:multi", source_sha="1" * 64)])
        after_obs = {"v8": {"metered": {"ok": True, "result": "1", "trapped": False, "status": 0, "fuelUsed": "2", "class": "completed"}}}
        current_doc = report([
            sample_case("case:multi", "declared-unsupported", error_code="LF-E002", error="LF-E002 GC (array type)", source_sha="2" * 64, observations=after_obs)
        ])
        write(previous, previous_doc)
        write(current, current_doc)
        run_tool(work, previous, current)
        record = load(work / "history.json")
        case("multiple categories stay sorted",
             record["cases"][0]["categories"] == ["unsupported", "upstream-evolution"])
        case("category counts count cases, not fields",
             record["summary"]["by_category"] == {"upstream-evolution": 1, "unsupported": 1})
        validate(SCHEMA, record, "multi-category record")

        # 9. Malformed inputs.
        bad_json = work / "bad.json"
        bad_json.write_text("{not json", encoding="utf-8")
        result = run_tool(work, bad_json, current)
        case("invalid JSON exits two", result.returncode == 2 and "not valid JSON" in result.stderr, result.stderr)
        wrong_schema = work / "wrong-schema.json"
        write(wrong_schema, {"schema_version": "other", "cases": [sample_case("case:x")]})
        result = run_tool(work, wrong_schema, current)
        case("wrong report schema exits two", result.returncode == 2 and "schema_version" in result.stderr, result.stderr)
        no_cases = work / "no-cases.json"
        write(no_cases, {"schema_version": "mwcb-report-v1", "cases": []})
        result = run_tool(work, no_cases, current)
        case("empty case list exits two", result.returncode == 2 and "cases" in result.stderr, result.stderr)
        duplicate = work / "duplicate.json"
        write(duplicate, report([sample_case("case:dup"), sample_case("case:dup")]))
        result = run_tool(work, duplicate, current)
        case("duplicate ids exit two", result.returncode == 2 and "repeats" in result.stderr, result.stderr)
        unknown = work / "unknown-disposition.json"
        write(unknown, report([sample_case("case:unknown", "skipped")]))
        result = run_tool(work, unknown, current)
        case("unknown disposition exits two", result.returncode == 2 and "disposition" in result.stderr, result.stderr)

        # 10. Determinism and input integrity.
        previous = work / "determinism-a.json"
        current = work / "determinism-b.json"
        write(previous, report([sample_case("case:a"), sample_case("case:b", "declared-unsupported", error_code="LF-E002", error="old")]))
        write(current, report([sample_case("case:a", "regression", error_code="LF-E001", error="new"), sample_case("case:b", "declared-unsupported", error_code="LF-E002", error="new")]))
        before_previous = digest(previous)
        before_current = digest(current)
        result = run_tool(work, previous, current, out="one.json")
        first = (work / "one.json").read_bytes()
        result2 = run_tool(work, previous, current, out="two.json")
        second = (work / "two.json").read_bytes()
        case("repeated comparisons are byte-identical", first == second)
        case("inputs stay byte-identical", digest(previous) == before_previous and digest(current) == before_current)
        record = json.loads(first)
        case("record binds both report digests",
             record["previous"]["sha256"] == before_previous and record["current"]["sha256"] == before_current)

        # 11. Stdout mode and external paths.
        result = run_tool(work, previous, current, out=None)
        case("stdout mode prints JSON", result.returncode == 1 and json.loads(result.stdout)["schema_version"] == "corpus-history-v1")
        case("stdout mode keeps the summary on stderr", "corpus-history:" in result.stderr)
        outside_dir = Path(tempfile.mkdtemp(prefix="liwenfuel-corpus-history-outside-"))
        outside = outside_dir / "report.json"
        write(outside, report([sample_case("case:outside")]))
        try:
            result = run_tool(work, outside, current)
            record = load(work / "history.json")
            case("outside reports are labelled external", record["previous"]["path"].startswith("<external>/"))
        finally:
            outside.unlink(missing_ok=True)
            outside_dir.rmdir()

        # 12. Environment and toolchain history stays out of case causes.
        previous_doc = report([sample_case("case:environment")])
        current_doc = report([sample_case("case:environment")])
        current_doc["environment"]["cli"]["sha256"] = "e" * 64
        current_doc["environment"]["tools"]["wasm5"] = "SHA-256 " + "f" * 64
        write(previous, previous_doc)
        write(current, current_doc)
        result = run_tool(work, previous, current)
        record = load(work / "history.json")
        case("environment-only changes exit one", result.returncode == 1, result.stderr)
        case("environment changes do not mark cases changed",
             record["summary"]["unchanged"] == 1
             and record["summary"]["changed"] == 0
             and record["cases"] == [])
        case("environment changes name the toolchain and CLI fields",
             {item["field"] for item in record["environment"]["differences"]}
             == {"cli.sha256", "tools.wasm5"})
        case("environment change summary is printed",
             "environment changes: 2" in result.stderr)
        validate(SCHEMA, record, "environment record")

        absent_environment = report([sample_case("case:environment")])
        absent_environment.pop("environment")
        write(previous, previous_doc)
        write(current, absent_environment)
        result = run_tool(work, previous, current)
        record = load(work / "history.json")
        case("a report without environment is still comparable by case",
             result.returncode == 1 and record["summary"]["unchanged"] == 1)
        case("absent environment values are recorded as null",
             len(record["environment"]["differences"]) == 14
             and all(item["current"] is None for item in record["environment"]["differences"]))

        # 13. Checked-in real record.
        if EVIDENCE.is_file() and PREVIOUS_REPORT.is_file() and CURRENT_REPORT.is_file():
            checked = load(EVIDENCE)
            validate(SCHEMA, checked, "checked-in corpus history")
            case("checked-in history matches the current report digest",
                 checked["current"]["sha256"] == digest(CURRENT_REPORT))
            case("checked-in history matches the previous report digest",
                 checked["previous"]["sha256"] == digest(PREVIOUS_REPORT))
            case("checked-in history summarizes the expected changes",
                 checked["summary"]["case_count"] == 38
                 and checked["summary"]["changed"] == 5
                 and checked["summary"]["by_category"] == {
                     "upstream-evolution": 1, "unsupported": 1,
                     "diagnostic-change": 3,
                 })
            with tempfile.TemporaryDirectory(prefix="liwenfuel-corpus-history-real-") as real_dir:
                result = run_tool(ROOT, PREVIOUS_REPORT, CURRENT_REPORT, out=str(Path(real_dir) / "history.json"))
                case("checked-in history is reproducible", result.returncode == 1, result.stderr)
                rebuilt = (Path(real_dir) / "history.json").read_bytes()
                expected = json.dumps(checked, ensure_ascii=False, indent=2).encode("utf-8") + b"\n"
                case("rebuilt history is byte-identical", rebuilt == expected)
        else:
            print("skip: checked-in corpus history is absent")

    print(f"corpus-history: {CHECKS - len(FAILURES)}/{CHECKS} checks passed")
    return 1 if FAILURES else 0


if __name__ == "__main__":
    raise SystemExit(main())
