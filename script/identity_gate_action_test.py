#!/usr/bin/env python3
"""Contract test for the audit Action's optional identity gate (long-term plan §6.2).

The Action runs identity_gate.sh against a published identity-manifest-v1
vector after a passing audit. This test exercises the wrapper and the
composite step's shell block: compatible and incompatible vectors, malformed
and unsupported vectors, a missing file, a CLI without check-identity, and the
Action wiring.

Usage: python3 script/identity_gate_action_test.py [--cli PATH]
"""
import argparse
import hashlib
import json
import os
import subprocess
import sys
import tempfile
import textwrap
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
SCRIPT = ROOT / ".github/actions/liwenfuel-audit/identity_gate.sh"
ACTION = ROOT / ".github/actions/liwenfuel-audit/action.yml"
VECTOR = ROOT / "tests/vectors/identity/identity-manifest-v1.json"
sys.path.insert(0, str(ROOT / "script"))
import identity_test as fixtures  # noqa: E402

CHECKS = 0


def case(label, condition, detail=""):
    global CHECKS
    if not condition:
        raise AssertionError(f"{label}: {detail}" if detail else label)
    CHECKS += 1


def gate(*argv):
    return subprocess.run(
        ["sh", str(SCRIPT), *map(str, argv)], capture_output=True, text=True, check=False
    )


def write_json(path, value):
    path.write_text(json.dumps(value, indent=2) + "\n", encoding="utf-8")
    return path


def mutated_vector(target, mutate):
    document = json.loads(VECTOR.read_text(encoding="utf-8"))
    mutate(document)
    document["manifest_sha256"] = hashlib.sha256(
        fixtures.canonical(document).encode("utf-8")
    ).hexdigest()
    return write_json(target, document)


def action_step_code():
    text = ACTION.read_text(encoding="utf-8").replace("\r\n", "\n")
    section = text.split("    - name: Check identity compatibility\n", 1)[1].split(
        "    - name: Upload identity compatibility report\n", 1
    )[0]
    return textwrap.dedent(section.split("      run: |\n", 1)[1])


