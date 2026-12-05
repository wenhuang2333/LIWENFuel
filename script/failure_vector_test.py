#!/usr/bin/env python3
"""Contract test for the failure-vector pack and replay (plan §5).

Usage: python3 script/failure_vector_test.py [--cli PATH]
"""
import argparse
import copy
import hashlib
import json
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
TOOL = ROOT / "script/failure_vector.py"
CORPUS = ROOT / "docs/evidence/corpus.json"
SOURCE = ROOT / ".mooncakes/moonbitlang/wasm5/smith/coverage_reference.wasm"
PACK_SCHEMA = ROOT / "docs/schema/failure-vector-pack.schema.json"
REPLAY_SCHEMA = ROOT / "docs/schema/failure-vector-replay.schema.json"
PACK = ROOT / "docs/vectors/failures/vector-pack-v1.json"
REPLAY = ROOT / "docs/evidence/failure-vector-replay.json"
CHECKS = 0


def case(label, condition, detail=""):
    global CHECKS
    if not condition:
        raise AssertionError(f"{label}: {detail}" if detail else label)
    CHECKS += 1


def check_schema(path, document, label):
    try:
        from jsonschema import Draft202012Validator
    except ImportError:
        return
    schema = json.loads(path.read_text(encoding="utf-8"))
    Draft202012Validator.check_schema(schema)
    errors = list(Draft202012Validator(schema).iter_errors(document))
    case(f"{label} matches its schema", not errors, str(errors[:1]))


