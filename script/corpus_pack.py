#!/usr/bin/env python3
"""Assemble, verify and replay the portable MWCBS corpus."""

from __future__ import annotations

import argparse
import dataclasses
import io
import json
import os
import re
import stat
import sys
import tempfile
import zipfile
from pathlib import Path

import corpus_report as corpus


FORMAT = "mwcbs-pack-v1"
RULE = {
    "cost_model": "cost-v1",
    "rule_id": "29c4f2e4f979920a",
    "rule_sha256": "29c4f2e4f979920a1ea6f38ee4a2006b3bbed27e9aff6fe7ecf1e13c75fd1055",
}
MAX_ARCHIVE_BYTES = 64 * 1024 * 1024
WASM5_ROOT = ".mooncakes/moonbitlang/wasm5"
LICENSES = {
    "licenses/liwenfuel/LICENSE": (
        "LICENSE", "86460c45017ffacb9aa9e18850fa9fdb036339dc8851125465f4a3f3442fc894",
    ),
    "licenses/wasm5/LICENSE": (
        f"{WASM5_ROOT}/LICENSE", "cfc7749b96f63bd31c3c42b5c471bf756814053e847c10f3eb003417bc523d30",
    ),
    "licenses/wasm5/NOTICE": (
        f"{WASM5_ROOT}/NOTICE", "45ed73b1ac588dca099a87007fb522ea9468123ecd1f328f2d27e0deaa4d0bbb",
    ),
}
MOONBIT_INPUTS = {
    "examples/moonbit_add/moon.mod": "d10edfc4e5eaf000c42ce9168c66fd3aa1e2b3392fa4fe2f50340f8e0502cc79",
    "examples/moonbit_add/lib/moon.pkg": "c70e19c0c98ab3154b1fc3b47bd50da7be7382ec6d3ef34f40a1e537b425ea3a",
    "examples/moonbit_add/lib/lib.mbt": corpus.MOONBIT_SOURCE_SHA,
}
SUPPORT_FILES = {
    "README.md": "docs/MWCBS-PACK.md",
    "runner/corpus_report.py": "script/corpus_report.py",
    "runner/corpus_pack.py": "script/corpus_pack.py",
}


def json_bytes(value) -> bytes:
    return (json.dumps(value, sort_keys=True, ensure_ascii=False, indent=2) + "\n").encode("utf-8")


def unique_object(pairs):
    result = {}
    for key, value in pairs:
        if key in result:
            raise ValueError(f"duplicate JSON key {key}")
        result[key] = value
    return result


def artifact_member(spec: corpus.CaseSpec) -> str:
    return f"artifacts/{spec.artifact_sha256}.wasm"


def case_record(spec: corpus.CaseSpec) -> dict:
    record = dataclasses.asdict(spec)
    record["artifact_member"] = artifact_member(spec)
    record["source_members"] = [
        "sources/" + name for name in (spec.build_inputs or [spec.source_path])
    ]
    record["license_members"] = (["licenses/liwenfuel/LICENSE"] if spec.kind == "moonbit"
                                 else ["licenses/wasm5/LICENSE", "licenses/wasm5/NOTICE"])
    record["recipe"] = {
        "locked-wasm": ["copy"],
        "wat": ["wat2wasm", "<source.wat>", "-o", "<original.wasm>"],
        "wast": ["extract_first_module", "wasm-tools", "parse", "<first-module.wat>", "-o", "<original.wasm>"],
        "moonbit": ["moon", "build", "--target", "wasm"],
    }[spec.kind]
    return record


def locks(specs: list[corpus.CaseSpec]) -> dict[str, str]:
    pinned = {name: digest for name, (_, digest) in LICENSES.items()}
    for path, digest in MOONBIT_INPUTS.items():
        pinned["sources/" + path] = digest
    for spec in specs:
        pinned["sources/" + spec.source_path] = spec.source_sha256
        pinned[artifact_member(spec)] = spec.artifact_sha256
    return pinned


def build_tools(args, root: Path) -> dict[str, str]:
    tools = {
        "moon": corpus.resolve_tool(args.moon, root),
        "wat2wasm": corpus.resolve_tool(args.wat2wasm, root),
        "wasm-tools": corpus.resolve_tool(args.wasm_tools, root),
    }
    missing = [name for name, path in tools.items() if path is None]
    if missing:
        raise ValueError(f"missing build tools: {', '.join(missing)}")
    return tools


def builder_versions(tools: dict[str, str]) -> dict[str, str]:
    versions = {}
    for name, argv in (
        ("moon", ["version", "--all"]),
        ("wat2wasm", ["--version"]),
        ("wasm-tools", ["--version"]),
    ):
        result = corpus.run_command([tools[name], *argv])
        if result.returncode != 0 or not result.stdout.strip():
            raise ValueError(f"cannot identify build tool {name}")
        identity = result.stdout.strip()
        if name == "moon":
            # Moon appends executable paths after the version and build date.
            identity = "\n".join(re.sub(r"(\d{4}-\d{2}-\d{2}\)).*$", r"\1", line)
                                 for line in identity.splitlines())
        versions[name] = identity
    return versions


