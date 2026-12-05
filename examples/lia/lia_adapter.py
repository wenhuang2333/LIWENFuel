#!/usr/bin/env python3
"""Build a fail-closed LIA 0.1 manifest from real CLI and wasm-tools output.

The reference instruction counter (ric-v0) counts function-body instructions; it
never executes a module. LIWENFuel execution is optional and is reported
separately from cross-tool semantics.

Usage:
  python3 examples/lia/lia_adapter.py --module examples/add.wasm \
      --cli _build/native/debug/build/cmd/liwenfuel/liwenfuel.exe \
      --wasm-tools temp/tools/cargo-bin/bin/wasm-tools \
      --out /tmp/lia.json
"""
import argparse
import hashlib
import json
import os
import re
import subprocess
import sys
import tempfile
from pathlib import Path

LIA_VERSION = "0.1"
MANIFEST_SCHEMA_VERSION = "lia-manifest-v1"
RIC_TOOL = "wasm-tools-reference-counter@0.1"
RIC_MODEL = "ric-v0"
RIC_SPEC = "ric-v0: 1 per instruction"
RIC_RULE_SHA256 = hashlib.sha256(RIC_SPEC.encode("utf-8")).hexdigest()
SHA256_RE = re.compile(r"^[0-9a-f]{64}$")
RULE_ID_RE = re.compile(r"^[0-9a-f]{16}$")


def sha256(data):
    return hashlib.sha256(data).hexdigest()


def decode(value):
    if value is None:
        return ""
    if isinstance(value, bytes):
        return value.decode("utf-8", "replace")
    return str(value)


def is_int(value):
    return isinstance(value, int) and not isinstance(value, bool)


def need(obj, key, kind, label):
    if key not in obj or not isinstance(obj[key], kind):
        raise ValueError(f"{label}.{key} missing or has the wrong type")
    return obj[key]


def need_int(obj, key, label, minimum=0):
    value = need(obj, key, int, label)
    if not is_int(value) or value < minimum:
        raise ValueError(f"{label}.{key} must be an integer >= {minimum}")
    return value


def need_sha(obj, key, label):
    value = need(obj, key, str, label)
    if not SHA256_RE.fullmatch(value):
        raise ValueError(f"{label}.{key} is not a SHA-256")
    return value


def need_string_list(obj, key, label):
    values = need(obj, key, list, label)
    if any(not isinstance(value, str) for value in values):
        raise ValueError(f"{label}.{key} must contain strings")
    return values


def validate_spec(report):
    label = "spec"
    for key in ("schema_version", "spec", "tool", "cost_model"):
        need(report, key, str, label)
    rule_id = need(report, "rule_id", str, label)
    if not RULE_ID_RE.fullmatch(rule_id):
        raise ValueError("spec.rule_id is not a 16-character rule id")
    need_sha(report, "rule_sha256", label)
    need_int(report, "opcodes_covered", label, 1)
    need_int(report, "import_call_cost", label)
    fuel = need(report, "fuel", dict, label)
    for key in ("signed", "bits", "fuel_max", "exhausted_when"):
        need(fuel, key, bool if key == "signed" else int if key in ("bits", "fuel_max") else str, "spec.fuel")
    need(report, "charging", dict, label)
    dynamic = need(report, "dynamic", list, label)
    for item in dynamic:
        if not isinstance(item, dict):
            raise ValueError("spec.dynamic must contain objects")
        for key in ("op", "formula", "charged_by"):
            need(item, key, str, "spec.dynamic")
    enforcement = need(report, "enforcement", dict, label)
    need(enforcement, "strict", dict, "spec.enforcement")
    need(enforcement, "bounded_lazy", dict, "spec.enforcement")
    need_string_list(report, "verification_levels", label)
    models = need(report, "cost_models", list, label)
    for item in models:
        if not isinstance(item, dict):
            raise ValueError("spec.cost_models must contain objects")
        for key in ("id", "status", "verifier_support", "table_fee"):
            need(item, key, str, "spec.cost_models")
    need_string_list(report, "unsupported", label)


def validate_capabilities(report):
    label = "capabilities"
    for key in ("schema_version", "spec", "tool", "cost_model"):
        need(report, key, str, label)
    rule_id = need(report, "rule_id", str, label)
    if not RULE_ID_RE.fullmatch(rule_id):
        raise ValueError("capabilities.rule_id is not a 16-character rule id")
    need_sha(report, "rule_sha256", label)
    need_int(report, "opcodes_covered", label, 1)
    need(report, "cost_models", list, label)
    need(report, "adapters", list, label)
    need_string_list(report, "enforcements", label)
    need_string_list(report, "verification_levels", label)
    need_string_list(report, "conformance_levels", label)
    need(report, "engines", list, label)


