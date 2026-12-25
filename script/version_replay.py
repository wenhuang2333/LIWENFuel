#!/usr/bin/env python3
"""Replay one portable MWCBS vector pack on a recorded baseline and a candidate CLI.

`record` runs a CLI over a version-vector-pack-v1 and writes a
version-replay-record-v1 baseline. `compare` replays the same pack on another
CLI and classifies every difference against that baseline. Categories are the
four required by the long-term plan §6.3: input-domain, rule,
observation-capability and specification-ambiguity. Raw stdout and stderr are
kept on both sides so a divergence can be reviewed without re-running either
version. The baseline is never rewritten by `compare`.

Usage:
  python3 script/version_replay.py record  --cli FILE --pack FILE [--out FILE]
  python3 script/version_replay.py compare --cli FILE --pack FILE --baseline FILE [--out FILE]

Exit: 0 all probes agree; 1 at least one divergence; 2 malformed input or CLI.
"""
import argparse
import hashlib
import json
import os
import platform
import re
import subprocess
import sys
import tempfile
from pathlib import Path, PurePosixPath

RECORD_SCHEMA = "version-replay-record-v1"
COMPARISON_SCHEMA = "version-replay-comparison-v1"
PACK_SCHEMA = "version-vector-pack-v1"
SHA256 = re.compile(r"^[0-9a-f]{64}$")
ID = re.compile(r"^[a-z0-9][a-z0-9._-]{0,63}$")
RULE_ID = re.compile(r"^[0-9a-f]{16}$")

VERIFY_FIELDS = (
    "schema_version",
    "ok",
    "verification_level",
    "erased_sha256",
    "violations",
    "stats",
)
RUN_FIELDS = (
    "schema_version",
    "engine",
    "adapter_capability",
    "instance_lifecycle",
    "budget_set",
    "fuel_before",
    "fuel_after",
    "fuel_used",
    "status",
    "class",
    "trapped",
    "result",
)
CATEGORIES = (
    "input-domain",
    "rule",
    "observation-capability",
    "specification-ambiguity",
)


class Failure(Exception):
    pass


def fail(message):
    raise Failure(message)


def reject_constant(value):
    raise ValueError(f"non-JSON numeric constant: {value}")


def no_duplicates(pairs):
    result = {}
    for key, value in pairs:
        if key in result:
            raise ValueError(f"duplicate key {key}")
        result[key] = value
    return result


def load_json(path, label):
    try:
        return json.loads(
            Path(path).read_bytes().decode("utf-8"),
            parse_constant=reject_constant,
            object_pairs_hook=no_duplicates,
        )
    except (OSError, UnicodeError, ValueError) as error:
        fail(f"cannot read {label}: {error}")


def digest_bytes(data):
    return hashlib.sha256(data).hexdigest()


def digest_file(path):
    return digest_bytes(Path(path).read_bytes())


def regular_file(path, label):
    path = Path(path)
    if path.is_symlink() or not path.is_file():
        fail(f"{label} is not a regular file: {path}")
    return path


def inside(root, relative, label):
    if (
        not isinstance(relative, str)
        or not relative
        or relative.startswith(("/", "\\"))
        or re.match(r"^[A-Za-z]:", relative)
        or ".." in PurePosixPath(relative).parts
    ):
        fail(f"{label} is not a repository-relative path: {relative!r}")
    raw = root / relative
    if raw.is_symlink():
        fail(f"{label} is a symbolic link: {relative}")
    path = raw.resolve()
    try:
        path.relative_to(root)
    except ValueError:
        fail(f"{label} escapes the replay root: {relative}")
    return regular_file(path, label)


def strict_keys(value, keys, label):
    if not isinstance(value, dict) or set(value) != set(keys):
        fail(f"{label} fields do not match its schema")
    return value


def sha_field(value, label):
    if not isinstance(value, str) or not SHA256.fullmatch(value):
        fail(f"{label} is not a lower-case SHA-256")


