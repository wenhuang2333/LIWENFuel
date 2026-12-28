#!/usr/bin/env python3
"""Contract test for the audit Action's optional cost baseline gate (plan §6.2).

The Action replays a published cost-baseline-v1 on the candidate CLI after a
passing audit and fails on any rule, fuel, dynamic-formula or opcode cost drift.
This test exercises the wrapper and the composite step's shell block: match,
drift, malformed input, missing arguments, the opt-in wiring and the archived
text report.

Usage: python3 script/cost_gate_action_test.py [--cli PATH]
"""
import argparse
import hashlib
import json
import os
import shutil
import subprocess
import sys
import tempfile
import textwrap
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
GATE = ROOT / ".github/actions/liwenfuel-audit/cost_gate.sh"
ACTION = ROOT / ".github/actions/liwenfuel-audit/action.yml"
BASELINE = ROOT / "tests/vectors/cost/baseline-v1.json"
CHECKS = 0


def case(label, condition, detail=""):
    global CHECKS
    if not condition:
        raise AssertionError(f"{label}: {detail}" if detail else label)
    CHECKS += 1


def gate(*argv):
    return subprocess.run(
        ["sh", str(GATE), *map(str, argv)], capture_output=True, text=True, check=False
    )


def canonical(body):
    return json.dumps(body, sort_keys=True, separators=(",", ":"), ensure_ascii=False).encode()