def validate_bound(report):
    label = "bound"
    need(report, "schema_version", str, label)
    need(report, "export", str, label)
    if report.get("result") == "Bounded":
        need_int(report, "bound", label)
        need_int(report, "import_call_cost", label)
        if need(report, "host_work", str, label) != "excluded":
            raise ValueError("bound.host_work must be excluded")
    elif report.get("result") == "Unbounded":
        if not need(report, "reason", str, label):
            raise ValueError("bound.reason must not be empty")
        need_int(report, "func", label)
        need_int(report, "offset", label)
        chain = need(report, "chain", list, label)
        if any(not is_int(item) or item < 0 for item in chain):
            raise ValueError("bound.chain must contain non-negative integers")
        if need(report, "host_work", str, label) != "excluded":
            raise ValueError("bound.host_work must be excluded")
    elif report.get("bound_type") == "conditional":
        need_sha(report, "module_sha256", label)
        for key in ("expression", "constraints", "verification_level"):
            need(report, key, str, label)
        need_sha(report, "expression_hash", label)
        need_sha(report, "constraint_hash", label)
        need(report, "parameters", list, label)
        for parameter in report["parameters"]:
            if not isinstance(parameter, dict):
                raise ValueError("bound.parameters must contain objects")
            for key in ("index", "bit_width", "minimum", "maximum"):
                need_int(parameter, key, "bound.parameters")
            for key in ("wasm_type", "interpretation"):
                need(parameter, key, str, "bound.parameters")
        if need(report, "precondition_enforced", bool, label) is not False:
            raise ValueError("bound.precondition_enforced must be false")
        if need(report, "host_work", str, label) != "excluded":
            raise ValueError("bound.host_work must be excluded")
    else:
        raise ValueError("bound report has no supported result shape")


def validate_instrument(report):
    label = "instrument"
    for key in ("schema_version", "spec", "tool", "rule_id", "rule_sha256"):
        need(report, key, str, label)
    if not RULE_ID_RE.fullmatch(report["rule_id"]):
        raise ValueError("instrument.rule_id is invalid")
    need_sha(report, "rule_sha256", label)
    if need(report, "policy", str, label) not in ("eager", "lazy"):
        raise ValueError("instrument.policy is unsupported")
    if need(report, "enforcement", str, label) not in ("strict", "bounded_lazy"):
        raise ValueError("instrument.enforcement is unsupported")
    if need(report, "emit", str, label) not in ("inline", "call"):
        raise ValueError("instrument.emit is unsupported")
    need_int(report, "start_fuel", label, -(2**63))
    source = need(report, "input", dict, label)
    need_int(source, "bytes", "instrument.input")
    need_int(source, "functions", "instrument.input")
    need_sha(source, "sha256", "instrument.input")
    output = need(report, "output", dict, label)
    need_int(output, "bytes", "instrument.output")
    need_int(output, "growth_permille", "instrument.output")
    plan = need(report, "plan", dict, label)
    need_int(plan, "charge_points", "instrument.plan")
    need_int(plan, "max_segment_cost", "instrument.plan")
    need_int(plan, "max_overrun_fuel", "instrument.plan")
    sites = need(plan, "dynamic_sites", dict, "instrument.plan")
    for key in ("grow", "bulk8", "bulk1"):
        need_int(sites, key, "instrument.plan.dynamic_sites")
    need_int(plan, "flat_table_ops", "instrument.plan")
    need_string_list(report, "warnings", label)


def validate_verify(report):
    label = "verify"
    need(report, "schema_version", str, label)
    need(report, "ok", bool, label)
    need(report, "verification_level", str, label)
    erased = need(report, "erased_sha256", str, label)
    if erased and not SHA256_RE.fullmatch(erased):
        raise ValueError("verify.erased_sha256 is invalid")
    violations = need(report, "violations", list, label)
    for item in violations:
        if not isinstance(item, dict):
            raise ValueError("verify.violations must contain objects")
        for key in ("code", "message"):
            need(item, key, str, "verify.violations")
        for key in ("func", "offset"):
            if key not in item or (item[key] is not None and (not is_int(item[key]) or item[key] < 0)):
                raise ValueError(f"verify.violations.{key} must be a non-negative integer or null")
    stats = need(report, "stats", dict, label)
    for key in ("functions_checked", "charge_points", "max_segment_cost"):
        need_int(stats, key, "verify.stats")
    if report["ok"] and (not erased or violations):
        raise ValueError("successful verify report lacks an erased hash or has violations")
    if not report["ok"] and not violations:
        raise ValueError("rejected verify report has no violations")