def integer_field(value, label, low=0, high=2**63 - 1):
    if type(value) is not int or value < low or value > high:
        fail(f"{label} is not an integer in range")


def text_field(value, label):
    if not isinstance(value, str):
        fail(f"{label} is not a string")


def load_pack(path, root):
    # The pack itself is addressed like every other script input: relative to
    # the caller's working directory. Module paths inside it are relative to
    # --root and checked by inside().
    pack_path = regular_file(Path(path).resolve(), "vector pack")
    document = load_json(pack_path, "vector pack")
    strict_keys(document, ("schema_version", "vectors"), "vector pack")
    if document["schema_version"] != PACK_SCHEMA:
        fail(f"unsupported vector pack schema: {document['schema_version']!r}")
    vectors = document["vectors"]
    if not isinstance(vectors, list) or not 1 <= len(vectors) <= 100:
        fail("vector pack must declare 1 to 100 vectors")
    seen = set()
    parsed = []
    for index, vector in enumerate(vectors):
        label = f"vector[{index}]"
        strict_keys(
            vector,
            ("id", "module", "sha256", "bytes", "export", "arguments", "fuel"),
            label,
        )
        vector_id = vector["id"]
        if not isinstance(vector_id, str) or not ID.fullmatch(vector_id):
            fail(f"{label} id is invalid")
        if vector_id in seen:
            fail(f"duplicate vector id: {vector_id}")
        seen.add(vector_id)
        module = inside(root, vector["module"], f"{label} module")
        sha_field(vector["sha256"], f"{label} sha256")
        if digest_file(module) != vector["sha256"]:
            fail(f"{label} module digest does not match: {vector['module']}")
        integer_field(vector["bytes"], f"{label} bytes", 0, 2**30)
        if module.stat().st_size != vector["bytes"]:
            fail(f"{label} module size does not match: {vector['module']}")
        text_field(vector["export"], f"{label} export")
        if not vector["export"]:
            fail(f"{label} export is empty")
        arguments = vector["arguments"]
        if not isinstance(arguments, list) or len(arguments) > 64:
            fail(f"{label} arguments are invalid")
        for argument in arguments:
            if not isinstance(argument, str) or not re.fullmatch(r"0|[1-9][0-9]{0,9}", argument):
                fail(f"{label} argument is not an unsigned decimal i32")
            if int(argument) > 4294967295:
                fail(f"{label} argument exceeds u32: {argument}")
        integer_field(vector["fuel"], f"{label} fuel", 1, 4611686018427387903)
        parsed.append(vector)
    pack_sha = digest_file(pack_path)
    return document, parsed, pack_path, pack_sha


def invoke(argv, timeout=120):
    try:
        completed = subprocess.run(
            [str(item) for item in argv],
            capture_output=True,
            text=True,
            timeout=timeout,
            check=False,
        )
        code = completed.returncode
        if code < 0:
            code = None
        return {"exit": code, "stdout": completed.stdout, "stderr": completed.stderr}
    except subprocess.TimeoutExpired:
        return {"exit": None, "stdout": "", "stderr": f"timed out after {timeout}s"}
    except OSError as error:
        return {"exit": None, "stdout": "", "stderr": str(error)}


def parse_report(text):
    if not isinstance(text, str) or not text.strip():
        return None
    try:
        document = json.loads(
            text,
            parse_constant=reject_constant,
            object_pairs_hook=no_duplicates,
        )
    except (ValueError, RecursionError):
        return None
    return document if isinstance(document, dict) else None


def tool_identity(cli):
    regular_file(cli, "CLI")
    if not os.access(cli, os.X_OK):
        fail(f"CLI is not executable: {cli}")
    version = invoke([cli, "--version"], timeout=30)
    version_text = (version["stdout"] or version["stderr"]).strip()
    if version["exit"] != 0 or ("(LFS-1)" not in version_text and "(LFS-1/LFS-2)" not in version_text):
        fail(f"CLI does not report an LFS-1/LFS-2 version: {version_text!r}")
    return {"version": version_text, "sha256": digest_file(cli)}


