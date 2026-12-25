#!/usr/bin/env python3
"""Zero-dependency reference checker for LIWENFuel receipts and certificates.

Modes (auto-detected when --mode is omitted):

* gc-receipt-v1  --verify a sealed `gc-receipt-v1` against the two modules.
* cert-v2        --verify a `liwenfuel.cert.v2` custom section or JSON file:
                   recompute `ruleset_v2_sha256`, and with --witness the
                   `opt_witness_sha256`; with --original the module digests.
* admit-v2       --recompute the multi-dimensional admission decision.

Only hashlib, json, argparse and sys are used; nothing is imported from
LIWENFuel. The canonical encodings mirror `src/cert` and `src/gcprofile`.

Exit: 0 verified, 3 rejected, 2 input error, 1 usage error.
"""
import argparse
import hashlib
import json
import re
import sys
from pathlib import Path

SCHEMA_VERSION = "gc-receipt-v1"
PROFILE = "gc-restricted-2"
COST_MODEL = "gc-cost-v2"
LAYOUT_ID = "gc-metering-layout-v2"
ENGINE = "v8"
START_FUEL = 100000000
INT_MAX = 2**53 - 1
HEX64 = re.compile(r"^[0-9a-f]{64}$")
STRING_FIELDS = (
    "schema_version", "profile_version", "cost_model", "cost_model_sha256",
    "layout_id", "layout_sha256", "original_sha256", "metered_sha256",
    "erased_sha256", "instrument_check", "export", "engine", "engine_version",
    "class", "result", "printed", "status", "run_status", "receipt_sha256",
)
RUN_STATUSES = ("passed", "failed", "expected-difference", "not-executed")
TRAPPED_CLASSES = ("fuel_exhausted", "guest_trap", "unclassified_trap")
REQUIRED = (
    "schema_version", "profile_version", "cost_model", "cost_model_sha256",
    "layout_id", "layout_sha256", "original_sha256", "metered_sha256",
    "erased_sha256", "erased_bytes_equal", "instrument_check", "export",
    "arguments", "budget", "budget_explicit", "start_fuel", "engine",
    "engine_version", "class", "trapped", "result", "printed", "status",
    "fuel_before", "fuel_after", "charged", "run_status", "receipt_sha256",
)
INT_FIELDS = ("budget", "start_fuel", "fuel_before", "fuel_after", "charged")
BOOL_FIELDS = ("erased_bytes_equal", "budget_explicit", "trapped")
CERT_V2_SECTION = "liwenfuel.cert.v2"
CERT_V2_KEYS = (
    "abi_sha256 abi_version charge_points cost_model_id enabled_passes "
    "erased_sha256 max_coalesce_slack max_mem_pages max_overrun_fuel "
    "max_segment_cost max_stack_limit max_tbl_elems opt_profile_sha256 "
    "opt_witness_sha256 orig_sha256 policy_sha256 rule_sha256 "
    "ruleset_v2_sha256 schema_version spec spec_version start_fuel "
    "support_profile support_profile_sha256 tool trace_profile_sha256"
).split()
CERT_V2_HEX = (
    "abi_sha256", "erased_sha256", "opt_profile_sha256", "opt_witness_sha256",
    "orig_sha256", "policy_sha256", "rule_sha256", "ruleset_v2_sha256",
    "support_profile_sha256", "trace_profile_sha256",
)
ADMIT_V2_KEYS = (
    "schema_version", "export", "orig_sha256", "args", "budget_fuel",
    "budget_depth", "budget_mem_pages", "req_fuel", "req_depth",
    "req_mem_pages", "decision", "exit_code", "violations",
)


def fail(message):
    raise ValueError(message)


def reject_duplicates(pairs):
    result = {}
    for key, value in pairs:
        if key in result:
            raise ValueError("duplicate JSON key: " + key)
        result[key] = value
    return result


def escape(value):
    """RFC 8259 escaping identical to `@cert.json_escape` in MoonBit."""
    out = []
    for ch in value:
        code = ord(ch)
        if ch == '"':
            out.append('\\"')
        elif ch == "\\":
            out.append("\\\\")
        elif ch == "\b":
            out.append("\\b")
        elif ch == "\f":
            out.append("\\f")
        elif ch == "\n":
            out.append("\\n")
        elif ch == "\r":
            out.append("\\r")
        elif ch == "\t":
            out.append("\\t")
        elif code < 0x20:
            out.append("\\u00%02x" % code)
        else:
            out.append(ch)
    return "".join(out)