def validate_run(report):
    label = "run"
    need(report, "schema_version", str, label)
    for key in ("engine", "engine_version", "adapter_capability", "instance_lifecycle", "class", "result"):
        need(report, key, str, label)
    need(report, "budget_set", bool, label)
    need(report, "trapped", bool, label)
    for key in ("fuel_before", "fuel_after", "fuel_used", "status"):
        if key not in report:
            raise ValueError(f"run.{key} is missing")
        value = report[key]
        if value is not None and not is_int(value):
            raise ValueError(f"run.{key} must be an integer or null")
    if report["class"] not in ("completed", "fuel_exhausted", "guest_trap", "unclassified_trap"):
        raise ValueError("run.class is unsupported")


def reject_constant(value):
    raise ValueError(f"non-standard JSON constant {value}")


def unique_object(pairs):
    result = {}
    for key, value in pairs:
        if key in result:
            raise ValueError(f"duplicate JSON key {key}")
        result[key] = value
    return result


class Runner:
    def __init__(self, export_dir, timeout, stable_argv=False):
        self.export_dir = Path(export_dir) if export_dir else None
        self.timeout = timeout
        self.stable_argv = stable_argv
        self.display_paths = {}
        self.issues = []

    def run(self, name, argv):
        record = {
            "name": name,
            "argv": [self.display_paths.get(str(item), str(item)) for item in argv] if self.stable_argv else [str(item) for item in argv],
            "status": "error",
            "exit_code": None,
            "stderr": "",
            "stdout": "",
            "stdout_sha256": sha256(b""),
            "report": None,
            "artifacts": None,
        }
        try:
            command = [str(item) for item in argv]
            if os.name == "nt" and Path(command[0]).suffix.lower() == ".py":
                command.insert(0, sys.executable)
            process = subprocess.run(
                command,
                stdout=subprocess.PIPE,
                stderr=subprocess.PIPE,
                timeout=self.timeout,
            )
            stdout, stderr, code = process.stdout, process.stderr, process.returncode
            record["exit_code"] = code
            record["status"] = "ok" if code == 0 else "failed"
        except subprocess.TimeoutExpired as error:
            stdout, stderr, code = error.stdout, error.stderr, None
            record["stderr"] = f"command timed out after {self.timeout:g}s"
        except OSError as error:
            stdout, stderr, code = b"", b"", None
            record["stderr"] = str(error)
        record["stdout"] = decode(stdout)
        record["stderr"] += decode(stderr)
        record["stdout_sha256"] = sha256(stdout or b"")
        if self.export_dir is not None:
            try:
                self.export_dir.mkdir(parents=True, exist_ok=True)
                stdout_name = f"{name}.stdout"
                stderr_name = f"{name}.stderr"
                (self.export_dir / stdout_name).write_bytes(stdout or b"")
                (self.export_dir / stderr_name).write_bytes(record["stderr"].encode("utf-8"))
                record["artifacts"] = {"stdout": stdout_name, "stderr": stderr_name}
            except OSError as error:
                self.issues.append(f"cannot export {name} output: {error}")
        return record


def parse_report(record, validator, issues):
    if not record["stdout"].strip():
        return None
    try:
        report = json.loads(
            record["stdout"],
            parse_constant=reject_constant,
            object_pairs_hook=unique_object,
        )
        if not isinstance(report, dict):
            raise ValueError("top-level JSON value is not an object")
        validator(report)
    except (ValueError, TypeError, KeyError) as error:
        record["status"] = "invalid-json" if isinstance(error, json.JSONDecodeError) else "invalid-report"
        issues.append(f"{record['name']}: {error}")
        return None
    record["report"] = report
    return report


