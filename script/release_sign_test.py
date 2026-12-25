#!/usr/bin/env python3
"""Check the release signing workflow's static contract.

The workflow cannot be executed locally (it needs GitHub Actions OIDC), so
this test pins the properties that make it safe: release-only triggers,
write access limited to contents plus id-token, a checksum-pinned cosign
download, keyless signing through a Sigstore bundle, verification against
the workflow's own OIDC identity, and attachment to the release.

Usage: python3 script/release_sign_test.py [--workflow PATH]
Exit: 0 contract holds; 1 violated; 77 workflow missing.
"""
import argparse
import pathlib
import re
import sys

ROOT = pathlib.Path(__file__).resolve().parents[1]
DEFAULT = ROOT / ".github/workflows/release-sign.yml"


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--workflow", default=str(DEFAULT))
    # The gate passes --cli to every assurance script; this check is static.
    parser.add_argument("--cli", default=None)
    args = parser.parse_args()
    path = pathlib.Path(args.workflow)
    if not path.is_file():
        print("release-sign: not executed (workflow missing)")
        return 77
    text = path.read_text(encoding="utf-8")
    failures = []

    def check(label, condition, detail=""):
        if not condition:
            failures.append(label + ((": " + detail) if detail else ""))

    check("release published trigger", "types: [published]" in text)
    check("manual dispatch trigger", "workflow_dispatch:" in text)
    check("id-token write", re.search(r"^\s+id-token:\s*write$", text, re.MULTILINE) is not None)
    check("contents write", re.search(r"^\s+contents:\s*write$", text, re.MULTILINE) is not None)
    check("checkout pinned by commit sha",
          re.search(r"uses:\s*actions/checkout@[0-9a-f]{40}\b", text) is not None)
    check("cosign version pinned", re.search(r"COSIGN_VERSION:\s*v\d+\.\d+\.\d+$", text, re.MULTILINE) is not None)
    check("cosign sha256 pinned", re.search(r"COSIGN_SHA256:\s*[0-9a-f]{64}$", text, re.MULTILINE) is not None)
    check("download checksum verified", "sha256sum -c -" in text)
    check("keyless bundle signing", "cosign sign-blob --yes" in text and "--bundle" in text)
    check("bundle verification", "cosign verify-blob" in text and "--bundle" in text)
    check("workflow identity verification",
          "--certificate-identity" in text and "release-sign.yml@" in text)
    check("issuer verification",
          "--certificate-oidc-issuer https://token.actions.githubusercontent.com" in text)
    check("tag format validated", r"^v[0-9]+\.[0-9]+\.[0-9]+$" in text)
    check("immutable tag commit verified", "rev-parse --verify" in text and "refs/tags/${RELEASE_TAG}^{commit}" in text)
    check("release upload without clobber", "gh release upload" in text and "--clobber" not in text and "refusing to overwrite" in text)
    check("provenance re-emitted", "script/provenance.py emit" in text and "--gate-exit 0" in text)
    check("provenance reverified", "script/provenance.py verify" in text)

    if failures:
        print("release-sign: FAILED (" + "; ".join(failures) + ")")
        return 1
    print("release-sign: static contract holds")
    return 0


if __name__ == "__main__":
    sys.exit(main())