def make_expect(checks, mismatches):
    def expect(label, condition, detail=""):
        checks.append(label)
        if not condition:
            mismatches.append(label + (": " + detail if detail else ""))
    return expect


def canonical_body(doc):
    args = doc["arguments"]
    truth = lambda value: "true" if value else "false"
    lines = [
        escape(doc["schema_version"]),
        "profile_version=" + escape(doc["profile_version"]),
        "cost_model=" + escape(doc["cost_model"]),
        "cost_model_sha256=" + escape(doc["cost_model_sha256"]),
        "layout_id=" + escape(doc["layout_id"]),
        "layout_sha256=" + escape(doc["layout_sha256"]),
        "original_sha256=" + escape(doc["original_sha256"]),
        "metered_sha256=" + escape(doc["metered_sha256"]),
        "erased_sha256=" + escape(doc["erased_sha256"]),
        "erased_bytes_equal=" + truth(doc["erased_bytes_equal"]),
        "instrument_check=" + escape(doc["instrument_check"]),
        "export=" + escape(doc["export"]),
        "arguments=" + escape("-" if not args else ",".join(args)),
        "budget=" + str(doc["budget"]),
        "budget_explicit=" + truth(doc["budget_explicit"]),
        "start_fuel=" + str(doc["start_fuel"]),
        "engine=" + escape(doc["engine"]),
        "engine_version=" + escape(doc["engine_version"]),
        "class=" + escape(doc["class"]),
        "trapped=" + truth(doc["trapped"]),
        "result=" + escape(doc["result"]),
        "printed=" + escape(doc["printed"]),
        "status=" + escape(doc["status"]),
        "fuel_before=" + str(doc["fuel_before"]),
        "fuel_after=" + str(doc["fuel_after"]),
        "charged=" + str(doc["charged"]),
        "run_status=" + escape(doc["run_status"]),
    ]
    return "\n".join(lines) + "\n"