def read_text_bytes(path: Path) -> bytes:
    return path.read_bytes().replace(b"\r\n", b"\n")


def write_pack(path: Path, members: dict[str, bytes]) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    with tempfile.NamedTemporaryFile(prefix=".mwcbs-", suffix=".zip", dir=path.parent, delete=False) as temp:
        staged = Path(temp.name)
    try:
        with zipfile.ZipFile(staged, "w", compression=zipfile.ZIP_STORED) as archive:
            for name, data in sorted(members.items()):
                info = zipfile.ZipInfo(name, date_time=(1980, 1, 1, 0, 0, 0))
                info.create_system = 3
                info.external_attr = (stat.S_IFREG | 0o644) << 16
                archive.writestr(info, data)
        try:
            # Atomic creation reserves the destination without replacing another pack.
            os.link(staged, path)
        except FileExistsError:
            if path.is_symlink() or not path.is_file() or corpus.sha256_file(path) != corpus.sha256_file(staged):
                raise ValueError(f"destination already contains different data: {path}") from None
    finally:
        staged.unlink()


def build_pack(args) -> None:
    root = Path(args.root).resolve()
    tools = build_tools(args, root)
    specs = corpus.make_specs()
    pinned = locks(specs)
    members = {name: read_text_bytes(root / source) for name, source in SUPPORT_FILES.items()}
    for name, (source, _) in LICENSES.items():
        members[name] = read_text_bytes(root / source)
    for spec in specs:
        for source in spec.build_inputs or [spec.source_path]:
            path = root / source
            members["sources/" + source] = read_text_bytes(path) if spec.kind == "moonbit" else path.read_bytes()
    for name, payload in members.items():
        if name in pinned and corpus.sha256_bytes(payload) != pinned[name]:
            raise ValueError(f"source or license differs from the pinned digest: {name}")
    with tempfile.TemporaryDirectory(prefix="mwcbs-pack-build-") as temporary:
        work = Path(temporary)
        # Build from the exact source bytes that will travel with the corpus.
        source_root = work / "sources"
        extract_sources(members, source_root)
        for spec in specs:
            original, _, error = corpus.prepare_artifact(spec, source_root, work, tools)
            if error:
                raise error
            members[artifact_member(spec)] = original.read_bytes()

    cases = [case_record(spec) for spec in specs]
    members["manifest.json"] = json_bytes({
        "schema_version": FORMAT,
        "rule": RULE,
        "corpus_sha256": corpus.sha256_bytes(json_bytes(cases)),
        "built_with": builder_versions(tools),
        "cases": cases,
        "files": {name: {"bytes": len(data), "sha256": corpus.sha256_bytes(data)}
                  for name, data in sorted(members.items())},
    })
    write_pack(Path(args.pack), members)
    print_verified(load_pack(Path(args.pack)))


def extract_sources(members: dict[str, bytes], root: Path) -> None:
    for name, data in members.items():
        if name.startswith("sources/"):
            dest = root / name.removeprefix("sources/")
            dest.parent.mkdir(parents=True, exist_ok=True)
            dest.write_bytes(data)


class VerifiedPack:
    def __init__(self, data: dict[str, bytes], manifest: dict, digest: str):
        self.data = data
        self.manifest = manifest
        self.digest = digest

    def identity(self) -> dict:
        return {
            "schema_version": FORMAT,
            "archive_sha256": self.digest,
            "manifest_sha256": corpus.sha256_bytes(self.data["manifest.json"]),
            "corpus_sha256": self.manifest["corpus_sha256"],
            "rule": self.manifest["rule"],
            "built_with": self.manifest["built_with"],
        }

    def inventory(self) -> dict:
        count = len(self.manifest["files"])
        return {"scope": FORMAT, "expected": count, "found": count, "closed": True, "missing": [], "unexpected": []}

    def materialize(self, spec: corpus.CaseSpec, work: Path) -> tuple[Path, dict]:
        member = artifact_member(spec)
        path = corpus.case_directory(work, spec) / "original.wasm"
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_bytes(self.data[member])
        return path, {
            "kind": spec.kind,
            "mode": "verified-pack-replay",
            "member": member,
            "source_sha256": spec.source_sha256,
            "artifact_sha256": spec.artifact_sha256,
            "artifact_bytes": len(self.data[member]),
        }


