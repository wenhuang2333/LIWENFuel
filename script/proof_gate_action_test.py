#!/usr/bin/env python3
"""Contract test for the audit Action's optional proof gate (long-term plan §6.2).

The Action keeps its budget audit unchanged and runs proof_gate.sh after a
passing audit when proof and proof-policy inputs are supplied. This test
exercises the wrapper directly with the local CLI: coverage and bound
admission, the audit-summary metered module binding, policy drift, a tampered
proof, missing inputs, a CLI without proof-gate, and the Action wiring.

Usage: python3 script/proof_gate_action_test.py [--cli PATH]
"""
import argparse
import copy
import hashlib
import json
import os
import subprocess
import sys
import tempfile
import textwrap
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
SCRIPT = ROOT / ".github/actions/liwenfuel-audit/proof_gate.sh"
ACTION = ROOT / ".github/actions/liwenfuel-audit/action.yml"
sys.path.insert(0, str(ROOT / "script"))
import proof_gate_test as fixtures  # noqa: E402

CHECKS = 0


def case(label, condition, detail=""):
    global CHECKS
    if not condition:
        raise AssertionError(f"{label}: {detail}" if detail else label)
    CHECKS += 1


def run(cli, *argv):
    return subprocess.run(
        [str(cli), *map(str, argv)], capture_output=True, text=True, check=False
    )


def gate(*argv):
    return subprocess.run(
        ["sh", str(SCRIPT), *map(str, argv)], capture_output=True, text=True, check=False
    )


def write_json(path, value):
    path.write_text(json.dumps(value, indent=2) + "\n", encoding="utf-8")
    return path


def proof_checks(report, expected):
    return [check["id"] for check in report["checks"]] == ["PG-401", "PG-402", "PG-403"] and all(
        check["status"] == "pass" for check in expected
    )


def action_step_code():
    text = ACTION.read_text(encoding="utf-8").replace("\r\n", "\n")
    section = text.split("    - name: Enforce proof gate\n", 1)[1].split(
        "    - name: Upload proof gate report\n", 1
    )[0]
    return textwrap.dedent(section.split("      run: |\n", 1)[1])