def check_document(doc, original, metered, pins):
    checks, mismatches = [], []
    expect = make_expect(checks, mismatches)
    if not isinstance(doc, dict):
        fail("receipt is not a JSON object")
    extra = sorted(set(doc) - set(REQUIRED))
    expect("fields.required", all(key in doc for key in REQUIRED),
           "missing " + ", ".join(key for key in REQUIRED if key not in doc))
    expect("fields.no-extras", not extra, "unexpected " + ", ".join(extra))
    if mismatches:
        return checks, mismatches
    expect("identity.schema", doc["schema_version"] == SCHEMA_VERSION,
           str(doc["schema_version"]))
    expect("identity.profile", doc["profile_version"] == PROFILE,
           str(doc["profile_version"]))
    expect("identity.cost-model", doc["cost_model"] == COST_MODEL,
           str(doc["cost_model"]))
    expect("identity.layout", doc["layout_id"] == LAYOUT_ID, str(doc["layout_id"]))
    if pins["cost_model_sha256"] is not None:
        expect("identity.cost-model-sha256",
               doc["cost_model_sha256"] == pins["cost_model_sha256"],
               "receipt " + str(doc["cost_model_sha256"]))
    if pins["layout_sha256"] is not None:
        expect("identity.layout-sha256",
               doc["layout_sha256"] == pins["layout_sha256"],
               "receipt " + str(doc["layout_sha256"]))
    for key in ("cost_model_sha256", "layout_sha256", "original_sha256",
                "metered_sha256", "erased_sha256", "receipt_sha256"):
        value = doc.get(key)
        expect("format." + key, isinstance(value, str) and bool(HEX64.match(value)),
               str(value))
    for key in STRING_FIELDS:
        expect("format." + key, isinstance(doc.get(key), str), str(doc.get(key)))
    for key in INT_FIELDS:
        value = doc.get(key)
        low = -INT_MAX if key == "fuel_after" else 0
        expect("format." + key,
               isinstance(value, int) and not isinstance(value, bool)
               and low <= value <= INT_MAX, str(value))
    for key in BOOL_FIELDS:
        expect("format." + key, isinstance(doc.get(key), bool), str(doc.get(key)))
    expect("format.export", isinstance(doc.get("export"), str) and
           0 < len(doc["export"]) <= 4096, str(doc.get("export")))
    expect("format.arguments", isinstance(doc.get("arguments"), list) and
           all(isinstance(item, str) for item in doc["arguments"]),
          str(doc.get("arguments")))
    if isinstance(doc.get("arguments"), list):
        args = doc["arguments"]
        expect("format.arguments-unambiguous",
               not (len(args) == 1 and args[0] == "-") and
               all("," not in item and "\n" not in item and "\r" not in item
                   for item in args), str(args))
    if (any(not isinstance(doc.get(key), str) for key in STRING_FIELDS) or
            any(not isinstance(doc.get(key), int) or isinstance(doc.get(key), bool)
                for key in INT_FIELDS) or
            not isinstance(doc.get("arguments"), list) or
            not isinstance(doc.get("export"), str)):
        return checks, mismatches
    expect("identity.engine", doc["engine"] == ENGINE, str(doc["engine"]))
    expect("identity.start-fuel", doc["start_fuel"] == START_FUEL,
           str(doc["start_fuel"]))
    expect("identity.run-status", doc["run_status"] in RUN_STATUSES,
           str(doc["run_status"]))
    expect("identity.class-trapped",
           not (doc["class"] == "completed" and doc["trapped"]) and
           not (doc["class"] in TRAPPED_CLASSES and not doc["trapped"]),
           "class=" + str(doc["class"]) + " trapped=" + str(doc["trapped"]))
    if doc["run_status"] == "passed":
        expect("identity.passed-class",
               doc["class"] == "completed" and not doc["trapped"] and
               doc["status"] in ("0", "null"),
               "class=" + str(doc["class"]) + " status=" + str(doc["status"]))
    if doc["run_status"] == "expected-difference":
        expect("identity.expected-class",
               doc["class"] == "fuel_exhausted" or doc["trapped"],
               "class=" + str(doc["class"]))
    expect("modules.original", doc["original_sha256"] == original,
           "receipt " + doc["original_sha256"] + " file " + original)
    expect("modules.metered", doc["metered_sha256"] == metered,
           "receipt " + doc["metered_sha256"] + " file " + metered)
    expect("modules.erased-equals-original",
           doc["erased_sha256"] == doc["original_sha256"], doc["erased_sha256"])
    expect("modules.erased-bytes-equal", doc["erased_bytes_equal"] is True,
           str(doc["erased_bytes_equal"]))
    expect("modules.instrument-check", doc["instrument_check"] == "verified",
           str(doc["instrument_check"]))
    before, after, charged = doc["fuel_before"], doc["fuel_after"], doc["charged"]
    start = doc["budget"] if doc["budget_explicit"] else doc["start_fuel"]
    expect("ledger.charged", charged == before - after,
           str(before) + " - " + str(after) + " != " + str(charged))
    expect("ledger.before", before == start,
           "fuel_before " + str(before) + " != " + str(start))
    expect("ledger.non-negative", charged >= 0, str(charged))
    seal = hashlib.sha256(canonical_body(doc).encode("utf-8")).hexdigest()
    expect("seal.receipt", seal == doc["receipt_sha256"],
           "canonical " + seal + " receipt " + doc["receipt_sha256"])
    return checks, mismatches


def reject_json_constant(token):
    raise ValueError("non-standard JSON constant: " + token)


def read_uleb(data, pos):
    result, shift = 0, 0
    while True:
        if pos >= len(data):
            raise ValueError("truncated ULEB")
        if shift > 63:
            raise ValueError("ULEB exceeds 64-bit width")
        byte = data[pos]
        pos += 1
        result |= (byte & 0x7F) << shift
        if not byte & 0x80:
            return result, pos
        shift += 7


def cert_payload_from_wasm(data):
    if len(data) < 8 or data[:4] != b"\x00asm" or data[4:8] != b"\x01\x00\x00\x00":
        raise ValueError("not a core wasm v1 module")
    pos = 8
    found = None
    while pos < len(data):
        section_id = data[pos]
        pos += 1
        size, pos = read_uleb(data, pos)
        end = pos + size
        if end > len(data):
            raise ValueError("section overruns module")
        if section_id == 0:
            name_len, name_pos = read_uleb(data, pos)
            if name_pos + name_len > end:
                raise ValueError("custom section name overruns section")
            name = data[name_pos:name_pos + name_len]
            if name.decode("utf-8", "strict") == CERT_V2_SECTION:
                if found is not None:
                    raise ValueError("duplicate " + CERT_V2_SECTION + " custom section")
                found = data[name_pos + name_len:end]
        pos = end
    if found is None:
        raise ValueError("missing " + CERT_V2_SECTION + " custom section")
    return found


