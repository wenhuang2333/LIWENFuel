#!/usr/bin/env python3
"""Export and replay the corpus's declared-unsupported failure vectors (plan §5).

The pack is derived from a `mwcb-report-v1` report. It contains no module
bytes, only the pinned relative source path, SHA-256 and expected rejection,
so the same pack can travel with a MoonBit project and replay against a pinned
dependency tree. Replay first verifies the artifact digest, then runs
`inspect` and compares the exit code and stable error code.

Commands:
  record  --corpus REPORT --root DIR --out PACK
  replay  --pack PACK --root DIR --cli CLI [--out REPORT]
"""
from __future__ import annotations

import argparse
import hashlib
import json
import os
import re
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path
from typing import Any

sys.path.insert(0, str(Path(__file__).resolve().parent))
from corpus_report import extract_first_module

REPORT_SCHEMA = "mwcb-report-v1"
PACK_SCHEMA = "failure-vector-pack-v1"
REPLAY_SCHEMA = "failure-vector-replay-v1"
ERROR_CODE = re.compile(r"LF-E\d{3}")


class FailureVectorError(Exception):
    def __init__(self, message: str) -> None:
        super().__init__(message)
        self.message = message


def sha256_file(path: Path) -> str:
    digest = hashlib.sha256()
    with open(path, "rb") as handle:
        for chunk in iter(lambda: handle.read(1 << 20), b""):
            digest.update(chunk)
    return digest.hexdigest()


def display_path(path: Path, root: Path) -> str:
    try:
        return path.resolve().relative_to(root.resolve()).as_posix()
    except ValueError:
        return "<external>/" + path.name


def atomic_write(path: Path, text: str) -> None:
    directory = path.parent
    if not directory.is_dir():
        raise FailureVectorError(f"output directory does not exist: {directory}")
    handle = tempfile.NamedTemporaryFile(
        "w", encoding="utf-8", dir=directory, prefix=path.name + ".", suffix=".tmp", delete=False
    )
    try:
        handle.write(text)
        handle.flush()
        os.fsync(handle.fileno())
        handle.close()
        os.replace(handle.name, path)
    except OSError:
        try:
            os.unlink(handle.name)
        except OSError:
            pass
        raise


def resolve_source(root: Path, source_path: str) -> Path:
    relative = Path(source_path)
    if relative.is_absolute() or ".." in relative.parts:
        raise FailureVectorError(f"vector path must stay under the root: {source_path}")
    return root / relative


def load_corpus(path: Path) -> tuple[dict[str, Any], bytes]:
    try:
        raw = path.read_bytes()
    except OSError as exc:
        raise FailureVectorError(f"cannot read corpus report: {exc}") from exc
    try:
        document = json.loads(raw.decode("utf-8"))
    except (UnicodeDecodeError, json.JSONDecodeError) as exc:
        raise FailureVectorError(f"corpus report is not valid JSON: {exc}") from exc
    if not isinstance(document, dict) or document.get("schema_version") != REPORT_SCHEMA:
        raise FailureVectorError(f"corpus report schema_version must be {REPORT_SCHEMA}")
    assets = document.get("regression_assets")
    if not isinstance(assets, list) or not assets:
        raise FailureVectorError("corpus report has no regression_assets array")
    return document, raw


def resolve_tool(value: str | None) -> str | None:
    if not value:
        return None
    found = shutil.which(value)
    return found or (value if Path(value).is_file() else None)


