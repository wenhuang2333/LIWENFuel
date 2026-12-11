#!/usr/bin/env python3
"""Phase B step 3 contract: bind an external cost-site report to the module.

`gc-check-cost-sites --report FILE` strictly reads a published
`gc-cost-sites-v1` JSON, rebuilds its canonical text and recomputes
`report_sha256`, then compares it field by field with the second
implementation over the module bytes. A report whose declared values do not
match — including one re-signed after tampering — must exit 3. Malformed or
unknown-format reports exit 2; usage errors exit 1.

Usage: python3 script/gc_phase_c103_test.py [--cli PATH] [--wasm-tools PATH]
Exit: 0 all cases passed; 1 failure; 77 dependency missing.
"""
import argparse
import hashlib
import json
import os
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path
from runpy import run_path

ROOT = Path(__file__).resolve().parent.parent
CASES = 0
FAILURES = []

PROBE = ROOT / "examples/moonbit_gc/probe.wasm"
PROBE_SHA256 = "04ab268be8f47696ae15c0de15d2dfabef49ae1a7cba7f0b55e8747c60039493"
PROBE_REPORT_SHA = "52462e8c52118e95c12b8d8f73bb7ba7eba5c5d08e4abed7fd9a2f718a394651"
WAT = run_path(str(ROOT / "script/gc_phase_c101_test.py"), run_name="not_main")["WAT"]


def case(label, condition, detail=""):
    global CASES
    CASES += 1
    if not condition:
        FAILURES.append(label)
        print(f"  FAIL {label}: {detail}")


def run(cli, *argv):
    proc = subprocess.run(
        [str(cli), *map(str, argv)], capture_output=True, text=True, check=False
    )
    return proc.returncode, proc.stdout, proc.stderr


def json_command(cli, *argv):
    rc, out, err = run(cli, *argv)
    doc = None
    if out.strip():
        try:
            doc = json.loads(out)
        except json.JSONDecodeError:
            doc = None
    return rc, doc, out, err


def canonical(report):
    """Rebuild the exact text whose sha256 the report commits to."""
    lines = [
        report["schema_version"],
        "profile_version=" + report["profile_version"],
        "cost_model=" + report["cost_model"],
        "cost_model_sha256=" + report["cost_model_sha256"],
        "module_sha256=" + report["module_sha256"],
        "status=" + report["status"],
        "body_count=" + str(report["body_count"]),
    ]
    for site in report["sites"]:
        cost = "-" if site["cost"] is None else str(site["cost"])
        lines.append("site|{}|{}|{}|{}|{}|{}|{}|{}|{}|{}|{}".format(
            site["body_index"], site["offset"], site["subopcode"], site["name"],
            site["source"], site["operand"], site["units"], site["base"],
            site["per_unit"], cost, site["reason"]))
    return "\n".join(lines) + "\n"


def resign(report):
    report["report_sha256"] = hashlib.sha256(canonical(report).encode()).hexdigest()
    return report


def mismatch_fields(check):
    return [item["field"] for item in check["mismatches"]] if check else []


