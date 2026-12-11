#!/usr/bin/env python3
"""Independent reference checker for LIWENFuel `gc-receipt-v1`.

This file deliberately imports nothing from LIWENFuel. It reimplements the
receipt invariants from `docs/GC-RECEIPT.md` and
`docs/schema/gc-receipt.schema.json` in Python, so the sealed record can be
checked on a machine that only has Python and the two module files.

It verifies identity constants, module digests, erasure binding, ledger
arithmetic and the canonical `receipt_sha256` seal. It does not execute V8 and
therefore does not replay the runtime observation; that remains the job of
`liwenfuel gc-check-receipt`.

Usage:
  python3 receipt_check.py RECEIPT ORIGINAL METERED [--json]
      [--cost-model-sha256 HEX] [--layout-sha256 HEX]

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


def canonical_body(doc):
    args = doc["arguments"]
    args_line = "-" if not args else ",".join(args)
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
        "arguments=" + escape(args_line),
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
    checks = []
    mismatches = []

    def expect(label, condition, detail=""):
        checks.append(label)
        if not condition:
            mismatches.append(label + (": " + detail if detail else ""))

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
                   for item in args),
               str(args))
    if (any(not isinstance(doc.get(key), str) for key in STRING_FIELDS) or
            any(not isinstance(doc.get(key), int) or isinstance(doc.get(key), bool)
                for key in INT_FIELDS) or
            not isinstance(doc.get("arguments"), list) or
            not isinstance(doc.get("export"), str)):
        # 类型前置守卫：后面的规范编码与算术只处理已通过类型检查的字段。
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
           doc["erased_sha256"] == doc["original_sha256"],
           doc["erased_sha256"])
    expect("modules.erased-bytes-equal", doc["erased_bytes_equal"] is True,
           str(doc["erased_bytes_equal"]))
    expect("modules.instrument-check", doc["instrument_check"] == "verified",
           str(doc["instrument_check"]))

    before = doc["fuel_before"]
    after = doc["fuel_after"]
    charged = doc["charged"]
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


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("receipt")
    parser.add_argument("original")
    parser.add_argument("metered")
    parser.add_argument("--json", action="store_true")
    parser.add_argument("--cost-model-sha256", default=None)
    parser.add_argument("--layout-sha256", default=None)
    args = parser.parse_args()
    pins = {
        "cost_model_sha256": args.cost_model_sha256,
        "layout_sha256": args.layout_sha256,
    }
    for name, value in pins.items():
        if value is not None and not HEX64.match(value):
            print("receipt-check: " + name + " is not a lowercase SHA-256", file=sys.stderr)
            return 1
    paths = [Path(args.receipt), Path(args.original), Path(args.metered)]
    if any(not path.is_file() for path in paths):
        print("receipt-check: missing receipt or module file", file=sys.stderr)
        return 2
    receipt_path, original_path, metered_path = paths
    try:
        doc = json.loads(
            receipt_path.read_text(encoding="utf-8"),
            object_pairs_hook=reject_duplicates,
        )
    except (OSError, UnicodeDecodeError, json.JSONDecodeError, ValueError) as exc:
        print("receipt-check: cannot parse receipt: " + str(exc), file=sys.stderr)
        return 2
    original = hashlib.sha256(original_path.read_bytes()).hexdigest()
    metered = hashlib.sha256(metered_path.read_bytes()).hexdigest()
    try:
        checks, mismatches = check_document(doc, original, metered, pins)
    except (KeyError, TypeError, ValueError) as exc:
        checks, mismatches = [], ["receipt shape: " + str(exc)]

    status = "verified" if not mismatches else "rejected"
    report = {
        "schema_version": "gc-reference-receipt-check-v1",
        "status": status,
        "checks": checks,
        "mismatches": mismatches,
        "replay": "not-executed (reference checker does not run V8)",
    }
    if args.json:
        print(json.dumps(report, indent=2))
    else:
        print("gc-reference-receipt-check: " + status)
        print("  checks=" + str(len(checks)) + " mismatches=" + str(len(mismatches)))
        for item in mismatches:
            print("  " + item)
        print("  replay=not-executed")
    return 0 if status == "verified" else 3


if __name__ == "__main__":
    raise SystemExit(main())