def sha(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def run(*argv):
    return subprocess.run(
        [sys.executable, "-B", str(TOOL), *map(str, argv)],
        capture_output=True,
        text=True,
        check=False,
    )


def vector(path="vectors/reject.wasm", code="LF-E002", exit_code=2, vector_id="case:reject"):
    return {
        "id": vector_id,
        "source_path": path,
        "source_sha256": "0" * 64,
        "sha256": "0" * 64,
        "bytes": 1,
        "reason": "GC (any heap type)",
        "error_code": code,
        "expected_exit": exit_code,
        "observed": "LF-E002 GC (any heap type) (at byte 0x25)",
    }


def pack(vectors, source_report_sha="a" * 64):
    return {
        "schema_version": "failure-vector-pack-v1",
        "spec": "LFS-1",
        "source": {
            "report_path": "corpus.json",
            "report_sha256": source_report_sha,
            "generated_at": "2026-12-03T00:00:00Z",
        },
        "vectors": vectors,
    }


def write(path, document):
    path.write_text(json.dumps(document, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument(
        "--cli",
        default=str(ROOT / "_build/native/debug/build/cmd/liwenfuel/liwenfuel.exe"),
    )
    args = parser.parse_args()
    cli = Path(args.cli).resolve()
    for path in (TOOL, CORPUS, SOURCE, PACK_SCHEMA, REPLAY_SCHEMA):
        if not path.is_file():
            raise SystemExit(f"missing component: {path}")
    if sys.platform == "darwin" and not cli.is_file():
        raise SystemExit(f"CLI not found: {cli}")
    wasm_tools = shutil.which("wasm-tools") or "/opt/homebrew/bin/wasm-tools"
    if not Path(wasm_tools).is_file():
        raise SystemExit(f"wasm-tools not found: {wasm_tools}")

    with tempfile.TemporaryDirectory(prefix="liwenfuel-failure-vector-") as directory:
        work = Path(directory)
        root = work / "root"
        (root / "vectors").mkdir(parents=True)
        copied = root / "vectors/reject.wasm"
        shutil.copyfile(SOURCE, copied)
        good = vector()
        good["source_sha256"] = sha(copied)
        good["sha256"] = sha(copied)
        good["bytes"] = copied.stat().st_size
        good_pack = work / "pack.json"
        write(good_pack, pack([good]))

        result = run("replay", "--pack", good_pack, "--root", root, "--cli", cli, "--out", work / "match.json")
        case("matching vector replays", result.returncode == 0, result.stderr)
        match = json.loads((work / "match.json").read_text(encoding="utf-8"))
        check_schema(REPLAY_SCHEMA, match, "matching replay")
        case(
            "matching summary counts one vector",
            match["summary"]["total"] == 1
            and match["summary"]["matched"] == 1
            and match["summary"]["by_status"] == {"match": 1},
        )
        case(
            "matching replay records the observed rejection",
            match["vectors"][0]["observed"]["exit"] == 2
            and match["vectors"][0]["observed"]["error_code"] == "LF-E002",
        )
        case(
            "matching replay binds the CLI digest",
            match["tool"]["sha256"] == sha(cli),
        )

        result = run("replay", "--pack", good_pack, "--root", root, "--cli", cli)
        case("stdout mode prints the replay", result.returncode == 0 and '"schema_version"' in result.stdout)
        case("stdout summary names the counts", "failure-vector:" in result.stderr)

        # Artifact digest mismatch must stop before running the CLI.
        tampered = root / "tampered"
        tampered.mkdir()
        (tampered / "vectors").mkdir()
        tampered_file = tampered / "vectors/reject.wasm"
        shutil.copyfile(copied, tampered_file)
        with tampered_file.open("ab") as handle:
            handle.write(b"\x00")
        result = run("replay", "--pack", good_pack, "--root", tampered, "--cli", cli, "--out", work / "tampered.json")
        case("changed artifact is refused", result.returncode == 1, result.stderr)
        tampered_record = json.loads((work / "tampered.json").read_text(encoding="utf-8"))
        case(
            "changed artifact is classified",
            tampered_record["vectors"][0]["status"] == "artifact-changed"
            and tampered_record["summary"]["artifact_changed"] == 1,
        )

        missing_root = work / "missing"
        missing_root.mkdir()
        result = run("replay", "--pack", good_pack, "--root", missing_root, "--cli", cli, "--out", work / "missing.json")
        case("missing artifact is refused", result.returncode == 1)
        missing_record = json.loads((work / "missing.json").read_text(encoding="utf-8"))
        case("missing artifact is classified", missing_record["vectors"][0]["status"] == "missing")

        wrong_code = copy.deepcopy(good)
        wrong_code["error_code"] = "LF-E001"
        wrong_code_pack = work / "wrong-code.json"
        write(wrong_code_pack, pack([wrong_code]))
        result = run("replay", "--pack", wrong_code_pack, "--root", root, "--cli", cli, "--out", work / "wrong-code-replay.json")
        case("wrong expected code is a mismatch", result.returncode == 1)
        case(
            "mismatch keeps the observed code",
            json.loads((work / "wrong-code-replay.json").read_text(encoding="utf-8"))["vectors"][0]["observed"]["error_code"] == "LF-E002",
        )

        wrong_exit = copy.deepcopy(good)
        wrong_exit["expected_exit"] = 1
        wrong_exit_pack = work / "wrong-exit.json"
        write(wrong_exit_pack, pack([wrong_exit]))
        result = run("replay", "--pack", wrong_exit_pack, "--root", root, "--cli", cli)
        case("wrong expected exit is a mismatch", result.returncode == 1)

        bad_wast = root / "vectors/bad.wast"
        bad_wast.write_text("(module (func\n", encoding="utf-8")
        bad_vector = vector(path="vectors/bad.wast", vector_id="case:bad-wast")
        bad_vector["source_sha256"] = sha(bad_wast)
        bad_vector["build"] = {"kind": "wast-first-module"}
        bad_pack = work / "bad-wast-pack.json"
        write(bad_pack, pack([bad_vector]))
        result = run(
            "replay", "--pack", bad_pack, "--root", root,
            "--wasm-tools", wasm_tools, "--cli", cli,
            "--out", work / "bad-wast-replay.json",
        )
        case("unparseable WAST is a build failure", result.returncode == 1, result.stderr)
        bad_replay = json.loads((work / "bad-wast-replay.json").read_text(encoding="utf-8"))
        case(
            "build failure is classified",
            bad_replay["vectors"][0]["status"] == "build-failed"
            and bad_replay["summary"]["build_failed"] == 1,
        )
        result = run(
            "replay", "--pack", bad_pack, "--root", root,
            "--wasm-tools", work / "absent-wasm-tools", "--cli", cli,
        )
        case("missing wasm-tools is rejected", result.returncode == 2, result.stderr)

        malformed = work / "malformed.json"
        malformed.write_text("{not json\n", encoding="utf-8")
        result = run("replay", "--pack", malformed, "--root", root, "--cli", cli)
        case("malformed pack is rejected", result.returncode == 2, result.stderr)

        wrong_schema = copy.deepcopy(pack([good]))
        wrong_schema["schema_version"] = "failure-vector-pack-v2"
        wrong_schema_path = work / "wrong-schema.json"
        write(wrong_schema_path, wrong_schema)
        result = run("replay", "--pack", wrong_schema_path, "--root", root, "--cli", cli)
        case("wrong pack schema is rejected", result.returncode == 2)

        duplicate = pack([good, copy.deepcopy(good)])
        duplicate_path = work / "duplicate.json"
        write(duplicate_path, duplicate)
        result = run("replay", "--pack", duplicate_path, "--root", root, "--cli", cli)
        case("duplicate vector id is rejected", result.returncode == 2)

        missing_field = copy.deepcopy(good)
        del missing_field["observed"]
        missing_field_path = work / "missing-field.json"
        write(missing_field_path, pack([missing_field]))
        result = run("replay", "--pack", missing_field_path, "--root", root, "--cli", cli)
        case("missing vector field is rejected", result.returncode == 2)

        traversal = copy.deepcopy(good)
        traversal["source_path"] = "../outside.wasm"
        traversal_path = work / "traversal.json"
        write(traversal_path, pack([traversal]))
        result = run("replay", "--pack", traversal_path, "--root", root, "--cli", cli)
        case("path traversal is rejected", result.returncode == 2, result.stderr)

        absolute = copy.deepcopy(good)
        absolute["source_path"] = str(SOURCE)
        absolute_path = work / "absolute.json"
        write(absolute_path, pack([absolute]))
        result = run("replay", "--pack", absolute_path, "--root", root, "--cli", cli)
        case("absolute vector path is rejected", result.returncode == 2)

        fake_cli = work / "fake-liwenfuel"
        fake_cli.write_text("#!/bin/sh\nexit 1\n", encoding="utf-8")
        fake_cli.chmod(0o755)
        result = run("replay", "--pack", good_pack, "--root", root, "--cli", fake_cli)
        case("unusable CLI is rejected", result.returncode == 2, result.stderr)

        result = run("record", "--corpus", work / "absent.json", "--root", root, "--out", work / "absent-pack.json")
        case("missing corpus report is rejected", result.returncode == 2, result.stderr)

        empty_root = work / "empty-root"
        empty_root.mkdir()
        result = run("record", "--corpus", CORPUS, "--root", empty_root, "--out", work / "empty-pack.json")
        case("record requires the vector sources", result.returncode == 2, result.stderr)

        # Real corpus pack and replay.
        result = run("record", "--corpus", CORPUS, "--root", ROOT, "--wasm-tools", wasm_tools, "--out", work / "real-pack.json")
        case("real corpus exports the failure vectors", result.returncode == 0, result.stderr)
        real_pack = json.loads((work / "real-pack.json").read_text(encoding="utf-8"))
        check_schema(PACK_SCHEMA, real_pack, "real pack")
        case(
            "real pack contains four vectors",
            len(real_pack["vectors"]) == 4,
            str(len(real_pack["vectors"])),
        )
        case(
            "real pack binds the corpus digest",
            real_pack["source"]["report_sha256"] == sha(CORPUS),
        )
        case(
            "real pack keeps relative paths",
            all(not Path(item["source_path"]).is_absolute() for item in real_pack["vectors"]),
        )

        result = run("record", "--corpus", CORPUS, "--root", ROOT, "--wasm-tools", wasm_tools, "--out", work / "real-pack-2.json")
        case("real pack rebuild is deterministic",
             (work / "real-pack.json").read_bytes() == (work / "real-pack-2.json").read_bytes())

        result = run("replay", "--pack", work / "real-pack.json", "--root", ROOT, "--wasm-tools", wasm_tools, "--cli", cli, "--out", work / "real-replay.json")
        case("real failure vectors replay", result.returncode == 0, result.stderr)
        real_replay = json.loads((work / "real-replay.json").read_text(encoding="utf-8"))
        check_schema(REPLAY_SCHEMA, real_replay, "real replay")
        case(
            "real replay matches every vector",
            real_replay["summary"]["matched"] == 4
            and real_replay["summary"]["by_status"] == {"match": 4},
            str(real_replay["summary"]),
        )

    if PACK.is_file() and REPLAY.is_file():
        checked_pack = json.loads(PACK.read_text(encoding="utf-8"))
        checked_replay = json.loads(REPLAY.read_text(encoding="utf-8"))
        check_schema(PACK_SCHEMA, checked_pack, "checked-in pack")
        check_schema(REPLAY_SCHEMA, checked_replay, "checked-in replay")
        result = run("replay", "--pack", PACK, "--root", ROOT, "--wasm-tools", wasm_tools, "--cli", cli)
        case("checked-in pack replays", result.returncode == 0, result.stderr)

    print(f"failure-vector: {CHECKS} checks passed")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