def ruleset_v2_sha256(cert):
    body = (
        "ruleset:v2\n"
        "rule:" + cert["rule_sha256"] + "\n"
        "support:" + cert["support_profile_sha256"] + "\n"
        "abi:" + cert["abi_sha256"] + "\n"
        "policy:" + cert["policy_sha256"] + "\n"
        "opt_profile:" + cert["opt_profile_sha256"] + "\n"
        "trace:" + cert["trace_profile_sha256"] + "\n"
    )
    return hashlib.sha256(body.encode("utf-8")).hexdigest()


def canonical_witness(value):
    """Compact canonical JSON for `opt-witness-v1` (explicit key order)."""
    def ordered(obj, keys):
        return {key: obj[key] for key in keys}

    funcs = []
    for func in value["functions"]:
        funcs.append({
            "coalesced_regions": [
                ordered(r, ("end_idx", "hoisted_cost", "max_cost",
                            "min_cost", "start_idx"))
                for r in func["coalesced_regions"]],
            "elided_leaf_stack": func["elided_leaf_stack"],
            "elided_nan_sites": [
                ordered(s, ("instr_idx", "reason"))
                for s in func["elided_nan_sites"]],
            "func_index": func["func_index"],
            "leaf_callee_margin": func["leaf_callee_margin"],
        })
    doc = {
        "functions": funcs,
        "max_coalesce_slack": value["max_coalesce_slack"],
        "schema_version": value["schema_version"],
    }
    return json.dumps(doc, ensure_ascii=False, separators=(",", ":"))


def check_cert_v2(doc, original, witness, pins):
    checks, mismatches = [], []
    expect = make_expect(checks, mismatches)
    if not isinstance(doc, dict):
        fail("certificate is not a JSON object")
    expect("fields.required", all(key in doc for key in CERT_V2_KEYS),
           "missing " + ", ".join(key for key in CERT_V2_KEYS if key not in doc))
    extra = sorted(set(doc) - set(CERT_V2_KEYS))
    expect("fields.no-extras", not extra, "unexpected " + ", ".join(extra))
    if mismatches:
        return checks, mismatches
    expect("identity.schema", doc["schema_version"] == "cert-v2",
           str(doc["schema_version"]))
    expect("identity.spec", doc["spec"] == "LFS-2", str(doc["spec"]))
    expect("identity.spec-version", doc["spec_version"] == "2.0.0",
           str(doc["spec_version"]))
    expect("identity.abi", doc["abi_version"] == "lfs-abi-v2",
           str(doc["abi_version"]))
    for key in CERT_V2_HEX:
        value = doc.get(key)
        expect("format." + key,
               isinstance(value, str) and bool(HEX64.match(value)), str(value))
    if any(not isinstance(doc.get(key), str) for key in CERT_V2_HEX):
        return checks, mismatches
    if pins["cost_model_sha256"] is not None:
        expect("identity.rule-sha256",
               doc["rule_sha256"] == pins["cost_model_sha256"],
               "cert " + doc["rule_sha256"])
    ruleset = ruleset_v2_sha256(doc)
    expect("ruleset.recompute", ruleset == doc["ruleset_v2_sha256"],
           "canonical " + ruleset + " cert " + doc["ruleset_v2_sha256"])
    if witness is not None:
        sha = hashlib.sha256(canonical_witness(witness).encode("utf-8")).hexdigest()
        expect("witness.recompute", sha == doc["opt_witness_sha256"],
               "canonical " + sha + " cert " + doc["opt_witness_sha256"])
    for key in ("start_fuel", "charge_points", "max_segment_cost",
                "max_overrun_fuel", "max_coalesce_slack", "max_stack_limit",
                "max_mem_pages", "max_tbl_elems"):
        if key in doc:
            val = doc[key]
            expect("format." + key,
                   isinstance(val, int) and not isinstance(val, bool) and val >= 0,
                   str(val))
    if "enabled_passes" in doc:
        ep = doc["enabled_passes"]
        expect("format.enabled_passes",
               isinstance(ep, list) and all(isinstance(x, str) for x in ep),
               str(ep))
    if original is not None:
        expect("modules.orig", doc["orig_sha256"] == original,
               "cert " + doc["orig_sha256"] + " file " + original)
        expect("modules.erased", doc["erased_sha256"] == doc["orig_sha256"],
               doc["erased_sha256"])
    return checks, mismatches