def count_instructions(dump_text):
    in_function = False
    functions = 0
    count = 0
    opcodes = {}
    for line in dump_text.splitlines():
        if line.startswith("===="):
            in_function = " func " in line
            if in_function:
                functions += 1
            continue
        if not in_function or "|" not in line:
            continue
        parts = [part.strip() for part in line.split("|")]
        if len(parts) < 3 or not parts[2]:
            continue
        mnemonic = parts[2].split()[0]
        if mnemonic in ("size", "of", "local", "blocks") or mnemonic[0].isdigit():
            continue
        count += 1
        opcodes[mnemonic] = opcodes.get(mnemonic, 0) + 1
    return count, opcodes, functions


def cost_model_metadata(spec, capabilities, bound):
    model_id = spec.get("cost_model") if spec else None
    status = None
    if capabilities:
        for item in capabilities.get("cost_models", []):
            if isinstance(item, dict) and item.get("id") == model_id:
                status = item.get("status")
                break
    return {
        "model_id": model_id,
        "spec_identity": spec.get("spec") if spec else None,
        "rule_id": spec.get("rule_id") if spec else None,
        "rule_sha256": spec.get("rule_sha256") if spec else None,
        "unit": "fuel" if spec and isinstance(spec.get("fuel"), dict) else None,
        "scope": f"host_work={bound['host_work']}" if bound and isinstance(bound.get("host_work"), str) else None,
        "version": spec.get("schema_version") if spec else None,
        "status": status,
    }


def ric_metadata():
    return {
        "model_id": RIC_MODEL,
        "spec_identity": RIC_SPEC,
        "rule_id": RIC_RULE_SHA256[:16],
        "rule_sha256": RIC_RULE_SHA256,
        "unit": "instructions",
        "scope": "function-body instruction count",
        "version": "0.1",
        "status": "reference",
    }


def bound_view(report):
    if not report:
        return {
            "status": "unavailable", "type": "unavailable", "export": None,
            "value": None, "reason": None, "expression": None,
            "constraints": None, "verification_level": None,
        }
    if report.get("result") == "Bounded":
        return {
            "status": "bounded", "type": "Bounded", "export": report["export"],
            "value": report["bound"], "reason": None, "expression": None,
            "constraints": None, "verification_level": None,
        }
    if report.get("result") == "Unbounded":
        return {
            "status": "unbounded", "type": "Unbounded", "export": report["export"],
            "value": None, "reason": report["reason"], "expression": None,
            "constraints": None, "verification_level": None,
        }
    return {
        "status": "conditional", "type": "Conditional", "export": report["export"],
        "value": None, "reason": None, "expression": report["expression"],
        "constraints": report["constraints"],
        "verification_level": report["verification_level"],
    }


def verification_view(record, report):
    if report is None:
        status = "not-run" if record is None else "error"
        return {"status": status, "ok": None, "level": None, "violations": None, "stats": None}
    if record["exit_code"] == 0 and report["ok"] is True:
        status, ok = "passed", True
    elif record["exit_code"] == 3 and report["ok"] is False:
        status, ok = "rejected", False
    else:
        status, ok = "error", None
    return {
        "status": status,
        "ok": ok,
        "level": report["verification_level"],
        "violations": report["violations"],
        "stats": report["stats"],
    }


def execution_view(record, report):
    if record is None or report is None:
        return None
    accepted = {0: "completed", 20: "fuel_exhausted", 21: "guest_trap", 22: "unclassified_trap"}
    if record["exit_code"] not in accepted or report["class"] != accepted[record["exit_code"]]:
        return None
    statuses = {
        "completed": "completed",
        "fuel_exhausted": "fuel-exhausted",
        "guest_trap": "guest-trap",
        "unclassified_trap": "unclassified-trap",
    }
    return {
        "status": statuses[report["class"]],
        "exit_code": record["exit_code"],
        "class": report["class"],
        "trapped": report["trapped"],
        "result": report["result"],
        "fuel_before": report["fuel_before"],
        "fuel_after": report["fuel_after"],
        "fuel_used": report["fuel_used"],
        "status_code": report["status"],
    }


def semantic_outcome(left, right):
    if left is None or right is None:
        return "not-assessed", "both sides were not executed"
    valid = {"completed", "fuel-exhausted", "guest-trap", "unclassified-trap"}
    if left.get("status") not in valid or right.get("status") not in valid:
        return "not-assessed", "at least one execution result is unavailable"

    def normalize(observation):
        if observation["status"] == "completed":
            return "completed", observation.get("result")
        if observation["status"] == "fuel-exhausted":
            return "fuel-exhausted", None
        return "trap", None

    if normalize(left) == normalize(right):
        return "semantically-identical", "both executions have the same return/trap/exhaustion outcome"
    return "different", "execution outcomes differ"