def build_wast_module(source: Path, wasm_tools: str | None, work: Path) -> Path:
    if not wasm_tools:
        raise FailureVectorError("wasm-tools is required for a WAST vector")
    try:
        text = source.read_text(encoding="utf-8")
    except (OSError, UnicodeError) as exc:
        raise FailureVectorError(f"cannot read WAST source: {exc}") from exc
    try:
        module_wat, _line = extract_first_module(text)
    except Exception as exc:
        raise FailureVectorError(f"cannot extract the first WAST module: {exc}") from exc
    wat = work / "first-module.wat"
    wasm = work / "original.wasm"
    wat.write_text(module_wat, encoding="utf-8")
    result = subprocess.run(
        [wasm_tools, "parse", str(wat), "-o", str(wasm)],
        capture_output=True,
        text=True,
        check=False,
    )
    if result.returncode != 0 or not wasm.is_file():
        raise FailureVectorError(
            f"wasm-tools parse failed: {first_line(result.stdout + result.stderr)}"
        )
    return wasm


def pack_record(corpus_path: Path, root: Path, wasm_tools: str | None = None) -> dict[str, Any]:
    document, raw = load_corpus(corpus_path)
    vectors: list[dict[str, Any]] = []
    ids: set[str] = set()
    for index, asset in enumerate(document["regression_assets"]):
        if not isinstance(asset, dict):
            raise FailureVectorError(f"regression asset {index} must be an object")
        for field in (
            "id", "source_path", "original_sha256", "reason",
            "error_code", "expected_exit", "observed",
        ):
            if field not in asset:
                raise FailureVectorError(f"regression asset {index} has no {field}")
        vector_id = asset["id"]
        if not isinstance(vector_id, str) or not vector_id:
            raise FailureVectorError(f"regression asset {index} has no string id")
        if vector_id in ids:
            raise FailureVectorError(f"corpus report repeats regression asset id {vector_id}")
        ids.add(vector_id)
        source = resolve_source(root, asset["source_path"])
        if not source.is_file():
            raise FailureVectorError(f"failure vector source is missing: {asset['source_path']}")
        source_digest = sha256_file(source)
        build: dict[str, Any] | None = None
        if source_digest == asset["original_sha256"]:
            module_digest = source_digest
            module_bytes = source.stat().st_size
        elif source.suffix == ".wast":
            with tempfile.TemporaryDirectory(prefix="liwenfuel-wast-record-") as directory:
                module = build_wast_module(source, wasm_tools, Path(directory))
                module_digest = sha256_file(module)
                module_bytes = module.stat().st_size
            if module_digest != asset["original_sha256"]:
                raise FailureVectorError(
                    f"failure vector module digest changed: {asset['source_path']}"
                )
            build = {"kind": "wast-first-module"}
        else:
            raise FailureVectorError(
                f"failure vector digest changed: {asset['source_path']}"
            )
        if asset["error_code"] != "LF-E002":
            raise FailureVectorError(
                f"failure vector {vector_id} is not a declared LF-E002 rejection"
            )
        if not isinstance(asset["expected_exit"], int) or asset["expected_exit"] != 2:
            raise FailureVectorError(f"failure vector {vector_id} must expect exit 2")
        vector = {
            "id": vector_id,
            "source_path": asset["source_path"],
            "source_sha256": source_digest,
            "sha256": module_digest,
            "bytes": module_bytes,
            "reason": asset["reason"],
            "error_code": asset["error_code"],
            "expected_exit": asset["expected_exit"],
            "observed": asset["observed"],
        }
        if build is not None:
            vector["build"] = build
        vectors.append(vector)
    return {
        "schema_version": PACK_SCHEMA,
        "spec": "LFS-1",
        "source": {
            "report_path": display_path(corpus_path, root),
            "report_sha256": hashlib.sha256(raw).hexdigest(),
            "generated_at": document.get("generated_at"),
        },
        "vectors": sorted(vectors, key=lambda item: item["id"]),
    }