def run_action_step(
    runner_temp, output_path, audit_root, run_rel, module, proof, policy, cli,
    required_rule="", required_profile="", required_proof_format="",
    required_verification_level="",
):
    environment = dict(
        os.environ,
        RUNNER_TEMP=str(runner_temp),
        GITHUB_OUTPUT=str(output_path),
        GITHUB_ACTION_PATH=str(ACTION.parent),
        AUDIT_PROOF=str(proof),
        AUDIT_PROOF_POLICY=str(policy),
        AUDIT_REQUIRED_RULE=required_rule,
        AUDIT_REQUIRED_PROFILE=required_profile,
        AUDIT_REQUIRED_PROOF_FORMAT=required_proof_format,
        AUDIT_REQUIRED_VERIFICATION_LEVEL=required_verification_level,
        AUDIT_OUT=str(audit_root),
        AUDIT_MODULE=str(module),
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
    if not SCRIPT.is_file():
        raise SystemExit(f"proof gate script not found: {SCRIPT}")

    with tempfile.TemporaryDirectory(prefix="liwenfuel-proof-action-") as directory:
        work = Path(directory)
        out = work / "proof gate out"  # a path with a space exercises quoting

        original = work / "add.wasm"
        original.write_bytes(fixtures.add_module())
        metered = work / "add.metered.wasm"
        result = run(cli, "instrument", original, "-o", metered)
        case("coverage fixture instruments", result.returncode == 0, result.stderr)
        proof_path = work / "coverage.json"
        result = run(cli, "prove", original, metered, "-o", proof_path)
        case("coverage proof is emitted", result.returncode == 0 and proof_path.is_file(), result.stderr)
        coverage = json.loads(proof_path.read_text(encoding="utf-8"))
        policy_path = write_json(
            work / "policy-coverage.json",
            fixtures.policy("coverage", "coverage-v1", coverage["artifact"]),
        )

        result = gate(
            "--policy", policy_path,
            "--proof", proof_path,
            "--module", original,
            "--metered", metered,
            "--out-dir", out,
            "--cli", cli,
        )
        case("coverage proof is admitted", result.returncode == 0, result.stderr + result.stdout)
        report_path = out / "proof-gate.json"
        case("coverage report is archived", report_path.is_file())
        report = json.loads(report_path.read_text(encoding="utf-8"))
        case("coverage decision is admitted", report["decision"] == "admitted")
        case("coverage check result is verified", report["check_result"] == "verified")
        case("coverage format is echoed", report["format"] == "coverage-v1")
        case(
            "coverage policy digest binds the policy bytes",
            report["policy_sha256"] == hashlib.sha256(policy_path.read_bytes()).hexdigest(),
        )
        case(
            "coverage proof digest binds the proof declaration",
            report["proof_sha256"] == coverage["proof_sha256"],
        )
        case(
            "coverage gate checks all pass",
            proof_checks(report, report["checks"]),
            str(report["checks"]),
        )
        case("coverage report has no mismatches", report["mismatches"] == [])
        case(
            "coverage artifact matches the policy",
            all(
                report["artifact"][key] == value
                for key, value in json.loads(policy_path.read_text(encoding="utf-8"))[
                    "required_identities"
                ].items()
            ),
        )
        case("wrapper prints the admitted decision", "proof-gate: admitted (coverage-v1)" in result.stdout)
        case("coverage independent checks are echoed", len(report["proof_checks"]) == 6)

        # The audit summary is the Action's path to the metered module.
        audit_root = work / "audit root"
        run_rel = "runs/run-proof_gate"
        run_dir = audit_root / run_rel
        run_dir.mkdir(parents=True)
        (run_dir / "module.metered.wasm").write_bytes(metered.read_bytes())
        summary = {
            "schema_version": "audit-v1",
            "decision": "pass",
            "run_dir": run_rel,
            "artifacts": {"metered_module": f"{run_rel}/module.metered.wasm"},
        }
        summary_path = write_json(audit_root / "audit-summary.json", summary)
        result = gate(
            "--policy", policy_path,
            "--proof", proof_path,
            "--module", original,
            "--audit-summary", summary_path,
            "--out-dir", run_dir,
            "--cli", cli,
        )
        case("audit summary supplies the metered module", result.returncode == 0, result.stderr + result.stdout)
        case(
            "audit summary report lands in the run directory",
            (run_dir / "proof-gate.json").is_file(),
        )
        failed_summary = dict(summary, decision="fail")
        failed_path = write_json(audit_root / "audit-summary-fail.json", failed_summary)
        result = gate(
            "--policy", policy_path,
            "--proof", proof_path,
            "--module", original,
            "--audit-summary", failed_path,
            "--out-dir", work / "failed audit out",
            "--cli", cli,
        )
        case("a failing audit summary is rejected", result.returncode == 2, result.stderr)
        case(
            "failing audit summary names the reason",
            "not a passing audit-v1 report" in result.stderr,
        )

        link_summary = audit_root / "audit-summary-link.json"
        link_summary.symlink_to(audit_root / "audit-summary.json")
        result = gate(
            "--policy", policy_path,
            "--proof", proof_path,
            "--module", original,
            "--audit-summary", link_summary,
            "--out-dir", work / "symlinked audit out",
            "--cli", cli,
        )
        case("symlinked audit summary is rejected", result.returncode == 2, result.stderr)
        case(
            "symlink rejection names the regular-file rule",
            "audit summary must be a regular file" in result.stderr,
        )

        # Explicit CI requirements are checked against the admitted report
        # after the policy's own identity comparison has passed.
        rule_id = coverage["artifact"]["rule_id"]
        rule_digest = coverage["artifact"]["rule_sha256"]
        profile_id = coverage["artifact"]["support_profile"]
        result = gate(
            "--policy", policy_path,
            "--proof", proof_path,
            "--module", original,
            "--metered", metered,
            "--out-dir", work / "required match",
            "--cli", cli,
            "--require-rule", rule_id,
            "--require-profile", profile_id,
            "--require-proof-format", "coverage-v1",
        )
        case(
            "explicit requirements admit a matching proof",
            result.returncode == 0,
            result.stderr + result.stdout,
        )
        case(
            "explicit requirements keep the admitted message",
            "proof-gate: admitted (coverage-v1)" in result.stdout,
        )
        result = gate(
            "--policy", policy_path,
            "--proof", proof_path,
            "--module", original,
            "--metered", metered,
            "--out-dir", work / "required digest match",
            "--cli", cli,
            "--require-rule", f"{rule_id}:{rule_digest}",
        )
        case(
            "rule id and digest requirement admit",
            result.returncode == 0,
            result.stderr + result.stdout,
        )
        mismatched_rule = rule_id[:-1] + ("0" if rule_id[-1] != "0" else "1")
        result = gate(
            "--policy", policy_path,
            "--proof", proof_path,
            "--module", original,
            "--metered", metered,
            "--out-dir", work / "required rule mismatch",
            "--cli", cli,
            "--require-rule", mismatched_rule,
        )
        case("a mismatched required rule is rejected", result.returncode == 2, result.stderr)
        case(
            "required rule mismatch names both ids",
            f"required rule_id {mismatched_rule} does not match" in result.stderr,
            result.stderr,
        )
        wrong_digest = "1" * 64 if rule_digest != "1" * 64 else "2" * 64
        result = gate(
            "--policy", policy_path,
            "--proof", proof_path,
            "--module", original,
            "--metered", metered,
            "--out-dir", work / "required digest mismatch",
            "--cli", cli,
            "--require-rule", f"{rule_id}:{wrong_digest}",
        )
        case("a mismatched required rule digest is rejected", result.returncode == 2, result.stderr)
        case(
            "required rule digest mismatch is named",
            "required rule_sha256" in result.stderr,
            result.stderr,
        )
        result = gate(
            "--policy", policy_path,
            "--proof", proof_path,
            "--module", original,
            "--metered", metered,
            "--out-dir", work / "required rule malformed",
            "--cli", cli,
            "--require-rule", "rule-29",
        )
        case("a malformed required rule is rejected", result.returncode == 2, result.stderr)
        case(
            "malformed required rule states the accepted forms",
            "required rule must be" in result.stderr,
            result.stderr,
        )
        wrong_profile = "core-mvp.0" if profile_id != "core-mvp.0" else "core-mvp.1"
        result = gate(
            "--policy", policy_path,
            "--proof", proof_path,
            "--module", original,
            "--metered", metered,
            "--out-dir", work / "required profile mismatch",
            "--cli", cli,
            "--require-profile", wrong_profile,
        )
        case("a mismatched required profile is rejected", result.returncode == 2, result.stderr)
        case(
            "required profile mismatch is named",
            f"required support_profile {wrong_profile} does not match" in result.stderr,
            result.stderr,
        )
        result = gate(
            "--policy", policy_path,
            "--proof", proof_path,
            "--module", original,
            "--metered", metered,
            "--out-dir", work / "required format mismatch",
            "--cli", cli,
            "--require-proof-format", "bound-v1",
        )
        case("a mismatched required proof format is rejected", result.returncode == 2, result.stderr)
        case(
            "required format mismatch is named",
            "required proof format bound-v1 does not match" in result.stderr,
            result.stderr,
        )
        result = gate(
            "--policy", policy_path,
            "--proof", proof_path,
            "--module", original,
            "--metered", metered,
            "--out-dir", work / "required level match",
            "--cli", cli,
            "--require-verification-level", "original-bound",
        )
        case(
            "a coverage proof meets the original-bound requirement",
            result.returncode == 0,
            result.stderr + result.stdout,
        )
        result = gate(
            "--policy", policy_path,
            "--proof", proof_path,
            "--module", original,
            "--metered", metered,
            "--out-dir", work / "required level mismatch",
            "--cli", cli,
            "--require-verification-level", "conditional-bound",
        )
        case(
            "a coverage proof fails a conditional-bound requirement",
            result.returncode == 2,
            result.stderr,
        )
        case(
            "required level mismatch names both levels",
            "required verification level conditional-bound does not match "
            "admitted verification level original-bound" in result.stderr,
            result.stderr,
        )
        result = gate(
            "--policy", policy_path,
            "--proof", proof_path,
            "--module", original,
            "--metered", metered,
            "--out-dir", work / "required level malformed",
            "--cli", cli,
            "--require-verification-level", "structural",
        )
        case("a non-admission verification level is rejected", result.returncode == 2, result.stderr)
        case(
            "non-admission level states the accepted values",
            "required verification level must be" in result.stderr,
            result.stderr,
        )
        result = gate(
            "--policy", policy_path,
            "--proof", proof_path,
            "--module", original,
            "--metered", metered,
            "--out-dir", work / "required empty",
            "--cli", cli,
            "--require-profile", "",
        )
        case("an empty required profile is rejected", result.returncode == 2, result.stderr)
        case(
            "empty requirement is named",
            "empty value for --require-profile" in result.stderr,
            result.stderr,
        )

        wrong = copy.deepcopy(json.loads(policy_path.read_text(encoding="utf-8")))
        wrong["required_identities"]["rule_sha256"] = "0" * 64
        wrong_path = write_json(work / "policy-wrong-rule.json", wrong)

        # Run the composite step's actual shell block against the same audit run.
        runner = work / "runner"
        admitted_output = work / "github-output-admitted.txt"
        if admitted_output.exists():
            admitted_output.unlink()
        result = run_action_step(
            runner, admitted_output, audit_root, run_rel, original, proof_path,
            policy_path, cli,
        )
        case("composite proof step admits", result.returncode == 0, result.stderr + result.stdout)
        step_values = dict(
            line.split("=", 1)
            for line in admitted_output.read_text(encoding="utf-8").splitlines()
        )
        case(
            "composite step reports the gate report path",
            Path(step_values.get("report", "")).resolve()
            == (run_dir / "proof-gate.json").resolve(),
            str(step_values),
        )
        case("composite step reports admitted", step_values.get("decision") == "admitted")
        case("composite step archives the report", (run_dir / "proof-gate.json").is_file())

        required_output = work / "github-output-required.txt"
        if required_output.exists():
            required_output.unlink()
        result = run_action_step(
            runner, required_output, audit_root, run_rel, original, proof_path,
            policy_path, cli,
            required_rule=f"{rule_id}:{rule_digest}",
            required_profile=profile_id,
            required_proof_format="coverage-v1",
            required_verification_level="original-bound",
        )
        case(
            "composite step admits matching explicit requirements",
            result.returncode == 0,
            result.stderr + result.stdout,
        )
        required_values = dict(
            line.split("=", 1)
            for line in required_output.read_text(encoding="utf-8").splitlines()
        )
        case(
            "composite step reports admitted with explicit requirements",
            required_values.get("decision") == "admitted",
            str(required_values),
        )
        rejected_required_output = work / "github-output-required-rejected.txt"
        if rejected_required_output.exists():
            rejected_required_output.unlink()
        result = run_action_step(
            runner, rejected_required_output, audit_root, run_rel, original, proof_path,
            policy_path, cli,
            required_profile=wrong_profile,
        )
        case(
            "composite step rejects a mismatched required profile",
            result.returncode == 2,
            result.stderr,
        )
        rejected_required_values = dict(
            line.split("=", 1)
            for line in rejected_required_output.read_text(encoding="utf-8").splitlines()
        )
        case(
            "composite step reports rejected for a requirement mismatch",
            rejected_required_values.get("decision") == "rejected",
            str(rejected_required_values),
        )
        rejected_level_output = work / "github-output-required-level.txt"
        if rejected_level_output.exists():
            rejected_level_output.unlink()
        result = run_action_step(
            runner, rejected_level_output, audit_root, run_rel, original, proof_path,
            policy_path, cli,
            required_verification_level="conditional-bound",
        )
        case(
            "composite step rejects a mismatched required level",
            result.returncode == 2,
            result.stderr,
        )
        rejected_level_values = dict(
            line.split("=", 1)
            for line in rejected_level_output.read_text(encoding="utf-8").splitlines()
        )
        case(
            "composite step reports rejected for a level mismatch",
            rejected_level_values.get("decision") == "rejected",
            str(rejected_level_values),
        )
        orphan_output = work / "github-output-required-orphan.txt"
        if orphan_output.exists():
            orphan_output.unlink()
        result = run_action_step(
            runner, orphan_output, audit_root, run_rel, original, "", "", cli,
            required_profile=profile_id,
        )
        case(
            "composite step rejects explicit requirements without proof inputs",
            result.returncode == 2,
            result.stderr,
        )
        case(
            "orphan requirements name the missing proof inputs",
            "need proof and proof-policy" in result.stderr,
            result.stderr,
        )

        rejected_output = work / "github-output-rejected.txt"
        if rejected_output.exists():
            rejected_output.unlink()
        result = run_action_step(
            runner, rejected_output, audit_root, run_rel, original, proof_path,
            wrong_path, cli,
        )
        case("composite proof step rejects policy drift", result.returncode == 3, result.stderr)
        rejected_values = dict(
            line.split("=", 1)
            for line in rejected_output.read_text(encoding="utf-8").splitlines()
        )
        case("composite step reports rejected", rejected_values.get("decision") == "rejected")
        case(
            "composite step archives the rejection report",
            json.loads((run_dir / "proof-gate.json").read_text(encoding="utf-8"))["decision"] == "rejected",
        )

        paired_output = work / "github-output-paired.txt"
        if paired_output.exists():
            paired_output.unlink()
        result = run_action_step(
            runner, paired_output, audit_root, run_rel, original, proof_path, "", cli,
        )
        case("composite step requires both proof inputs", result.returncode == 2, result.stderr)
        case(
            "composite step names the input pairing",
            "proof and proof-policy must be provided together" in result.stderr,
        )

        # Policy drift and a tampered proof must not admit.
        result = gate(
            "--policy", wrong_path,
            "--proof", proof_path,
            "--module", original,
            "--metered", metered,
            "--out-dir", work / "rejected rule",
            "--cli", cli,
        )
        case("rule identity drift is rejected", result.returncode == 3, result.stderr)
        rejected = json.loads((work / "rejected rule" / "proof-gate.json").read_text(encoding="utf-8"))
        case("rule drift report is rejected", rejected["decision"] == "rejected")
        case("rule drift report names PG-403", any(
            check["id"] == "PG-403" and check["status"] == "fail"
            for check in rejected["checks"]
        ))
        case("rejected output does not claim admission", "admitted" not in result.stdout)

        tampered = copy.deepcopy(coverage)
        tampered["proof_sha256"] = "0" * 64
        tampered_path = write_json(work / "tampered.json", tampered)
        result = gate(
            "--policy", policy_path,
            "--proof", tampered_path,
            "--module", original,
            "--metered", metered,
            "--out-dir", work / "rejected proof",
            "--cli", cli,
        )
        case("tampered proof is rejected", result.returncode == 3, result.stderr)
        tampered_report = json.loads(
            (work / "rejected proof" / "proof-gate.json").read_text(encoding="utf-8")
        )
        case("tampered proof report is rejected", tampered_report["decision"] == "rejected")
        case("tampered output does not claim admission", "admitted" not in result.stdout)

        # Bound proofs do not need the metered module.
        bound_original = work / "countdown.wasm"
        bound_original.write_bytes(fixtures.countdown_module())
        bound_proof = work / "bound.json"
        result = run(
            cli, "prove-bound", bound_original, "--export", "run", "--param", "0:0:100",
            "-o", bound_proof,
        )
        case("bound proof is emitted", result.returncode == 0 and bound_proof.is_file(), result.stderr)
        bound = json.loads(bound_proof.read_text(encoding="utf-8"))
        bound_policy = write_json(
            work / "policy-bound.json",
            fixtures.policy("bound", "bound-v1", bound["artifact"]),
        )
        result = gate(
            "--policy", bound_policy,
            "--proof", bound_proof,
            "--module", bound_original,
            "--out-dir", work / "bound out",
            "--cli", cli,
        )
        case("bound proof is admitted without a metered module", result.returncode == 0, result.stderr)
        bound_report = json.loads((work / "bound out" / "proof-gate.json").read_text(encoding="utf-8"))
        case("bound decision is admitted", bound_report["decision"] == "admitted")
        case(
            "bound independent checks are echoed",
            bound_report["proof_checks"] == ["PB-201", "PB-202", "PB-203", "PB-204", "PB-205", "PB-206"],
        )
        case(
            "bound artifact leaves coverage-only fields null",
            all(bound_report["artifact"][key] is None for key in ("enforcement", "policy", "emit")),
        )
        result = gate(
            "--policy", bound_policy,
            "--proof", bound_proof,
            "--module", bound_original,
            "--out-dir", work / "bound required",
            "--cli", cli,
            "--require-rule", bound["artifact"]["rule_id"],
            "--require-profile", bound["artifact"]["support_profile"],
            "--require-proof-format", "bound-v1",
        )
        case(
            "explicit requirements admit a bound proof",
            result.returncode == 0,
            result.stderr + result.stdout,
        )
        result = gate(
            "--policy", bound_policy,
            "--proof", bound_proof,
            "--module", bound_original,
            "--out-dir", work / "bound required format mismatch",
            "--cli", cli,
            "--require-proof-format", "coverage-v1",
        )
        case(
            "a bound proof rejects the coverage requirement",
            result.returncode == 2,
            result.stderr,
        )
        bound_level = bound["claim"]["verification_level"]
        other_level = (
            "unconditional-bound"
            if bound_level == "conditional-bound"
            else "conditional-bound"
        )
        result = gate(
            "--policy", bound_policy,
            "--proof", bound_proof,
            "--module", bound_original,
            "--out-dir", work / "bound required level",
            "--cli", cli,
            "--require-verification-level", bound_level,
        )
        case(
            "a bound proof meets its own verification level",
            result.returncode == 0,
            result.stderr + result.stdout,
        )
        result = gate(
            "--policy", bound_policy,
            "--proof", bound_proof,
            "--module", bound_original,
            "--out-dir", work / "bound required level mismatch",
            "--cli", cli,
            "--require-verification-level", other_level,
        )
        case(
            "a bound proof fails a different verification level",
            result.returncode == 2,
            result.stderr,
        )

        # Argument and file errors fail closed before the gate runs.
        result = gate(
            "--policy", policy_path,
            "--module", original,
            "--metered", metered,
            "--out-dir", work / "missing proof",
            "--cli", cli,
        )
        case("missing proof argument is rejected", result.returncode == 2, result.stderr)
        case("missing proof reports usage", "missing --proof" in result.stderr)
        result = gate(
            "--policy", work / "absent-policy.json",
            "--proof", proof_path,
            "--module", original,
            "--metered", metered,
            "--out-dir", work / "missing policy",
            "--cli", cli,
        )
        case("missing policy file is rejected", result.returncode == 2, result.stderr)
        case("missing policy names the path", "policy file not found" in result.stderr)
        result = gate(
            "--policy", policy_path,
            "--proof", proof_path,
            "--module", original,
            "--metered", metered,
            "--audit-summary", summary_path,
            "--out-dir", work / "both sources",
            "--cli", cli,
        )
        case("metered and audit summary are mutually exclusive", result.returncode == 2, result.stderr)

        fake_cli = work / "fake-liwenfuel"
        fake_cli.write_text(
            "#!/bin/sh\n"
            "if [ \"${1:-}\" = \"--help\" ]; then echo \"usage: fake\"; exit 0; fi\n"
            "echo \"unknown command\" >&2\nexit 1\n",
            encoding="utf-8",
        )
        fake_cli.chmod(0o755)
        result = gate(
            "--policy", policy_path,
            "--proof", proof_path,
            "--module", original,
            "--metered", metered,
            "--out-dir", work / "no command",
            "--cli", fake_cli,
        )
        case("a CLI without proof-gate is rejected", result.returncode == 1, result.stderr)
        case(
            "missing proof-gate names the candidate CLI requirement",
            "does not provide proof-gate" in result.stderr,
        )

    action = ACTION.read_text(encoding="utf-8")
    for token in (
        "proof-policy:", "proof-decision:", "Enforce proof gate",
        "proof_gate.sh", "Upload proof gate report",
        "required-rule:", "required-profile:", "required-proof-format:",
        "required-verification-level:",
        "AUDIT_REQUIRED_RULE: ${{ inputs.required-rule }}",
        "AUDIT_REQUIRED_PROFILE: ${{ inputs.required-profile }}",
        "AUDIT_REQUIRED_PROOF_FORMAT: ${{ inputs.required-proof-format }}",
        "AUDIT_REQUIRED_VERIFICATION_LEVEL: ${{ inputs.required-verification-level }}",
        '--require-rule "$AUDIT_REQUIRED_RULE"',
        '--require-profile "$AUDIT_REQUIRED_PROFILE"',
        '--require-proof-format "$AUDIT_REQUIRED_PROOF_FORMAT"',
        '--require-verification-level "$AUDIT_REQUIRED_VERIFICATION_LEVEL"',
    ):
        case(f"Action declares {token}", token in action)
    case(
        "the proof step also runs for explicit requirements",
        "inputs.required-rule != '' || inputs.required-profile != '' || "
        "inputs.required-proof-format != '' || inputs.required-verification-level != ''" in action,
    )
    audit_upload = action.index("Upload audit reports")
    proof_step = action.index("Enforce proof gate")
    proof_upload = action.index("Upload proof gate report")
    case(
        "proof gate runs after the audit report upload and before its own upload",
        audit_upload < proof_step < proof_upload,
    )
    case(
        "proof gate is opt-in through the proof inputs",
        "inputs.proof != '' || inputs.proof-policy != ''" in action,
    )
    case(
        "proof gate reads the audit summary",
        "--audit-summary \"$OUT_ROOT/audit-summary.json\"" in action,
    )
    case(
        "proof gate requires the candidate CLI path when the default lacks the command",
        "does not provide proof-gate" in SCRIPT.read_text(encoding="utf-8"),
    )
    script = SCRIPT.read_text(encoding="utf-8")
    for token in (
        "--require-rule", "--require-profile", "--require-proof-format",
        "--require-verification-level",
    ):
        case(f"proof_gate.sh accepts {token}", token in script)

    print(f"proof-gate-action: {CHECKS}/{CHECKS} checks passed")


if __name__ == "__main__":
    main()