def comparison(dimension, outcome, detail):
    return {"dimension": dimension, "outcome": outcome, "detail": detail}


def build_comparisons(spec, bound, capabilities, instrument, verify, dump_record,
                      validate_record, command_records, module_sha, ric_module_sha, lf_source, ric_source):
    json_reports = (spec, bound, capabilities, instrument, verify)
    malformed = any(record["status"] in ("invalid-json", "invalid-report") for record in command_records)
    format_ok = all(report is not None for report in json_reports) and dump_record["status"] == "ok" and validate_record["status"] == "ok"
    format_outcome = "parseable" if format_ok else "not-parseable" if malformed else "not-assessed"

    if module_sha and ric_module_sha:
        module_outcome = "identical" if module_sha == ric_module_sha else "different"
        module_detail = "SHA-256 values compared from the bytes supplied to each source"
    else:
        module_outcome = "not-assessed"
        module_detail = "at least one source lacks a trustworthy module SHA-256"

    left = lf_source["cost_model_metadata"]
    right = ric_source["cost_model_metadata"]
    identity_keys = ("model_id", "spec_identity", "rule_id", "rule_sha256")
    if all(left.get(key) and right.get(key) for key in identity_keys):
        rule_outcome = "rule-identical" if all(left[key] == right[key] for key in identity_keys) else "different"
        rule_detail = "model id, spec identity, rule id and rule SHA-256 compared"
    else:
        rule_outcome = "not-assessed"
        rule_detail = "at least one source lacks complete rule identity"

    semantics, semantics_detail = semantic_outcome(lf_source.get("execution"), ric_source.get("execution"))
    if ric_source.get("execution") is None:
        semantics_detail = "RIC does not execute modules"

    if not left.get("model_id") or not right.get("model_id"):
        fuel_outcome, fuel_detail = "not-assessed", "at least one cost model id is missing"
    elif left["model_id"] != right["model_id"]:
        fuel_outcome, fuel_detail = "not-comparable", f"different cost models: {left['model_id']} vs {right['model_id']}"
    elif left.get("unit") != right.get("unit"):
        fuel_outcome, fuel_detail = "not-comparable", f"different units: {left.get('unit')} vs {right.get('unit')}"
    elif rule_outcome != "rule-identical":
        fuel_outcome, fuel_detail = "not-comparable", "rule identity is not identical"
    else:
        left_fuel = (lf_source.get("execution") or {}).get("fuel_used")
        right_fuel = (ric_source.get("execution") or {}).get("fuel_used")
        if is_int(left_fuel) and is_int(right_fuel):
            fuel_outcome, fuel_detail = "comparable", "same model, rule and unit with measured values on both sides"
        else:
            fuel_outcome, fuel_detail = "not-assessed", "same model and rule, but both sides have no measured fuel value"

    return [
        comparison("format", format_outcome, "required CLI reports parsed and wasm-tools validate/dump succeeded" if format_ok else "not all required reports and reference outputs are available"),
        comparison("module_identity", module_outcome, module_detail),
        comparison("rule_identity", rule_outcome, rule_detail),
        comparison("semantics", semantics, semantics_detail),
        comparison("fuel_values", fuel_outcome, fuel_detail),
    ]


