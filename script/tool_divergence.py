#!/usr/bin/env python3
"""Record cross-tool divergences on the same vector (long-term plan §6.3).

`record` runs one metering CLI plus independent validators over the same
version-vector-pack-v1, plus optional control modules. It captures exit status,
admission, and raw stdout/stderr per tool and stage, compares the admission
sets, and classifies every divergence as input-domain, rule,
observation-capability, or specification-ambiguity. The record is written
atomically; inputs are never rewritten.

The first stage instruments the original module with the metering CLI. The
second stage validates and verifies the single metered artifact produced by
that call. When the metering CLI rejects the original module, the metered stage
is recorded as not-applicable rather than as a new divergence, so one input
cause does not cascade into three tool findings.

Usage:
  python3 script/tool_divergence.py record --pack FILE [--out FILE]
      [--control NAME=PATH] [--rule-cli NAME=COMMAND]

Exit: 0 no divergence, 1 at least one divergence, 2 malformed input or an
unusable reference tool.
"""
import argparse
import hashlib
import json
import os
import platform
import re
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path, PurePosixPath

RECORD_SCHEMA = "tool-divergence-record-v1"
PACK_SCHEMA = "version-vector-pack-v1"
SHA256 = re.compile(r"^[0-9a-f]{64}$")
ID = re.compile(r"^[a-z0-9][a-z0-9._-]{0,63}$")
RULE_ID = re.compile(r"^[0-9a-f]{16}$")
CATEGORIES = (
    "input-domain",
    "rule",
    "observation-capability",
    "specification-ambiguity",
)
DOMAIN_MARKERS = (
    "lf-e",
    "unsupported",
    "not supported",
    "unexpected type form",
    "cannot read",
    "malformed",
    "not found",
    "unknown feature",
    "unknown type",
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
        fail(f"{label} escapes the record root: {relative}")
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
    pack_path = regular_file(Path(path).resolve(), "vector pack")
    try:
        pack_relative = pack_path.relative_to(root)
    except ValueError:
        fail("vector pack must be inside the record root")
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
        parsed.append(
            {
                "id": vector_id,
                "kind": "vector",
                "module": vector["module"],
                "sha256": vector["sha256"],
                "bytes": vector["bytes"],
            }
        )
    return {
        "path": str(PurePosixPath(pack_relative)),
        "sha256": digest_file(pack_path),
    }, parsed


def load_controls(specs, root, known_ids):
    seen = set(known_ids)
    controls = []
    for index, spec in enumerate(specs):
        name, separator, relative = spec.partition("=")
        label = f"control[{index}]"
        if not separator or not name or not relative:
            fail(f"{label} must be NAME=PATH")
        if not ID.fullmatch(name):
            fail(f"{label} name is invalid: {name!r}")
        if name in seen:
            fail(f"duplicate case id: {name}")
        seen.add(name)
        module = inside(root, relative, f"{label} module")
        controls.append(
            {
                "id": name,
                "kind": "control",
                "module": relative,
                "sha256": digest_file(module),
                "bytes": module.stat().st_size,
            }
        )
    return controls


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


def command_path(spec, label):
    if not isinstance(spec, str) or not spec:
        fail(f"{label} command is empty")
    pathlike = spec.startswith(("/", "\\")) or "/" in spec or "\\" in spec
    if pathlike:
        path = Path(spec).resolve()
        if path.is_symlink() or not path.is_file():
            fail(f"{label} is not a regular file: {spec}")
        command = path
    else:
        local = Path(spec).resolve()
        if local.is_file() and not local.is_symlink():
            command = local
        else:
            found = shutil.which(spec)
            if found is None:
                return None
            command = Path(found).resolve()
    if not os.access(command, os.X_OK):
        fail(f"{label} is not executable: {command}")
    return command


def version_text(command, arguments, timeout):
    result = invoke([command, *arguments], timeout)
    if result["exit"] != 0:
        fail(f"{Path(command).name} does not report a version")
    text = (result["stdout"] or result["stderr"]).strip()
    if not text:
        fail(f"{Path(command).name} reports an empty version")
    return text


def available_tool(tool_id, kind, command, timeout, require_lfs=False):
    version = version_text(command, ["--version"], timeout)
    if require_lfs and "(LFS-1)" not in version and "(LFS-1/LFS-2)" not in version:
        fail(f"CLI does not report an LFS-1/LFS-2 version: {version!r}")
    return {
        "id": tool_id,
        "kind": kind,
        "status": "available",
        "version": version[:128],
        "sha256": digest_file(command),
        "reason": "",
        "command": command,
    }


def unavailable_tool(tool_id, kind, reason):
    return {
        "id": tool_id,
        "kind": kind,
        "status": "unavailable",
        "version": None,
        "sha256": None,
        "reason": reason,
        "command": None,
    }


def public_tool(tool):
    return {
        "id": tool["id"],
        "kind": tool["kind"],
        "status": tool["status"],
        "version": tool["version"],
        "sha256": tool["sha256"],
        "reason": tool["reason"],
    }


def sanitize(text, root, work):
    return text.replace(str(work), "<work>").replace(str(root), "<root>")


def checked_output(text, label):
    if len(text) > 1048576:
        fail(f"{label} output exceeds 1 MiB; refusing to truncate evidence")
    return text


def observation(tool_id, result, root, work, label):
    status = "observed" if result["exit"] is not None else "not_executed"
    admission = None
    if status == "observed":
        admission = "accept" if result["exit"] == 0 else "reject"
    return {
        "tool": tool_id,
        "status": status,
        "exit": result["exit"],
        "admission": admission,
        "stdout": checked_output(sanitize(result["stdout"], root, work), f"{label}.stdout"),
        "stderr": checked_output(sanitize(result["stderr"], root, work), f"{label}.stderr"),
    }


def absent_observation(tool_id, status, reason):
    return {
        "tool": tool_id,
        "status": status,
        "exit": None,
        "admission": None,
        "stdout": "",
        "stderr": reason,
    }


def validator_argv(tool, module):
    if tool["kind"] == "validator" and tool["id"] == "wasm-tools":
        return [tool["command"], "validate", module]
    return [tool["command"], module]


def agreement(observations):
    observed = [item for item in observations if item["status"] == "observed"]
    if not observed:
        return "not_observed"
    values = {item["admission"] for item in observed}
    if values == {"accept"}:
        return "accept"
    if values == {"reject"}:
        return "reject"
    return "mixed"


def divergence(case_id, stage, category, tools, accepting, rejecting, unobserved, detail):
    if category not in CATEGORIES:
        fail(f"internal divergence category is invalid: {category}")
    return {
        "case": case_id,
        "stage": stage,
        "category": category,
        "tools": sorted(tools),
        "accepting": sorted(accepting),
        "rejecting": sorted(rejecting),
        "unobserved": sorted(unobserved),
        "detail": detail,
    }


def classify_admission(observations):
    rejecting = [item for item in observations if item["admission"] == "reject"]
    text = "\n".join(
        (item["stdout"] or "") + "\n" + (item["stderr"] or "") for item in rejecting
    ).lower()
    for marker in DOMAIN_MARKERS:
        if marker in text:
            return "input-domain", f"rejection output matches {marker!r}"
    return "specification-ambiguity", "admission differs without a domain or feature marker"


def stage_report(case_id, stage, observations):
    observed = [item for item in observations if item["status"] == "observed"]
    missing = [item for item in observations if item["status"] == "not_executed"]
    accepting = [item["tool"] for item in observed if item["admission"] == "accept"]
    rejecting = [item["tool"] for item in observed if item["admission"] == "reject"]
    found = []
    if observed and accepting and rejecting:
        category, detail = classify_admission(observed)
        found.append(
            divergence(
                case_id,
                stage,
                category,
                accepting + rejecting + [item["tool"] for item in missing],
                accepting,
                rejecting,
                [item["tool"] for item in missing],
                detail,
            )
        )
    if observed and missing:
        found.append(
            divergence(
                case_id,
                stage,
                "observation-capability",
                accepting + rejecting + [item["tool"] for item in missing],
                accepting,
                rejecting,
                [item["tool"] for item in missing],
                "one or more tools produced no observation",
            )
        )
    elif missing:
        found.append(
            divergence(
                case_id,
                stage,
                "observation-capability",
                [item["tool"] for item in missing],
                [],
                [],
                [item["tool"] for item in missing],
                "no tool produced an observation",
            )
        )
    return agreement(observations), found


def probe_case(case, reference, validators, root, work, timeout):
    module = inside(root, case["module"], f"case {case['id']} module")
    metered = work / f"{case['id']}.metered.wasm"
    if metered.exists() or metered.is_symlink():
        metered.unlink()
    original = []
    result = invoke([reference["command"], "instrument", module, "-o", metered], timeout)
    original.append(observation("liwenfuel", result, root, work, f"{case['id']}.original.liwenfuel"))
    artifact = None
    if result["exit"] == 0 and metered.is_file() and not metered.is_symlink():
        artifact = {
            "sha256": digest_file(metered),
            "bytes": metered.stat().st_size,
        }
    for validator in validators:
        if validator["status"] == "unavailable":
            original.append(
                absent_observation(validator["id"], "not_executed", validator["reason"])
            )
        else:
            probe = invoke(validator_argv(validator, module), timeout)
            original.append(
                observation(validator["id"], probe, root, work, f"{case['id']}.original.{validator['id']}")
            )
    metered_observations = []
    if artifact is None:
        for tool in [reference, *validators]:
            metered_observations.append(
                absent_observation(tool["id"], "not_applicable", "original module was rejected")
            )
    else:
        verify = invoke(
            [reference["command"], "verify", metered, "--original", module, "--json"],
            timeout,
        )
        metered_observations.append(
            observation("liwenfuel", verify, root, work, f"{case['id']}.metered.liwenfuel")
        )
        for validator in validators:
            if validator["status"] == "unavailable":
                metered_observations.append(
                    absent_observation(validator["id"], "not_executed", validator["reason"])
                )
            else:
                probe = invoke(validator_argv(validator, metered), timeout)
                metered_observations.append(
                    observation(
                        validator["id"],
                        probe,
                        root,
                        work,
                        f"{case['id']}.metered.{validator['id']}",
                    )
                )
    original_agreement, original_divergences = stage_report(case["id"], "original", original)
    metered_agreement, metered_divergences = stage_report(case["id"], "metered", metered_observations)
    return {
        "id": case["id"],
        "kind": case["kind"],
        "module": {
            "path": case["module"],
            "sha256": case["sha256"],
            "bytes": case["bytes"],
        },
        "original": {
            "observations": original,
            "agreement": original_agreement,
        },
        "metered": {
            "artifact": artifact,
            "observations": metered_observations,
            "agreement": metered_agreement,
        },
    }, original_divergences + metered_divergences


def probe_rule(tool, root, work, timeout):
    if tool["status"] == "unavailable":
        return {
            "tool": tool["id"],
            "status": "not_executed",
            "report": None,
            "stdout": "",
            "stderr": tool["reason"],
        }
    result = invoke([tool["command"], "spec"], timeout)
    report = parse_report(result["stdout"]) if result["exit"] == 0 else None
    if (
        isinstance(report, dict)
        and isinstance(report.get("cost_model"), str)
        and isinstance(report.get("rule_id"), str)
        and RULE_ID.fullmatch(report["rule_id"])
        and isinstance(report.get("rule_sha256"), str)
        and SHA256.fullmatch(report["rule_sha256"])
    ):
        report = {
            "cost_model": report["cost_model"],
            "rule_id": report["rule_id"],
            "rule_sha256": report["rule_sha256"],
        }
        status = "observed"
    else:
        report = None
        status = "not_executed"
    return {
        "tool": tool["id"],
        "status": status,
        "report": report,
        "stdout": checked_output(sanitize(result["stdout"], root, work), f"rules.{tool['id']}.stdout"),
        "stderr": checked_output(sanitize(result["stderr"], root, work), f"rules.{tool['id']}.stderr"),
    }


def rule_divergences(observations):
    reference = observations[0]
    found = []
    if reference["status"] != "observed":
        found.append(
            divergence(
                None,
                "rules",
                "observation-capability",
                [reference["tool"]],
                [],
                [],
                [reference["tool"]],
                "the reference CLI did not report a rule identity",
            )
        )
    for alternate in observations[1:]:
        if alternate["status"] != "observed":
            found.append(
                divergence(
                    None,
                    "rules",
                    "observation-capability",
                    [alternate["tool"]],
                    [],
                    [],
                    [alternate["tool"]],
                    "the alternate CLI did not report a rule identity",
                )
            )
            continue
        if reference["status"] != "observed":
            continue
        details = []
        for field in ("cost_model", "rule_id", "rule_sha256"):
            left = reference["report"][field]
            right = alternate["report"][field]
            if left != right:
                details.append(
                    f"{field}: liwenfuel={left} {alternate['tool']}={right}"
                )
        if details:
            found.append(
                divergence(
                    None,
                    "rules",
                    "rule",
                    [reference["tool"], alternate["tool"]],
                    [],
                    [],
                    [],
                    "; ".join(details),
                )
            )
    return found


def summarize(cases, tools, divergences):
    stages = len(cases) * 2
    case_tools = sum(1 for tool in tools if tool["kind"] != "rule-cli")
    observations = [item for case in cases for stage in ("original", "metered") for item in case[stage]["observations"]]
    by_category = {category: 0 for category in CATEGORIES}
    for item in divergences:
        by_category[item["category"]] += 1
    return {
        "cases": len(cases),
        "stages": stages,
        "tools": len(tools),
        "case_tools": case_tools,
        "observations": stages * case_tools,
        "observed": sum(1 for item in observations if item["status"] == "observed"),
        "not_executed": sum(1 for item in observations if item["status"] == "not_executed"),
        "not_applicable": sum(1 for item in observations if item["status"] == "not_applicable"),
        "divergences": len(divergences),
        "cases_with_divergence": len({item["case"] for item in divergences if item["case"] is not None}),
        "by_category": by_category,
    }


def verify_document(document):
    summary = document["summary"]
    cases = document["cases"]
    tools = document["tools"]
    divergences = document["divergences"]
    case_tools = sum(1 for tool in tools if tool["kind"] != "rule-cli")
    if summary["cases"] != len(cases):
        fail("summary case count does not match the case list")
    if summary["stages"] != 2 * len(cases):
        fail("summary stage count does not match the case list")
    if summary["tools"] != len(tools) or summary["case_tools"] != case_tools:
        fail("summary tool count does not match the tool list")
    if summary["observations"] != summary["stages"] * case_tools:
        fail("summary observation count does not match its parts")
    parts = summary["observed"] + summary["not_executed"] + summary["not_applicable"]
    if parts != summary["observations"]:
        fail("observation status counts do not sum to the observation total")
    case_tool_ids = [tool["id"] for tool in tools if tool["kind"] != "rule-cli"]
    for case in cases:
        for stage in ("original", "metered"):
            observations = case[stage]["observations"]
            if len(observations) != case_tools:
                fail(f"case {case['id']} stage {stage} does not cover every case tool")
            if {item["tool"] for item in observations} != set(case_tool_ids):
                fail(f"case {case['id']} stage {stage} names an unexpected tool")
    if summary["divergences"] != len(divergences):
        fail("summary divergence count does not match the divergence list")
    if sum(summary["by_category"].values()) != summary["divergences"]:
        fail("divergence category counts do not sum to the divergence total")
    for item in divergences:
        if item["category"] not in CATEGORIES:
            fail(f"divergence category is invalid: {item['category']!r}")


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


def parse_rule_tools(specs):
    seen = set()
    parsed = []
    for index, spec in enumerate(specs):
        name, separator, command = spec.partition("=")
        if not separator or not name or not command:
            fail(f"rule-cli[{index}] must be NAME=COMMAND")
        if not ID.fullmatch(name):
            fail(f"rule-cli[{index}] name is invalid: {name!r}")
        if name in seen:
            fail(f"duplicate rule-cli name: {name}")
        seen.add(name)
        parsed.append((name, command))
    return parsed


def main():
    parser = argparse.ArgumentParser()
    sub = parser.add_subparsers(dest="command", required=True)
    record = sub.add_parser("record")
    record.add_argument("--pack", default="tests/vectors/version/vector-pack-v1.json")
    record.add_argument("--root", default=".")
    record.add_argument("--out")
    record.add_argument(
        "--liwenfuel",
        default="_build/native/debug/build/cmd/liwenfuel/liwenfuel.exe",
    )
    record.add_argument("--wasm-tools", default="wasm-tools")
    record.add_argument("--wabt", default="wasm-validate")
    record.add_argument("--rule-cli", action="append", default=[], metavar="NAME=COMMAND")
    record.add_argument("--control", action="append", default=[], metavar="NAME=PATH")
    record.add_argument("--timeout", type=float, default=120.0)
    args = parser.parse_args()

    root = Path(args.root).resolve()
    if not root.is_dir():
        fail(f"record root is not a directory: {root}")
    if args.timeout <= 0:
        fail("timeout must be positive")
    pack, vectors = load_pack(args.pack, root)
    controls = load_controls(args.control, root, {vector["id"] for vector in vectors})
    if len(vectors) + len(controls) > 100:
        fail("the record supports at most 100 cases")

    reference_command = command_path(args.liwenfuel, "liwenfuel CLI")
    if reference_command is None:
        fail(f"liwenfuel CLI is not available: {args.liwenfuel}")
    reference = available_tool("liwenfuel", "metering", reference_command, args.timeout, require_lfs=True)

    validators = []
    for tool_id, spec in (
        ("wasm-tools", args.wasm_tools),
        ("wabt", args.wabt),
    ):
        command = command_path(spec, tool_id)
        if command is None:
            validators.append(unavailable_tool(tool_id, "validator", "not found on PATH"))
        else:
            validators.append(available_tool(tool_id, "validator", command, args.timeout))

    rule_tools = []
    for name, command_spec in parse_rule_tools(args.rule_cli):
        if name in {"liwenfuel", "wasm-tools", "wabt"}:
            fail(f"rule-cli name collides with a case tool: {name}")
        if len(rule_tools) >= 7:
            fail("the record supports at most 7 rule-cli tools")
        command = command_path(command_spec, f"rule-cli {name}")
        if command is None:
            rule_tools.append(unavailable_tool(name, "rule-cli", "not found on PATH"))
        else:
            rule_tools.append(available_tool(name, "rule-cli", command, args.timeout, require_lfs=True))

    case_tools = [reference, *validators]
    if sum(1 for tool in case_tools if tool["status"] == "available") < 2:
        fail("at least two case tools must be available for a cross-tool record")

    all_cases = vectors + controls
    divergences = []
    with tempfile.TemporaryDirectory(prefix="liwenfuel-tool-divergence-") as temporary:
        work = Path(temporary)
        cases = []
        for case in all_cases:
            observed, found = probe_case(case, reference, validators, root, work, args.timeout)
            cases.append(observed)
            divergences.extend(found)
        rule_observations = [probe_rule(reference, root, work, args.timeout)]
        for tool in rule_tools:
            rule_observations.append(probe_rule(tool, root, work, args.timeout))
        divergences.extend(rule_divergences(rule_observations))

    tools = [public_tool(tool) for tool in [reference, *validators, *rule_tools]]
    document = {
        "schema_version": RECORD_SCHEMA,
        "vector_pack": pack,
        "environment": {
            "platform": platform.system().lower(),
            "python": platform.python_version()[:16],
        },
        "tools": tools,
        "rules": rule_observations,
        "cases": cases,
        "divergences": divergences,
        "summary": summarize(cases, tools, divergences),
    }
    verify_document(document)
    summary = (
        f"tool-divergence: {document['summary']['cases']} case(s), "
        f"{document['summary']['observed']} observed, "
        f"{document['summary']['not_executed']} not-executed, "
        f"{document['summary']['not_applicable']} not-applicable, "
        f"{document['summary']['divergences']} divergence(s)"
    )
    if divergences:
        summary += "; categories: " + ", ".join(
            f"{category}={count}"
            for category, count in document["summary"]["by_category"].items()
            if count
        )
    emit(document, args.out, summary)
    return 1 if divergences else 0


if __name__ == "__main__":
    try:
        sys.exit(main())
    except Failure as error:
        print(f"tool-divergence: {error}", file=sys.stderr)
        sys.exit(2)
    except (OSError, ValueError) as error:
        print(f"tool-divergence: {error}", file=sys.stderr)
        sys.exit(2)