def load_pack(path: Path, root: Path) -> dict[str, Any]:
    try:
        raw = path.read_bytes()
    except OSError as exc:
        raise FailureVectorError(f"cannot read failure vector pack: {exc}") from exc
    try:
        document = json.loads(raw.decode("utf-8"))
    except (UnicodeDecodeError, json.JSONDecodeError) as exc:
        raise FailureVectorError(f"failure vector pack is not valid JSON: {exc}") from exc
    if not isinstance(document, dict) or document.get("schema_version") != PACK_SCHEMA:
        raise FailureVectorError(f"pack schema_version must be {PACK_SCHEMA}")
    source = document.get("source")
    if not isinstance(source, dict) or not isinstance(source.get("report_sha256"), str):
        raise FailureVectorError("pack has no source.report_sha256")
    vectors = document.get("vectors")
    if not isinstance(vectors, list) or not vectors:
        raise FailureVectorError("pack has no vectors array")
    by_id: dict[str, dict[str, Any]] = {}
    for index, vector in enumerate(vectors):
        if not isinstance(vector, dict):
            raise FailureVectorError(f"vector {index} must be an object")
        for field in (
            "id", "source_path", "source_sha256", "sha256", "bytes", "reason",
            "error_code", "expected_exit", "observed",
        ):
            if field not in vector:
                raise FailureVectorError(f"vector {index} has no {field}")
        vector_id = vector["id"]
        if not isinstance(vector_id, str) or not vector_id:
            raise FailureVectorError(f"vector {index} has no string id")
        if vector_id in by_id:
            raise FailureVectorError(f"pack repeats vector id {vector_id}")
        if not isinstance(vector["expected_exit"], int):
            raise FailureVectorError(f"vector {vector_id} expected_exit must be an integer")
        if not isinstance(vector["error_code"], str) or not ERROR_CODE.fullmatch(vector["error_code"]):
            raise FailureVectorError(f"vector {vector_id} error_code is not LF-E###")
        build = vector.get("build")
        if build is not None and (
            not isinstance(build, dict) or build.get("kind") != "wast-first-module"
        ):
            raise FailureVectorError(f"vector {vector_id} has an unknown build kind")
        by_id[vector_id] = vector
    return {
        "path": display_path(path, root),
        "sha256": hashlib.sha256(raw).hexdigest(),
        "source": source,
        "vectors": by_id,
        "count": len(by_id),
    }


def first_line(text: str) -> str:
    lines = [line.strip() for line in text.splitlines() if line.strip()]
    return lines[0] if lines else ""


def observed_error_code(text: str) -> str | None:
    match = ERROR_CODE.search(text)
    return match.group(0) if match else None


def replay_record(
    pack_path: Path, root: Path, cli: Path, wasm_tools: str | None = None
) -> dict[str, Any]:
    pack = load_pack(pack_path, root)
    if not cli.is_file() or not os.access(cli, os.X_OK):
        raise FailureVectorError(f"CLI is not executable: {cli}")
    version = subprocess.run([cli, "--version"], capture_output=True, text=True, check=False)
    if version.returncode != 0:
        raise FailureVectorError(f"CLI is not usable: {cli}")
    if any(vector.get("build") for vector in pack["vectors"].values()) and not wasm_tools:
        raise FailureVectorError("wasm-tools is required for a WAST vector")
    status_counts = {
        name: 0
        for name in ("match", "mismatch", "missing", "artifact-changed", "build-failed")
    }
    results: list[dict[str, Any]] = []
    for vector_id in sorted(pack["vectors"]):
        vector = pack["vectors"][vector_id]
        source = resolve_source(root, vector["source_path"])
        module: Path | None = None
        temporary: str | None = None
        status = "match"
        error_line: str | None = None
        if not source.is_file():
            status = "missing"
        elif sha256_file(source) != vector["source_sha256"]:
            status = "artifact-changed"
        elif vector.get("build"):
            temporary = tempfile.mkdtemp(prefix="liwenfuel-wast-replay-")
            try:
                module = build_wast_module(source, wasm_tools, Path(temporary))
            except FailureVectorError as exc:
                status = "build-failed"
                error_line = exc.message
            else:
                if sha256_file(module) != vector["sha256"]:
                    status = "artifact-changed"
                    module = None
        else:
            module = source
        observed = {"exit": None, "error_code": None, "first_line": error_line}
        if status == "match" and module is not None:
            result = subprocess.run(
                [cli, "inspect", module], capture_output=True, text=True, check=False
            )
            text = result.stdout + result.stderr
            code = observed_error_code(text)
            if result.returncode == vector["expected_exit"] and code == vector["error_code"]:
                status = "match"
            else:
                status = "mismatch"
            observed = {
                "exit": result.returncode,
                "error_code": code,
                "first_line": first_line(text),
            }
        if temporary is not None:
            shutil.rmtree(temporary, ignore_errors=True)
        status_counts[status] += 1
        results.append(
            {
                "id": vector_id,
                "source_path": vector["source_path"],
                "expected": {
                    "exit": vector["expected_exit"],
                    "error_code": vector["error_code"],
                },
                "observed": observed,
                "status": status,
            }
        )
    matched = status_counts["match"]
    return {
        "schema_version": REPLAY_SCHEMA,
        "spec": "LFS-1",
        "pack": {"path": pack["path"], "sha256": pack["sha256"]},
        "tool": {
            "version": first_line(version.stdout + version.stderr),
            "sha256": sha256_file(cli),
        },
        "summary": {
            "total": pack["count"],
            "matched": matched,
            "mismatched": status_counts["mismatch"],
            "missing": status_counts["missing"],
            "artifact_changed": status_counts["artifact-changed"],
            "build_failed": status_counts["build-failed"],
            "by_status": {name: status_counts[name] for name in status_counts if status_counts[name]},
        },
        "vectors": results,
    }


