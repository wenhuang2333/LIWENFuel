#!/usr/bin/env python3
"""Create or verify the versioned public release asset inventory."""
import argparse
import hashlib
import json
import os
import subprocess
import sys
import tempfile
from datetime import datetime, timezone
from pathlib import Path

SCHEMA_VERSION = "release-assets-v1"
ROLES = {
    "docs/LFS-1.md": "metering-specification",
    "docs/FEATURE-PROFILES.md": "feature-profile",
    "docs/LIA-0.1.md": "interoperability-design",
    "docs/MWCBS.md": "corpus-guide",
    "docs/evidence/corpus.json": "corpus-results",
    "docs/evidence/corpus.md": "corpus-summary",
    "docs/vectors/release/bundle-v1.json": "release-bundle",
    "docs/vectors/version/vector-pack-v1.json": "version-vector-pack",
    "docs/vectors/version/baseline-0.2.0.json": "version-replay-baseline",
    "docs/vectors/failures/vector-pack-v1.json": "failure-vector-pack",
    "examples/add.wasm": "public-vector",
    "examples/lia/lia_adapter.py": "interoperability-adapter",
    "examples/lia/build_report.py": "vector-generator",
    "examples/lia/public-vectors.json": "interoperability-results",
    "examples/lia/public-vectors.md": "interoperability-summary",
    "examples/lia/vectors/fill.wasm": "public-vector",
    "examples/lia/vectors/loop.wasm": "public-vector",
    "examples/lia/vectors/trap.wasm": "public-vector",
    "examples/moonbit_add/moon.mod": "moonbit-example",
    "examples/moonbit_add/lib/moon.pkg": "moonbit-example",
    "examples/moonbit_add/lib/lib.mbt": "moonbit-example",
    "examples/ci_action_demo/moon.mod": "consumer-example",
    "examples/ci_action_demo/lib/moon.pkg": "consumer-example",
    "examples/ci_action_demo/lib/lib.mbt": "consumer-example",
    "examples/ci_action_demo/.github/workflows/audit.yml": "consumer-workflow",
    "examples/ci_action_demo/toolchain/script/install_moonbit.sh": "consumer-toolchain",
    "examples/ci_action_demo/toolchain/script/check-toolchain.sh": "consumer-toolchain",
    "examples/ci_action_demo/toolchain/script/toolchain.lock": "consumer-toolchain",
}


def git(*args, cwd=None):
    result = subprocess.run(["git", *args], cwd=cwd, stdout=subprocess.PIPE, stderr=subprocess.PIPE)
    if result.returncode:
        raise RuntimeError(result.stderr.decode("utf-8", "replace").strip())
    return result.stdout.decode("utf-8", "replace").rstrip()


def dirty_status(root, output):
    status = git("status", "--porcelain", "--untracked-files=all", cwd=root)
    try:
        generated = output.resolve().relative_to(root.resolve()).as_posix()
    except ValueError:
        generated = None
    paths = []
    for line in status.splitlines():
        if not line.strip():
            continue
        path = line[3:].strip().strip('"')
        if path != generated and not path.startswith("docs/evidence/"):
            paths.append(line)
    return bool(paths)


def paths(root):
    selected = set(ROLES)
    selected.update(path.relative_to(root).as_posix() for path in sorted((root / "docs/schema").glob("*.json")))
    required = {
        "docs/LFS-1.md", "docs/FEATURE-PROFILES.md", "docs/LIA-0.1.md", "docs/MWCBS.md",
        "docs/evidence/corpus.json", "docs/evidence/corpus.md",
        "docs/schema/audit-summary.schema.json", "docs/schema/lia-manifest.schema.json",
        "docs/schema/verify-report.schema.json", "docs/vectors/release/bundle-v1.json",
        "docs/vectors/version/vector-pack-v1.json", "docs/vectors/version/baseline-0.2.0.json",
        "examples/lia/lia_adapter.py", "examples/lia/build_report.py",
        "examples/lia/public-vectors.json", "examples/lia/public-vectors.md",
        "examples/lia/vectors/fill.wasm", "examples/lia/vectors/loop.wasm",
        "examples/lia/vectors/trap.wasm",
    }
    missing = required - selected
    if missing:
        raise RuntimeError("missing release assets: " + ", ".join(sorted(missing)))
    return sorted(selected)