def load_pack(path: Path, expected_sha256: str | None = None) -> VerifiedPack:
    with path.open("rb") as handle:
        raw = handle.read(MAX_ARCHIVE_BYTES + 1)
    if len(raw) > MAX_ARCHIVE_BYTES:
        raise ValueError("archive exceeds the MWCBS size limit")
    digest = corpus.sha256_bytes(raw)
    if expected_sha256 is not None and expected_sha256.lower() != digest:
        raise ValueError("archive SHA-256 does not match the expected digest")
    specs = corpus.make_specs()
    pinned = locks(specs)
    expected = set(pinned) | set(SUPPORT_FILES)
    with zipfile.ZipFile(io.BytesIO(raw), "r") as archive:
        entries = archive.infolist()
        names = {info.filename for info in entries}
        if len(names) != len(entries) or names != expected | {"manifest.json"}:
            raise ValueError("archive contains missing, unexpected or duplicate entries")
        if any(info.compress_type != zipfile.ZIP_STORED or info.is_dir()
               or stat.S_IFMT(info.external_attr >> 16) != stat.S_IFREG for info in entries):
            raise ValueError("archive entries must be ordinary stored files")
        if sum(info.file_size for info in entries) > MAX_ARCHIVE_BYTES:
            raise ValueError("archive payload exceeds the MWCBS size limit")
        data = {name: archive.read(name) for name in sorted(names)}
    manifest = json.loads(data["manifest.json"].decode("utf-8"), object_pairs_hook=unique_object)
    if not isinstance(manifest, dict) or manifest.get("schema_version") != FORMAT:
        raise ValueError("unsupported MWCBS pack format")
    if manifest.get("rule") != RULE:
        raise ValueError("pack rule identity differs from the locked corpus")
    cases = [case_record(spec) for spec in specs]
    if manifest.get("cases") != cases or manifest.get("corpus_sha256") != corpus.sha256_bytes(json_bytes(cases)):
        raise ValueError("case inventory, provenance or expectations differ from the locked corpus")
    versions = manifest.get("built_with")
    if not isinstance(versions, dict) or set(versions) != {"moon", "wat2wasm", "wasm-tools"} or not all(
        isinstance(version, str) and version.strip() for version in versions.values()
    ):
        raise ValueError("missing builder identities")
    files = manifest.get("files")
    if not isinstance(files, dict) or set(files) != expected:
        raise ValueError("manifest file inventory differs from the locked corpus")
    for name, file in files.items():
        payload = data[name]
        actual = corpus.sha256_bytes(payload)
        if (not isinstance(file, dict) or type(file.get("bytes")) is not int
                or file != {"bytes": len(payload), "sha256": actual} or pinned.get(name, actual) != actual):
            raise ValueError(f"archive file identity differs: {name}")
    return VerifiedPack(data, manifest, digest)


def print_verified(pack: VerifiedPack) -> None:
    count = len(pack.manifest["cases"])
    artifacts = len({case["artifact_member"] for case in pack.manifest["cases"]})
    print(f"mwcbs-pack: {count} cases, {artifacts} distinct modules, {len(pack.manifest['files'])} checked files")
    print(f"archive sha256: {pack.digest}")


def verify_rebuild(pack: VerifiedPack, args) -> None:
    root = Path(args.root).resolve()
    tools = build_tools(args, root)
    with tempfile.TemporaryDirectory(prefix="mwcbs-pack-verify-") as temporary:
        work = Path(temporary)
        source_root = work / "sources"
        extract_sources(pack.data, source_root)
        for spec in corpus.make_specs():
            original, _, error = corpus.prepare_artifact(spec, source_root, work, tools)
            if error:
                raise error
            if original.read_bytes() != pack.data[artifact_member(spec)]:
                raise ValueError(f"rebuilt module differs: {spec.case_id}")
    print("mwcbs-pack: rebuilt all modules from packaged sources")


def parser() -> argparse.ArgumentParser:
    cli = argparse.ArgumentParser(description=__doc__)
    sub = cli.add_subparsers(dest="command", required=True)
    build = sub.add_parser("build")
    verify = sub.add_parser("verify")
    replay = sub.add_parser("replay", parents=[corpus.build_parser()], add_help=False)
    replay.set_defaults(out="mwcbs-replay.json", moon="", wat2wasm="")
    for command in (build, verify, replay):
        command.add_argument("pack")
    for command in (build, verify):
        command.add_argument("--root", default=".")
        command.add_argument("--moon", default=os.environ.get("MOON", "moon"))
        command.add_argument("--wat2wasm", default=os.environ.get("WAT2WASM", "wat2wasm"))
        command.add_argument("--wasm-tools", default=(os.environ.get("WASM_TOOLS") or "wasm-tools"))
    verify.add_argument("--rebuild", action="store_true")
    for command in (verify, replay):
        command.add_argument("--sha256", help="expected SHA-256 obtained separately from the ZIP")
    return cli


def main() -> int:
    cli = parser()
    args = cli.parse_args()
    try:
        if args.command == "build":
            build_pack(args)
        else:
            pack = load_pack(Path(args.pack), args.sha256)
            print_verified(pack)
            if args.command == "replay":
                if args.self_test or not 1 <= args.perf_runs <= 100 or args.fuel < 0:
                    cli.error("replay requires 1–100 samples, non-negative fuel and runtime configuration")
                return corpus.run_report(args, Path(args.root).resolve(), replay=pack)
            if args.rebuild:
                verify_rebuild(pack, args)
    except (ValueError, OSError, RuntimeError, zipfile.BadZipFile, corpus.CorpusError) as error:
        print(f"mwcbs-pack: {error}", file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