def check_admit_v2(doc, original, pins):
    checks, mismatches = [], []
    expect = make_expect(checks, mismatches)
    if not isinstance(doc, dict):
        fail("admission is not a JSON object")
    expect("fields.required", all(key in doc for key in ADMIT_V2_KEYS),
           "missing " + ", ".join(key for key in ADMIT_V2_KEYS if key not in doc))
    extra = sorted(set(doc) - set(ADMIT_V2_KEYS))
    expect("fields.no-extras", not extra, "unexpected " + ", ".join(extra))
    if mismatches:
        return checks, mismatches
    expect("identity.schema", doc["schema_version"] == "admit-v2",
           str(doc["schema_version"]))
    expect("identity.decision", doc["decision"] in ("admit", "reject"),
           str(doc["decision"]))
    exit_code = doc["exit_code"]
    expect("format.exit_code",
           isinstance(exit_code, int) and not isinstance(exit_code, bool)
           and exit_code in (0, 20), str(exit_code))
    if isinstance(exit_code, int) and not isinstance(exit_code, bool):
        expect("decision.exit_code", (exit_code == 0) == (doc["decision"] == "admit"),
               "decision=" + str(doc["decision"]) + " exit_code=" + str(exit_code))
    violations = doc["violations"]
    expect("format.violations",
           isinstance(violations, list) and all(isinstance(v, str) for v in violations),
           str(violations))
    expect("format.export", isinstance(doc["export"], str), str(doc["export"]))
    args_val = doc["args"]
    expect("format.args",
           isinstance(args_val, list)
           and all(isinstance(v, int) and not isinstance(v, bool) for v in args_val),
           str(args_val))
    if "orig_sha256" in doc:
        val = doc["orig_sha256"]
        expect("format.orig_sha256",
               isinstance(val, str) and bool(HEX64.match(val)), str(val))
    names = ("req_fuel", "req_depth", "req_mem_pages",
             "budget_fuel", "budget_depth", "budget_mem_pages")
    for key in names:
        value = doc.get(key)
        expect("format." + key,
               isinstance(value, int) and not isinstance(value, bool) and value >= 0,
               str(value))
    if any(not isinstance(doc.get(key), int) or isinstance(doc.get(key), bool)
           for key in names):
        return checks, mismatches
    admitted = (
        doc["req_fuel"] <= doc["budget_fuel"] and
        doc["req_depth"] <= doc["budget_depth"] and
        doc["req_mem_pages"] <= doc["budget_mem_pages"]
    )
    expect("decision.recompute", (doc["decision"] == "admit") == admitted,
           "req=(" + str(doc["req_fuel"]) + "," + str(doc["req_depth"]) + "," +
           str(doc["req_mem_pages"]) + ") budget=(" + str(doc["budget_fuel"]) +
           "," + str(doc["budget_depth"]) + "," + str(doc["budget_mem_pages"]) + ")")
    if original is not None and "orig_sha256" in doc:
        expect("modules.orig", doc["orig_sha256"] == original,
               "admission " + str(doc["orig_sha256"]) + " file " + original)
    return checks, mismatches


def load_document(path):
    data = path.read_bytes()
    if data[:4] == b"\x00asm":
        return True, json.loads(cert_payload_from_wasm(data).decode("utf-8"),
                                object_pairs_hook=reject_duplicates,
                                parse_constant=reject_json_constant)
    return False, json.loads(data.decode("utf-8"),
                             object_pairs_hook=reject_duplicates,
                             parse_constant=reject_json_constant)