def summarize(record: dict[str, Any]) -> str:
    summary = record["summary"]
    categories = ", ".join(
        f"{name}={count}" for name, count in summary["by_status"].items()
    ) or "none"
    return (
        f"failure-vector: {summary['total']} vector(s), {summary['matched']} matched, "
        f"{summary['mismatched']} mismatched, {summary['missing']} missing, "
        f"{summary['artifact_changed']} artifact-changed, "
        f"{summary['build_failed']} build-failed; statuses: {categories}"
    )


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    sub = parser.add_subparsers(dest="command", required=True)
    tool_default = os.environ.get("WASM_TOOLS")
    record = sub.add_parser("record")
    record.add_argument("--corpus", required=True)
    record.add_argument("--root", default=".")
    record.add_argument("--wasm-tools", default=tool_default)
    record.add_argument("--out", required=True)
    replay = sub.add_parser("replay")
    replay.add_argument("--pack", required=True)
    replay.add_argument("--root", default=".")
    replay.add_argument("--wasm-tools", default=tool_default)
    replay.add_argument("--cli", required=True)
    replay.add_argument("--out")
    args = parser.parse_args(argv)
    try:
        if args.command == "record":
            document = pack_record(
                Path(args.corpus), Path(args.root), resolve_tool(args.wasm_tools)
            )
            atomic_write(
                Path(args.out),
                json.dumps(document, ensure_ascii=False, indent=2) + "\n",
            )
            print(f"failure-vector: wrote {args.out} ({len(document['vectors'])} vector(s))")
            return 0
        record_document = replay_record(
            Path(args.pack),
            Path(args.root),
            Path(args.cli),
            resolve_tool(args.wasm_tools),
        )
    except FailureVectorError as exc:
        print(f"failure-vector: {exc.message}", file=sys.stderr)
        return 2
    text = json.dumps(record_document, ensure_ascii=False, indent=2) + "\n"
    if args.out:
        try:
            atomic_write(Path(args.out), text)
        except (FailureVectorError, OSError) as exc:
            message = getattr(exc, "message", f"cannot write output: {exc}")
            print(f"failure-vector: {message}", file=sys.stderr)
            return 2
    else:
        print(text, end="")
    print(summarize(record_document), file=sys.stderr)
    return 0 if record_document["summary"]["by_status"] == {"match": record_document["summary"]["total"]} else 1


if __name__ == "__main__":
    raise SystemExit(main())