def identity_probe(cli):
    result = invoke([cli, "spec"], timeout=60)
    report = None
    if result["exit"] == 0:
        document = parse_report(result["stdout"])
        if (
            isinstance(document, dict)
            and isinstance(document.get("cost_model"), str)
            and isinstance(document.get("rule_id"), str)
            and RULE_ID.fullmatch(document["rule_id"])
            and isinstance(document.get("rule_sha256"), str)
            and SHA256.fullmatch(document["rule_sha256"])
        ):
            report = {
                "cost_model": document["cost_model"],
                "rule_id": document["rule_id"],
                "rule_sha256": document["rule_sha256"],
            }
    return {"exit": result["exit"], "report": report}


def environment(engine):
    node = "unavailable"
    version = invoke(["node", "--version"], timeout=30) if _which("node") else None
    if version is not None and version["exit"] == 0:
        node = (version["stdout"] or version["stderr"]).strip() or "unavailable"
    return {"engine": engine, "node": node, "platform": platform.system().lower()}


def _which(name):
    from shutil import which

    return which(name)


def sanitize(text, root, work):
    # Probe paths are temporary by construction. Normalizing them to <root>
    # and <work> keeps records reviewable and byte-identical across re-runs;
    # parsed reports and exit codes are unaffected.
    return text.replace(str(work), "<work>").replace(str(root), "<root>")


def probe_case(cli, vector, root, work, engine):
    module = inside(root, vector["module"], f"vector {vector['id']} module")
    metered = work / f"{vector['id']}.metered.wasm"
    if metered.exists() or metered.is_symlink():
        metered.unlink()
    instrument = invoke([cli, "instrument", module, "-o", metered])
    metered_sha = None
    metered_bytes = None
    if metered.is_file() and not metered.is_symlink():
        metered_bytes = metered.stat().st_size
        metered_sha = digest_file(metered)
    observation = {
        "id": vector["id"],
        "module_sha256": vector["sha256"],
        "instrument": {
            "exit": instrument["exit"],
            "stdout": sanitize(instrument["stdout"], root, work),
            "stderr": sanitize(instrument["stderr"], root, work),
            "metered_sha256": metered_sha,
            "metered_bytes": metered_bytes,
        },
        "verify": {"exit": None, "stdout": "", "stderr": "", "report": None},
        "run": {"exit": None, "stdout": "", "stderr": "", "report": None},
    }
    if instrument["exit"] != 0 or metered_sha is None:
        return observation
    verify = invoke([cli, "verify", metered, "--original", module, "--json"])
    observation["verify"] = {
        "exit": verify["exit"],
        "stdout": sanitize(verify["stdout"], root, work),
        "stderr": sanitize(verify["stderr"], root, work),
        "report": parse_report(verify["stdout"]),
    }
    argv = [
        cli,
        "run",
        metered,
        "--invoke",
        vector["export"],
        "--fuel",
        str(vector["fuel"]),
        "--engine",
        engine,
        "--json",
    ]
    for argument in vector["arguments"]:
        argv.extend(["--arg", argument])
    executed = invoke(argv)
    observation["run"] = {
        "exit": executed["exit"],
        "stdout": sanitize(executed["stdout"], root, work),
        "stderr": sanitize(executed["stderr"], root, work),
        "report": parse_report(executed["stdout"]),
    }
    return observation


def record_document(cli, tool, root, pack_path, pack_sha, vectors, engine):
    cases = []
    with tempfile.TemporaryDirectory(prefix="liwenfuel-version-replay-") as temporary:
        work = Path(temporary)
        for vector in vectors:
            cases.append(probe_case(cli, vector, root, work, engine))
    return {
        "schema_version": RECORD_SCHEMA,
        "mode": "record",
        "tool": tool,
        "vector_pack": {
            "path": str(pack_path),
            "sha256": pack_sha,
        },
        "environment": environment(engine),
        "identity": identity_probe(cli),
        "cases": cases,
    }


