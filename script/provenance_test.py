#!/usr/bin/env python3
"""Contract test for the SLSA-style provenance statement and its signature.

Builds a synthetic release-asset inventory, emits the statement, verifies its
subject digests, then signs and verifies it with an ephemeral OpenSSH key.
Tampering of the statement or an asset must be rejected. Signature checking
never runs the metering CLI, so the two reports stay separate.

Usage: python3 script/provenance_test.py [--provenance PATH]
Exit: 0 all cases passed; 1 failure; 77 ssh-keygen unavailable.
"""
import argparse
import atexit
import hashlib
import json
import pathlib
import shutil
import subprocess
import sys
import tempfile

ROOT = pathlib.Path(__file__).resolve().parent.parent
PROVENANCE = ROOT / "script/provenance.py"
CASES = 0


def sha256(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def run(script, *argv):
    proc = subprocess.run(
        [sys.executable, "-I", str(script), *map(str, argv)],
        capture_output=True,
        text=True,
        check=False,
    )
    return proc.returncode, proc.stdout, proc.stderr


def main():
    global CASES
    parser = argparse.ArgumentParser()
    parser.add_argument("--provenance", default=str(PROVENANCE))
    args = parser.parse_args()
    provenance = pathlib.Path(args.provenance).resolve()
    if not provenance.is_file():
        print(f"provenance-test: not executed (missing {provenance})")
        return 77
    if shutil.which("ssh-keygen") is None:
        print("provenance-test: not executed (ssh-keygen unavailable)")
        return 77

    def case(label, condition):
        global CASES
        if not condition:
            raise AssertionError(label)
        CASES += 1

    work = pathlib.Path(tempfile.mkdtemp(prefix="lf_provenance_"))
    atexit.register(shutil.rmtree, work, True)
    assets_dir = work / "assets"
    assets_dir.mkdir()
    (assets_dir / "a.wasm").write_bytes(b"\0asm\x01\0\0\0")
    (assets_dir / "b.md").write_text("release asset\n", encoding="utf-8")
    (work / "moon.mod").write_text(
        'name = "probe/root"\nversion = "0.1.0"\n'
        'repository = "https://github.com/example/root"\n',
        encoding="utf-8",
    )
    (work / "toolchain-lock.txt").write_text("moon 0.1.test\n", encoding="utf-8")

    def asset_document(paths):
        return {
            "schema_version": "release-assets-v1",
            "source": {
                "git_sha": "0" * 39 + "1",
                "dirty": False,
            },
            "assets": [
                {
                    "path": relative,
                    "role": "test",
                    "bytes": (work / relative).stat().st_size,
                    "sha256": sha256(work / relative),
                }
                for relative in paths
            ],
        }

    assets = work / "release-assets.json"
    assets.write_text(
        json.dumps(asset_document(["assets/a.wasm", "assets/b.md"]), indent=2),
        encoding="utf-8",
    )
    statement = work / "provenance.json"

    rc, out, err = run(
        provenance, "emit", "--root", work, "--assets", assets, "--out", statement
    )
    case("emit succeeds", rc == 0 and statement.is_file())
    document = json.loads(statement.read_text(encoding="utf-8"))
    case("in-toto statement type", document["_type"] == "https://in-toto.io/Statement/v1")
    case(
        "SLSA v1 predicate",
        document["predicateType"] == "https://slsa.dev/provenance/v1",
    )
    case("subjects are sorted and complete",
         [s["name"] for s in document["subject"]] == ["assets/a.wasm", "assets/b.md"])
    case(
        "source and gate are bound",
        document["predicate"]["buildDefinition"]["externalParameters"]["sourceCommit"]
        == "0" * 39 + "1"
        and document["predicate"]["buildDefinition"]["externalParameters"]["gateExitCode"]
        == 0,
    )
    first = statement.read_bytes()
    rc, _, _ = run(
        provenance, "emit", "--root", work, "--assets", assets, "--out", statement
    )
    case("emit is deterministic", rc == 0 and statement.read_bytes() == first)

    rc, _, _ = run(provenance, "verify", "--root", work, "--statement", statement)
    case("unsigned verification checks subjects", rc == 0)

    (assets_dir / "b.md").write_text("tampered\n", encoding="utf-8")
    rc, _, _ = run(provenance, "verify", "--root", work, "--statement", statement)
    case("asset tamper is rejected", rc == 1)
    (assets_dir / "b.md").write_text("release asset\n", encoding="utf-8")

    bad = json.loads(assets.read_text(encoding="utf-8"))
    bad["assets"][0]["sha256"] = "0" * 64
    bad_assets = work / "bad-assets.json"
    bad_assets.write_text(json.dumps(bad, indent=2), encoding="utf-8")
    rc, _, _ = run(
        provenance, "emit", "--root", work, "--assets", bad_assets,
        "--out", work / "bad.json",
    )
    case("wrong asset digest is rejected", rc == 2)

    duplicate = json.loads(assets.read_text(encoding="utf-8"))
    duplicate["assets"].append(duplicate["assets"][0])
    duplicate_assets = work / "duplicate-assets.json"
    duplicate_assets.write_text(json.dumps(duplicate, indent=2), encoding="utf-8")
    rc, _, _ = run(
        provenance, "emit", "--root", work, "--assets", duplicate_assets,
        "--out", work / "duplicate.json",
    )
    case("duplicate subject is rejected", rc == 2)

    escaped = json.loads(assets.read_text(encoding="utf-8"))
    escaped["assets"][0]["path"] = "../escape.wasm"
    escaped_assets = work / "escaped-assets.json"
    escaped_assets.write_text(json.dumps(escaped, indent=2), encoding="utf-8")
    rc, _, _ = run(
        provenance, "emit", "--root", work, "--assets", escaped_assets,
        "--out", work / "escaped.json",
    )
    case("path escape is rejected", rc == 2)

    malformed_source = json.loads(assets.read_text(encoding="utf-8"))
    malformed_source["source"] = "not an object"
    malformed_source_path = work / "malformed-source.json"
    malformed_source_path.write_text(
        json.dumps(malformed_source, indent=2), encoding="utf-8"
    )
    rc, _, _ = run(
        provenance, "emit", "--root", work, "--assets", malformed_source_path,
        "--out", work / "malformed-source-out.json",
    )
    case("malformed assets source is rejected", rc == 2)

    non_string_path = json.loads(assets.read_text(encoding="utf-8"))
    non_string_path["assets"][0]["path"] = 7
    non_string_path_path = work / "non-string-path.json"
    non_string_path_path.write_text(
        json.dumps(non_string_path, indent=2), encoding="utf-8"
    )
    rc, _, _ = run(
        provenance, "emit", "--root", work, "--assets", non_string_path_path,
        "--out", work / "non-string-path-out.json",
    )
    case("non-string asset path is rejected", rc == 2)

    key = work / "key"
    keygen = subprocess.run(
        ["ssh-keygen", "-q", "-t", "ed25519", "-N", "", "-C", "provenance-test",
         "-f", str(key)],
        capture_output=True,
        text=True,
        check=False,
    )
    case("ephemeral key generation", keygen.returncode == 0 and key.is_file())
    allowed = work / "allowed_signers"
    allowed.write_text("tester " + key.with_suffix(".pub").read_text(), encoding="utf-8")
    signature = work / "provenance.sig"

    rc, _, _ = run(
        provenance, "sign", "--statement", statement, "--key", key,
        "--signer", "tester", "--signature", signature,
    )
    case("sign succeeds", rc == 0 and signature.is_file())
    rc, _, _ = run(
        provenance, "verify", "--root", work, "--statement", statement,
        "--signature", signature, "--allowed-signers", allowed, "--signer", "tester",
    )
    case("signature verifies", rc == 0)

    tampered_statement = json.loads(statement.read_text(encoding="utf-8"))
    tampered_statement["predicate"]["buildDefinition"]["externalParameters"][
        "gateExitCode"
    ] = 1
    tampered = work / "tampered.json"
    tampered.write_text(json.dumps(tampered_statement, indent=2), encoding="utf-8")
    rc, _, _ = run(
        provenance, "verify", "--root", work, "--statement", tampered,
        "--signature", signature, "--allowed-signers", allowed, "--signer", "tester",
    )
    case("statement tamper breaks the signature", rc == 1)

    rc, _, _ = run(
        provenance, "verify", "--root", work, "--statement", statement,
        "--signature", signature, "--allowed-signers", allowed, "--signer", "other",
    )
    case("unknown signer is rejected", rc == 1)

    rc, _, _ = run(
        provenance, "verify", "--root", work, "--statement", statement,
        "--signature", work / "missing.sig", "--allowed-signers", allowed,
        "--signer", "tester",
    )
    case("missing signature is rejected", rc == 1)

    malformed_subject = json.loads(statement.read_text(encoding="utf-8"))
    malformed_subject["subject"][0]["digest"] = "not-a-digest"
    malformed_subject_path = work / "malformed-subject.json"
    malformed_subject_path.write_text(
        json.dumps(malformed_subject, indent=2), encoding="utf-8"
    )
    rc, _, _ = run(
        provenance, "verify", "--root", work, "--statement", malformed_subject_path
    )
    case("malformed subject digest is rejected", rc == 2)

    print(f"provenance-test: {CASES} cases passed")
    return 0


if __name__ == "__main__":
    sys.exit(main())