def emit(report, as_json):
    if as_json:
        print(json.dumps(report, indent=2))
        return
    name = report["schema_version"]
    if name.endswith("-v1"):
        name = name[:-3]
    print(name + ": " + report["status"])
    print("  checks=" + str(len(report["checks"])) +
          " mismatches=" + str(len(report["mismatches"])))
    for item in report["mismatches"]:
        print("  " + item)
    print("  replay=not-executed")


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("receipt")
    parser.add_argument("original", nargs="?")
    parser.add_argument("metered", nargs="?")
    parser.add_argument("--json", action="store_true")
    parser.add_argument("--cost-model-sha256", default=None)
    parser.add_argument("--layout-sha256", default=None)
    parser.add_argument("--mode", choices=("auto", "gc-receipt-v1", "cert-v2",
                                           "admit-v2"), default="auto")
    parser.add_argument("--witness", default=None)
    parser.add_argument("--original", dest="original_file", default=None)
    args = parser.parse_args()
    pins = {
        "cost_model_sha256": args.cost_model_sha256,
        "layout_sha256": args.layout_sha256,
    }
    for name, value in pins.items():
        if value is not None and not HEX64.match(value):
            print("receipt-check: " + name + " is not a lowercase SHA-256",
                  file=sys.stderr)
            return 1
    receipt_path = Path(args.receipt)
    if not receipt_path.is_file():
        print("receipt-check: missing receipt or module file", file=sys.stderr)
        return 2
    try:
        is_wasm, doc = load_document(receipt_path)
    except (OSError, UnicodeDecodeError, json.JSONDecodeError, ValueError) as exc:
        print("receipt-check: cannot parse receipt: " + str(exc), file=sys.stderr)
        return 2
    mode = args.mode
    if mode == "auto":
        schema = doc.get("schema_version") if isinstance(doc, dict) else None
        mode = ("cert-v2" if is_wasm or schema == "cert-v2" else
                "admit-v2" if schema == "admit-v2" else "gc-receipt-v1")
    if mode in ("cert-v2", "admit-v2"):
        path = args.original_file or args.original
        original = None
        if path is not None:
            if not Path(path).is_file():
                print("receipt-check: missing original module file", file=sys.stderr)
                return 2
            original = hashlib.sha256(Path(path).read_bytes()).hexdigest()
        witness = None
        if args.witness is not None:
            witness_path = Path(args.witness)
            if not witness_path.is_file():
                print("receipt-check: missing witness file", file=sys.stderr)
                return 2
            try:
                witness = json.loads(witness_path.read_text(encoding="utf-8"),
                                     object_pairs_hook=reject_duplicates,
                                     parse_constant=reject_json_constant)
            except (OSError, UnicodeDecodeError, json.JSONDecodeError,
                    ValueError) as exc:
                print("receipt-check: cannot parse witness: " + str(exc),
                      file=sys.stderr)
                return 2
        try:
            if mode == "cert-v2":
                checks, mismatches = check_cert_v2(doc, original, witness, pins)
            else:
                checks, mismatches = check_admit_v2(doc, original, pins)
        except (KeyError, TypeError, ValueError) as exc:
            checks, mismatches = [], [mode + " shape: " + str(exc)]
        status = "verified" if not mismatches else "rejected"
        emit({
            "schema_version": mode + "-reference-check-v1",
            "mode": mode,
            "verification_scope": "envelope-only (does not erase/verify wasm bytecode)",
            "status": status,
            "checks": checks,
            "mismatches": mismatches,
            "replay": "not-executed (reference checker does not run V8)",
        }, args.json)
        return 0 if status == "verified" else 3
    if args.original is None or args.metered is None:
        print("receipt-check: gc-receipt-v1 needs RECEIPT ORIGINAL METERED",
              file=sys.stderr)
        return 1
    paths = [Path(args.original), Path(args.metered)]
    if any(not path.is_file() for path in paths):
        print("receipt-check: missing receipt or module file", file=sys.stderr)
        return 2
    original = hashlib.sha256(paths[0].read_bytes()).hexdigest()
    metered = hashlib.sha256(paths[1].read_bytes()).hexdigest()
    try:
        checks, mismatches = check_document(doc, original, metered, pins)
    except (KeyError, TypeError, ValueError) as exc:
        checks, mismatches = [], ["receipt shape: " + str(exc)]
    status = "verified" if not mismatches else "rejected"
    emit({
        "schema_version": "gc-reference-receipt-check-v1",
        "verification_scope": "envelope-only (does not erase/verify wasm bytecode)",
        "status": status,
        "checks": checks,
        "mismatches": mismatches,
        "replay": "not-executed (reference checker does not run V8)",
    }, args.json)
    return 0 if status == "verified" else 3


if __name__ == "__main__":
    raise SystemExit(main())
