#!/usr/bin/env python3
"""Convert a LIWENFuel audit-summary.json (and optional verify report) into SARIF 2.1.0.

Uses only the Python standard library so CI actions and local consumers can
emit GitHub Code Scanning findings without extra dependencies.
"""
from __future__ import annotations

import argparse
import json
import sys
from pathlib import Path
from typing import Any

SARIF_SCHEMA = "https://json.schemastore.org/sarif-2.1.0.json"
SARIF_VERSION = "2.1.0"


def _uri(path_text: str) -> str:
    return path_text.replace("\\", "/").lstrip("/") or "module.wasm"


def _rule_entry(rule_id: str, short_text: str, level: str = "error") -> dict[str, Any]:
    return {
        "id": rule_id,
        "shortDescription": {"text": short_text},
        "defaultConfiguration": {"level": level},
    }


def build_sarif(
    summary: dict[str, Any],
    verify_report: dict[str, Any] | None = None,
    tool_version: str = "0.5.0",
) -> dict[str, Any]:
    module_uri = _uri(str(summary.get("module") or "module.wasm"))
    decision = summary.get("decision", "fail")
    rules: dict[str, dict[str, Any]] = {}
    results: list[dict[str, Any]] = []

    def add_result(rule_id: str, short_text: str, message: str, level: str = "error", byte_offset: int | None = None) -> None:
        if rule_id not in rules:
            rules[rule_id] = _rule_entry(rule_id, short_text, level)
        location: dict[str, Any] = {
            "physicalLocation": {
                "artifactLocation": {"uri": module_uri},
            }
        }
        if isinstance(byte_offset, int) and byte_offset >= 0:
            location["physicalLocation"]["region"] = {
                "byteOffset": byte_offset,
                "byteLength": 1,
            }
        results.append(
            {
                "ruleId": rule_id,
                "level": level,
                "message": {"text": message},
                "locations": [location],
            }
        )

    violations = (verify_report or {}).get("violations")
    if isinstance(violations, list):
        for v in violations:
            if not isinstance(v, dict):
                continue
            code = str(v.get("code") or "VF-UNKNOWN")
            name = str(v.get("name") or code)
            detail = str(v.get("detail") or v.get("message") or name)
            off = v.get("instr_offset")
            if off is None:
                off = v.get("offset")
            add_result(code, name, detail, "error", off if isinstance(off, int) else None)

    if decision != "pass":
        problems = summary.get("problems")
        if isinstance(problems, list) and problems:
            for item in problems:
                text = str(item)
                add_result("LIWENFUEL-AUDIT-FAIL", "LIWENFuel audit rejection", text, "error")
        elif not results:
            add_result(
                "LIWENFUEL-AUDIT-FAIL",
                "LIWENFuel audit rejection",
                f"audit failed at stage {summary.get('stage', 'unknown')}",
                "error",
            )
    else:
        bound = summary.get("bound")
        budget = summary.get("budget")
        add_result(
            "LIWENFUEL-AUDIT-PASS",
            "LIWENFuel audit admitted",
            f"export {summary.get('export', '')} admitted: bound={bound}, budget={budget}",
            "note",
        )

    return {
        "$schema": SARIF_SCHEMA,
        "version": SARIF_VERSION,
        "runs": [
            {
                "tool": {
                    "driver": {
                        "name": "LIWENFuel",
                        "version": tool_version,
                        "informationUri": "https://github.com/wenhuang2333/LIWENFuel",
                        "rules": list(rules.values()),
                    }
                },
                "properties": {
                    "schema_version": summary.get("schema_version"),
                    "run_id": summary.get("run_id"),
                    "decision": decision,
                    "export": summary.get("export"),
                    "bound": summary.get("bound"),
                    "budget": summary.get("budget"),
                    "rule_id": summary.get("rule_id"),
                },
                "results": results,
            }
        ],
    }


def _self_test() -> int:
    failing = {
        "schema_version": "audit-v1",
        "run_id": "run-test",
        "stage": "decision",
        "module": "plugins\\bad.wasm",
        "export": "run",
        "bound": 120,
        "budget": 100,
        "decision": "fail",
        "problems": ["bound 120 exceeds budget 100"],
    }
    verify = {
        "violations": [
            {"code": "VF-202", "name": "missing_charge", "instr_offset": 17, "detail": "charge deleted"}
        ]
    }
    sarif = build_sarif(failing, verify)
    assert sarif["version"] == "2.1.0"
    assert len(sarif["runs"]) == 1
    res = sarif["runs"][0]["results"]
    assert len(res) == 2
    assert res[0]["ruleId"] == "VF-202"
    assert res[0]["locations"][0]["physicalLocation"]["artifactLocation"]["uri"] == "plugins/bad.wasm"
    assert res[0]["locations"][0]["physicalLocation"]["region"]["byteOffset"] == 17
    assert res[1]["ruleId"] == "LIWENFUEL-AUDIT-FAIL"
    passing = dict(failing, decision="pass", stage="complete", problems=[], bound=50)
    sarif_ok = build_sarif(passing)
    assert sarif_ok["runs"][0]["results"][0]["level"] == "note"
    print("sarif_emit self-test: ok")
    return 0


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--summary", help="Path to audit-summary.json")
    parser.add_argument("--verify", help="Optional verify.json / verify-v2 JSON report")
    parser.add_argument("--out", help="Output SARIF 2.1.0 path")
    parser.add_argument("--version", default="0.5.0")
    parser.add_argument("--self-test", action="store_true")
    args = parser.parse_args(argv)

    if args.self_test:
        return _self_test()
    if not args.summary or not args.out:
        parser.error("--summary and --out are required")
    summary_path = Path(args.summary)
    summary = json.loads(summary_path.read_text(encoding="utf-8"))
    if not isinstance(summary, dict):
        print("sarif_emit: summary must be a JSON object", file=sys.stderr)
        return 2
    verify_report = None
    if args.verify:
        verify_report = json.loads(Path(args.verify).read_text(encoding="utf-8"))
    else:
        for rel in (
            summary.get("artifacts", {}).get("verify") if isinstance(summary.get("artifacts"), dict) else None,
            "reports/verify.json",
        ):
            if not rel:
                continue
            candidate = (summary_path.resolve().parent / rel).resolve()
            try:
                candidate.relative_to(summary_path.resolve().parent)
            except ValueError:
                continue
            if candidate.is_file():
                try:
                    verify_report = json.loads(candidate.read_text(encoding="utf-8"))
                    break
                except (OSError, ValueError):
                    pass
    doc = build_sarif(summary, verify_report, tool_version=args.version)
    out_path = Path(args.out)
    out_path.parent.mkdir(parents=True, exist_ok=True)
    out_path.write_text(json.dumps(doc, ensure_ascii=False, indent=2) + "\n", encoding="utf-8", newline="\n")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
