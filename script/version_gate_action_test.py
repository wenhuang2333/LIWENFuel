#!/usr/bin/env python3
"""Contract test for the audit Action's optional version replay gate (plan §6.2).

The Action replays a published version-vector-pack-v1 on the candidate CLI
against a version-replay-record-v1 baseline after a passing audit. This test
exercises the wrapper and the composite step's shell block: agree, divergence,
missing inputs, a missing CLI, the opt-in wiring and the archived report.

Usage: python3 script/version_gate_action_test.py [--cli PATH]
"""
import argparse
import json
import os
import shutil
import subprocess
import sys
import tempfile
import textwrap
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
GATE = ROOT / ".github/actions/liwenfuel-audit/version_gate.sh"
ACTION = ROOT / ".github/actions/liwenfuel-audit/action.yml"
BASELINE = ROOT / "tests/vectors/version/baseline-0.2.0.json"
PACK = ROOT / "tests/vectors/version/vector-pack-v1.json"
SCHEMA = ROOT / "contracts/schemas/version-replay-comparison.schema.json"
CATEGORIES = (
    "input-domain",
    "rule",
    "observation-capability",
    "specification-ambiguity",
)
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


def mutated_baseline(target):
    document = json.loads(BASELINE.read_text(encoding="utf-8"))
    for item in document["cases"]:
        if item["id"] == "add" and item.get("run", {}).get("report"):
            item["run"]["report"]["result"] = "4"
            break
    target.write_text(json.dumps(document, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    return target


def action_step_code():
    text = ACTION.read_text(encoding="utf-8").replace("\r\n", "\n")
    section = text.split("    - name: Replay version vectors\n", 1)[1].split(
        "    - name: Upload version replay report\n", 1
    )[0]
    return textwrap.dedent(section.split("      run: |\n", 1)[1])


def run_action_step(runner_temp, output_path, audit_root, run_rel, baseline, pack, cli):
    environment = dict(
        os.environ,
        RUNNER_TEMP=str(runner_temp),
        GITHUB_OUTPUT=str(output_path),
        GITHUB_ACTION_PATH=str(ACTION.parent),
        AUDIT_VERSION_BASELINE=str(baseline),
        AUDIT_VERSION_VECTOR_PACK=str(pack),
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


def validate(document, label):
    try:
        from jsonschema import Draft202012Validator
    except ImportError:
        return
    schema = json.loads(SCHEMA.read_text(encoding="utf-8"))
    Draft202012Validator.check_schema(schema)
    errors = list(Draft202012Validator(schema).iter_errors(document))
    case(f"{label} matches its schema", not errors, str(errors[:1]))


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
        raise SystemExit("version gate wrapper or Action is missing")
    if not BASELINE.is_file() or not PACK.is_file():
        raise SystemExit("version replay baseline or vector pack is missing")
    if shutil.which("node") is None:
        raise SystemExit("node is required for V8 replay observations")
    raw = GATE.read_bytes()
    case("version gate wrapper is LF text", b"\r" not in raw)
    case(
        "version gate wrapper parses",
        subprocess.run(["sh", "-n", str(GATE)], capture_output=True, check=False).returncode == 0,
    )

    with tempfile.TemporaryDirectory(prefix="liwenfuel-version-action-") as directory:
        work = Path(directory)
        out = work / "version gate out"  # a path with a space exercises quoting

        result = gate("--baseline", BASELINE, "--pack", PACK, "--out-dir", out, "--cli", cli)
        case("agreeing baseline is admitted", result.returncode == 0, result.stderr + result.stdout)
        report_path = out / "version-replay.json"
        case("agreeing report is archived", report_path.is_file())
        report = json.loads(report_path.read_text(encoding="utf-8"))
        validate(report, "agreeing report")
        case(
            "agreeing summary has no divergence",
            report["summary"]["diverging"] == 0 and report["summary"]["agreeing"] == 7,
            str(report.get("summary")),
        )
        case(
            "agreeing wrapper prints the summary",
            "7 agree, 0 diverge" in result.stdout + result.stderr,
        )

        drifted = mutated_baseline(work / "baseline-drift.json")
        result = gate("--baseline", drifted, "--pack", PACK, "--out-dir", work / "drift out", "--cli", cli)
        case("drifted baseline is rejected", result.returncode == 1, result.stderr)
        drift = json.loads((work / "drift out/version-replay.json").read_text(encoding="utf-8"))
        validate(drift, "drift report")
        case(
            "drift summary names one divergence",
            drift["summary"]["diverging"] == 1 and drift["summary"]["agreeing"] == 6,
            str(drift.get("summary")),
        )
        case("drift is classified", drift["divergences"][0]["category"] in CATEGORIES)
        case(
            "drift names the vector and field",
            drift["divergences"][0]["case"] == "add"
            and drift["divergences"][0]["field"] == "result",
            str(drift["divergences"][0]),
        )
        case(
            "drift output is not the agreeing summary",
            "0 diverge" not in result.stdout + result.stderr,
        )

        result = gate("--baseline", work / "absent.json", "--pack", PACK, "--out-dir", work / "absent", "--cli", cli)
        case("missing baseline is rejected", result.returncode == 2, result.stderr)
        case("missing baseline names the path", "baseline not found" in result.stderr)

        result = gate("--baseline", BASELINE, "--pack", work / "absent-pack.json", "--out-dir", work / "no pack", "--cli", cli)
        case("missing pack is rejected", result.returncode == 2, result.stderr)
        case("missing pack names the path", "vector pack not found" in result.stderr)

        fake_cli = work / "fake-liwenfuel"
        fake_cli.write_text("#!/bin/sh\nexit 1\n", encoding="utf-8")
        fake_cli.chmod(0o755)
        result = gate("--baseline", BASELINE, "--pack", PACK, "--out-dir", work / "no cli", "--cli", fake_cli)
        case("unusable CLI is rejected", result.returncode == 2, result.stderr)

        result = gate("--cli", cli)
        case("missing arguments show usage", result.returncode == 2 and "usage" in result.stderr)

        # Run the composite step's actual shell block.
        audit_root = work / "audit root"
        run_rel = "runs/run-version_gate"
        run_dir = audit_root / run_rel
        run_dir.mkdir(parents=True)
        runner = work / "runner"
        agree_output = work / "github-output-version-agree.txt"
        result = run_action_step(runner, agree_output, audit_root, run_rel, BASELINE, PACK, cli)
        case("composite version step agrees", result.returncode == 0, result.stderr + result.stdout)
        values = output_values(agree_output)
        case(
            "composite step reports the comparison path",
            Path(values.get("report", "")).resolve()
            == (run_dir / "version-replay.json").resolve(),
            str(values),
        )
        case("composite step reports agreement", values.get("decision") == "agree")
        case(
            "composite step archives the agreeing report",
            json.loads((run_dir / "version-replay.json").read_text(encoding="utf-8"))["summary"]["diverging"] == 0,
        )

        reject_output = work / "github-output-version-reject.txt"
        result = run_action_step(runner, reject_output, audit_root, run_rel, drifted, PACK, cli)
        case("composite version step rejects drift", result.returncode == 1, result.stderr)
        values = output_values(reject_output)
        case("composite step reports rejection", values.get("decision") == "rejected")
        case(
            "composite step archives the diverging report",
            json.loads((run_dir / "version-replay.json").read_text(encoding="utf-8"))["summary"]["diverging"] == 1,
        )

        pair_output = work / "github-output-version-pair.txt"
        result = run_action_step(runner, pair_output, audit_root, run_rel, BASELINE, "", cli)
        case("composite step requires both inputs", result.returncode == 2, result.stderr)
        case(
            "composite step names the missing pair",
            "must be provided together" in result.stderr,
        )

    action = ACTION.read_text(encoding="utf-8")
    for token in (
        "version-baseline:", "version-vector-pack:", "version-decision:",
        "Replay version vectors", "version_gate.sh", "Upload version replay report",
        "liwenfuel-version-",
    ):
        case(f"Action declares {token}", token in action)
    audit_upload = action.index("Upload audit reports")
    version_step = action.index("Replay version vectors")
    version_upload = action.index("Upload version replay report")
    case(
        "version gate runs after the audit upload and before its own upload",
        audit_upload < version_step < version_upload,
    )
    case(
        "version gate is opt-in through both replay inputs",
        "inputs.version-baseline != ''" in action
        and "inputs.version-vector-pack != ''" in action,
    )
    case(
        "version gate uses the run-owned report directory",
        'OUT_DIR="$OUT_ROOT/$AUDIT_RUN_DIR"' in action,
    )

    print(f"version-gate-action: {CHECKS} checks passed")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