def digest(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def build(root, output):
    assets = []
    for relative in paths(root):
        path = root / relative
        if path.is_symlink() or not path.is_file():
            raise RuntimeError(f"release asset is not a regular file: {relative}")
        assets.append({
            "path": relative,
            "role": "cli-json-schema" if relative.startswith("docs/schema/") else ROLES[relative],
            "bytes": path.stat().st_size,
            "sha256": digest(path),
        })
    return {
        "schema_version": SCHEMA_VERSION,
        "generated_at": datetime.now(timezone.utc).isoformat(),
        "source": {"git_sha": git("rev-parse", "HEAD", cwd=root), "dirty": dirty_status(root, output)},
        "assets": assets,
    }


def verify(root, document, output, expected_source=None, check_worktree=True):
    errors = []
    required = {"schema_version", "generated_at", "source", "assets"}
    if not isinstance(document, dict) or set(document) != required:
        return ["release asset fields do not match release-assets-v1"]
    if document["schema_version"] != SCHEMA_VERSION:
        errors.append("unsupported release asset schema")
    source = document["source"]
    if not isinstance(source, dict) or set(source) != {"git_sha", "dirty"}:
        errors.append("invalid release asset source")
    else:
        if source["git_sha"] != (expected_source or git("rev-parse", "HEAD", cwd=root)):
            errors.append("release asset source SHA does not match the expected source")
        if check_worktree and (type(source["dirty"]) is not bool or source["dirty"] != dirty_status(root, output)):
            errors.append("release asset dirty status does not match the worktree")
    expected = paths(root)
    assets = document["assets"]
    if not isinstance(assets, list):
        return errors + ["invalid release asset list"]
    actual = []
    for asset in assets:
        if not isinstance(asset, dict) or set(asset) != {"path", "role", "bytes", "sha256"}:
            errors.append("invalid release asset record")
            continue
        relative = asset["path"]
        if not isinstance(relative, str):
            errors.append("invalid release asset path")
            continue
        actual.append(relative)
        path = root / relative
        if path.is_symlink() or not path.is_file():
            errors.append(f"missing or non-regular release asset: {relative}")
            continue
        if type(asset["bytes"]) is not int or asset["bytes"] != path.stat().st_size:
            errors.append(f"release asset size mismatch: {relative}")
        if asset["sha256"] != digest(path):
            errors.append(f"release asset digest mismatch: {relative}")
        expected_role = "cli-json-schema" if relative.startswith("docs/schema/") else ROLES.get(relative)
        if asset["role"] != expected_role:
            errors.append(f"release asset role mismatch: {relative}")
    if actual != expected:
        errors.append("release asset inventory does not match the selected paths")
    return errors


def atomic_write(path, document):
    path.parent.mkdir(parents=True, exist_ok=True)
    descriptor, temporary = tempfile.mkstemp(prefix=path.name + ".", dir=path.parent)
    try:
        with os.fdopen(descriptor, "w", encoding="utf-8") as stream:
            json.dump(document, stream, ensure_ascii=False, indent=2)
            stream.write("\n")
        os.replace(temporary, path)
    finally:
        if os.path.exists(temporary):
            os.unlink(temporary)


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--output", default="docs/evidence/release-assets.json")
    parser.add_argument("--verify", action="store_true")
    parser.add_argument("--require-clean", action="store_true")
    args = parser.parse_args()
    root = Path.cwd()
    output = Path(args.output)
    if args.verify:
        try:
            document = json.loads(output.read_text(encoding="utf-8"))
        except (OSError, UnicodeError, json.JSONDecodeError) as error:
            print(f"release-assets: unavailable: {error}", file=sys.stderr)
            return 1
        errors = verify(root, document, output)
        if args.require_clean and document.get("source", {}).get("dirty") is not False:
            errors.append("release assets require a clean source tree")
        if errors:
            print("release-assets: " + "; ".join(errors), file=sys.stderr)
            return 1
        print(f"release-assets: {len(document['assets'])} file(s) match sha256; source {document['source']['git_sha']}")
        return 0
    if args.require_clean and dirty_status(root, output):
        print("release-assets: refusing to generate for a dirty source tree", file=sys.stderr)
        return 1
    document = build(root, output)
    atomic_write(output, document)
    print(f"release-assets: wrote {len(document['assets'])} file(s) to {output}")
    return 0


if __name__ == "__main__":
    try:
        sys.exit(main())
    except (OSError, RuntimeError) as error:
        print(f"release-assets: {error}", file=sys.stderr)
        sys.exit(1)
