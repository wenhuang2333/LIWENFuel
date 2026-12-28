#!/usr/bin/env python3
"""Emit and verify SLSA-style provenance for release assets.

The statement is an in-toto Statement v1 with a `https://slsa.dev/provenance/v1`
predicate. Subjects are the release-asset inventory paths and SHA-256 digests.
Signing is a detached OpenSSH Ed25519 signature over the canonical statement;
verification is separate from the metering checks. A release may replace the
OpenSSH signer with cosign keyless signing over the same canonical bytes.

Usage:
  python3 script/provenance.py emit --root . --out provenance.json
  python3 script/provenance.py sign --statement provenance.json \
      --key KEY --signer NAME --signature provenance.sig
  python3 script/provenance.py verify --root . --statement provenance.json \
      --signature provenance.sig --allowed-signers allowed_signers --signer NAME
Exit: 0 ok, 1 signature or digest mismatch, 2 malformed input, 77 tool missing.
"""
import argparse
import hashlib
import json
import pathlib
import re
import shutil
import subprocess
import sys
import tempfile

SCHEMA_VERSION = "provenance-statement-v1"
NAMESPACE = "liwenfuel-provenance"
ASSET_SCHEMA = "release-assets-v1"


def reject_duplicate_keys(pairs):
    result = {}
    for key, value in pairs:
        if key in result:
            raise ValueError("duplicate JSON key: " + key)
        result[key] = value
    return result


def load_json(path):
    try:
        return json.loads(
            path.read_text(encoding="utf-8"),
            object_pairs_hook=reject_duplicate_keys,
        )
    except (OSError, UnicodeError, json.JSONDecodeError) as error:
        raise ValueError(f"cannot read JSON: {error}")


def canonical_bytes(document):
    return (
        json.dumps(document, ensure_ascii=False, sort_keys=True, separators=(",", ":"))
        + "\n"
    ).encode()


def sha256_bytes(data):
    return hashlib.sha256(data).hexdigest()