def validate_observation(observation, vector, label):
    strict_keys(observation, ("id", "module_sha256", "instrument", "verify", "run"), label)
    if observation["id"] != vector["id"]:
        fail(f"{label} id does not match the vector pack")
    if observation["module_sha256"] != vector["sha256"]:
        fail(f"{label} module digest does not match the vector pack")
    instrument = strict_keys(
        observation["instrument"],
        ("exit", "stdout", "stderr", "metered_sha256", "metered_bytes"),
        f"{label}.instrument",
    )
    if instrument["exit"] is not None:
        integer_field(instrument["exit"], f"{label}.instrument.exit", 0, 255)
    text_field(instrument["stdout"], f"{label}.instrument.stdout")
    text_field(instrument["stderr"], f"{label}.instrument.stderr")
    if instrument["metered_sha256"] is not None:
        sha_field(instrument["metered_sha256"], f"{label}.instrument.metered_sha256")
    if instrument["metered_bytes"] is not None:
        integer_field(instrument["metered_bytes"], f"{label}.instrument.metered_bytes")
    for name in ("verify", "run"):
        command = strict_keys(
            observation[name],
            ("exit", "stdout", "stderr", "report"),
            f"{label}.{name}",
        )
        if command["exit"] is not None:
            integer_field(command["exit"], f"{label}.{name}.exit", 0, 255)
        text_field(command["stdout"], f"{label}.{name}.stdout")
        text_field(command["stderr"], f"{label}.{name}.stderr")
        if command["report"] is not None and not isinstance(command["report"], dict):
            fail(f"{label}.{name}.report is not an object or null")


def validate_record(document, pack_sha, vectors, engine):
    strict_keys(
        document,
        ("schema_version", "mode", "tool", "vector_pack", "environment", "identity", "cases"),
        "baseline record",
    )
    if document["schema_version"] != RECORD_SCHEMA or document["mode"] != "record":
        fail("baseline record is not version-replay-record-v1")
    tool = strict_keys(document["tool"], ("version", "sha256"), "baseline tool")
    text_field(tool["version"], "baseline tool version")
    sha_field(tool["sha256"], "baseline tool sha256")
    pack = strict_keys(document["vector_pack"], ("path", "sha256"), "baseline vector pack")
    text_field(pack["path"], "baseline vector pack path")
    sha_field(pack["sha256"], "baseline vector pack sha256")
    if pack["sha256"] != pack_sha:
        fail("baseline record was recorded against a different vector pack")
    env = strict_keys(document["environment"], ("engine", "node", "platform"), "baseline environment")
    for key in ("engine", "node", "platform"):
        text_field(env[key], f"baseline environment {key}")
    if env["engine"] != engine:
        fail(f"baseline engine {env['engine']!r} does not match requested engine {engine!r}")
    identity = strict_keys(document["identity"], ("exit", "report"), "baseline identity")
    if identity["exit"] is not None:
        integer_field(identity["exit"], "baseline identity exit", 0, 255)
    if identity["report"] is not None:
        report = strict_keys(
            identity["report"],
            ("cost_model", "rule_id", "rule_sha256"),
            "baseline identity report",
        )
        text_field(report["cost_model"], "baseline cost_model")
        if not isinstance(report["rule_id"], str) or not RULE_ID.fullmatch(report["rule_id"]):
            fail("baseline rule_id is invalid")
        sha_field(report["rule_sha256"], "baseline rule_sha256")
    cases = document["cases"]
    if not isinstance(cases, list) or len(cases) != len(vectors):
        fail("baseline case list does not match the vector pack")
    for index, (case, vector) in enumerate(zip(cases, vectors)):
        validate_observation(case, vector, f"baseline.cases[{index}]")