def write_report(path, report):
    path.write_text(json.dumps(report))
    return path


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument(
        "--cli",
        default=str(ROOT / "_build/native/debug/build/cmd/liwenfuel/liwenfuel.exe"),
    )
    parser.add_argument("--wasm-tools", default=os.environ.get("WASM_TOOLS", "wasm-tools"))
    args = parser.parse_args()
    cli = Path(args.cli)
    external = shutil.which(args.wasm_tools) or (
        args.wasm_tools if Path(args.wasm_tools).exists() else None
    )
    if not cli.exists():
        print(f"gc-phase-c103: missing CLI {cli}")
        return 77
    if external is None:
        print("gc-phase-c103: not executed: wasm-tools unavailable")
        return 77

    work = Path(tempfile.mkdtemp(prefix="gc-c103-"))

    # 1. Probe: publish a report, then bind it back to the same module.
    probe_report = work / "probe-report.json"
    rc, _, err = run(cli, "gc-cost-sites", str(PROBE), "--json", "-o", str(probe_report))
    case("probe publish exit", rc == 0, f"exit={rc} {err.strip()[:120]}")
    case("probe publish file", probe_report.exists())
    published = json.loads(probe_report.read_text()) if probe_report.exists() else None
    if published is not None:
        case("probe published digest", published["report_sha256"] == PROBE_REPORT_SHA,
             published["report_sha256"])
        case("probe canonical replication",
             resign(dict(published))["report_sha256"] == published["report_sha256"])
    rc, check, out, err = json_command(
        cli, "gc-check-cost-sites", str(PROBE), "--report", str(probe_report), "--json"
    )
    case("probe report exit", rc == 0, f"exit={rc} {err.strip()[:120]}")
    case("probe report JSON", check is not None, out.strip()[:120])
    if check is not None:
        case("probe report schema", check["schema_version"] == "gc-cost-sites-check-v1")
        case("probe report status", check["status"] == "verified", check["status"])
        case("probe report mismatches", check["mismatches"] == [], str(check["mismatches"][:2]))
        case("probe report module sha", check["module_sha256"] == PROBE_SHA256)
        case("probe report expected sha", check["expected_report_sha256"] == PROBE_REPORT_SHA)
        case("probe report actual sha", check["actual_report_sha256"] == PROBE_REPORT_SHA)
        case("probe report sites", check["expected_sites"] == 36 and check["actual_sites"] == 36)
    rc2, check2, _, _ = json_command(
        cli, "gc-check-cost-sites", str(PROBE), "--report", str(probe_report), "--json"
    )
    case(
        "probe report deterministic",
        rc2 == 0 and check2 is not None and check is not None
        and check2["actual_report_sha256"] == check["actual_report_sha256"],
    )

    # 2. Fixtures: each published report binds back to its module.
    valid_modules = 1  # probe
    fixture_reports = {}
    for name, wat in WAT.items():
        wat_path = work / f"{name}.wat"
        wasm_path = work / f"{name}.wasm"
        wat_path.write_text(wat)
        proc = subprocess.run(
            [external, "parse", str(wat_path), "-o", str(wasm_path)],
            capture_output=True, text=True, check=False,
        )
        case(f"{name} parses", proc.returncode == 0, proc.stderr.strip()[:120])
        if proc.returncode != 0:
            continue
        verdict = subprocess.run(
            [external, "validate", str(wasm_path)],
            capture_output=True, text=True, check=False,
        )
        case(f"{name} wasm-tools valid", verdict.returncode == 0,
             verdict.stderr.strip()[:120])
        if verdict.returncode == 0:
            valid_modules += 1
        if name == "ref-i31":
            rc, doc, out, err = json_command(cli, "gc-cost-sites", str(wasm_path), "--json")
            case("ref.i31 publish accepted", rc == 0, f"exit={rc} {err.strip()[:120]}")
            case("ref.i31 publish cost", doc is not None and doc.get("total_cost") == 1,
                 str(doc.get("total_cost")) if doc else out[:120])
            continue
        report_path = work / f"{name}-report.json"
        rc, _, err = run(cli, "gc-cost-sites", str(wasm_path), "--json",
                         "-o", str(report_path))
        case(f"{name} publish exit", rc == 0, f"exit={rc} {err.strip()[:120]}")
        if not report_path.exists():
            continue
        fixture_reports[name] = report_path
        fixture_report = json.loads(report_path.read_text())
        rc, fixture_check, out, err = json_command(
            cli, "gc-check-cost-sites", str(wasm_path), "--report", str(report_path), "--json"
        )
        case(f"{name} report exit", rc == 0, f"exit={rc} {err.strip()[:120]}")
        case(f"{name} report JSON", fixture_check is not None, out.strip()[:120])
        if fixture_check is not None:
            case(f"{name} report verified", fixture_check["status"] == "verified",
                 fixture_check["status"])
            case(f"{name} report mismatches", fixture_check["mismatches"] == [])
            case(f"{name} report digest",
                 fixture_check["expected_report_sha256"] == fixture_report["report_sha256"])

    # 3. Tampering: each edited field is refused, even when re-signed.
    source = fixture_reports.get("resolved-fixed")
    if source is not None:
        base = json.loads(source.read_text())
        wasm = work / "resolved-fixed.wasm"
        first_cost_site = next(i for i, s in enumerate(base["sites"]) if s["cost"] is not None)

        def tampered(label, mutate, resign_after=False, expect_rc=3):
            doc = json.loads(json.dumps(base))
            mutate(doc)
            if resign_after:
                resign(doc)
            path = write_report(work / f"tamper-{label}.json", doc)
            rc, check, out, err = json_command(
                cli, "gc-check-cost-sites", str(wasm), "--report", str(path), "--json"
            )
            case(f"tamper {label} exit", rc == expect_rc, f"exit={rc} {err.strip()[:120]}")
            case(f"tamper {label} JSON", check is not None, out.strip()[:120])
            return check

        check = tampered("site-cost", lambda d: d["sites"][first_cost_site].__setitem__(
            "cost", d["sites"][first_cost_site]["cost"] + 1))
        case("tamper site-cost field",
             f"sites[{first_cost_site}].cost" in mismatch_fields(check), mismatch_fields(check))
        check = tampered("site-cost-resigned", lambda d: d["sites"][first_cost_site].__setitem__(
            "cost", d["sites"][first_cost_site]["cost"] + 1), resign_after=True)
        case("tamper site-cost-resigned field",
             f"sites[{first_cost_site}].cost" in mismatch_fields(check), mismatch_fields(check))
        case("tamper site-cost-resigned self-hash",
             "report_sha256.recomputed" not in mismatch_fields(check), mismatch_fields(check))
        check = tampered("total", lambda d: d.__setitem__("total_cost", d["total_cost"] + 1),
                         resign_after=True)
        case("tamper total field", "total_cost" in mismatch_fields(check), mismatch_fields(check))
        check = tampered("module", lambda d: d.__setitem__(
            "module_sha256", "0" * 64))
        case("tamper module field", "module_sha256" in mismatch_fields(check), mismatch_fields(check))
        check = tampered("digest", lambda d: d.__setitem__(
            "report_sha256", "f" * 64))
        case("tamper digest field", "report_sha256.recomputed" in mismatch_fields(check),
             mismatch_fields(check))
        check = tampered("status", lambda d: d.__setitem__(
            "status", "no-gc-instructions"), resign_after=True)
        case("tamper status field", "status" in mismatch_fields(check), mismatch_fields(check))
        check = tampered("profile", lambda d: d.__setitem__(
            "profile_version", "gc-restricted-1"), resign_after=True)
        case("tamper profile field", "profile_version" in mismatch_fields(check),
             mismatch_fields(check))
        check = tampered("model", lambda d: d.__setitem__(
            "cost_model", "gc-cost-v1"), resign_after=True)
        case("tamper model field", "cost_model" in mismatch_fields(check),
             mismatch_fields(check))
        check = tampered("model-sha", lambda d: d.__setitem__(
            "cost_model_sha256", "0" * 64), resign_after=True)
        case("tamper model-sha field", "cost_model_sha256" in mismatch_fields(check),
             mismatch_fields(check))
        check = tampered("site-name", lambda d: d["sites"][0].__setitem__(
            "name", "array.nope"))
        case("tamper site-name field", "sites[0].name" in mismatch_fields(check),
             mismatch_fields(check))

        # Structural refusals: unreadable reports never reach comparison.
        dropped = json.loads(json.dumps(base))
        del dropped["status"]
        write_report(work / "drop-status.json", dropped)
        rc, _, err = run(cli, "gc-check-cost-sites", str(wasm), "--report",
                         str(work / "drop-status.json"))
        case("missing field refused", rc == 2, f"exit={rc}")
        case("missing field message", "LF-E001" in err, err.strip()[:120])

        unknown = json.loads(json.dumps(base))
        unknown["schema_version"] = "gc-cost-sites-v0"
        write_report(work / "unknown-schema.json", unknown)
        rc, _, err = run(cli, "gc-check-cost-sites", str(wasm), "--report",
                         str(work / "unknown-schema.json"))
        case("unknown schema refused", rc == 2, f"exit={rc}")
        case("unknown schema message", "unsupported" in err, err.strip()[:120])

        duplicate = json.dumps(base)
        duplicate = duplicate.replace(
            '"schema_version": "gc-cost-sites-v1",',
            '"schema_version": "gc-cost-sites-v1", "schema_version": "gc-cost-sites-v1",',
            1,
        )
        (work / "duplicate.json").write_text(duplicate)
        rc, _, err = run(cli, "gc-check-cost-sites", str(wasm), "--report",
                         str(work / "duplicate.json"))
        case("duplicate key refused", rc == 2, f"exit={rc}")

        (work / "malformed.json").write_text('{"schema_version": ')
        rc, _, err = run(cli, "gc-check-cost-sites", str(wasm), "--report",
                         str(work / "malformed.json"))
        case("malformed JSON refused", rc == 2, f"exit={rc}")

    # 4. Usage and regression paths.
    rc, _, err = run(cli, "gc-check-cost-sites", "-", "--report", "-")
    case("double stdin refused", rc == 1, f"exit={rc}")
    case("double stdin message", "cannot both read standard input" in err, err.strip()[:120])
    rc, _, err = run(cli, "gc-check-cost-sites", str(PROBE), "--profile",
                     "gc-restricted-1", "--report", str(probe_report))
    case("v1 profile refused", rc == 1, f"exit={rc}")
    rc, _, err = run(cli, "gc-check-cost-sites", str(PROBE), "--report",
                     str(work / "missing-report.json"))
    case("missing report", rc == 2, f"exit={rc}")
    rc, check, out, err = json_command(cli, "gc-check-cost-sites", str(PROBE), "--json")
    case("no-report regression", rc == 0 and check is not None
         and check["status"] == "verified", f"exit={rc}")
    rc, out, err = run(cli, "gc-check-cost-sites", str(PROBE))
    case("no-report summary", rc == 0 and "verified" in out, f"exit={rc} {out[:80]}")

    print(
        f"gc-phase-c103: external wasm-tools validate {valid_modules}/"
        f"{valid_modules} modules accepted"
    )
    print(
        f"gc-phase-c103: published probe report binds to "
        f"{check['actual_sites'] if check else '?'} sites and digest {PROBE_REPORT_SHA[:12]}"
    )
    print(f"gc-phase-c103: {CASES - len(FAILURES)}/{CASES} cases passed")
    if FAILURES:
        print(f"gc-phase-c103: FAIL {len(FAILURES)} case(s)")
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