def sha256_file(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def safe_path(root, relative):
    if not isinstance(relative, str) or not relative:
        raise ValueError("asset path is empty")
    path = pathlib.PurePosixPath(relative)
    if path.is_absolute() or ".." in path.parts:
        raise ValueError(f"asset path escapes the root: {relative}")
    target = (root / path).resolve()
    try:
        target.relative_to(root.resolve())
    except ValueError:
        raise ValueError(f"asset path escapes the root: {relative}")
    if not target.is_file():
        raise ValueError(f"asset is not a regular file: {relative}")
    return target


def repository_uri(root):
    text = (root / "moon.mod").read_text(encoding="utf-8")
    match = re.search(r'^repository\s*=\s*"([^"]+)"', text, re.MULTILINE)
    if not match:
        raise ValueError("moon.mod has no repository field")
    return "git+" + match.group(1)


def load_assets(root, path):
    document = load_json(path)
    if not isinstance(document, dict):
        raise ValueError("assets document is not an object")
    if document.get("schema_version") != ASSET_SCHEMA:
        raise ValueError("assets schema is not " + ASSET_SCHEMA)
    assets = document.get("assets")
    if not isinstance(assets, list) or not assets:
        raise ValueError("assets list is empty")
    source = document.get("source")
    if not isinstance(source, dict):
        raise ValueError("assets source is not an object")
    commit = source.get("git_sha")
    if not isinstance(commit, str) or not re.fullmatch(r"[0-9a-f]{40}", commit):
        raise ValueError("assets source has no 40-hex git_sha")
    subjects = []
    seen = set()
    for asset in assets:
        if not isinstance(asset, dict):
            raise ValueError("asset entry is not an object")
        relative = asset.get("path")
        if not isinstance(relative, str):
            raise ValueError("asset path is not a string")
        if relative in seen:
            raise ValueError(f"duplicate asset path: {relative}")
        seen.add(relative)
        target = safe_path(root, relative)
        actual = sha256_file(target)
        declared = asset.get("sha256")
        if declared != actual:
            raise ValueError(f"asset digest mismatch: {relative}")
        subjects.append({"name": relative, "digest": {"sha256": actual}})
    subjects.sort(key=lambda item: item["name"])
    return commit, subjects, document


def build_statement(root, assets_path, gate_command, gate_exit, toolchain_path):
    commit, subjects, assets = load_assets(root, assets_path)
    toolchain_sha = sha256_file(toolchain_path) if toolchain_path.is_file() else "-"
    invocation_id = sha256_bytes(
        canonical_bytes(
            {
                "subjects": subjects,
                "source_commit": commit,
                "gate_command": gate_command,
                "gate_exit": gate_exit,
                "toolchain_sha256": toolchain_sha,
            }
        )
    )
    return {
        "_type": "https://in-toto.io/Statement/v1",
        "subject": subjects,
        "predicateType": "https://slsa.dev/provenance/v1",
        "predicate": {
            "buildDefinition": {
                "buildType": "https://liwenfuel.dev/build/release-gate/v1",
                "externalParameters": {
                    "gateCommand": gate_command,
                    "gateExitCode": gate_exit,
                    "sourceCommit": commit,
                },
                "internalParameters": {
                    "assetsSchema": assets.get("schema_version"),
                    "assetsSourceDirty": bool(assets.get("source", {}).get("dirty")),
                    "toolchainEvidenceSha256": toolchain_sha,
                },
                "resolvedDependencies": [
                    {
                        "uri": repository_uri(root),
                        "digest": {"gitCommit": commit},
                    }
                ],
            },
            "runDetails": {
                "builder": {"id": "https://liwenfuel.dev/builder/local-gate"},
                "metadata": {"invocationId": invocation_id},
            },
        },
    }


def check_statement(document):
    if not isinstance(document, dict):
        raise ValueError("statement is not an object")
    if document.get("_type") != "https://in-toto.io/Statement/v1":
        raise ValueError("statement _type is not in-toto Statement v1")
    if document.get("predicateType") != "https://slsa.dev/provenance/v1":
        raise ValueError("predicateType is not slsa.dev/provenance/v1")
    subjects = document.get("subject")
    if not isinstance(subjects, list) or not subjects:
        raise ValueError("statement has no subjects")
    for subject in subjects:
        if not isinstance(subject, dict):
            raise ValueError("statement subject is not an object")
        if not isinstance(subject.get("name"), str) or not subject["name"]:
            raise ValueError("statement subject has no name")
        digest = subject.get("digest")
        if (
            not isinstance(digest, dict)
            or not isinstance(digest.get("sha256"), str)
            or not re.fullmatch(r"[0-9a-f]{64}", digest["sha256"])
        ):
            raise ValueError("statement subject has no 64-hex sha256 digest")
    predicate = document.get("predicate")
    if not isinstance(predicate, dict):
        raise ValueError("statement has no predicate")
    build = predicate.get("buildDefinition")
    run = predicate.get("runDetails")
    if not isinstance(build, dict) or not isinstance(run, dict):
        raise ValueError("provenance lacks buildDefinition or runDetails")
    external = build.get("externalParameters")
    if not isinstance(external, dict):
        raise ValueError("buildDefinition lacks externalParameters")
    for key in ("gateCommand", "gateExitCode", "sourceCommit"):
        if key not in external:
            raise ValueError("externalParameters lacks " + key)
    if not isinstance(external["gateCommand"], str):
        raise ValueError("externalParameters.gateCommand is not a string")
    if type(external["gateExitCode"]) is not int:
        raise ValueError("externalParameters.gateExitCode is not an integer")
    if (
        not isinstance(external["sourceCommit"], str)
        or not re.fullmatch(r"[0-9a-f]{40}", external["sourceCommit"])
    ):
        raise ValueError("externalParameters.sourceCommit is not 40-hex")
    internal = build.get("internalParameters")
    if not isinstance(internal, dict):
        raise ValueError("buildDefinition lacks internalParameters")
    if internal.get("assetsSourceDirty") is not False:
        raise ValueError("assetsSourceDirty must be false")
    toolchain_sha = internal.get("toolchainEvidenceSha256")
    if not isinstance(toolchain_sha, str) or not toolchain_sha:
        raise ValueError("internalParameters.toolchainEvidenceSha256 is missing")
    dependencies = build.get("resolvedDependencies")
    if not isinstance(dependencies, list) or not dependencies:
        raise ValueError("buildDefinition has no resolvedDependencies")
    for dependency in dependencies:
        if not isinstance(dependency, dict) or not isinstance(dependency.get("uri"), str):
            raise ValueError("resolvedDependency is malformed")
        digest = dependency.get("digest")
        if not isinstance(digest, dict) or not isinstance(digest.get("gitCommit"), str):
            raise ValueError("resolvedDependency has no gitCommit")
    metadata = run.get("metadata")
    invocation = metadata.get("invocationId") if isinstance(metadata, dict) else None
    if (
        not isinstance(invocation, str)
        or not re.fullmatch(r"[0-9a-f]{64}", invocation)
    ):
        raise ValueError("runDetails has no 64-hex invocationId")
    return subjects


def expected_invocation(document):
    """Recompute the invocation identity from the statement's own fields."""
    build = document["predicate"]["buildDefinition"]
    external = build["externalParameters"]
    internal = build["internalParameters"]
    subjects = sorted(document["subject"], key=lambda item: item["name"])
    material = {
        "subjects": subjects,
        "source_commit": external["sourceCommit"],
        "gate_command": external["gateCommand"],
        "gate_exit": external["gateExitCode"],
        "toolchain_sha256": internal["toolchainEvidenceSha256"],
    }
    return sha256_bytes(canonical_bytes(material))


def cmd_emit(args):
    root = pathlib.Path(args.root).resolve()
    assets = pathlib.Path(args.assets).resolve()
    toolchain = pathlib.Path(args.toolchain_evidence).resolve()
    statement = build_statement(
        root, assets, args.gate_command, args.gate_exit, toolchain
    )
    out = pathlib.Path(args.out)
    out.write_text(
        json.dumps(statement, ensure_ascii=False, indent=2) + "\n", encoding="utf-8"
    )
    print(
        "provenance: emitted %d subject(s) for %s"
        % (len(statement["subject"]), statement["predicate"]["buildDefinition"]
          ["externalParameters"]["sourceCommit"])
    )
    return 0


def require_ssh_keygen():
    tool = shutil.which("ssh-keygen")
    if tool is None:
        print("provenance: not executed (ssh-keygen unavailable)")
        return None
    return tool


def cmd_sign(args):
    tool = require_ssh_keygen()
    if tool is None:
        return 77
    statement_path = pathlib.Path(args.statement)
    try:
        document = load_json(statement_path)
    except ValueError as error:
        print(f"provenance: malformed statement: {error}")
        return 2
    try:
        check_statement(document)
    except ValueError as error:
        print(f"provenance: malformed statement: {error}")
        return 2
    signature = pathlib.Path(args.signature)
    with tempfile.TemporaryDirectory(prefix="lf_sign_") as tmp:
        payload = pathlib.Path(tmp) / "statement"
        payload.write_bytes(canonical_bytes(document))
        proc = subprocess.run(
            [tool, "-Y", "sign", "-f", args.key, "-n", NAMESPACE, str(payload)],
            capture_output=True,
            text=True,
            check=False,
        )
        if proc.returncode != 0:
            print("provenance: signing failed: " + (proc.stderr or proc.stdout).strip())
            return 1
        produced = pathlib.Path(str(payload) + ".sig")
        if not produced.is_file():
            print("provenance: signing produced no signature")
            return 1
        signature.write_bytes(produced.read_bytes())
    print("provenance: signed with signer " + args.signer)
    return 0


def cmd_verify(args):
    root = pathlib.Path(args.root).resolve()
    statement_path = pathlib.Path(args.statement)
    try:
        document = load_json(statement_path)
    except ValueError as error:
        print(f"provenance: malformed statement: {error}")
        return 2
    try:
        subjects = check_statement(document)
        invocation = expected_invocation(document)
    except ValueError as error:
        print(f"provenance: malformed statement: {error}")
        return 2
    problems = []
    actual_invocation = document["predicate"]["runDetails"]["metadata"]["invocationId"]
    if invocation != actual_invocation:
        problems.append("invocationId does not match the recorded build inputs")
    names = set()
    for subject in subjects:
        if not isinstance(subject, dict):
            problems.append("subject is not an object")
            continue
        name = subject.get("name")
        digest = subject.get("digest", {}).get("sha256")
        if name in names:
            problems.append("duplicate subject " + str(name))
            continue
        names.add(name)
        try:
            target = safe_path(root, name)
        except ValueError as error:
            problems.append(str(error))
            continue
        actual = sha256_file(target)
        if digest != actual:
            problems.append(f"digest mismatch for {name}")
    signature = getattr(args, "signature", None)
    if signature:
        tool = require_ssh_keygen()
        if tool is None:
            return 77
        proc = subprocess.run(
            [
                tool, "-Y", "verify",
                "-f", args.allowed_signers,
                "-I", args.signer,
                "-n", NAMESPACE,
                "-s", signature,
            ],
            input=canonical_bytes(document).decode(),
            capture_output=True,
            text=True,
            check=False,
        )
        if proc.returncode != 0:
            problems.append("signature verification failed: " +
                            (proc.stderr or proc.stdout).strip())
    if problems:
        print("provenance: rejected")
        for problem in problems:
            print("  " + problem)
        return 1
    suffix = " with signature" if signature else ""
    print(f"provenance: verified {len(subjects)} subject(s){suffix}")
    return 0


def main():
    parser = argparse.ArgumentParser()
    sub = parser.add_subparsers(dest="command", required=True)

    emit = sub.add_parser("emit")
    emit.add_argument("--root", default=".")
    emit.add_argument("--assets", default="_build/evidence/release-assets.json")
    emit.add_argument("--toolchain-evidence", default="_build/evidence/toolchain-lock.txt")
    emit.add_argument("--gate-command", default="sh script/check.sh")
    emit.add_argument("--gate-exit", type=int, default=0)
    emit.add_argument("--out", required=True)
    emit.set_defaults(func=cmd_emit)

    sign = sub.add_parser("sign")
    sign.add_argument("--statement", required=True)
    sign.add_argument("--key", required=True)
    sign.add_argument("--signer", required=True)
    sign.add_argument("--signature", required=True)
    sign.set_defaults(func=cmd_sign)

    verify = sub.add_parser("verify")
    verify.add_argument("--root", default=".")
    verify.add_argument("--statement", required=True)
    verify.add_argument("--signature")
    verify.add_argument("--allowed-signers")
    verify.add_argument("--signer")
    verify.set_defaults(func=cmd_verify)

    args = parser.parse_args()
    if args.command == "emit":
        try:
            return args.func(args)
        except ValueError as error:
            print(f"provenance: malformed input: {error}")
            return 2
    if args.command == "verify" and args.signature:
        if not args.allowed_signers or not args.signer:
            print("provenance: --signature requires --allowed-signers and --signer")
            return 2
    return args.func(args)


if __name__ == "__main__":
    sys.exit(main())
