#!/usr/bin/env python3
import json
import os
import subprocess
import sys
import tempfile
from pathlib import Path

TOOL = Path(__file__).resolve().with_name("release_assets.py")
ENV = os.environ.copy()
ENV.update({
    "GIT_CONFIG_NOSYSTEM": "1",
    "GIT_CONFIG_GLOBAL": os.devnull,
    "GIT_OPTIONAL_LOCKS": "0",
    "GIT_TERMINAL_PROMPT": "0",
})
REQUIRED = [
    "docs/LFS-1.md",
    "docs/FEATURE-PROFILES.md",
    "docs/LIA-0.1.md",
    "docs/MWCBS.md",
    "docs/vectors/release/bundle-v1.json",
    "docs/vectors/failures/vector-pack-v1.json",
    "docs/vectors/version/vector-pack-v1.json",
    "docs/vectors/version/baseline-0.2.0.json",
    "docs/evidence/corpus.json",
    "docs/evidence/corpus.md",
    "docs/schema/audit-summary.schema.json",
    "docs/schema/lia-manifest.schema.json",
    "docs/schema/verify-report.schema.json",
    "examples/add.wasm",
    "examples/lia/lia_adapter.py",
    "examples/lia/build_report.py",
    "examples/lia/public-vectors.json",
    "examples/lia/public-vectors.md",
    "examples/lia/vectors/fill.wasm",
    "examples/lia/vectors/loop.wasm",
    "examples/lia/vectors/trap.wasm",
    "examples/moonbit_add/moon.mod",
    "examples/moonbit_add/lib/moon.pkg",
    "examples/moonbit_add/lib/lib.mbt",
    "examples/ci_action_demo/moon.mod",
    "examples/ci_action_demo/lib/moon.pkg",
    "examples/ci_action_demo/lib/lib.mbt",
    "examples/ci_action_demo/.github/workflows/audit.yml",
    "examples/ci_action_demo/toolchain/script/install_moonbit.sh",
    "examples/ci_action_demo/toolchain/script/check-toolchain.sh",
    "examples/ci_action_demo/toolchain/script/toolchain.lock",
]


def run(root, *args, env=None):
    return subprocess.run(
        [sys.executable, str(TOOL), *args], cwd=root,
        stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True,
        env=ENV if env is None else env, timeout=20,
    )


def command(root, *args, input_text=None):
    return subprocess.run(
        ["git", *args], cwd=root, check=True, input=input_text,
        text=True, stdout=subprocess.PIPE, env=ENV, timeout=20,
    ).stdout.strip()


def initialize(root):
    for relative in REQUIRED:
        path = root / relative
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_text(relative + "\n", encoding="utf-8")
    command(root, "init", "-q")
    command(root, "add", ".")
    tree = command(root, "write-tree")
    commit = command(
        root, "hash-object", "-t", "commit", "-w", "--stdin",
        input_text=(
            f"tree {tree}\n"
            "author Release Test <release@example.invalid> 1700000000 +0000\n"
            "committer Release Test <release@example.invalid> 1700000000 +0000\n\n"
            "fixture\n"
        ),
    )
    command(root, "update-ref", "HEAD", commit)


def expect(root, args, code, needle, env=None):
    result = run(root, *args, env=env)
    if result.returncode != code or needle not in result.stdout:
        raise AssertionError(f"expected exit {code} and {needle!r}, got {result.returncode}: {result.stdout}")
    print(f"ok: {needle}")


def main():
    with tempfile.TemporaryDirectory(prefix="liwenfuel-release-assets-") as temporary:
        root = Path(temporary)
        initialize(root)
        output = "docs/evidence/release-assets.json"
        count = len(REQUIRED)
        expect(root, ("--output", output), 0, f"wrote {count} file(s)")
        expect(root, ("--verify", "--output", output, "--require-clean"), 0, f"{count} file(s) match sha256")

        asset = root / "docs/LFS-1.md"
        asset.write_text("tampered\n", encoding="utf-8")
        expect(root, ("--verify", "--output", output), 1, "release asset digest mismatch: docs/LFS-1.md")
        asset.write_text("docs/LFS-1.md\n", encoding="utf-8")

        extra = root / "docs/schema/extra.schema.json"
        extra.write_text("{}\n", encoding="utf-8")
        expect(root, ("--verify", "--output", output), 1, "inventory does not match")
        extra.unlink()

        (root / "untracked.txt").write_text("dirty\n", encoding="utf-8")
        expect(root, ("--verify", "--output", output, "--require-clean"), 1, "dirty status does not match")
        expect(root, ("--require-clean", "--output", output), 1, "refusing to generate")
        expect(root, ("--output", output), 0, f"wrote {count} file(s)")
        expect(root, ("--verify", "--output", output), 0, f"{count} file(s) match sha256")
        expect(root, ("--verify", "--output", output, "--require-clean"), 1, "require a clean source tree")
        (root / "untracked.txt").unlink()

        document = json.loads((root / output).read_text(encoding="utf-8"))
        document["assets"] = document["assets"][:-1]
        (root / output).write_text(json.dumps(document), encoding="utf-8")
        expect(root, ("--verify", "--output", output), 1, "inventory does not match")
    print("release-assets: 10 cases passed")
    return 0


if __name__ == "__main__":
    sys.exit(main())
