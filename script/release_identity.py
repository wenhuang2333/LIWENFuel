#!/usr/bin/env python3
"""Build or verify the release identity that links source, evidence and consumers."""
import argparse
import hashlib
import json
import re
import subprocess
import sys
from datetime import datetime, timezone
from pathlib import Path

import release_assets

SCHEMA_VERSION = "release-identity-v1"
CONSUMER_SCHEMA_VERSION = "consumer-install-v2"
REQUIRED_STATUSES = (
    "toolchain_lock", "consumer_audit", "feature_profile", "wasm5_engine",
    "cli_identity", "lia", "moonbit_example", "corpus", "release_assets",
    "spec_suite", "schema_contract", "external_validator",
)


def git(root, *args, check=True):
    result = subprocess.run(["git", *args], cwd=root, stdout=subprocess.PIPE,
                            stderr=subprocess.PIPE, timeout=60)
    if check and result.returncode:
        raise RuntimeError(result.stderr.decode("utf-8", "replace").strip())
    return result.returncode, result.stdout.decode("utf-8", "replace").strip()


def digest(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def read_json(path):
    return json.loads(path.read_text(encoding="utf-8"))


def cli_identity(root):
    path = root / "docs/evidence/cli-identity.txt"
    fields = {}
    for line in path.read_text(encoding="utf-8").splitlines():
        if "=" in line:
            key, value = line.split("=", 1)
            fields[key] = value
    binary = Path(fields["path"])
    if not binary.is_absolute():
        binary = root / binary
    return {
        "evidence": "docs/evidence/cli-identity.txt",
        "version": fields["version"],
        "sha256": digest(binary),
        "binary_matches_evidence": digest(binary) == fields["sha256"],
        # Native executables embed their build directory, so a registry install can
        # never be byte-identical; the version-bound self-describing reports carry the
        # identity that survives a different build path and optimization mode.
        "self_identity_sha256": fields.get("self_identity_sha256", ""),
    }


def expected_cli_version(version):
    match = re.fullmatch(r"([0-9]+)\.([0-9]+)\.([0-9]+)", version)
    if not match:
        raise RuntimeError(f"moon.mod version is not X.Y.Z: {version}")
    semver = tuple(int(part) for part in match.groups())
    spec = "LFS-1/LFS-2" if semver >= (0, 5, 1) else "LFS-1"
    return f"liwenfuel {version} ({spec})"


def package_identity(root):
    text = (root / "moon.mod").read_text(encoding="utf-8")
    name = re.search(r'^name\s*=\s*"([^"]+)"', text, re.M)
    version = re.search(r'^version\s*=\s*"([^"]+)"', text, re.M)
    if not name or not version:
        raise RuntimeError("moon.mod lacks package name or version")
    return {"name": name.group(1) + "/cmd/liwenfuel", "version": version.group(1)}


def command_statuses(evidence):
    summary = evidence.get("summary", {})
    statuses = {
        "gate": "ok" if evidence.get("gate", {}).get("exit_code") == 0 else "failed",
        "integration": summary.get("integration"),
        "spec_suite": summary.get("spec_suite"),
        "schema_contract": summary.get("schema_contract"),
    }
    statuses.update({key: summary.get(key, "not recorded") for key in REQUIRED_STATUSES})
    return statuses


def read_consumer(root, relative):
    if relative is None:
        return None, "not provided"
    path = Path(relative)
    if not path.is_absolute():
        path = root / path
    try:
        record = read_json(path)
    except (OSError, UnicodeError, json.JSONDecodeError) as error:
        return None, str(error)
    required = {"schema_version", "package", "version", "cli_identity", "cli_output_sha256",
                "executable_sha256", "installation_command", "command_status", "executed_at", "source"}
    if not isinstance(record, dict) or set(record) != required:
        return None, "consumer record fields do not match consumer-install-v2"
    if record["schema_version"] != CONSUMER_SCHEMA_VERSION:
        return None, "unsupported consumer record schema"
    if record["source"] != "public-registry" or record["command_status"] != "ok":
        return None, "consumer installation did not complete from the public registry"
    try:
        path.relative_to(root)
        recorded_path = path.relative_to(root).as_posix()
    except ValueError:
        return None, "consumer evidence must stay inside the repository"
    record = dict(record, evidence=recorded_path, evidence_sha256=digest(path))
    return record, ""


def committed_digest(root, commit, relative):
    result = subprocess.run(["git", "show", f"{commit}:{relative}"], cwd=root,
                            stdout=subprocess.PIPE, stderr=subprocess.PIPE, timeout=60)
    if result.returncode:
        return None
    return hashlib.sha256(result.stdout).hexdigest()


def evidence_commit_allowed(root, source_commit, evidence_commit):
    if git(root, "merge-base", "--is-ancestor", source_commit, evidence_commit, check=False)[0]:
        return False, "evidence commit is not a descendant of the tested source commit"
    _, changed = git(root, "diff", "--name-only", source_commit, evidence_commit)
    outside = [path for path in changed.splitlines() if path and not path.startswith("docs/evidence/")]
    return not outside, "evidence commit changes non-evidence paths: " + ", ".join(outside)


def evidence_only_advance(root, recorded, current):
    """True when `current` is `recorded` or reaches it by evidence-only commits."""
    if not recorded or recorded == current:
        return recorded == current
    if git(root, "merge-base", "--is-ancestor", recorded, current, check=False)[0]:
        return False
    _, changed = git(root, "diff", "--name-only", recorded, current)
    return all(path.startswith("docs/evidence/") for path in changed.splitlines() if path)


def build(root, output, tag=None, evidence_commit=None, consumer=None):
    evidence_path = root / "docs/evidence/evidence-manifest.json"
    assets_path = root / "docs/evidence/release-assets.json"
    evidence = read_json(evidence_path)
    assets = read_json(assets_path)
    if evidence.get("manifest_version") != "evidence-v1":
        raise RuntimeError("unsupported evidence manifest")
    if evidence.get("report_validation", {}).get("errors"):
        raise RuntimeError("evidence manifest contains report validation errors")
    tested_source = evidence.get("source", {}).get("git_sha")
    asset_errors = release_assets.verify(root, assets, assets_path, expected_source=tested_source,
                                         check_worktree=False)
    if asset_errors:
        raise RuntimeError("invalid release asset inventory: " + "; ".join(asset_errors))
    head = git(root, "rev-parse", "HEAD")[1]
    source_dirty = release_assets.dirty_status(root, output)
    statuses = command_statuses(evidence)
    blockers = []
    if source_dirty or evidence.get("source", {}).get("dirty"):
        blockers.append("source tree is dirty")
    if assets.get("source", {}).get("dirty") is not False:
        blockers.append("release assets were generated from a dirty source tree")
    if evidence.get("gate", {}).get("exit_code") != 0:
        blockers.append("gate did not pass")
    for key in REQUIRED_STATUSES:
        if not str(statuses.get(key, "")).startswith("ok"):
            blockers.append(f"command status is not ok: {key}")
    integration = statuses.get("integration")
    if (not isinstance(integration, dict)
            or any(type(integration.get(key)) is not int for key in
                   ("total", "not_executed", "executed_passed"))
            or integration["total"] <= 0
            or integration["not_executed"] != 0
            or integration["executed_passed"] != integration["total"]):
        blockers.append("integration tests are not fully executed and passed")
    cli = cli_identity(root)
    if not cli["binary_matches_evidence"]:
        blockers.append("CLI binary does not match its evidence digest")
    package = package_identity(root)
    if cli["version"] != expected_cli_version(package["version"]):
        blockers.append("CLI identity does not match moon.mod version")
    core_blockers = list(blockers)

    tag_commit = None
    if tag:
        code, tag_commit = git(root, "rev-parse", f"{tag}^{{commit}}", check=False)
        if code:
            blockers.append("release tag does not resolve to a commit")
        elif tag_commit != tested_source:
            blockers.append("release tag does not point to the tested source commit")
    else:
        blockers.append("release tag not provided")

    evidence_status = "not provided"
    if evidence_commit:
        code, resolved = git(root, "rev-parse", f"{evidence_commit}^{{commit}}", check=False)
        if code:
            evidence_status = "invalid commit"
            blockers.append("evidence commit does not resolve")
        else:
            evidence_commit = resolved
            allowed, reason = evidence_commit_allowed(root, tested_source, evidence_commit)
            evidence_status = "verified" if allowed else "invalid"
            if not allowed:
                blockers.append(reason)
    else:
        blockers.append("evidence commit not provided")

    if evidence_status == "verified":
        for relative in ("docs/evidence/evidence-manifest.json", "docs/evidence/release-assets.json"):
            if committed_digest(root, evidence_commit, relative) != digest(root / relative):
                message = f"evidence commit does not contain the current {relative}"
                blockers.append(message)
                core_blockers.append(message)

    head_allowed = head in {tested_source, evidence_commit}
    if not head_allowed and evidence_status == "verified":
        ancestor = git(root, "merge-base", "--is-ancestor", evidence_commit, head, check=False)[0] == 0
        if ancestor:
            _, later_changes = git(root, "diff", "--name-only", evidence_commit, head)
            head_allowed = all(path.startswith("docs/evidence/") for path in later_changes.splitlines())
    if not head_allowed:
        blockers.append("HEAD is neither the tested source commit nor a later evidence-only commit")
        core_blockers.append("HEAD is neither the tested source commit nor a later evidence-only commit")

    consumer_record, consumer_error = read_consumer(root, consumer)
    consumer_status = "not provided" if consumer is None else "recorded"
    if consumer_error:
        consumer_status = "invalid"
        blockers.append("consumer evidence: " + consumer_error)
    elif consumer_record:
        if consumer_record["package"] != package["name"] or consumer_record["version"] != package["version"]:
            blockers.append("consumer package identity does not match moon.mod")
        if consumer_record["cli_identity"] != cli["version"]:
            blockers.append("consumer CLI identity does not match the tested CLI")
        if not cli["self_identity_sha256"]:
            blockers.append("tested CLI functional identity is not recorded")
        elif consumer_record["cli_output_sha256"] != cli["self_identity_sha256"]:
            blockers.append("consumer CLI functional identity does not match the tested CLI")
        if evidence_status == "verified" and committed_digest(
                root, evidence_commit, consumer_record["evidence"]) != consumer_record["evidence_sha256"]:
            blockers.append("evidence commit does not contain the current consumer installation record")

    document = {
        "schema_version": SCHEMA_VERSION,
        "generated_at": datetime.now(timezone.utc).isoformat(),
        "release": {
            "status": "blocked" if core_blockers else "released" if not blockers else "candidate",
            "blockers": blockers,
            "index": "docs/RELEASE-INDEX.md",
        },
        "source": {
            "tested_commit": tested_source,
            "current_commit": head,
            "dirty": source_dirty,
        },
        "evidence": {
            "commit": evidence_commit,
            "status": evidence_status,
            "manifest": "docs/evidence/evidence-manifest.json",
            "manifest_sha256": digest(evidence_path),
            "asset_inventory": "docs/evidence/release-assets.json",
            "asset_inventory_sha256": digest(assets_path),
        },
        "tag": {"name": tag, "commit": tag_commit},
        "package": package,
        "cli": cli,
        "consumer_installation": {
            "status": consumer_status,
            "record": consumer_record,
            # Kept even when the record is invalid so --verify rebuilds the same judgement.
            "evidence": consumer,
        },
        "toolchain": evidence.get("toolchain"),
        "dependencies": evidence.get("dependencies"),
        "commands": {
            "gate_command": evidence.get("gate", {}).get("command"),
            "statuses": statuses,
            "summary": "docs/evidence/check-summary.md",
        },
    }
    return document


def identity_shape(document):
    required = {"schema_version", "generated_at", "release", "source", "evidence", "tag",
                "package", "cli", "consumer_installation", "toolchain", "dependencies", "commands"}
    if not isinstance(document, dict) or set(document) != required:
        return False
    nested = {
        "release": {"status", "blockers", "index"},
        "source": {"tested_commit", "current_commit", "dirty"},
        "evidence": {"commit", "status", "manifest", "manifest_sha256", "asset_inventory", "asset_inventory_sha256"},
        "tag": {"name", "commit"},
        "package": {"name", "version"},
        "cli": {"evidence", "version", "sha256", "binary_matches_evidence", "self_identity_sha256"},
        "consumer_installation": {"status", "record", "evidence"},
        "commands": {"gate_command", "statuses", "summary"},
    }
    if any(not isinstance(document[name], dict) or set(document[name]) != keys
           for name, keys in nested.items()):
        return False
    if not isinstance(document["release"]["blockers"], list) or not all(
            isinstance(item, str) for item in document["release"]["blockers"]):
        return False
    if not isinstance(document["commands"]["statuses"], dict):
        return False
    record = document["consumer_installation"]["record"]
    return record is None or isinstance(record, dict)


def verify(root, document, output):
    errors = []
    required = {"schema_version", "generated_at", "release", "source", "evidence", "tag",
                "package", "cli", "consumer_installation", "toolchain", "dependencies", "commands"}
    if not identity_shape(document):
        return ["release identity fields do not match release-identity-v1"]
    if document["schema_version"] != SCHEMA_VERSION:
        errors.append("unsupported release identity schema")
    expected = build(root, output, document["tag"].get("name"), document["evidence"].get("commit"),
                     document["consumer_installation"].get("evidence"))
    for key in required - {"generated_at"}:
        actual, wanted = document.get(key), expected.get(key)
        if key == "source" and actual != wanted and isinstance(actual, dict):
            # Committing the released document moves HEAD past the commit it was built in.
            # The tested identity must still match byte for byte, and only evidence may
            # differ between the recorded commit and HEAD.
            if (actual.get("tested_commit") == wanted.get("tested_commit")
                    and actual.get("dirty") == wanted.get("dirty")
                    and evidence_only_advance(root, actual.get("current_commit"),
                                             wanted.get("current_commit"))):
                continue
        if actual != wanted:
            errors.append(f"release identity {key} does not match current state")
    if document["release"]["status"] == "released" and document["release"]["blockers"]:
        errors.append("released identity still has blockers")
    return errors


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--output", default="docs/evidence/release-identity.json")
    parser.add_argument("--verify", action="store_true")
    parser.add_argument("--tag")
    parser.add_argument("--evidence-commit")
    parser.add_argument("--consumer-evidence")
    parser.add_argument("--require-released", action="store_true")
    args = parser.parse_args()
    root = Path.cwd()
    output = Path(args.output)
    try:
        if args.verify:
            document = read_json(output)
            errors = verify(root, document, output)
            if args.require_released:
                if document.get("release", {}).get("status") != "released":
                    errors.append("release identity is not released")
                index = root / "docs/RELEASE-INDEX.md"
                if not index.is_file():
                    errors.append("release index is missing")
                else:
                    text = index.read_text(encoding="utf-8")
                    for reference in ("evidence/release-identity.json", "evidence/release-assets.json",
                                      "evidence/evidence-manifest.json"):
                        if reference not in text:
                            errors.append(f"release index does not reference {reference}")
            if errors:
                print("release-identity: " + "; ".join(errors), file=sys.stderr)
                return 1
            print(f"release-identity: {document['release']['status']}; source {document['source']['tested_commit']}")
            return 0
        document = build(root, output, args.tag, args.evidence_commit, args.consumer_evidence)
        output.parent.mkdir(parents=True, exist_ok=True)
        output.write_text(json.dumps(document, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
        if args.require_released and document["release"]["status"] != "released":
            print("release-identity: " + "; ".join(document["release"]["blockers"]), file=sys.stderr)
            return 1
        print(f"release-identity: {document['release']['status']}; {len(document['release']['blockers'])} blocker(s)")
        return 0
    except (OSError, UnicodeError, json.JSONDecodeError, RuntimeError, KeyError, TypeError, ValueError) as error:
        print(f"release-identity: {error}", file=sys.stderr)
        return 1


if __name__ == "__main__":
    sys.exit(main())