def divergence(case, command, field, baseline, candidate, category):
    if category not in CATEGORIES:
        fail(f"internal divergence category is invalid: {category}")
    return {
        "case": case,
        "command": command,
        "field": field,
        "baseline": baseline,
        "candidate": candidate,
        "category": category,
    }


def combined(observation):
    return ((observation.get("stdout") or "") + "\n" + (observation.get("stderr") or "")).lower()


def classify_difference(baseline, candidate):
    left = combined(baseline)
    right = combined(candidate)
    text = left + "\n" + right
    if baseline.get("exit") is None or candidate.get("exit") is None:
        return "observation-capability"
    if any(token in text for token in ("unknown option", "unknown command", "not configured", "does not provide")):
        return "observation-capability"
    if any(token in text for token in ("lf-e", "unsupported", "cannot read", "malformed", "not found")):
        return "input-domain"
    return "specification-ambiguity"


def compare_identity(baseline, candidate):
    divergences = []
    if baseline["exit"] != candidate["exit"]:
        divergences.append(
            divergence(
                None,
                "identity",
                "exit",
                baseline["exit"],
                candidate["exit"],
                classify_difference(baseline, candidate),
            )
        )
    left = baseline["report"]
    right = candidate["report"]
    if left is None or right is None:
        if left is not right:
            divergences.append(
                divergence(
                    None,
                    "identity",
                    "report",
                    left,
                    right,
                    "observation-capability",
                )
            )
        return divergences
    for field in ("cost_model", "rule_id", "rule_sha256"):
        if left[field] != right[field]:
            divergences.append(
                divergence(None, "identity", field, left[field], right[field], "rule")
            )
    return divergences


def compare_command(case_id, name, baseline, candidate):
    divergences = []
    if baseline["exit"] != candidate["exit"]:
        divergences.append(
            divergence(
                case_id,
                name,
                "exit",
                baseline["exit"],
                candidate["exit"],
                classify_difference(baseline, candidate),
            )
        )
    left = baseline["report"]
    right = candidate["report"]
    if left is None or right is None:
        if left is not right:
            divergences.append(
                divergence(
                    case_id,
                    name,
                    "report",
                    left,
                    right,
                    classify_difference(baseline, candidate)
                    if baseline["exit"] != candidate["exit"]
                    else "observation-capability",
                )
            )
        return divergences
    fields = VERIFY_FIELDS if name == "verify" else RUN_FIELDS
    for field in fields:
        if left.get(field) != right.get(field):
            category = (
                "observation-capability"
                if field == "schema_version"
                else "specification-ambiguity"
            )
            divergences.append(
                divergence(case_id, name, field, left.get(field), right.get(field), category)
            )
    return divergences


def compare_case(vector, baseline, candidate):
    divergences = []
    left = baseline["instrument"]
    right = candidate["instrument"]
    if left["exit"] != right["exit"]:
        divergences.append(
            divergence(
                vector["id"],
                "instrument",
                "exit",
                left["exit"],
                right["exit"],
                classify_difference(left, right),
            )
        )
    artifact_presence_differs = (
        (left["metered_sha256"] is None) != (right["metered_sha256"] is None)
    )
    if artifact_presence_differs:
        divergences.append(
            divergence(
                vector["id"],
                "instrument",
                "metered_artifact",
                left["metered_sha256"],
                right["metered_sha256"],
                classify_difference(left, right),
            )
        )
    # When instrument acceptance differs, the missing verify/run observations
    # are a consequence, not separate findings. Report the instrument cause.
    if left["exit"] != right["exit"] or artifact_presence_differs:
        return divergences
    divergences.extend(compare_command(vector["id"], "verify", baseline["verify"], candidate["verify"]))
    divergences.extend(compare_command(vector["id"], "run", baseline["run"], candidate["run"]))
    return divergences