def run_action_step(runner_temp, output_path, audit_root, run_rel, vector, cli):
    environment = dict(
        os.environ,
        RUNNER_TEMP=str(runner_temp),
        GITHUB_OUTPUT=str(output_path),
        GITHUB_ACTION_PATH=str(ACTION.parent),
        AUDIT_IDENTITY_VECTOR=str(vector),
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
        raise SystemExit(f"identity gate script not found: {SCRIPT}")
    if not VECTOR.is_file():
        raise SystemExit(f"identity vector not found: {VECTOR}")

    with tempfile.TemporaryDirectory(prefix="liwenfuel-identity-action-") as directory:
        work = Path(directory)
        out = work / "identity gate out"  # a path with a space exercises quoting

        result = gate("--vector", VECTOR, "--cli", cli, "--out-dir", out)
        case("compatible vector is admitted", result.returncode == 0, result.stderr + result.stdout)
        report_path = out / "identity-compat.json"
        case("compatible report is archived", report_path.is_file())
        report = json.loads(report_path.read_text(encoding="utf-8"))
        case("compatible status is echoed", report["status"] == "compatible")
        case(
            "compatible report has zero incompatible entries",
            report["incompatible_entries"] == 0,
            str(report.get("incompatible_entries")),
        )
        case(
            "compatible report has zero incompatible formats",
            report["incompatible_formats"] == 0,
            str(report.get("incompatible_formats")),
        )
        case(
            "compatible report has zero incompatible adapters",
            report["incompatible_adapters"] == 0,
            str(report.get("incompatible_adapters")),
        )
        vector_digest = json.loads(VECTOR.read_text(encoding="utf-8"))["manifest_sha256"]
        case(
            "reference digest binds the vector",
            report["reference_manifest_sha256"] == vector_digest,
        )
        case(
            "current digest is present",
            isinstance(report["current_manifest_sha256"], str)
            and len(report["current_manifest_sha256"]) == 64,
        )
        case(
            "wrapper prints the compatible decision",
            "identity-compat: compatible" in result.stdout,
        )

        digest_drift = mutated_vector(
            work / "digest-drift.json",
            lambda document: document["identities"][0].update(sha256="0" * 64),
        )
        result = gate("--vector", digest_drift, "--cli", cli, "--out-dir", work / "digest out")
        case("digest drift is rejected", result.returncode == 3, result.stderr)
        drift = json.loads((work / "digest out" / "identity-compat.json").read_text(encoding="utf-8"))
        case("digest drift report is incompatible", drift["status"] == "incompatible")
        case(
            "digest drift is classified",
            "digest-changed" in drift["entries"][0]["changes"],
            str(drift["entries"][0]["changes"]),
        )
        case(
            "drift output is not the compatible summary",
            "identity-compat: compatible" not in result.stdout,
        )

        malformed = work / "malformed.json"
        malformed.write_text("{", encoding="utf-8")
        result = gate("--vector", malformed, "--cli", cli, "--out-dir", work / "malformed out")
        case("malformed vector is rejected", result.returncode == 2, result.stderr)
        case(
            "malformed vector names the input",
            "bad identity vector" in result.stdout + result.stderr,
        )

        unsupported = mutated_vector(
            work / "unsupported.json",
            lambda document: document.update(schema_version="identity-manifest-v9"),
        )
        result = gate("--vector", unsupported, "--cli", cli, "--out-dir", work / "unsupported out")
        case("unsupported vector is rejected", result.returncode == 6, result.stderr)
        case(
            "unsupported vector names the version",
            "unsupported identity vector" in result.stdout + result.stderr,
        )

        result = gate(
            "--vector", work / "absent.json", "--cli", cli, "--out-dir", work / "absent out"
        )
        case("missing vector is rejected", result.returncode == 2, result.stderr)
        case("missing vector names the path", "identity vector not found" in result.stderr)

        fake_cli = work / "fake-liwenfuel"
        fake_cli.write_text(
            "#!/bin/sh\n"
            "if [ \"${1:-}\" = \"--help\" ]; then echo \"usage: fake\"; exit 0; fi\n"
            "echo \"unknown command\" >&2\nexit 1\n",
            encoding="utf-8",
        )
        fake_cli.chmod(0o755)
        result = gate("--vector", VECTOR, "--cli", fake_cli, "--out-dir", work / "no command")
        case("a CLI without check-identity is rejected", result.returncode == 1, result.stderr)
        case(
            "missing check-identity names the candidate CLI requirement",
            "does not provide check-identity" in result.stderr,
        )

        # Run the composite step's actual shell block.
        audit_root = work / "audit root"
        run_rel = "runs/run-identity_gate"
        run_dir = audit_root / run_rel
        run_dir.mkdir(parents=True)
        runner = work / "runner"
        compatible_output = work / "github-output-identity-compatible.txt"
        result = run_action_step(runner, compatible_output, audit_root, run_rel, VECTOR, cli)
        case("composite identity step is compatible", result.returncode == 0, result.stderr + result.stdout)
        values = dict(
            line.split("=", 1)
            for line in compatible_output.read_text(encoding="utf-8").splitlines()
        )
        case(
            "composite step reports the compatibility report path",
            Path(values.get("report", "")).resolve()
            == (run_dir / "identity-compat.json").resolve(),
            str(values),
        )
        case("composite step reports compatible", values.get("decision") == "compatible")
        case(
            "composite step archives the compatible report",
            json.loads((run_dir / "identity-compat.json").read_text(encoding="utf-8"))["status"]
            == "compatible",
        )

        rejected_output = work / "github-output-identity-rejected.txt"
        result = run_action_step(runner, rejected_output, audit_root, run_rel, digest_drift, cli)
        case("composite identity step rejects drift", result.returncode == 3, result.stderr)
        values = dict(
            line.split("=", 1)
            for line in rejected_output.read_text(encoding="utf-8").splitlines()
        )
        case("composite step reports rejected", values.get("decision") == "rejected")
        case(
            "composite step archives the incompatible report",
            json.loads((run_dir / "identity-compat.json").read_text(encoding="utf-8"))["status"]
            == "incompatible",
        )

    action = ACTION.read_text(encoding="utf-8")
    for token in (
        "identity-vector:", "identity-decision:", "Check identity compatibility",
        "identity_gate.sh", "Upload identity compatibility report",
    ):
        case(f"Action declares {token}", token in action)
    proof_upload = action.index("Upload proof gate report")
    identity_step = action.index("Check identity compatibility")
    identity_upload = action.index("Upload identity compatibility report")
    case(
        "identity gate runs after the proof report upload and before its own upload",
        proof_upload < identity_step < identity_upload,
    )
    case(
        "identity gate is opt-in through the identity vector input",
        "inputs.identity-vector != ''" in action,
    )
    case(
        "identity gate uses the run-owned report directory",
        "OUT_DIR=\"$OUT_ROOT/$AUDIT_RUN_DIR\"" in action,
    )
    case(
        "identity wrapper requires the candidate CLI when the default lacks the command",
        "does not provide check-identity" in SCRIPT.read_text(encoding="utf-8"),
    )

    print(f"identity-gate-action: {CHECKS}/{CHECKS} checks passed")


if __name__ == "__main__":
    main()
