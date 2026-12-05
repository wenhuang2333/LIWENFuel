#!/usr/bin/env python3
"""Exercise the integrity checks against an actual MWCBS corpus pack."""

import json
from pathlib import Path
import sys
import tempfile

import corpus_pack as pack


def require_rejection(operation, message):
    try:
        operation()
    except ValueError as error:
        if message in str(error):
            return
        raise AssertionError(f"expected {message!r}, got {error}") from error
    raise AssertionError(f"expected rejection: {message}")


def verify_failures(source: Path, temporary: Path) -> None:
    original = pack.load_pack(source)
    require_rejection(lambda: pack.load_pack(source, "0" * 64), "archive SHA-256")

    artifact = original.manifest["cases"][0]["artifact_member"]
    missing = dict(original.data)
    del missing[artifact]
    missing_path = temporary / "missing.zip"
    pack.write_pack(missing_path, missing)
    require_rejection(lambda: pack.load_pack(missing_path), "missing, unexpected or duplicate entries")

    modified = dict(original.data)
    modified[artifact] += b"\x00"
    manifest = json.loads(modified["manifest.json"])
    manifest["files"][artifact] = {
        "bytes": len(modified[artifact]),
        "sha256": pack.corpus.sha256_bytes(modified[artifact]),
    }
    modified["manifest.json"] = pack.json_bytes(manifest)
    modified_path = temporary / "module-differs.zip"
    pack.write_pack(modified_path, modified)
    require_rejection(lambda: pack.load_pack(modified_path), "archive file identity differs")

    modified = dict(original.data)
    manifest = json.loads(modified["manifest.json"])
    manifest["cases"][0]["expected"] = "different expectation"
    manifest["corpus_sha256"] = pack.corpus.sha256_bytes(pack.json_bytes(manifest["cases"]))
    modified["manifest.json"] = pack.json_bytes(manifest)
    expectations_path = temporary / "expectations-differ.zip"
    pack.write_pack(expectations_path, modified)
    require_rejection(lambda: pack.load_pack(expectations_path), "case inventory, provenance or expectations")

    copy = temporary / "copy.zip"
    pack.write_pack(copy, original.data)
    pack.write_pack(copy, original.data)
    require_rejection(lambda: pack.write_pack(copy, modified), "destination already contains different data")
    if pack.load_pack(copy).digest != original.digest:
        raise AssertionError("repacking same members changed the original archive")


if __name__ == "__main__":
    if len(sys.argv) != 2:
        sys.exit("usage: corpus_pack_test.py ARCHIVE.zip")
    with tempfile.TemporaryDirectory(prefix="mwcbs-integrity-") as directory:
        verify_failures(Path(sys.argv[1]), Path(directory))
    print("mwcbs-pack: 5 integrity rejection checks and deterministic repack passed")