def comparison_document(baseline, candidate_tool, root, pack_path, pack_sha, vectors, engine, cli):
    baseline_tool = baseline["tool"]
    candidate_identity = identity_probe(cli)
    identity_divergences = compare_identity(baseline["identity"], candidate_identity)
    cases = []
    all_divergences = list(identity_divergences)
    agreeing = 0
    with tempfile.TemporaryDirectory(prefix="liwenfuel-version-replay-") as temporary:
        work = Path(temporary)
        for vector, recorded in zip(vectors, baseline["cases"]):
            observed = probe_case(cli, vector, root, work, engine)
            divergences = compare_case(vector, recorded, observed)
            all_divergences.extend(divergences)
            if divergences:
                result = "diverge"
            else:
                result = "agree"
                agreeing += 1
            cases.append(
                {
                    "id": vector["id"],
                    "result": result,
                    "baseline": recorded,
                    "candidate": observed,
                    "divergences": divergences,
                }
            )
    diverging = len(cases) - agreeing
    return {
        "schema_version": COMPARISON_SCHEMA,
        "mode": "comparison",
        "vector_pack": {"path": str(pack_path), "sha256": pack_sha},
        "baseline": baseline_tool,
        "candidate": candidate_tool,
        "environment": environment(engine),
        "identity": {
            "baseline": baseline["identity"],
            "candidate": candidate_identity,
            "result": "diverge" if identity_divergences else "agree",
            "divergences": identity_divergences,
        },
        "cases": cases,
        "summary": {
            "cases": len(cases),
            "agreeing": agreeing,
            "diverging": diverging,
        },
        "divergences": all_divergences,
    }, all_divergences, diverging


def display_path(path, root):
    try:
        return str(Path(path).resolve().relative_to(root))
    except ValueError:
        return str(path)


def atomic_write(path, document):
    path = Path(path)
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


def emit(document, out, summary):
    if out:
        atomic_write(out, document)
        print(summary)
    else:
        print(json.dumps(document, ensure_ascii=False, indent=2))
        print(summary, file=sys.stderr)


def main():
    parser = argparse.ArgumentParser()
    sub = parser.add_subparsers(dest="command", required=True)
    for name in ("record", "compare"):
        command = sub.add_parser(name)
        command.add_argument("--cli", required=True)
        command.add_argument("--pack", required=True)
        command.add_argument("--root", default=".")
        command.add_argument("--out")
        command.add_argument("--engine", default="v8")
        if name == "compare":
            command.add_argument("--baseline", required=True)
    args = parser.parse_args()
    root = Path(args.root).resolve()
    if not root.is_dir():
        fail(f"replay root is not a directory: {root}")
    _, vectors, pack_path, pack_sha = load_pack(args.pack, root)
    pack_display = display_path(pack_path, root)
    cli = str(Path(args.cli).resolve())
    tool = tool_identity(cli)

    if args.command == "record":
        document = record_document(cli, tool, root, pack_display, pack_sha, vectors, args.engine)
        emit(
            document,
            args.out,
            f"version-replay: recorded {len(vectors)} case(s) "
            f"from {tool['version']} pack_sha256={pack_sha}",
        )
        return 0

    regular_file(args.baseline, "baseline record")
    baseline = load_json(args.baseline, "baseline record")
    validate_record(baseline, pack_sha, vectors, args.engine)
    document, divergences, diverging = comparison_document(
        baseline, tool, root, pack_display, pack_sha, vectors, args.engine, cli
    )
    summary = (
        f"version-replay: {document['summary']['cases']} case(s), "
        f"{document['summary']['agreeing']} agree, {diverging} diverge; "
        f"identity {document['identity']['result']}"
    )
    if divergences:
        categories = ", ".join(sorted({item["category"] for item in divergences}))
        summary += f"; categories: {categories}"
    emit(document, args.out, summary)
    return 1 if divergences else 0


if __name__ == "__main__":
    try:
        sys.exit(main())
    except Failure as error:
        print(f"version-replay: {error}", file=sys.stderr)
        sys.exit(2)
    except (OSError, ValueError) as error:
        print(f"version-replay: {error}", file=sys.stderr)
        sys.exit(2)