def build_manifest(args):
    module_path = Path(args.module)
    data = module_path.read_bytes()
    module_sha = sha256(data)
    issues = []
    fatal = []
    expected = []
    runner = Runner(args.export, args.timeout, stable_argv=args.stable_argv)
    commands = []

    def execute(name, argv):
        record = runner.run(name, argv)
        commands.append(record)
        return record

    with tempfile.TemporaryDirectory(prefix="lia-") as temporary:
        work = Path(temporary)
        snapshot = work / "module.wasm"
        snapshot.write_bytes(data)
        metered = work / "module.metered.wasm"
        if args.stable_argv:
            runner.display_paths = {
                str(args.cli): "liwenfuel",
                str(args.wasm_tools): "wasm-tools",
                str(snapshot): "module.wasm",
                str(metered): "module.metered.wasm",
            }

        spec_record = execute("spec", [args.cli, "spec"])
        bound_argv = [args.cli, "bound", str(snapshot)]
        if args.bound_export:
            bound_argv += ["--export", args.bound_export]
        if args.param:
            bound_argv.append("--symbolic")
            for value in args.param:
                bound_argv += ["--param", value]
        bound_argv.append("--json")
        bound_record = execute("bound", bound_argv)
        caps_record = execute("capabilities", [args.cli, "capabilities"])
        instrument_record = execute("instrument", [args.cli, "instrument", str(snapshot), "-o", str(metered), "--json"])
        instrument = parse_report(instrument_record, validate_instrument, issues)

        verify_record = None
        verify = None
        if instrument_record["exit_code"] == 0 and metered.is_file():
            verify_record = execute("verify", [args.cli, "verify", str(metered), "--original", str(snapshot), "--json"])
            verify = parse_report(verify_record, validate_verify, issues)

        validate_record = execute("wasm-tools-validate", [args.wasm_tools, "validate", str(snapshot)])
        dump_record = execute("wasm-tools-dump", [args.wasm_tools, "dump", str(snapshot)])

        original_record = None
        original_report = None
        metered_record = None
        metered_report = None
        if args.invoke:
            if not args.no_original_run:
                original_record = execute("run-original", [args.cli, "run", str(snapshot), "--invoke", args.invoke, "--engine", args.engine, "--json"] + [item for value in args.arg for item in ("--arg", value)])
                original_report = parse_report(original_record, validate_run, issues)
            if instrument_record["exit_code"] == 0 and metered.is_file():
                run_argv = [args.cli, "run", str(metered), "--invoke", args.invoke, "--engine", args.engine]
                if args.fuel is not None:
                    run_argv += ["--fuel", str(args.fuel)]
                run_argv.append("--json")
                run_argv += [item for value in args.arg for item in ("--arg", value)]
                metered_record = execute("run-metered", run_argv)
                metered_report = parse_report(metered_record, validate_run, issues)

        spec = parse_report(spec_record, validate_spec, issues)
        bound = parse_report(bound_record, validate_bound, issues)
        capabilities = parse_report(caps_record, validate_capabilities, issues)

        snapshot_sha_after = sha256(snapshot.read_bytes()) if snapshot.is_file() else None
        snapshot_ok = snapshot_sha_after == module_sha
        if not snapshot_ok:
            fatal.append("module snapshot changed while external commands were running")

        metered_data = metered.read_bytes() if metered.is_file() else None
        metered_info = None
        if metered_data is not None:
            metered_info = {"sha256": sha256(metered_data), "bytes": len(metered_data), "export": None}
            if args.export:
                try:
                    export_dir = Path(args.export)
                    export_dir.mkdir(parents=True, exist_ok=True)
                    (export_dir / "module.metered.wasm").write_bytes(metered_data)
                    metered_info["export"] = "module.metered.wasm"
                except OSError as error:
                    fatal.append(f"cannot export metered module: {error}")

    for record in (spec_record, bound_record, caps_record):
        if record["exit_code"] != 0:
            if record["name"] == "bound" and record["exit_code"] == 2:
                record["status"] = "rejected"
                expected.append("bound rejected the input (exit 2)")
            else:
                fatal.append(f"{record['name']} failed with exit {record['exit_code']}")
    if instrument_record["exit_code"] == 2:
        instrument_record["status"] = "rejected"
        expected.append("instrument rejected the input as unsupported (exit 2)")
    elif instrument_record["exit_code"] != 0:
        fatal.append(f"instrument failed with exit {instrument_record['exit_code']}")
    if verify_record is not None:
        if verify_record["exit_code"] == 3 and verify and verify["ok"] is False:
            verify_record["status"] = "rejected"
            expected.append("verify rejected the metered module (exit 3)")
        elif verify_record["exit_code"] != 0 or verify is None or verify["ok"] is not True:
            fatal.append("verify did not return a valid passing report")
    elif instrument_record["exit_code"] == 0:
        fatal.append("verify was not run because no metered module was available")

    if validate_record["exit_code"] != 0:
        validate_record["status"] = "failed"
        fatal.append(f"wasm-tools validate failed with exit {validate_record['exit_code']}")
    if dump_record["exit_code"] != 0:
        dump_record["status"] = "failed"
        fatal.append(f"wasm-tools dump failed with exit {dump_record['exit_code']}")

    if instrument:
        if instrument["input"]["sha256"] != module_sha or instrument["input"]["bytes"] != len(data):
            fatal.append("instrument input identity does not match the module snapshot")
        if metered_info is None or instrument["output"]["bytes"] != metered_info["bytes"]:
            fatal.append("instrument output size does not match the metered module")
    if bound and bound.get("bound_type") == "conditional" and bound["module_sha256"] != module_sha:
        fatal.append("conditional bound is bound to a different module SHA-256")

    if spec and capabilities:
        for key in ("spec", "tool", "cost_model", "rule_id", "rule_sha256"):
            if spec[key] != capabilities[key]:
                fatal.append(f"spec/capabilities identity mismatch: {key}")
    if spec and instrument:
        for key in ("spec", "tool", "rule_id", "rule_sha256"):
            if spec[key] != instrument[key]:
                fatal.append(f"spec/instrument identity mismatch: {key}")
    if capabilities and instrument:
        for key in ("spec", "tool", "rule_id", "rule_sha256"):
            if capabilities[key] != instrument[key]:
                fatal.append(f"capabilities/instrument identity mismatch: {key}")
    if verify and instrument:
        stats = verify["stats"]
        plan = instrument["plan"]
        if stats["functions_checked"] != instrument["input"]["functions"] or stats["charge_points"] != plan["charge_points"] or stats["max_segment_cost"] != plan["max_segment_cost"]:
            fatal.append("verify stats do not match the instrument report")

    instructions = None
    opcodes = None
    dump_functions = None
    if dump_record["exit_code"] == 0:
        instructions, opcodes, dump_functions = count_instructions(dump_record["stdout"])
        if instrument and dump_functions != instrument["input"]["functions"]:
            fatal.append("wasm-tools dump function count does not match the instrument report")

    execution_status = "not-requested"
    original_observation = execution_view(original_record, original_report)
    metered_observation = execution_view(metered_record, metered_report)
    execution_semantics = "not-assessed"
    execution_detail = "execution was not requested"
    runtime_code = 0
    if args.invoke:
        execution_failed = False
        for name, record, report in (("run-original", original_record, original_report), ("run-metered", metered_record, metered_report)):
            if record is None:
                continue
            accepted = {0: "completed", 20: "fuel_exhausted", 21: "guest_trap", 22: "unclassified_trap"}
            if record["exit_code"] not in accepted or report is None or report["class"] != accepted[record["exit_code"]]:
                fatal.append(f"{name} failed or returned an inconsistent execution report")
                execution_failed = True
            else:
                record["status"] = {0: "ok", 20: "fuel-exhausted", 21: "guest-trap", 22: "unclassified-trap"}[record["exit_code"]]
                runtime_code = max(runtime_code, record["exit_code"])
        if execution_failed:
            execution_status = "failed"
        elif original_observation and metered_observation:
            execution_status = "complete"
            execution_semantics, execution_detail = semantic_outcome(original_observation, metered_observation)
            if execution_semantics == "different":
                fatal.append("original and metered execution outcomes differ")
        else:
            execution_status = "partial"
            execution_detail = "both original and metered modules were not executed"

    lf_metadata = cost_model_metadata(spec, capabilities, bound)
    lf_coverage_status = "reported" if spec and instrument else "unavailable"
    lf_source = {
        "source_id": "liwenfuel",
        "tool": spec.get("tool") if spec else capabilities.get("tool") if capabilities else None,
        "module": {"sha256": module_sha, "bytes": len(data)},
        "cost_model_metadata": lf_metadata,
        "coverage": {
            "status": lf_coverage_status,
            "opcodes_covered": spec.get("opcodes_covered") if spec else None,
            "functions": instrument["input"]["functions"] if instrument else None,
            "charge_points": instrument["plan"]["charge_points"] if instrument else None,
            "dynamic_sites": instrument["plan"]["dynamic_sites"] if instrument else None,
            "flat_table_ops": instrument["plan"]["flat_table_ops"] if instrument else None,
        },
        "verification": verification_view(verify_record, verify),
        "bound": bound_view(bound),
        "execution": metered_observation,
    }
    ric_module_sha = module_sha if snapshot_ok else None
    ric_source = {
        "source_id": "ric-v0",
        "tool": RIC_TOOL,
        "module": {"sha256": ric_module_sha, "bytes": len(data)},
        "cost_model_metadata": ric_metadata(),
        "coverage": {
            "status": "counted" if dump_record["exit_code"] == 0 else "unavailable",
            "instructions": instructions,
            "functions": dump_functions,
            "top_opcodes": dict(sorted(opcodes.items(), key=lambda item: (-item[1], item[0]))[:5]) if opcodes is not None else None,
        },
        "verification": {
            "status": "passed" if validate_record["exit_code"] == 0 else "failed",
            "ok": validate_record["exit_code"] == 0,
            "level": "binary-validation",
            "violations": None,
            "stats": None,
        },
        "bound": {"status": "not-provided", "type": "not-provided", "export": None, "value": None, "reason": None, "expression": None, "constraints": None, "verification_level": None},
        "execution": None,
    }

    comparisons = build_comparisons(spec, bound, capabilities, instrument, verify, dump_record, validate_record, commands, module_sha, ric_module_sha, lf_source, ric_source)
    for record in commands:
        if record["status"] in ("invalid-json", "invalid-report", "error"):
            fatal.append(f"{record['name']} did not produce a usable result")
    fatal.extend(runner.issues)
    issues.extend(fatal)
    issues.extend(expected)

    if fatal:
        status, exit_code = "internal-error", 70
    elif verify_record is not None and verify_record["exit_code"] == 3:
        status, exit_code = "verify-rejected", 3
    elif instrument_record["exit_code"] == 2 or bound_record["exit_code"] == 2:
        status, exit_code = "unsupported", 2
    elif runtime_code:
        if runtime_code == 20:
            status, exit_code = "fuel-exhausted", 20
        else:
            status, exit_code = "runtime-trap", runtime_code
    elif bound and bound.get("result") == "Unbounded":
        status, exit_code = "unbounded", 2
        expected.append("static bound is Unbounded")
    else:
        status, exit_code = "complete", 0

    return {
        "lia_version": LIA_VERSION,
        "schema_version": MANIFEST_SCHEMA_VERSION,
        "module": {"path": args.module, "sha256": module_sha, "bytes": len(data)},
        "instrumented_module": metered_info,
        "generated_by": {"tool": "lia_adapter.py", "version": "0.1"},
        "status": status,
        "exit_code": exit_code,
        "issues": issues,
        "sources": [lf_source, ric_source],
        "comparisons": comparisons,
        "commands": commands,
        "execution": {
            "status": execution_status,
            "engine": args.engine,
            "invoke": args.invoke,
            "arguments": args.arg,
            "fuel_budget": args.fuel,
            "original": original_observation,
            "metered": metered_observation,
            "semantics": execution_semantics,
            "detail": execution_detail,
        },
    }


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--module", required=True)
    parser.add_argument("--cli", required=True)
    parser.add_argument("--wasm-tools", required=True)
    parser.add_argument("--out", required=True)
    parser.add_argument("--export", help="write raw command output and the metered module to this directory")
    parser.add_argument("--bound-export", help="function export passed to liwenfuel bound --export")
    parser.add_argument("--param", action="append", default=[], help="use a symbolic bound; repeat idx:lo:hi")
    parser.add_argument("--invoke", help="execute this export on the original and metered modules")
    parser.add_argument("--arg", action="append", default=[], help="repeat an execution argument")
    parser.add_argument("--fuel", type=int, help="metered-module runtime budget")
    parser.add_argument("--engine", choices=("v8", "wasm5"), default="v8")
    parser.add_argument("--no-original-run", action="store_true", help="execute only the metered module")
    parser.add_argument("--stable-argv", action="store_true", help="record logical executable and snapshot names instead of host paths")
    parser.add_argument("--timeout", type=float, default=30.0)
    args = parser.parse_args()
    if args.timeout <= 0:
        parser.error("--timeout must be positive")
    if args.fuel is not None and args.fuel < 0:
        parser.error("--fuel must be non-negative")
    if args.fuel is not None and not args.invoke:
        parser.error("--fuel requires --invoke")
    if args.no_original_run and not args.invoke:
        parser.error("--no-original-run requires --invoke")
    if args.engine == "wasm5" and args.fuel is not None:
        parser.error("--fuel requires --engine v8")
    try:
        manifest = build_manifest(args)
    except OSError as error:
        print(f"lia: cannot read module or prepare workspace: {error}", file=sys.stderr)
        return 2
    try:
        output = Path(args.out)
        output.parent.mkdir(parents=True, exist_ok=True)
        output.write_text(json.dumps(manifest, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
    except OSError as error:
        print(f"lia: cannot write manifest: {error}", file=sys.stderr)
        return 70
    print(f"wrote {args.out}: status={manifest['status']} exit={manifest['exit_code']}")
    return manifest["exit_code"]


if __name__ == "__main__":
    sys.exit(main())