def mutated_baseline(target):
    document = json.loads(BASELINE.read_text(encoding="utf-8"))
    document["entries"][0]["cost"] += 1
    body = {key: value for key, value in document.items() if key != "baseline_sha256"}
    document["baseline_sha256"] = hashlib.sha256(canonical(body)).hexdigest()
    target.write_text(json.dumps(document, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    return target


def action_step_code():
    text = ACTION.read_text(encoding="utf-8").replace("\r\n", "\n")
    section = text.split("    - name: Replay cost baseline\n", 1)[1].split(
        "    - name: Upload cost baseline report\n", 1
    )[0]
    return textwrap.dedent(section.split("      run: |\n", 1)[1])


def run_action_step(runner_temp, output_path, audit_root, run_rel, baseline, cli):
    environment = dict(
        os.environ,
        RUNNER_TEMP=str(runner_temp),
        GITHUB_OUTPUT=str(output_path),
        GITHUB_ACTION_PATH=str(ACTION.parent),
        AUDIT_COST_BASELINE=str(baseline),
        AUDIT_OUT=str(audit_root),
        AUDIT_RUN_DIR=run_rel,
        AUDIT_CLI_PATH=str(cli),
    )
    return subprocess.run(
        ["bash", "-e", "-o", "pipefail", "-c", action_step_code()],
        cwd=ROOT,
        env=environment,
        capture_output=True,
        text=True,
        check=False,
    )


def output_values(path):
    return dict(
        line.split("=", 1)
        for line in path.read_text(encoding="utf-8").splitlines()
        if "=" in line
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
    if not GATE.is_file() or not ACTION.is_file():
        raise SystemExit("cost gate wrapper or Action is missing")
    if not BASELINE.is_file():
        raise SystemExit("cost baseline is missing")
    raw = GATE.read_bytes()
    case("cost gate wrapper is LF text", b"\r" not in raw)
    case(
        "cost gate wrapper parses",
        subprocess.run(["sh", "-n", str(GATE)], capture_output=True, check=False).returncode == 0,
    )

    with tempfile.TemporaryDirectory(prefix="liwenfuel-cost-action-") as directory:
        work = Path(directory)
        out = work / "cost gate out"  # a path with a space exercises quoting

        result = gate("--baseline", BASELINE, "--out-dir", out, "--cli", cli)
        case("matching baseline is admitted", result.returncode == 0, result.stderr + result.stdout)
        report_path = out / "cost-baseline.txt"
        case("matching report is archived", report_path.is_file())
        report = report_path.read_text(encoding="utf-8")
        case(
            "matching report records the full replay",
            "658/658 checks passed" in report and "209 entries" in report,
            report[-200:],
        )
        case("matching wrapper prints the replay", "checks passed" in result.stdout)

        drifted = mutated_baseline(work / "baseline-drift.json")
        result = gate("--baseline", drifted, "--out-dir", work / "drift out", "--cli", cli)
        case("drifted baseline is rejected", result.returncode == 1, result.stderr)
        drift = (work / "drift out/cost-baseline.txt").read_text(encoding="utf-8")
        case("drift report says DRIFT", "DRIFT" in drift, drift[-300:])
        case(
            "drift report counts one changed entry",
            "missing 0, extra 0, changed 1" in drift,
            drift,
        )
        case(
            "drift report names the changed opcode field",
            "cost:" in drift and "->" in drift,
            drift,
        )

        malformed = work / "baseline-malformed.json"
        malformed.write_text("{not json\n", encoding="utf-8")
        result = gate("--baseline", malformed, "--out-dir", work / "malformed", "--cli", cli)
        case("malformed baseline is rejected", result.returncode == 1, result.stderr)
        case(
            "malformed baseline names the read failure",
            "FAIL cannot read baseline" in result.stdout + result.stderr,
        )

        result = gate("--baseline", work / "absent.json", "--out-dir", work / "absent", "--cli", cli)
        case("missing baseline is rejected", result.returncode == 2, result.stderr)
        case("missing baseline names the path", "baseline not found" in result.stderr)

        fake_cli = work / "fake-liwenfuel"
        fake_cli.write_text("#!/bin/sh\nexit 1\n", encoding="utf-8")
        fake_cli.chmod(0o755)
        result = gate("--baseline", BASELINE, "--out-dir", work / "no cli", "--cli", fake_cli)
        case("unusable CLI is rejected", result.returncode == 2, result.stderr)

        result = gate("--cli", cli)
        case("missing arguments show usage", result.returncode == 2 and "usage" in result.stderr)

        # Run the composite step's actual shell block.
        audit_root = work / "audit root"
        run_rel = "runs/run-cost_gate"
        run_dir = audit_root / run_rel
        run_dir.mkdir(parents=True)
        runner = work / "runner"
        match_output = work / "github-output-cost-match.txt"
        result = run_action_step(runner, match_output, audit_root, run_rel, BASELINE, cli)
        case("composite cost step matches", result.returncode == 0, result.stderr + result.stdout)
        values = output_values(match_output)
        case(
            "composite step reports the replay path",
            Path(values.get("report", "")).resolve()
            == (run_dir / "cost-baseline.txt").resolve(),
            str(values),
        )
        case("composite step reports a match", values.get("decision") == "match")
        case(
            "composite step archives the matching report",
            "checks passed" in (run_dir / "cost-baseline.txt").read_text(encoding="utf-8"),
        )

        reject_output = work / "github-output-cost-reject.txt"
        result = run_action_step(runner, reject_output, audit_root, run_rel, drifted, cli)
        case("composite cost step rejects drift", result.returncode == 1, result.stderr)
        values = output_values(reject_output)
        case("composite step reports rejection", values.get("decision") == "rejected")
        case(
            "composite step archives the drifted report",
            "DRIFT" in (run_dir / "cost-baseline.txt").read_text(encoding="utf-8"),
        )

        empty_output = work / "github-output-cost-empty.txt"
        result = run_action_step(runner, empty_output, audit_root, run_rel, "", cli)
        case("composite step requires the baseline input", result.returncode == 2, result.stderr)
        case(
            "composite step names the missing baseline",
            "cost-baseline is required" in result.stderr,
        )

    action = ACTION.read_text(encoding="utf-8")
    for token in (
        "cost-baseline:", "cost-decision:", "Replay cost baseline", "cost_gate.sh",
        "Upload cost baseline report", "liwenfuel-cost-",
    ):
        case(f"Action declares {token}", token in action)
    version_upload = action.index("Upload version replay report")
    cost_step = action.index("Replay cost baseline")
    cost_upload = action.index("Upload cost baseline report")
    case(
        "cost gate runs after the version upload and before its own upload",
        version_upload < cost_step < cost_upload,
    )
    case(
        "cost gate is opt-in through cost-baseline",
        "inputs.cost-baseline != ''" in action,
    )
    case(
        "cost gate uses the run-owned report directory",
        'OUT_DIR="$OUT_ROOT/$AUDIT_RUN_DIR"' in action,
    )

    print(f"cost-gate-action: {CHECKS} checks passed")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
