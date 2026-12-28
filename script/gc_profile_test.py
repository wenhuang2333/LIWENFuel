#!/usr/bin/env python3
"""Phase A Wasm-GC closed-profile contract test.

Checks `gc-profile` publishes a versioned, closed catalog with no supported
instruction or type, and that `gc-admit` classifies modules fail-closed:
GC instructions and type forms are rejected with LF-E002 and an absolute byte
offset; non-GC unsupported features stay rejected; malformed bytes stay
LF-E001. The script also validates both JSON reports against their schemas.

Usage: python3 script/gc_profile_test.py [--cli PATH]
Exit: 0 all cases passed; 1 failure.
"""
import argparse
import hashlib
import json
import subprocess
import tempfile
from pathlib import Path

try:
    import jsonschema
except ImportError:
    jsonschema = None

ROOT = Path(__file__).resolve().parent.parent
CASES = 0


def uleb(n):
    out = bytearray()
    while True:
        b = n & 0x7F
        n >>= 7
        if n:
            out.append(b | 0x80)
        else:
            out.append(b)
            return bytes(out)


def section(sid, payload):
    return bytes([sid]) + uleb(len(payload)) + payload


def vec(items):
    return uleb(len(items)) + b"".join(items)


def module_with_body(body):
    types = section(1, vec([bytes([0x60, 0x00, 0x00])]))
    funcs = section(3, vec([bytes([0x00])]))
    code = section(10, vec([uleb(len(body)) + body]))
    return b"\0asm\x01\0\0\0" + types + funcs + code


def type_only(entry):
    return b"\0asm\x01\0\0\0" + section(1, vec([entry]))


def gc_body(sub):
    return bytes([0x00, 0xFB, *uleb(sub), 0x0B])


def run(cli, *argv):
    proc = subprocess.run(
        [str(cli), *map(str, argv)], capture_output=True, text=True, check=False
    )
    return proc.returncode, proc.stdout, proc.stderr


def main():
    global CASES
    parser = argparse.ArgumentParser()
    parser.add_argument(
        "--cli",
        default=str(ROOT / "_build/native/debug/build/cmd/liwenfuel/liwenfuel.exe"),
    )
    args = parser.parse_args()
    cli = Path(args.cli).resolve()
    if not cli.exists():
        raise SystemExit(f"CLI not found: {cli}")

    work = Path(tempfile.mkdtemp(prefix="lf_gc_"))
    schemas = {}
    if jsonschema is not None:
        for name, path in (
            ("profile", "contracts/schemas/gc-profile.schema.json"),
            ("admission", "contracts/schemas/gc-admission.schema.json"),
            ("graph", "contracts/schemas/gc-type-graph.schema.json"),
            ("typecheck", "contracts/schemas/gc-type-check.schema.json"),
            ("recheck", "contracts/schemas/gc-type-recheck.schema.json"),
            ("inventory", "contracts/schemas/gc-instruction-inventory.schema.json"),
            ("cost", "contracts/schemas/gc-cost-model.schema.json"),
            ("costcheck", "contracts/schemas/gc-cost-recheck.schema.json"),
            ("metering", "contracts/schemas/gc-metering-plan.schema.json"),
            ("check", "contracts/schemas/gc-plan-check.schema.json"),
            ("invcheck", "contracts/schemas/gc-inventory-check.schema.json"),
            ("graphcheck", "contracts/schemas/gc-graph-check.schema.json"),
        ):
            schemas[name] = jsonschema.Draft202012Validator(
                json.loads((ROOT / path).read_text())
            )

    def case(label, condition):
        global CASES
        if not condition:
            raise AssertionError(label)
        CASES += 1

    def validate(kind, document, label):
        if kind not in schemas:
            return
        errors = sorted(
            schemas[kind].iter_errors(document), key=lambda e: list(e.path)
        )
        if errors:
            detail = "; ".join(f"{list(e.path)}: {e.message}" for e in errors[:4])
            raise AssertionError(f"{label} violates its schema: {detail}")

    def json_command(*argv):
        rc, out, err = run(cli, *argv, "--json")
        try:
            return rc, json.loads(out), out
        except json.JSONDecodeError:
            raise AssertionError(
                f"{argv[0]} did not emit JSON: rc={rc} stdout={out[:200]!r} "
                f"stderr={err[:200]!r}"
            )

    def write_module(label, payload):
        path = work / f"{label}.wasm"
        path.write_bytes(payload)
        return path

    # 1. The profile is closed, versioned and deterministic.
    rc, profile, profile_out = json_command("gc-profile")
    validate("profile", profile, "gc-profile")
    case("gc-profile exits zero", rc == 0)
    case("profile version is gc-restricted-0", profile["profile_version"] == "gc-restricted-0")
    case("profile is defined-unsupported", profile["status"] == "defined-unsupported")
    case("no instruction is supported", profile["supported_instructions"] == [])
    case("no type is supported", profile["supported_types"] == [])
    case("thirty-one GC instructions are catalogued", len(profile["instructions"]) == 31)
    case("first instruction is struct.new", profile["instructions"][0]["name"] == "struct.new")
    case("last instruction is i31.get_u", profile["instructions"][-1]["name"] == "i31.get_u")
    case("seven GC type forms are catalogued", len(profile["type_forms"]) == 7)
    case("cost model stays cost-v1", profile["cost_model"] == "cost-v1")
    case("GC cost is undefined", profile["cost_status"] == "undefined-for-gc")

    canonical = []
    canonical.append("gc-profile-v1")
    canonical.append("profile_version=gc-restricted-0")
    canonical.append("status=defined-unsupported")
    canonical.append("cost_model=cost-v1")
    canonical.append("cost_status=undefined-for-gc")
    for item in profile["instructions"]:
        canonical.append(
            f"op|0x{item['subopcode']:02x}|{item['name']}|{item['immediate']}"
        )
    for item in profile["type_forms"]:
        canonical.append(f"type|0x{item['tag']:02x}|{item['name']}")
    for line in profile["module_shape"]:
        canonical.append(f"shape|{line}")
    canonical.append("supported_instructions=none")
    canonical.append("supported_types=none")
    digest = hashlib.sha256(("\n".join(canonical) + "\n").encode()).hexdigest()
    case("profile digest recomputes", profile["profile_sha256"] == digest)

    profile_file = work / "profile.json"
    rc, document, out = json_command("gc-profile", "-o", profile_file)
    case("profile output file matches stdout", json.loads(profile_file.read_text()) == document)
    rc2, document2, out2 = json_command("gc-profile")
    case("repeated profile runs are deterministic", rc2 == 0 and out2 == out)

    # 1b. The GC cost model is a separate evaluating identity, not a receipt.
    rc, cost, cost_out = json_command("gc-cost")
    validate("cost", cost, "gc-cost")
    case("gc-cost exits zero", rc == 0)
    case(
        "gc-cost is an independent evaluating model",
        cost["cost_model"] == "gc-cost-v0"
        and cost["status"] == "evaluating"
        and cost["core_cost_model"] == "cost-v1",
    )
    case(
        "gc-cost defines all rules and none is receipt-ready",
        cost["total_instructions"] == 31
        and cost["defined_rules"] == 31
        and cost["receipt_ready_rules"] == 0
        and len(cost["rules"]) == 31,
    )
    rules_by_subopcode = {rule["subopcode"]: rule for rule in cost["rules"]}
    case(
        "gc-cost separates static and dynamic sources",
        rules_by_subopcode[0x02]["source"] == "static"
        and rules_by_subopcode[0x02]["base"] == 1
        and rules_by_subopcode[0x06]["source"] == "operand-length"
        and rules_by_subopcode[0x06]["operand"] == "length"
        and rules_by_subopcode[0x08]["source"] == "immediate-count",
    )

    canonical = [
        "gc-cost-model-v1",
        "profile_version=gc-restricted-0",
        "cost_model=gc-cost-v0",
        "status=evaluating",
        "core_cost_model=cost-v1",
        f"total_instructions={cost['total_instructions']}",
        f"defined_rules={cost['defined_rules']}",
        f"receipt_ready_rules={cost['receipt_ready_rules']}",
    ]
    for rule in cost["rules"]:
        ready = "true" if rule["receipt_ready"] else "false"
        canonical.append(
            f"rule|{rule['subopcode']}|{rule['name']}|{rule['source']}|"
            f"{rule['operand']}|{rule['base']}|{rule['per_unit']}|{rule['unit']}|"
            f"{rule['zero_length']}|{rule['overflow']}|{rule['trap_order']}|{ready}"
        )
    canonical.extend(f"ledger|{value}" for value in cost["ledgers"])
    canonical.extend(f"host|{value}" for value in cost["host_recorded"])
    digest = hashlib.sha256(("\n".join(canonical) + "\n").encode()).hexdigest()
    case("gc-cost digest recomputes", cost["model_sha256"] == digest)

    cost_file = work / "cost.json"
    rc, document, out = json_command("gc-cost", "-o", cost_file)
    case("gc-cost output file matches stdout", json.loads(cost_file.read_text()) == document)
    rc2, document2, out2 = json_command("gc-cost")
    case("repeated gc-cost runs are deterministic", rc2 == 0 and out2 == out)

    # 1c. A second, independently written cost table verifies the model.
    rc, cost_check, cost_check_out = json_command("gc-check-cost")
    validate("costcheck", cost_check, "gc-cost-check")
    case("gc-check-cost exits zero", rc == 0)
    case(
        "second cost table verifies the model",
        cost_check["status"] == "verified"
        and cost_check["mismatches"] == []
        and cost_check["expected_rules"] == 31
        and cost_check["actual_rules"] == 31
        and cost_check["expected_receipt_ready_rules"] == 0
        and cost_check["actual_receipt_ready_rules"] == 0
        and cost_check["expected_model_sha256"] == cost["model_sha256"]
        and cost_check["actual_model_sha256"] == cost["model_sha256"],
    )
    canonical = [
        "gc-cost-recheck-v1",
        "profile_version=gc-restricted-0",
        "cost_model=gc-cost-v0",
        f"status={cost_check['status']}",
        f"expected_model_sha256={cost_check['expected_model_sha256']}",
        f"actual_model_sha256={cost_check['actual_model_sha256']}",
        f"expected_rules={cost_check['expected_rules']}",
        f"actual_rules={cost_check['actual_rules']}",
        f"expected_receipt_ready_rules={cost_check['expected_receipt_ready_rules']}",
        f"actual_receipt_ready_rules={cost_check['actual_receipt_ready_rules']}",
    ]
    canonical.extend(
        f"mismatch|{item['index']}|{item['field']}|{item['expected']}|{item['actual']}"
        for item in cost_check["mismatches"]
    )
    digest = hashlib.sha256(("\n".join(canonical) + "\n").encode()).hexdigest()
    case("gc-check-cost digest recomputes", cost_check["recheck_sha256"] == digest)

    check_file = work / "cost-check.json"
    rc, document, out = json_command("gc-check-cost", "-o", check_file)
    case(
        "gc-check-cost output file matches stdout",
        json.loads(check_file.read_text()) == document,
    )
    rc2, document2, out2 = json_command("gc-check-cost")
    case("repeated gc-check-cost runs are deterministic", rc2 == 0 and out2 == out)

    published_cost = work / "published-cost.json"
    published_cost.write_text(json.dumps(cost))
    rc, document, _ = json_command("gc-check-cost", "--cost", published_cost)
    case(
        "published cost model verifies",
        rc == 0 and document["status"] == "verified"
        and document["mismatches"] == [],
    )
    tampered_cost = json.loads(json.dumps(cost))
    tampered_cost["rules"][0]["base"] += 1
    tampered_path = work / "tampered-cost.json"
    tampered_path.write_text(json.dumps(tampered_cost))
    rc, document, _ = json_command("gc-check-cost", "--cost", tampered_path)
    validate("costcheck", document, "gc-cost-check-mismatch")
    fields = [item["field"] for item in document["mismatches"]]
    case(
        "tampered cost rule is reported",
        rc == 3 and document["status"] == "mismatch"
        and "model_sha256" in fields and "rules[0].base" in fields,
    )
    zero_cost = json.loads(json.dumps(cost))
    zero_cost["model_sha256"] = "0" * 64
    zero_path = work / "zero-cost.json"
    zero_path.write_text(json.dumps(zero_cost))
    rc, document, _ = json_command("gc-check-cost", "--cost", zero_path)
    case(
        "stale cost digest is reported",
        rc == 3 and document["status"] == "mismatch"
        and document["mismatches"][0]["field"] == "model_sha256",
    )
    unknown_cost = json.loads(json.dumps(cost))
    unknown_cost["schema_version"] = "gc-cost-model-v2"
    unknown_path = work / "unknown-cost.json"
    unknown_path.write_text(json.dumps(unknown_cost))
    rc, _, err = run(cli, "gc-check-cost", "--cost", unknown_path, "--json")
    case(
        "unknown cost schema exits two",
        rc == 2 and "unsupported GC cost model schema" in err,
    )
    broken_path = work / "broken-cost.json"
    broken_path.write_text("{")
    rc, _, _ = run(cli, "gc-check-cost", "--cost", broken_path, "--json")
    case("malformed cost model exits two", rc == 2)

    # 2. The type graph parses Core and GC type sections without admitting them.
    core_type_path = write_module("core-type", module_with_body(bytes([0x00, 0x0B])))
    rc, graph, _ = json_command("gc-type-graph", core_type_path)
    validate("graph", graph, "core-type")
    case("Core type graph is no-gc-types", rc == 0 and graph["status"] == "no-gc-types")
    case("Core type graph has one function type", len(graph["types"]) == 1 and graph["types"][0]["kind"] == "func")
    case("Core type graph has no GC offset", graph["first_gc_offset"] is None)

    rec_payload = bytes([
        0x01, 0x4E, 0x02,
        0x5F, 0x01, 0x7F, 0x01,
        0x50, 0x01, 0x00, 0x5E, 0x7F, 0x01,
    ])
    rec_path = write_module("rec-graph", b"\0asm\x01\0\0\0" + section(1, rec_payload))
    rc, graph, graph_out = json_command("gc-type-graph", rec_path)
    validate("graph", graph, "rec-graph")
    case("GC type graph is parsed-unsupported", rc == 0 and graph["status"] == "parsed-unsupported")
    case("first GC offset is absolute", graph["first_gc_offset"] == rec_path.read_bytes().index(b"\x4e"))
    case("rec group has two types", len(graph["types"]) == 2)
    struct_type = graph["types"][0]
    array_type = graph["types"][1]
    case("struct type is recorded", struct_type["kind"] == "struct" and struct_type["rec_group"] == 0)
    case("array subtype is recorded", array_type["kind"] == "array" and array_type["is_final"] is False)
    case("array supertype is recorded", array_type["supertypes"] == [0])
    case(
        "struct field offset is absolute",
        struct_type["fields"][0]["offset"] == rec_path.read_bytes().index(b"\x7f"),
    )

    canonical = [
        "gc-type-graph-v1",
        "profile_version=gc-restricted-0",
        f"status={graph['status']}",
        f"module_sha256={graph['module_sha256']}",
        f"first_gc_offset={graph['first_gc_offset']}",
    ]
    for type_def in graph["types"]:
        rec = "none" if type_def["rec_group"] is None else str(type_def["rec_group"])
        final = "true" if type_def["is_final"] else "false"
        canonical.append(
            f"type|{type_def['index']}|{rec}|{type_def['kind']}|{final}|{type_def['offset']}"
        )
        canonical.extend(f"super|{value}" for value in type_def["supertypes"])
        canonical.extend(f"param|{value}" for value in type_def["params"])
        canonical.extend(f"result|{value}" for value in type_def["results"])
        for field in type_def["fields"]:
            mutable = "true" if field["mutable"] else "false"
            canonical.append(f"field|{field['storage']}|{mutable}|{field['offset']}")
        canonical.append(f"end-type|{type_def['index']}")
    digest = hashlib.sha256(("\n".join(canonical) + "\n").encode()).hexdigest()
    case("graph digest recomputes", graph["graph_sha256"] == digest)

    graph_file = work / "graph.json"
    rc, document, out = json_command("gc-type-graph", rec_path, "-o", graph_file)
    graph_doc = document
    case("graph output file matches stdout", json.loads(graph_file.read_text()) == document)
    rc2, _, out2 = json_command("gc-type-graph", rec_path)
    case("repeated graph runs are deterministic", rc2 == 0 and out2 == out)

    rc, out, err = run(cli, "gc-type-graph", write_module("graph-malformed", b"\0asm\x01\0\0\0\x01"), "--json")
    case("malformed type graph exits two", rc == 2 and "LF-E001" in err)

    # 2c. Type integrity checks references and supertype shape, not full validity.
    tc_valid = write_module(
        "tc-valid", b"\0asm\x01\0\0\0" + section(1, bytes.fromhex(
            "02 50 00 5F 01 7F 00 50 01 00 5F 01 7F 00"
        )),
    )
    rc, tc, _ = json_command("gc-type-check", tc_valid)
    validate("typecheck", tc, "type-check-valid")
    case(
        "non-final struct subtype is valid",
        rc == 0 and tc["status"] == "valid" and tc["type_count"] == 2
        and tc["supertype_edges"] == 1 and tc["concrete_refs"] == 0
        and tc["issues"] == [],
    )
    case(
        "type check declares its rules and exclusions",
        tc["checks"] == ["type-index-bounds", "type-reference-order",
                         "supertype-count", "supertype-kind",
                         "supertype-final", "field-subtyping", "function-signature-subtyping",
                         "gc-instruction-type-use", "gc-defaultable-storage-use",
                         "field-access-compatibility", "array-copy-element-compatibility",
                         "gc-segment-use",
                         "core-instruction-type-use", "call-indirect-table-use",
                         "ref-func-use",
                         "table-defaultability", "element-segment-table-use",
                         "module-shape-type-use", "limits-min-max-order",
                         "memory-page-limit"]
        and tc["not_checked"] == ["stack-type-validity"]
        and tc["admission_unchanged"] is True and tc["receipt_ready"] is False,
    )
    case(
        "type-only module has no instruction or module type uses",
        tc["runtime_type_uses"] == 0 and tc["module_type_uses"] == 0,
    )
    tc_canonical = [
        "gc-type-check-v1",
        "profile_version=gc-restricted-0",
        f"status={tc['status']}",
        f"module_sha256={tc['module_sha256']}",
        f"type_count={tc['type_count']}",
        f"supertype_edges={tc['supertype_edges']}",
        f"concrete_refs={tc['concrete_refs']}",
        f"runtime_type_uses={tc['runtime_type_uses']}",
        f"module_type_uses={tc['module_type_uses']}",
        "admission_unchanged=true",
        "receipt_ready=false",
    ]
    tc_canonical.extend(f"check|{value}" for value in tc["checks"])
    tc_canonical.extend(f"not-checked|{value}" for value in tc["not_checked"])
    tc_canonical.extend(
        f"issue|{issue['code']}|{issue['type_index']}|{issue['offset']}|{issue['detail']}"
        for issue in tc["issues"]
    )
    tc_digest = hashlib.sha256(("\n".join(tc_canonical) + "\n").encode()).hexdigest()
    case("type check digest recomputes", tc["check_sha256"] == tc_digest)

    tc_file = work / "type-check.json"
    rc, document, out = json_command("gc-type-check", tc_valid, "-o", tc_file)
    case("type check output file matches stdout", json.loads(tc_file.read_text()) == document)
    rc2, _, out2 = json_command("gc-type-check", tc_valid)
    case("repeated type-check runs are deterministic", rc2 == 0 and out2 == out)

    for label, hex_payload, code in (
        ("final-super", "02 5F 01 7F 00 50 01 00 5F 01 7F 00", "final-supertype"),
        ("kind-mismatch", "02 50 00 5F 01 7F 00 50 01 00 60 00 00", "supertype-kind-mismatch"),
        ("multi-super", "03 50 00 5F 01 7F 00 50 00 5F 01 7F 00 50 02 00 01 5F 01 7F 00", "multiple-supertypes"),
        ("ref-oob", "01 5F 01 63 05 00", "type-index-out-of-bounds"),
        ("forward-field", "02 5F 01 63 01 00 5F 00", "forward-type-reference"),
        ("forward-func", "02 60 01 63 01 00 5F 00", "forward-type-reference"),
        ("forward-rec", "02 5F 01 63 01 00 4E 01 5F 00", "forward-type-reference"),
        ("group-later", "02 4E 01 5F 01 63 01 00 5F 00", "forward-type-reference"),
        ("field-mut", "02 50 00 5F 01 7F 01 50 01 00 5F 01 7E 01", "field-subtyping-mismatch"),
        ("array-mut", "02 50 00 5E 7F 01 50 01 00 5E 7E 01", "field-subtyping-mismatch"),
        ("field-prefix-short", "02 50 00 5F 02 7F 00 7E 00 50 01 00 5F 01 7F 00", "field-subtyping-mismatch"),
        ("field-prefix-mismatch", "02 50 00 5F 01 7F 00 50 01 00 5F 02 7E 00 7F 00", "field-subtyping-mismatch"),
        ("func-sig", "02 50 00 60 01 7F 00 50 01 00 60 01 7E 00", "function-signature-mismatch"),
    ):
        path = write_module("tc-" + label, b"\0asm\x01\0\0\0" + section(1, bytes.fromhex(hex_payload)))
        rc, report, _ = json_command("gc-type-check", path)
        validate("typecheck", report, "type-check-" + label)
        case(
            f"type check rejects {label}",
            rc == 3 and report["status"] == "invalid"
            and len(report["issues"]) == 1 and report["issues"][0]["code"] == code,
        )

    tc_prefix = write_module(
        "tc-prefix", b"\0asm\x01\0\0\0" + section(1, bytes.fromhex(
            "02 50 00 5F 01 7F 00 50 01 00 5F 02 7F 00 7E 00"
        )),
    )
    rc, report, _ = json_command("gc-type-check", tc_prefix)
    validate("typecheck", report, "type-check-prefix")
    case(
        "struct subtype may append fields",
        rc == 0 and report["status"] == "valid" and report["issues"] == []
        and report["type_count"] == 2 and report["supertype_edges"] == 1,
    )
    tc_prefix_ref = write_module(
        "tc-prefix-ref", b"\0asm\x01\0\0\0" + section(1, bytes.fromhex(
            "02 50 00 5F 02 7F 00 7E 00 50 01 00 5F 03 7F 00 7E 00 64 70 00"
        )),
    )
    rc, report, _ = json_command("gc-type-check", tc_prefix_ref)
    case(
        "appended field may be a non-null reference",
        rc == 0 and report["status"] == "valid" and report["issues"] == [],
    )
    rc, recheck, _ = json_command("gc-check-type", tc_prefix)
    validate("recheck", recheck, "recheck-prefix")
    case(
        "struct prefix extension rechecks",
        rc == 0 and recheck["status"] == "verified"
        and recheck["expected_status"] == "valid"
        and recheck["actual_issues"] == [],
    )

    tc_mutual = write_module(
        "tc-mutual", b"\0asm\x01\0\0\0" + section(1, bytes.fromhex(
            "01 4E 02 5F 01 63 01 00 5F 01 63 00 00"
        )),
    )
    rc, report, _ = json_command("gc-type-check", tc_mutual)
    case(
        "mutual references inside a rec group are valid",
        rc == 0 and report["status"] == "valid" and report["concrete_refs"] == 2,
    )

    tc_self = write_module(
        "tc-self", b"\0asm\x01\0\0\0" + section(1, bytes.fromhex(
            "01 5F 01 63 00 00"
        )),
    )
    rc, report, _ = json_command("gc-type-check", tc_self)
    case(
        "self references are in scope",
        rc == 0 and report["status"] == "valid" and report["concrete_refs"] == 1,
    )

    def table_module(entry_hex, body_hex, type_entries=None):
        entries = type_entries or [bytes.fromhex("60 00 00")]
        body = bytes.fromhex(body_hex)
        parts = (
            b"\0asm\x01\0\0\0"
            + section(1, vec(entries))
            + section(3, vec([bytes([0])]))
        )
        if entry_hex is not None:
            parts += section(4, vec([bytes.fromhex(entry_hex)]))
        parts += section(10, vec([uleb(len(body)) + body]))
        return parts

    tc_table_ok = write_module(
        "tc-table-ok", table_module("70 00 00", "00 41 00 11 00 00 0B"),
    )
    rc, report, _ = json_command("gc-type-check", tc_table_ok)
    case(
        "funcref tables are valid call_indirect operands",
        rc == 0 and report["status"] == "valid" and report["issues"] == [],
    )

    tc_table_extern = write_module(
        "tc-table-extern", table_module("6F 00 00", "00 41 00 11 00 00 0B"),
    )
    rc, report, _ = json_command("gc-type-check", tc_table_extern)
    validate("typecheck", report, "type-check-table-extern")
    case(
        "externref tables are rejected call_indirect operands",
        rc == 3 and report["status"] == "invalid"
        and len(report["issues"]) == 1
        and report["issues"][0]["code"] == "table-type-mismatch"
        and report["issues"][0]["type_index"] == 0,
    )

    rc, check, _ = json_command("gc-check-type", tc_table_extern)
    validate("recheck", check, "recheck-table-extern")
    case(
        "table operand rejection rechecks",
        rc == 0 and check["status"] == "verified"
        and check["expected_status"] == "invalid"
        and len(check["actual_issues"]) == 1
        and check["actual_issues"][0]["code"] == "table-type-mismatch",
    )

    tc_table_missing = write_module(
        "tc-table-missing", table_module(None, "00 41 00 11 00 00 0B"),
    )
    rc, report, _ = json_command("gc-type-check", tc_table_missing)
    case(
        "missing tables are rejected call_indirect operands",
        rc == 3 and report["status"] == "invalid"
        and len(report["issues"]) == 1
        and report["issues"][0]["code"] == "table-index-out-of-bounds",
    )

    tc_table_oob = write_module(
        "tc-table-oob", table_module("70 00 00", "00 41 00 11 00 01 0B"),
    )
    rc, report, _ = json_command("gc-type-check", tc_table_oob)
    case(
        "out-of-range table indices are rejected",
        rc == 3 and report["status"] == "invalid"
        and len(report["issues"]) == 1
        and report["issues"][0]["code"] == "table-index-out-of-bounds"
        and report["issues"][0]["type_index"] == 1,
    )

    tc_table_concrete = write_module(
        "tc-table-concrete",
        table_module("63 00 00 00", "00 41 00 11 00 00 0B",
                     type_entries=[bytes.fromhex("60 00 00"),
                                   bytes.fromhex("60 00 00")]),
    )
    rc, report, _ = json_command("gc-type-check", tc_table_concrete)
    case(
        "concrete func tables are valid call_indirect operands",
        rc == 0 and report["status"] == "valid" and report["issues"] == [],
    )

    tc_table_tail = write_module(
        "tc-table-tail", table_module("6F 00 00", "00 41 00 13 00 00 0B"),
    )
    rc, report, _ = json_command("gc-type-check", tc_table_tail)
    case(
        "return_call_indirect checks the table type",
        rc == 3 and report["status"] == "invalid"
        and len(report["issues"]) == 1
        and report["issues"][0]["code"] == "table-type-mismatch",
    )

    def table_elem_module(table_hexes, elem_hex, type_entries=None):
        entries = type_entries or [bytes.fromhex("60 00 00")]
        body = bytes.fromhex("00 0B")
        return (
            b"\0asm\x01\0\0\0"
            + section(1, vec(entries))
            + section(3, vec([bytes([0])]))
            + section(4, vec([bytes.fromhex(h) for h in table_hexes]))
            + section(9, vec([bytes.fromhex(elem_hex)]))
            + section(10, vec([uleb(len(body)) + body]))
        )

    tc_elem_ok = write_module(
        "tc-elem-ok", table_elem_module(["70 00 01"], "00 41 00 0B 01 00"),
    )
    rc, report, _ = json_command("gc-type-check", tc_elem_ok)
    case(
        "funcref element segments match funcref tables",
        rc == 0 and report["status"] == "valid" and report["issues"] == [],
    )

    tc_elem_extern_table = write_module(
        "tc-elem-extern-table",
        table_elem_module(["6F 00 01"], "00 41 00 0B 01 00"),
    )
    rc, report, _ = json_command("gc-type-check", tc_elem_extern_table)
    validate("typecheck", report, "type-check-elem-extern-table")
    case(
        "externref tables reject funcref element segments",
        rc == 3 and report["status"] == "invalid"
        and len(report["issues"]) == 1
        and report["issues"][0]["code"] == "table-type-mismatch"
        and report["issues"][0]["type_index"] == 0,
    )
    rc, check, _ = json_command("gc-check-type", tc_elem_extern_table)
    validate("recheck", check, "recheck-elem-extern-table")
    case(
        "element segment table rejection rechecks",
        rc == 0 and check["status"] == "verified"
        and check["expected_status"] == "invalid"
        and len(check["actual_issues"]) == 1
        and check["actual_issues"][0]["code"] == "table-type-mismatch",
    )

    report_path = work / "tc-elem-extern-report.json"
    report_path.write_text(json.dumps(report))
    rc, bound, _ = json_command(
        "gc-check-type", tc_elem_extern_table, "--type-check", report_path,
    )
    validate("recheck", bound, "recheck-elem-extern-bound")
    case(
        "published element segment reports bind",
        rc == 0 and bound["status"] == "verified"
        and bound["expected_issues"] == 1
        and bound["check_sha256"] == report["check_sha256"],
    )

    tc_elem_explicit = write_module(
        "tc-elem-explicit",
        table_elem_module(["70 00 01"], "06 00 41 00 0B 6F 01 D0 6F 0B"),
    )
    rc, report, _ = json_command("gc-type-check", tc_elem_explicit)
    case(
        "explicit externref segments are rejected on funcref tables",
        rc == 3 and report["status"] == "invalid"
        and len(report["issues"]) == 1
        and report["issues"][0]["code"] == "table-type-mismatch",
    )

    tc_elem_concrete = write_module(
        "tc-elem-concrete",
        table_elem_module(
            ["70 00 01", "63 00 00 01"], "02 01 41 00 0B 00 01 00",
            [bytes.fromhex("60 00 00"), bytes.fromhex("60 00 00")],
        ),
    )
    rc, report, _ = json_command("gc-type-check", tc_elem_concrete)
    case(
        "concrete table element types reject funcref segments",
        rc == 3 and report["status"] == "invalid"
        and len(report["issues"]) == 1
        and report["issues"][0]["code"] == "table-type-mismatch"
        and report["issues"][0]["type_index"] == 1,
    )

    tc_elem_oob = write_module(
        "tc-elem-oob",
        table_elem_module(["70 00 01"], "02 05 41 00 0B 00 01 00"),
    )
    rc, report, _ = json_command("gc-type-check", tc_elem_oob)
    case(
        "element segments reject out-of-range table indices",
        rc == 3 and report["status"] == "invalid"
        and len(report["issues"]) == 1
        and report["issues"][0]["code"] == "table-index-out-of-bounds"
        and report["issues"][0]["type_index"] == 5,
    )

    tc_elem_passive = write_module(
        "tc-elem-passive",
        table_elem_module(["70 00 01"], "05 6F 01 D0 6F 0B"),
    )
    rc, report, _ = json_command("gc-type-check", tc_elem_passive)
    case(
        "passive element segments are not table-checked",
        rc == 0 and report["status"] == "valid" and report["issues"] == [],
    )

    tc_elem_nonnull_index = write_module(
        "tc-elem-nonnull-index",
        table_elem_module(
            ["40 00 64 70 00 01 D2 00 0B"], "00 41 00 0B 01 00",
        ),
    )
    rc, report, _ = json_command("gc-type-check", tc_elem_nonnull_index)
    case(
        "index segments fill non-null funcref tables",
        rc == 0 and report["status"] == "valid" and report["issues"] == [],
    )

    tc_elem_nonnull_expr = write_module(
        "tc-elem-nonnull-expr",
        table_elem_module(
            ["40 00 64 70 00 01 D2 00 0B"], "04 41 00 0B 01 D2 00 0B",
        ),
    )
    rc, report, _ = json_command("gc-type-check", tc_elem_nonnull_expr)
    case(
        "nullable expression segments are rejected on non-null tables",
        rc == 3 and report["status"] == "invalid"
        and len(report["issues"]) == 1
        and report["issues"][0]["code"] == "table-type-mismatch",
    )

    def ref_func_module(body_hex, export_func=None, elem_hexes=None,
                        import_funcs=0, globals_hex=None):
        body = bytes.fromhex(body_hex)
        parts = b"\0asm\x01\0\0\0" + section(1, vec([b"\x60\x00\x00"]))
        if import_funcs:
            parts += section(2, vec([b"\x01m\x01f\x00\x00"]))
        parts += section(3, vec([b"\x00"]))
        if globals_hex is not None:
            parts += section(6, vec([bytes.fromhex(globals_hex)]))
        if export_func is not None:
            parts += section(7, vec([b"\x01e\x00" + uleb(export_func)]))
        if elem_hexes is not None:
            parts += section(9, vec([bytes.fromhex(h) for h in elem_hexes]))
        parts += section(10, vec([uleb(len(body)) + body]))
        return parts

    tc_ref_undeclared = write_module(
        "tc-ref-undeclared",
        ref_func_module("00 D2 00 1A 0B"),
    )
    rc, report, _ = json_command("gc-type-check", tc_ref_undeclared)
    validate("typecheck", report, "type-check-ref-undeclared")
    case(
        "undeclared ref.func uses are rejected",
        rc == 3 and report["status"] == "invalid"
        and len(report["issues"]) == 1
        and report["issues"][0]["code"] == "function-reference-undeclared"
        and report["issues"][0]["type_index"] == 0,
    )
    rc, check, _ = json_command("gc-check-type", tc_ref_undeclared)
    validate("recheck", check, "recheck-ref-undeclared")
    case(
        "undeclared ref.func rejection rechecks",
        rc == 0 and check["status"] == "verified"
        and check["expected_status"] == "invalid"
        and len(check["actual_issues"]) == 1
        and check["actual_issues"][0]["code"] == "function-reference-undeclared",
    )
    ref_report = work / "tc-ref-undeclared-report.json"
    ref_report.write_text(json.dumps(report))
    rc, bound, _ = json_command(
        "gc-check-type", tc_ref_undeclared, "--type-check", ref_report,
    )
    validate("recheck", bound, "recheck-ref-undeclared-bound")
    case(
        "published ref.func reports bind",
        rc == 0 and bound["status"] == "verified"
        and bound["expected_issues"] == 1
        and bound["check_sha256"] == report["check_sha256"],
    )

    tc_ref_exported = write_module(
        "tc-ref-exported",
        ref_func_module("00 D2 00 1A 0B", export_func=0),
    )
    rc, report, _ = json_command("gc-type-check", tc_ref_exported)
    case(
        "function exports declare ref.func uses",
        rc == 0 and report["status"] == "valid" and report["issues"] == [],
    )

    tc_ref_elem_declared = write_module(
        "tc-ref-elem-declared",
        ref_func_module("00 D2 00 1A 0B", elem_hexes=["01 00 01 00"]),
    )
    rc, report, _ = json_command("gc-type-check", tc_ref_elem_declared)
    case(
        "passive element segments declare ref.func uses",
        rc == 0 and report["status"] == "valid" and report["issues"] == [],
    )

    tc_ref_code_oob = write_module(
        "tc-ref-code-oob",
        ref_func_module("00 D2 05 1A 0B"),
    )
    rc, report, _ = json_command("gc-type-check", tc_ref_code_oob)
    case(
        "ref.func uses reject out-of-range function indices",
        rc == 3 and report["status"] == "invalid"
        and len(report["issues"]) == 1
        and report["issues"][0]["code"] == "function-index-out-of-bounds"
        and report["issues"][0]["type_index"] == 5,
    )

    tc_ref_imported = write_module(
        "tc-ref-imported",
        ref_func_module("00 D2 00 1A 0B", import_funcs=1),
    )
    rc, report, _ = json_command("gc-type-check", tc_ref_imported)
    case(
        "imported functions are undeclared until referenced",
        rc == 3 and report["status"] == "invalid"
        and len(report["issues"]) == 1
        and report["issues"][0]["code"] == "function-reference-undeclared"
        and report["issues"][0]["type_index"] == 0,
    )

    tc_ref_global = write_module(
        "tc-ref-global", ref_func_module(
            "00 0B", globals_hex="70 00 D2 00 0B",
        ),
    )
    rc, report, _ = json_command("gc-type-check", tc_ref_global)
    case(
        "constant expression ref.func uses are bounds-checked only",
        rc == 0 and report["status"] == "valid" and report["issues"] == [],
    )

    tc_ref_global_oob = write_module(
        "tc-ref-global-oob", ref_func_module(
            "00 0B", globals_hex="70 00 D2 05 0B",
        ),
    )
    rc, report, _ = json_command("gc-type-check", tc_ref_global_oob)
    case(
        "global initializer ref.func uses reject out-of-range indices",
        rc == 3 and report["status"] == "invalid"
        and len(report["issues"]) == 1
        and report["issues"][0]["code"] == "function-index-out-of-bounds"
        and report["issues"][0]["type_index"] == 5,
    )

    tc_ref_elem_expr = write_module(
        "tc-ref-elem-expr", ref_func_module(
            "00 0B", elem_hexes=["05 70 01 D2 00 0B"],
        ),
    )
    rc, report, _ = json_command("gc-type-check", tc_ref_elem_expr)
    case(
        "expression element segments declare their ref.func targets",
        rc == 0 and report["status"] == "valid" and report["issues"] == [],
    )

    tc_ref_elem_expr_oob = write_module(
        "tc-ref-elem-expr-oob", ref_func_module(
            "00 0B", elem_hexes=["05 70 01 D2 05 0B"],
        ),
    )
    rc, report, _ = json_command("gc-type-check", tc_ref_elem_expr_oob)
    case(
        "expression element ref.func uses reject out-of-range indices",
        rc == 3 and report["status"] == "invalid"
        and len(report["issues"]) == 1
        and report["issues"][0]["code"] == "function-index-out-of-bounds"
        and report["issues"][0]["type_index"] == 5,
    )

    def import_table_module(entry_hex, body_hex):
        body = bytes.fromhex(body_hex)
        return (
            b"\0asm\x01\0\0\0"
            + section(1, vec([bytes.fromhex("60 00 00")]))
            + section(2, vec([b"\x01m\x01t\x01" + bytes.fromhex(entry_hex)]))
            + section(3, vec([bytes([0])]))
            + section(10, vec([uleb(len(body)) + body]))
        )

    tc_table_nondefault = write_module(
        "tc-table-nondefault",
        table_module("64 70 00 00", "00 0B"),
    )
    rc, report, _ = json_command("gc-type-check", tc_table_nondefault)
    validate("typecheck", report, "type-check-table-nondefault")
    case(
        "non-nullable defined tables need an initializer",
        rc == 3 and report["status"] == "invalid"
        and len(report["issues"]) == 1
        and report["issues"][0]["code"] == "non-defaultable-table"
        and report["issues"][0]["type_index"] == 0,
    )

    rc, check, _ = json_command("gc-check-type", tc_table_nondefault)
    case(
        "table defaultability rejection rechecks",
        rc == 0 and check["status"] == "verified"
        and check["expected_status"] == "invalid"
        and len(check["actual_issues"]) == 1
        and check["actual_issues"][0]["code"] == "non-defaultable-table",
    )

    tc_table_initialized = write_module(
        "tc-table-initialized",
        table_module("40 00 64 70 00 00 D2 00 0B", "00 0B"),
    )
    rc, report, _ = json_command("gc-type-check", tc_table_initialized)
    case(
        "initialized non-nullable tables are valid",
        rc == 0 and report["status"] == "valid" and report["issues"] == [],
    )

    tc_table_import_nonnull = write_module(
        "tc-table-import-nonnull",
        import_table_module("64 70 00 00", "00 0B"),
    )
    rc, report, _ = json_command("gc-type-check", tc_table_import_nonnull)
    case(
        "imported non-nullable tables are valid",
        rc == 0 and report["status"] == "valid" and report["issues"] == [],
    )

    tc_forward = write_module(
        "tc-forward", b"\0asm\x01\0\0\0" + section(1, bytes.fromhex(
            "01 4E 02 50 01 01 5F 01 7F 00 50 00 5F 01 7F 00"
        )),
    )
    rc, out, err = run(cli, "gc-type-check", tc_forward, "--json")
    case("forward supertype fails at parse time", rc == 2 and "LF-E001" in err)

    for label, hex_payload in (
        ("field-cov", "02 50 00 5F 01 6B 00 50 01 00 5F 01 71 00"),
        ("func-result-cov", "02 50 00 60 00 01 6B 50 01 00 60 00 01 71"),
    ):
        path = write_module("tc-" + label, b"\0asm\x01\0\0\0" + section(1, bytes.fromhex(hex_payload)))
        rc, report, _ = json_command("gc-type-check", path)
        validate("typecheck", report, "type-check-" + label)
        case(
            f"type check accepts covariance: {label}",
            rc == 0 and report["status"] == "valid" and report["issues"] == [],
        )
        rc, bound, _ = json_command("gc-check-type", path)
        case(
            f"covariant type check verifies: {label}",
            rc == 0 and bound["status"] == "verified",
        )

    def code_module(
        type_hex, body_hex, table_hex=None,
        elem_hex=None, datacount_hex=None, data_hex=None,
        memory_hex=None, global_hex=None, start_hex=None, import_hex=None,
        export_hex=None, func_count=1, code_count=1, omit_func_section=False,
    ):
        body = bytes.fromhex(body_hex)
        parts = (
            b"\0asm\x01\0\0\0"
            + section(1, bytes.fromhex(type_hex))
        )
        if import_hex is not None:
            parts += section(2, bytes.fromhex(import_hex))
        if not omit_func_section:
            parts += section(3, uleb(func_count) + b"\x00" * func_count)
        if table_hex is not None:
            parts += section(4, bytes.fromhex(table_hex))
        if memory_hex is not None:
            parts += section(5, bytes.fromhex(memory_hex))
        if global_hex is not None:
            parts += section(6, bytes.fromhex(global_hex))
        if export_hex is not None:
            parts += section(7, bytes.fromhex(export_hex))
        if start_hex is not None:
            parts += section(8, bytes.fromhex(start_hex))
        if elem_hex is not None:
            parts += section(9, bytes.fromhex(elem_hex))
        if datacount_hex is not None:
            parts += section(12, bytes.fromhex(datacount_hex))
        body_payload = uleb(code_count)
        for _ in range(code_count):
            body_payload += uleb(len(body)) + body
        parts += section(10, body_payload)
        if data_hex is not None:
            parts += section(11, bytes.fromhex(data_hex))
        return parts

    instruction_cases = (
        ("struct-new", "02 60 00 00 5F 01 7F 00",
         "00 41 07 FB 00 01 1A 0B", None, 1),
        ("struct-field-oob", "02 60 00 00 5F 01 7F 00",
         "00 FB 01 01 FB 02 01 01 1A 0B", "field-index-out-of-bounds", 2),
        ("array-kind-mismatch", "01 60 00 00",
         "00 41 07 41 00 FB 06 00 1A 0B", "runtime-type-kind-mismatch", 1),
        ("array-type-oob", "01 60 00 00",
         "00 41 07 41 00 FB 06 05 1A 0B", "runtime-type-index-out-of-bounds", 1),
        ("ref-test-type-oob", "01 60 00 00",
         "00 D0 6E FB 14 05 1A 0B", "runtime-type-index-out-of-bounds", 1),
        ("array-new", "02 60 00 00 5E 7F 00",
         "00 41 07 41 00 FB 06 01 1A 0B", None, 1),
        ("struct-new-default-valid", "02 60 00 00 5F 01 63 70 00",
         "00 FB 01 01 1A 0B", None, 1),
        ("struct-new-default-nondefaultable", "02 60 00 00 5F 01 64 70 00",
         "00 FB 01 01 1A 0B", "non-defaultable-field", 1),
        ("array-new-default-valid", "02 60 00 00 5E 63 70 00",
         "00 41 00 FB 07 01 1A 0B", None, 1),
        ("array-new-default-nondefaultable", "02 60 00 00 5E 64 70 00",
         "00 41 00 FB 07 01 1A 0B", "non-defaultable-field", 1),
        ("struct-get-packed", "02 60 00 00 5F 01 78 00",
         "00 FB 02 01 00 1A 0B", "field-kind-mismatch", 1),
        ("struct-get-valid", "02 60 00 00 5F 01 7F 00",
         "00 FB 02 01 00 1A 0B", None, 1),
        ("struct-get-s-unpacked", "02 60 00 00 5F 01 7F 00",
         "00 FB 03 01 00 1A 0B", "field-kind-mismatch", 1),
        ("struct-set-immutable", "02 60 00 00 5F 01 7F 00",
         "00 FB 05 01 00 1A 0B", "immutable-field", 1),
        ("array-get-packed", "02 60 00 00 5E 78 00",
         "00 FB 0B 01 1A 0B", "field-kind-mismatch", 1),
        ("array-get-valid", "02 60 00 00 5E 7F 00",
         "00 FB 0B 01 1A 0B", None, 1),
        ("array-get-u-unpacked", "02 60 00 00 5E 7F 00",
         "00 FB 0D 01 1A 0B", "field-kind-mismatch", 1),
        ("array-set-immutable", "02 60 00 00 5E 7F 00",
         "00 FB 0E 01 1A 0B", "immutable-field", 1),
        ("array-fill-immutable", "02 60 00 00 5E 7F 00",
         "00 FB 10 01 1A 0B", "immutable-field", 1),
        ("array-copy-valid", "03 60 00 00 5E 7F 01 5E 7F 00",
         "00 00 FB 11 01 02 1A 0B", None, 2),
        ("array-copy-immutable-dst", "03 60 00 00 5E 7F 00 5E 7F 01",
         "00 00 FB 11 01 02 1A 0B", "immutable-field", 2),
        ("array-copy-same-type", "02 60 00 00 5E 7F 01",
         "00 00 FB 11 01 01 1A 0B", None, 2),
        ("brcast-valid", "01 60 00 00",
         "00 02 70 00 FB 18 00 00 70 70 0B 1A 0B", None, 0),
        ("brcast-concrete", "02 60 00 00 5F 01 7F 00",
         "00 02 70 00 FB 18 00 00 01 01 0B 1A 0B", None, 2),
        ("brcast-abstract-downcast", "01 60 00 00",
         "00 02 6E 00 FB 18 03 00 6E 6B 0B 1A 0B", None, 0),
        ("brcast-abstract-upcast", "01 60 00 00",
         "00 02 6B 00 FB 18 03 00 6B 6E 0B 1A 0B", "cast-type-mismatch", 0),
        ("brcast-nonnull-target", "01 60 00 00",
         "00 02 70 00 FB 18 01 00 70 70 0B 1A 0B", None, 0),
        ("brcast-nullable-target", "01 60 00 00",
         "00 02 64 70 00 FB 18 02 00 70 70 0B 1A 0B", "cast-type-mismatch", 0),
        ("brcast-struct-identical",
         "03 60 00 00 5F 01 7F 00 5F 01 7F 00",
         "00 02 6B 00 00 FB 18 03 00 01 02 0B 1A 0B", None, 2),
        ("brcast-unrelated-structs",
         "03 60 00 00 5F 01 7F 00 5F 01 7E 00",
         "00 02 6B 00 00 FB 18 03 00 01 02 0B 1A 0B", "cast-type-mismatch", 2),
        ("brcast-declared-subtype",
         "03 60 00 00 50 00 5F 01 7F 00 50 01 01 5F 01 7F 00",
         "00 02 6B 00 00 FB 18 03 00 01 02 0B 1A 0B", None, 2),
        ("brcast-declared-supertype",
         "03 60 00 00 50 00 5F 01 7F 00 50 01 01 5F 01 7F 00",
         "00 02 6B 00 00 FB 18 03 00 02 01 0B 1A 0B", "cast-type-mismatch", 2),
        ("brcast-sibling-subtypes",
         "04 60 00 00 50 00 5F 01 7F 00 50 01 01 5F 01 7F 00 50 01 01 5F 01 7F 00",
         "00 02 6B 00 00 FB 18 03 00 02 03 0B 1A 0B", None, 2),
        ("brcast-finality-mismatch",
         "03 60 00 00 5F 01 7F 00 50 00 5F 01 7F 00",
         "00 02 6B 00 00 FB 18 03 00 01 02 0B 1A 0B", "cast-type-mismatch", 2),
        ("brcast-fail-valid", "01 60 00 00",
         "00 02 6E 00 FB 19 03 00 6E 6B 0B 1A 0B", None, 0),
        ("brcast-fail-abstract-upcast", "01 60 00 00",
         "00 02 6B 00 FB 19 03 00 6B 6E 0B 1A 0B", "cast-type-mismatch", 0),
        ("brcast-rec-group-plain",
         "03 60 00 00 4E 02 5F 01 7F 00 5F 00 5F 01 7F 00",
         "00 02 6B 00 00 FB 18 03 00 01 03 0B 1A 0B", "cast-type-mismatch", 2),
        ("brcast-rec-group-aligned",
         "03 60 00 00 4E 02 5F 01 7F 00 5F 00 4E 02 5F 01 7F 00 5F 00",
         "00 02 6B 00 00 FB 18 03 00 01 03 0B 1A 0B", None, 2),
        ("brcast-rec-group-swapped",
         "03 60 00 00 4E 02 5F 01 7F 00 5F 01 7F 00 4E 02 5F 01 7F 00 5F 01 7F 00",
         "00 02 6B 00 00 FB 18 03 00 01 04 0B 1A 0B", "cast-type-mismatch", 2),
        ("brcast-rec-group-sibling-differs",
         "03 60 00 00 4E 02 5F 01 7F 00 5F 00 4E 02 5F 01 7F 00 5F 01 7E 00",
         "00 02 6B 00 00 FB 18 03 00 01 03 0B 1A 0B", "cast-type-mismatch", 2),
        ("brcast-rec-group-member-position",
         "02 60 00 00 4E 02 5F 01 7F 00 5F 01 7F 00",
         "00 02 6B 00 00 FB 18 03 00 01 02 0B 1A 0B", "cast-type-mismatch", 2),
        ("brcast-rec-group-singleton-plain",
         "03 60 00 00 5F 01 7F 00 4E 01 5F 01 7F 00",
         "00 02 6B 00 00 FB 18 03 00 01 02 0B 1A 0B", None, 2),
        ("brcast-rec-group-recursive",
         "03 60 00 00 4E 01 5F 01 63 01 00 4E 01 5F 01 63 02 00",
         "00 02 6B 00 00 FB 18 03 00 01 02 0B 1A 0B", None, 2),
        ("brcast-rec-group-mutual",
         "03 60 00 00 4E 02 5F 01 63 02 00 5F 01 63 01 00 4E 02 5F 01 63 04 00 5F 01 63 03 00",
         "00 02 6B 00 00 FB 18 03 00 01 03 0B 1A 0B", None, 2),
        ("array-copy-struct-identical",
         "05 60 00 00 5F 01 7F 00 5F 01 7F 00 5E 63 01 01 5E 63 02 01",
         "00 00 FB 11 03 04 0B", None, 2),
        ("array-copy-abstract-direction",
         "04 60 00 00 5F 01 7F 00 5E 63 6B 01 5E 63 6E 01",
         "00 00 FB 11 03 02 0B", None, 2),
        ("array-copy-unrelated-structs",
         "05 60 00 00 5F 01 7F 00 5F 01 7E 00 5E 63 01 01 5E 63 02 01",
         "00 00 FB 11 03 04 0B", "element-type-mismatch", 2),
        ("array-copy-nullable-source",
         "04 60 00 00 5F 01 7F 00 5E 64 6B 01 5E 63 6B 01",
         "00 00 FB 11 02 03 0B", "element-type-mismatch", 2),
        ("array-copy-numeric-mismatch",
         "03 60 00 00 5E 7F 01 5E 7E 01",
         "00 00 FB 11 02 01 0B", "element-type-mismatch", 2),
    )
    for label, type_hex, body_hex, expected_code, expected_uses in instruction_cases:
        path = write_module("tc-" + label, code_module(type_hex, body_hex))
        rc, report, _ = json_command("gc-type-check", path)
        validate("typecheck", report, "type-check-" + label)
        case(
            f"instruction type use is checked: {label}",
            report["runtime_type_uses"] == expected_uses
            and (rc == 0 and report["status"] == "valid"
                 if expected_code is None else
                 rc == 3 and report["status"] == "invalid"
                 and len(report["issues"]) == 1
                 and report["issues"][0]["code"] == expected_code),
        )
        rc2, recheck, _ = json_command("gc-check-type", path)
        case(
            f"instruction type use rechecks: {label}",
            rc2 == 0 and recheck["status"] == "verified"
            and recheck["expected_runtime_type_uses"] == expected_uses
            and recheck["actual_runtime_type_uses"] == expected_uses,
        )

    brcast_bad = write_module(
        "tc-brcast-flags",
        code_module("01 60 00 00", "00 02 70 00 FB 18 04 00 70 70 0B 1A 0B"),
    )
    rc, out, err = run(cli, "gc-type-check", brcast_bad, "--json")
    case("invalid cast flags are rejected by type check", rc == 2 and "LF-E001" in err)
    rc, out, err = run(cli, "gc-inventory", brcast_bad, "--json")
    case("invalid cast flags are rejected by inventory", rc == 2 and "LF-E001" in err)

    control_cases = (
        ("control-label-oob", "00 0C 01 0B"),
        ("control-brcast-label-oob", "00 02 40 00 FB 18 03 02 6E 6B 0B 0B"),
        ("control-else-outside-if", "00 02 40 05 0B 0B"),
        ("control-missing-end", "00 02 40 0B"),
    )
    for label, body_hex in control_cases:
        path = write_module(
            "tc-" + label, code_module("01 60 00 00", body_hex),
        )
        for command in ("gc-type-check", "gc-inventory", "gc-metering-plan"):
            rc, out, err = run(cli, command, path, "--json")
            case(
                f"structured control flow is checked: {label} ({command})",
                rc == 2 and "LF-E001" in err,
            )

    order_type = section(1, bytes.fromhex("01 60 00 00"))
    order_func = section(3, bytes.fromhex("01 00"))
    order_code = section(10, bytes.fromhex("01 02 00 0B"))
    order_import = section(2, bytes.fromhex("01 01 6D 01 66 00 00"))
    order_export = section(7, bytes.fromhex("01 01 66 00 00"))
    order_datacount = section(12, bytes.fromhex("01"))
    order_correct = (
        order_type + order_func + section(9, bytes.fromhex("01 01 00 00"))
        + order_datacount + order_code + section(11, bytes.fromhex("01 01 00"))
    )
    structure_cases = (
        ("order-valid", order_type + order_func + order_code, True),
        ("order-datacount-correct", order_correct, True),
        ("order-func-before-type", order_func + order_type + order_code, False),
        ("order-code-before-func", order_type + order_code + order_func, False),
        ("order-datacount-after-code",
         order_type + order_func + order_code + order_datacount, False),
        ("order-dup-type", order_type + order_type + order_func + order_code, False),
        ("order-dup-import",
         order_type + order_import + order_import + order_func + order_code, False),
        ("order-dup-function",
         order_type + order_func + section(3, b"\x00") + order_code, False),
        ("order-dup-export",
         order_type + order_func + order_export + order_export + order_code, False),
        ("order-dup-datacount",
         order_type + order_func + order_datacount + order_datacount
         + order_code, False),
        ("order-dup-code", order_type + order_func + order_code + order_code, False),
    )
    for label, body, accepted in structure_cases:
        path = write_module("tc-" + label, b"\0asm\x01\0\0\0" + body)
        if accepted:
            for command in (
                "gc-type-graph", "gc-type-check", "gc-check-type",
                "gc-inventory", "gc-metering-plan", "gc-check-graph",
                "gc-check-inventory", "gc-check-plan",
            ):
                rc, out, err = run(cli, command, path, "--json")
                case(
                    f"section order accepted: {label} ({command})",
                    rc == 0,
                )
        else:
            for command in (
                "gc-type-graph", "gc-type-check", "gc-check-type",
                "gc-inventory", "gc-metering-plan",
            ):
                rc, out, err = run(cli, command, path, "--json")
                case(
                    f"section order is fail-closed: {label} ({command})",
                    rc == 2 and "LF-E001" in err,
                )

    dc_type = section(1, bytes.fromhex("01 60 00 00"))
    dc_func = section(3, bytes.fromhex("01 00"))
    dc_code = section(10, bytes.fromhex("01 02 00 0B"))
    dc_passive = section(11, bytes.fromhex("01 01 00"))
    datacount_cases = (
        ("dc-1-data-1", section(12, b"\x01"), dc_passive, True),
        ("dc-0-no-data", section(12, b"\x00"), b"", True),
        ("dc-no-datacount-data-1", b"", dc_passive, True),
        ("dc-2-data-1", section(12, b"\x02"), dc_passive, False),
        ("dc-1-no-data", section(12, b"\x01"), b"", False),
        ("dc-0-data-1", section(12, b"\x00"), dc_passive, False),
        ("dc-1-data-2", section(12, b"\x01"),
         section(11, b"\x02\x01\x00\x01\x00"), False),
        ("dc-empty-payload", section(12, b""), b"", False),
        ("dc-trailing-byte", section(12, b"\x01\x00"), dc_passive, False),
    )
    for label, dc_part, data_part, accepted in datacount_cases:
        path = write_module(
            "tc-" + label,
            b"\0asm\x01\0\0\0" + dc_type + dc_func + dc_part + dc_code
            + data_part,
        )
        if accepted:
            for command in (
                "gc-admit", "gc-type-graph", "gc-type-check", "gc-check-type",
                "gc-inventory", "gc-metering-plan", "gc-check-graph",
                "gc-check-inventory", "gc-check-plan",
            ):
                rc, out, err = run(cli, command, path, "--json")
                case(
                    f"data count is accepted: {label} ({command})",
                    rc == 0,
                )
        else:
            rc, out, err = run(cli, "gc-admit", path)
            case(
                f"data count is fail-closed: {label} (gc-admit)",
                rc == 2 and "malformed" in out and "LF-E001" in out,
            )
            for command in (
                "gc-type-graph", "gc-type-check", "gc-check-type",
                "gc-inventory", "gc-metering-plan",
            ):
                rc, out, err = run(cli, command, path, "--json")
                case(
                    f"data count is fail-closed: {label} ({command})",
                    rc == 2 and "LF-E001" in err,
                )

    im_type = section(1, bytes.fromhex("01 60 00 00"))
    im_func = section(3, bytes.fromhex("01 00"))
    im_code = section(10, bytes.fromhex("01 02 00 0B"))
    im_import = section(2, bytes.fromhex("01 01 6D 01 66 00 00"))
    im_tag = section(2, bytes.fromhex("01 01 6D 01 74 04 00 00"))
    im_memory = section(5, bytes.fromhex("01 00 00"))
    import_cases = (
        ("import-valid", im_import, b"", True, None),
        ("import-memory-valid", im_import, im_memory, True, None),
        ("import-bad-module-utf8",
         section(2, bytes.fromhex("01 01 FF 01 66 00 00")), b"", False,
         "LF-E001"),
        ("import-bad-field-utf8",
         section(2, bytes.fromhex("01 01 6D 01 FF 00 00")), b"", False,
         "LF-E001"),
        ("import-bad-kind",
         section(2, bytes.fromhex("01 01 6D 01 66 05 00")), b"", False,
         "LF-E001"),
        ("import-tag", im_tag, b"", False, "LF-E002"),
        ("memory-bad-limits", b"", section(5, bytes.fromhex("01 03 01")),
         False, "LF-E001"),
        ("memory-shared-no-max", b"", section(5, bytes.fromhex("01 02 01")),
         False, "LF-E001"),
        ("memory-reserved-flags", b"", section(5, bytes.fromhex("01 08 00")),
         False, "LF-E002"),
        ("memory-flags-padded", b"", section(5, bytes.fromhex("01 80 00 01")),
         False, "LF-E002"),
        ("import-table-flags-padded",
         section(2, bytes.fromhex("01 01 6D 01 74 01 70 80 00 01")), b"",
         False, "LF-E002"),
        ("import-memory-flags-padded",
         section(2, bytes.fromhex("01 01 6D 01 6D 02 80 00 01")), b"",
         False, "LF-E002"),
        ("memory-shared-valid", b"", section(5, bytes.fromhex("01 03 01 02")),
         True, None),
        ("import-table-bad-reftype",
         section(2, bytes.fromhex("01 01 6D 01 74 01 7A 00 00")), b"", False,
         "LF-E001"),
        ("import-table-shared-max",
         section(2, bytes.fromhex("01 01 6D 01 74 01 70 03 01 02")), b"",
         False, "LF-E002"),
        ("import-groups-shared-everything",
         section(2, bytes.fromhex(
             "02 00 00 7F 02 01 33 03 7F 01 01 27 03 7B 00 "
             "00 01 36 02 01 C4 68 FE CC 01"
         )), b"", False, "LF-E002"),
    )
    for label, import_part, memory_part, accepted, expected_code in import_cases:
        path = write_module(
            "tc-" + label,
            b"\0asm\x01\0\0\0" + im_type + import_part + im_func
            + memory_part + im_code,
        )
        if accepted:
            for command in (
                "gc-admit", "gc-type-graph", "gc-type-check", "gc-check-type",
                "gc-inventory", "gc-metering-plan", "gc-check-graph",
                "gc-check-inventory", "gc-check-plan",
            ):
                rc, out, err = run(cli, command, path, "--json")
                case(
                    f"import and memory structure is accepted: {label} ({command})",
                    rc == 0,
                )
        else:
            expected_rc = 3 if expected_code == "LF-E002" else 2
            rc, out, err = run(cli, "gc-admit", path)
            case(
                f"import and memory structure is fail-closed: {label} (gc-admit)",
                rc == expected_rc and expected_code in out,
            )
            for command in (
                "gc-type-graph", "gc-type-check", "gc-check-type",
                "gc-inventory", "gc-metering-plan",
            ):
                rc, out, err = run(cli, command, path, "--json")
                case(
                    f"import and memory structure is fail-closed: {label} ({command})",
                    rc == 2 and expected_code in err,
                )

    multi_shape_cases = (
        ("two-imported-tables",
         section(2, bytes.fromhex(
             "02 01 6D 01 61 01 70 00 01 01 6D 01 62 01 70 00 01")),
         b"", "multiple tables"),
        ("import-and-defined-table",
         section(2, bytes.fromhex("01 01 6D 01 74 01 70 00 01")),
         section(4, bytes.fromhex("01 70 00 01")), "multiple tables"),
        ("two-imported-memories",
         section(2, bytes.fromhex(
             "02 01 6D 01 61 02 00 01 01 6D 01 62 02 00 01")),
         b"", "multi-memory"),
        ("import-and-defined-memory",
         section(2, bytes.fromhex("01 01 6D 01 6D 02 00 01")),
         section(5, bytes.fromhex("01 00 01")), "multi-memory"),
    )
    for label, import_part, defined_part, reason in multi_shape_cases:
        path = write_module(
            "tc-" + label,
            b"\0asm\x01\0\0\0" + im_type + import_part + im_func
            + defined_part + im_code,
        )
        rc, out, err = run(cli, "gc-admit", path)
        case(
            f"table/memory total is fail-closed: {label} (gc-admit)",
            rc == 3 and "LF-E002" in out and reason in out,
        )
        for command in (
            "gc-type-graph", "gc-type-check", "gc-check-type",
            "gc-inventory", "gc-metering-plan",
        ):
            rc, out, err = run(cli, command, path, "--json")
            case(
                f"table/memory total stays analysis-visible: {label} ({command})",
                rc == 0,
            )

    single_shape_path = write_module(
        "tc-single-imported-table-and-memory",
        b"\0asm\x01\0\0\0" + im_type + section(2, bytes.fromhex(
            "02 01 6D 01 61 01 70 00 01 01 6D 01 62 02 00 01"
        )) + im_func + im_code,
    )
    for command in (
        "gc-admit", "gc-type-graph", "gc-type-check", "gc-check-type",
        "gc-inventory", "gc-metering-plan",
    ):
        rc, out, err = run(cli, command, single_shape_path, "--json")
        case(
            f"one imported table and one imported memory accepted ({command})",
            rc == 0,
        )

    sx_ts = section(1, bytes.fromhex("01 60 00 00"))
    sx_fs = section(3, bytes.fromhex("01 00"))
    sx_code = section(10, bytes.fromhex("01 02 00 0B"))
    section_cases = (
        ("table-bad-limits", sx_ts + sx_fs
         + section(4, bytes.fromhex("01 70 03 01")) + sx_code,
         3, "LF-E002", "LF-E002"),
        ("table-shared-with-max", sx_ts + sx_fs
         + section(4, bytes.fromhex("01 70 03 01 02")) + sx_code,
         3, "LF-E002", "LF-E002"),
        ("table-shared-no-max", sx_ts + sx_fs
         + section(4, bytes.fromhex("01 70 02 01")) + sx_code,
         3, "LF-E002", "LF-E002"),
        ("table-bad-reftype", sx_ts + sx_fs
         + section(4, bytes.fromhex("01 7A 00 00")) + sx_code,
         2, "LF-E001", "LF-E001"),
        ("global-bad-valtype", sx_ts + sx_fs
         + section(6, bytes.fromhex("01 7A 00 0B")) + sx_code,
         2, "LF-E001", "LF-E001"),
        ("global-trailing", sx_ts + sx_fs
         + section(6, bytes.fromhex("01 7F 00 41 00 0B 00")) + sx_code,
         2, "LF-E001", "LF-E001"),
        ("export-bad-utf8", sx_ts + sx_fs
         + section(7, bytes.fromhex("01 01 FF 00 00")) + sx_code,
         2, "LF-E001", "LF-E001"),
        ("export-bad-kind", sx_ts + sx_fs
         + section(7, bytes.fromhex("01 01 66 05 00")) + sx_code,
         2, "LF-E001", "LF-E001"),
        ("tag-section-empty", sx_ts + sx_fs + section(13, b"\x00") + sx_code,
         3, "LF-E002", "LF-E002"),
        ("tag-section-nonempty", sx_ts
         + section(13, bytes.fromhex("01 00 00")) + sx_fs + sx_code,
         3, "LF-E002", "LF-E002"),
        ("tag-export", sx_ts + sx_fs
         + section(7, bytes.fromhex("01 01 66 04 00")) + sx_code,
         3, "LF-E002", "LF-E002"),
        ("start-trailing", sx_ts + sx_fs
         + section(8, bytes.fromhex("00 00")) + sx_code,
         2, "LF-E001", "LF-E001"),
        ("element-bad-flags", sx_ts + sx_fs
         + section(9, bytes.fromhex("01 08")) + sx_code,
         2, "LF-E001", "LF-E001"),
        ("element-bad-reftype", sx_ts + sx_fs
         + section(9, bytes.fromhex("01 05 7A 00")) + sx_code,
         2, "LF-E001", "LF-E001"),
        ("code-block-bad-negative", sx_ts + sx_fs
         + section(10, bytes.fromhex("01 06 00 02 7A 01 0B 0B")),
         2, "LF-E001", "LF-E001"),
        ("code-select-bad-valtype", sx_ts + sx_fs
         + section(10, bytes.fromhex("01 09 00 41 00 41 00 1C 01 7A 0B")),
         2, "LF-E001", "LF-E001"),
        ("code-select-zero-arity", sx_ts + sx_fs
         + section(10, bytes.fromhex("01 04 00 1C 00 0B")),
         2, "LF-E001", "LF-E001"),
        ("code-select-two-arity", sx_ts + sx_fs
         + section(10, bytes.fromhex("01 06 00 1C 02 7F 7F 0B")),
         2, "LF-E001", "LF-E001"),
        ("code-block-negative-wide", sx_ts + sx_fs
         + section(10, bytes.fromhex("01 0A 00 02 FF FF FF FF 7F 01 0B 0B")),
         2, "LF-E001", "LF-E001"),
        ("code-block-leb-too-long", sx_ts + sx_fs
         + section(10, bytes.fromhex("01 0B 00 02 80 80 80 80 80 00 01 0B 0B")),
         2, "LF-E001", "LF-E001"),
        ("code-block-unclosed", sx_ts + sx_fs
         + section(10, bytes.fromhex("01 03 00 02 40")),
         2, "LF-E001", "LF-E001"),
        ("code-extra-end", sx_ts + sx_fs
         + section(10, bytes.fromhex("01 03 00 0B 0B")),
         2, "LF-E001", "LF-E001"),
        ("code-else-outside-if", sx_ts + sx_fs
         + section(10, bytes.fromhex("01 06 00 02 40 05 0B 0B")),
         2, "LF-E001", "LF-E001"),
        ("code-br-label-oob", sx_ts + sx_fs
         + section(10, bytes.fromhex("01 07 00 02 40 0C 05 0B 0B")),
         2, "LF-E001", "LF-E001"),
        ("code-br-table-label-oob", sx_ts + sx_fs
         + section(10, bytes.fromhex("01 0B 00 02 40 41 00 0E 01 05 05 0B 0B")),
         2, "LF-E001", "LF-E001"),
        ("code-br-if-label-oob", sx_ts + sx_fs
         + section(10, bytes.fromhex("01 04 00 0C 05 0B")),
         2, "LF-E001", "LF-E001"),
        ("code-br-on-null-label-oob", sx_ts + sx_fs
         + section(10, bytes.fromhex("01 06 00 20 00 D5 05 0B")),
         2, "LF-E001", "LF-E001"),
        ("func-truncated-typeidx", sx_ts
         + section(3, bytes.fromhex("01 80")) + sx_code,
         2, "LF-E001", "LF-E001"),
        ("code-bad-opcode", sx_ts + sx_fs
         + section(10, bytes.fromhex("01 02 00 FF")),
         3, "LF-E002", "LF-E002"),
        ("code-missing-end", sx_ts + sx_fs
         + section(10, bytes.fromhex("01 02 00 41")),
         2, "LF-E001", "LF-E001"),
        ("custom-name-truncated", section(0, bytes.fromhex("80 70 01"))
         + sx_ts + sx_fs + sx_code,
         2, "LF-E001", "LF-E001"),
        ("custom-name-invalid-utf8", section(0, bytes.fromhex("01 FF"))
         + sx_ts + sx_fs + sx_code,
         2, "LF-E001", "LF-E001"),
    )
    for label, body, admit_rc, admit_code, analysis_code in section_cases:
        path = write_module("tc-" + label, b"\0asm\x01\0\0\0" + body)
        rc, out, err = run(cli, "gc-admit", path)
        case(
            f"section payload is fail-closed: {label} (gc-admit)",
            rc == admit_rc and admit_code in out,
        )
        if label.startswith("code-"):
            # 类型图命令按契约不解析函数体，未知指令不阻止类型图输出。
            rc, out, err = run(cli, "gc-type-graph", path, "--json")
            case(
                f"section payload is accepted by the type graph: {label}",
                rc == 0,
            )
            analysis_commands = (
                "gc-type-check", "gc-check-type", "gc-inventory",
                "gc-metering-plan",
            )
        else:
            analysis_commands = (
                "gc-type-graph", "gc-type-check", "gc-check-type",
                "gc-inventory", "gc-metering-plan",
            )
        for command in analysis_commands:
            rc, out, err = run(cli, command, path, "--json")
            case(
                f"section payload is fail-closed: {label} ({command})",
                rc == 2 and analysis_code in err,
            )

    custom_valid_path = write_module(
        "tc-custom-name-valid",
        b"\0asm\x01\0\0\0" + section(0, bytes.fromhex("01 61 00"))
        + sx_ts + sx_fs + sx_code,
    )
    for command in (
        "gc-admit", "gc-type-graph", "gc-type-check", "gc-check-type",
        "gc-inventory", "gc-metering-plan", "gc-check-graph",
        "gc-check-inventory", "gc-check-plan",
    ):
        rc, out, err = run(cli, command, custom_valid_path, "--json")
        case(
            f"valid custom section name is accepted ({command})",
            rc == 0,
        )

    block_gc_path = write_module(
        "tc-code-block-gc",
        b"\0asm\x01\0\0\0" + sx_ts + sx_fs
        + section(10, bytes.fromhex("01 06 00 02 6B 01 0B 0B")),
    )
    rc, out, err = run(cli, "gc-admit", block_gc_path)
    case(
        "GC block type is rejected at admission",
        rc == 3 and "LF-E002" in out,
    )
    for command in (
        "gc-type-graph", "gc-type-check", "gc-check-type",
        "gc-inventory", "gc-metering-plan",
    ):
        rc, out, err = run(cli, command, block_gc_path, "--json")
        case(
            f"GC block type is accepted by analysis ({command})",
            rc == 0,
        )

    block_idx_path = write_module(
        "tc-code-block-index",
        b"\0asm\x01\0\0\0"
        + section(1, bytes.fromhex("02 60 00 00 60 00 00"))
        + section(3, bytes.fromhex("01 01"))
        + section(10, bytes.fromhex("01 07 00 02 81 00 01 0B 0B")),
    )
    for command in (
        "gc-admit", "gc-type-graph", "gc-type-check", "gc-check-type",
        "gc-inventory", "gc-metering-plan",
    ):
        rc, out, err = run(cli, command, block_idx_path, "--json")
        case(
            f"padded s33 block type index is accepted ({command})",
            rc == 0,
        )

    segment_cases = (
        ("array-new-data-valid", "02 60 00 00 5E 7F 01",
         "00 41 00 41 00 FB 09 01 00 1A 0B",
         None, "01", "01 01 00", None, 1),
        ("array-new-data-oob", "02 60 00 00 5E 7F 01",
         "00 41 00 41 00 FB 09 01 00 1A 0B",
         None, "00", None, "data-index-out-of-bounds", 1),
        ("array-new-data-ref-storage", "02 60 00 00 5E 63 70 01",
         "00 41 00 41 00 FB 09 01 00 1A 0B",
         None, "01", "01 01 00", "segment-storage-mismatch", 1),
        ("array-new-elem-valid", "02 60 00 00 5E 63 70 00",
         "00 41 00 41 00 FB 0A 01 00 1A 0B",
         "01 01 00 00", None, None, None, 1),
        ("array-new-elem-oob", "02 60 00 00 5E 63 70 00",
         "00 41 00 41 00 FB 0A 01 00 1A 0B",
         None, None, None, "element-index-out-of-bounds", 1),
        ("array-new-elem-numeric-storage", "02 60 00 00 5E 7F 01",
         "00 41 00 41 00 FB 0A 01 00 1A 0B",
         "01 01 00 00", None, None, "segment-storage-mismatch", 1),
        ("array-new-elem-type-mismatch", "02 60 00 00 5E 63 6E 01",
         "00 41 00 41 00 FB 0A 01 00 1A 0B",
         "01 01 00 00", None, None, "element-type-mismatch", 1),
        ("array-new-elem-type-match", "02 60 00 00 5E 63 6B 01",
         "00 41 00 41 00 FB 0A 01 00 1A 0B",
         "01 05 63 6B 01 D0 6B 0B", None, None, None, 1),
        ("array-init-elem-type-mismatch", "02 60 00 00 5E 63 6E 01",
         "00 41 00 41 00 FB 13 01 00 1A 0B",
         "01 01 00 00", None, None, "element-type-mismatch", 1),
    )
    for label, type_hex, body_hex, elem_hex, datacount_hex, data_hex, expected_code, expected_uses in segment_cases:
        path = write_module(
            "tc-" + label,
            code_module(type_hex, body_hex, None, elem_hex, datacount_hex, data_hex),
        )
        rc, report, _ = json_command("gc-type-check", path)
        validate("typecheck", report, "type-check-" + label)
        case(
            f"segment use is checked: {label}",
            report["runtime_type_uses"] == expected_uses
            and (rc == 0 and report["status"] == "valid"
                 if expected_code is None else
                 rc == 3 and report["status"] == "invalid"
                 and len(report["issues"]) == 1
                 and report["issues"][0]["code"] == expected_code),
        )
        rc2, recheck, _ = json_command("gc-check-type", path)
        case(
            f"segment use rechecks: {label}",
            rc2 == 0 and recheck["status"] == "verified"
            and recheck["expected_runtime_type_uses"] == expected_uses
            and recheck["actual_runtime_type_uses"] == expected_uses,
        )

    core_cases = (
        ("core-block-valid", "01 60 00 00", "00 02 00 0B 0B", None, None, 1),
        ("core-block-struct", "02 60 00 00 5F 01 7F 00",
         "00 02 01 0B 0B", None, "runtime-type-kind-mismatch", 1),
        ("core-call-ind-valid", "01 60 00 00",
         "00 41 00 11 00 00 0B", "01 70 00 00", None, 1),
        ("core-call-ind-struct", "02 60 00 00 5F 01 7F 00",
         "00 41 00 11 01 00 0B", "01 70 00 00", "runtime-type-kind-mismatch", 1),
        ("core-refnull-oob", "01 60 00 00",
         "00 D0 05 1A 0B", None, "runtime-type-index-out-of-bounds", 1),
        ("core-call-ref-valid", "01 60 00 00",
         "00 D0 70 14 00 0B", None, None, 1),
        ("core-call-ref-struct", "02 60 00 00 5F 01 7F 00",
         "00 D0 70 14 01 0B", None, "runtime-type-kind-mismatch", 1),
        ("core-call-ref-oob", "01 60 00 00",
         "00 D0 70 14 05 0B", None, "runtime-type-index-out-of-bounds", 1),
        ("core-refnull-valid", "01 60 00 00",
         "00 D0 00 1A 0B", None, None, 1),
        ("core-select-oob", "01 60 00 00",
         "00 1C 01 63 05 1A 0B", None, "runtime-type-index-out-of-bounds", 1),
    )
    for label, type_hex, body_hex, table_hex, expected_code, expected_uses in core_cases:
        path = write_module(
            "tc-" + label, code_module(type_hex, body_hex, table_hex)
        )
        rc, report, _ = json_command("gc-type-check", path)
        validate("typecheck", report, "type-check-" + label)
        case(
            f"core instruction type use is checked: {label}",
            report["runtime_type_uses"] == expected_uses
            and (rc == 0 and report["status"] == "valid"
                 if expected_code is None else
                 rc == 3 and report["status"] == "invalid"
                 and len(report["issues"]) == 1
                 and report["issues"][0]["code"] == expected_code),
        )
        rc2, recheck, _ = json_command("gc-check-type", path)
        case(
            f"core instruction type use rechecks: {label}",
            rc2 == 0 and recheck["status"] == "verified"
            and recheck["expected_runtime_type_uses"] == expected_uses
            and recheck["actual_runtime_type_uses"] == expected_uses,
        )

    table_op_cases = (
        ("table-get-oob", "01 70 00 01", None,
         "00 25 01 1A 0B", "table-index-out-of-bounds", 1),
        ("table-set-oob", "01 70 00 01", None,
         "00 41 00 26 01 0B", "table-index-out-of-bounds", 1),
        ("table-size-oob", "01 70 00 01", None,
         "00 FC 10 01 0B", "table-index-out-of-bounds", 1),
        ("table-grow-oob", "01 70 00 01", None,
         "00 FC 0F 01 0B", "table-index-out-of-bounds", 1),
        ("table-fill-oob", "01 70 00 01", None,
         "00 FC 11 01 0B", "table-index-out-of-bounds", 1),
        ("table-init-table-oob", "01 70 00 01", "01 01 00 01 00",
         "00 41 00 41 00 41 00 FC 0C 00 01 0B",
         "table-index-out-of-bounds", 1),
        ("table-init-elem-oob", "01 70 00 01", "01 01 00 01 00",
         "00 41 00 41 00 41 00 FC 0C 01 00 0B",
         "element-index-out-of-bounds", 1),
        ("table-init-mismatch", "01 70 00 01", "01 05 6F 01 D0 6F 0B",
         "00 41 00 41 00 41 00 FC 0C 00 00 0B",
         "table-type-mismatch", 0),
        ("table-init-valid", "01 70 00 01", "01 04 41 00 0B 01 D0 70 0B",
         "00 41 00 41 00 41 00 FC 0C 00 00 0B", None, 0),
        ("table-copy-mismatch", "02 70 00 01 6F 00 01", None,
         "00 41 00 41 00 41 00 FC 0E 00 01 0B",
         "table-type-mismatch", 0),
        ("table-copy-oob", "01 70 00 01", None,
         "00 41 00 41 00 41 00 FC 0E 00 01 0B",
         "table-index-out-of-bounds", 1),
        ("table-copy-valid", "02 70 00 01 70 00 01", None,
         "00 41 00 41 00 41 00 FC 0E 00 01 0B", None, 0),
        ("elem-drop-oob", "01 70 00 01", "01 01 00 01 00",
         "00 FC 0D 01 0B", "element-index-out-of-bounds", 1),
        ("elem-drop-valid", "01 70 00 01", "01 01 00 01 00",
         "00 FC 0D 00 0B", None, 0),
    )
    for label, table_hex, elem_hex, body_hex, expected_code, expected_index in table_op_cases:
        path = write_module(
            "tc-" + label,
            code_module("01 60 00 00", body_hex, table_hex, elem_hex),
        )
        rc, report, _ = json_command("gc-type-check", path)
        validate("typecheck", report, "type-check-" + label)
        case(
            f"table instruction is checked: {label}",
            (rc == 0 and report["status"] == "valid"
             if expected_code is None else
             rc == 3 and report["status"] == "invalid"
             and len(report["issues"]) == 1
             and report["issues"][0]["code"] == expected_code
             and report["issues"][0]["type_index"] == expected_index),
        )
        rc2, recheck, _ = json_command("gc-check-type", path)
        validate("recheck", recheck, "recheck-" + label)
        case(
            f"table instruction rechecks: {label}",
            rc2 == 0 and recheck["status"] == "verified"
            and recheck["expected_status"] == report["status"]
            and len(recheck["actual_issues"]) == (0 if expected_code is None else 1),
        )

    bulk_extra = {
        "memory_hex": "01 00 01",
        "datacount_hex": "01",
        "data_hex": "01 00 41 00 0B 00",
    }
    index_cases = (
        ("call-valid", "01 60 00 00", "00 10 00 0B", {}, None, 0),
        ("call-oob", "01 60 00 00", "00 10 05 0B", {},
         "function-index-out-of-bounds", 5),
        ("return-call-oob", "01 60 00 00", "00 12 05 0B", {},
         "function-index-out-of-bounds", 5),
        ("global-get-valid", "01 60 00 00", "00 23 00 1A 0B",
         {"global_hex": "01 7F 01 41 00 0B"}, None, 0),
        ("global-get-oob", "01 60 00 00", "00 23 01 1A 0B",
         {"global_hex": "01 7F 01 41 00 0B"}, "global-index-out-of-bounds", 1),
        ("global-set-oob", "01 60 00 00", "00 41 00 24 01 0B",
         {"global_hex": "01 7F 01 41 00 0B"}, "global-index-out-of-bounds", 1),
        ("memory-init-valid", "01 60 00 00",
         "00 41 00 41 00 41 00 FC 08 00 00 0B", bulk_extra, None, 0),
        ("memory-init-oob", "01 60 00 00",
         "00 41 00 41 00 41 00 FC 08 01 00 0B", bulk_extra,
         "data-index-out-of-bounds", 1),
        ("data-drop-valid", "01 60 00 00", "00 FC 09 00 0B", bulk_extra,
         None, 0),
        ("data-drop-oob", "01 60 00 00", "00 FC 09 01 0B", bulk_extra,
         "data-index-out-of-bounds", 1),
        ("start-valid", "01 60 00 00", "00 0B", {"start_hex": "00"}, None, 0),
        ("start-oob", "01 60 00 00", "00 0B", {"start_hex": "05"},
         "function-index-out-of-bounds", 5),
        ("start-signature", "01 60 01 7F 00", "00 0B", {"start_hex": "00"},
         "function-signature-mismatch", 0),
        ("elem-passive-func-oob", "01 60 00 00", "00 0B",
         {"elem_hex": "01 01 00 01 05"},
         "function-index-out-of-bounds", 5),
        ("elem-decl-func-oob", "01 60 00 00", "00 0B",
         {"elem_hex": "01 03 00 01 05"},
         "function-index-out-of-bounds", 5),
        ("elem-active-func-oob", "01 60 00 00", "00 0B",
         {"table_hex": "01 70 00 01", "elem_hex": "01 00 41 00 0B 01 05"},
         "function-index-out-of-bounds", 5),
        ("elem-passive-func-valid", "01 60 00 00", "00 0B",
         {"elem_hex": "01 01 00 01 00"}, None, 0),
        ("const-global-oob", "01 60 00 00", "00 0B",
         {"global_hex": "01 7F 00 23 05 0B"},
         "global-index-out-of-bounds", 5),
        ("const-global-self", "01 60 00 00", "00 0B",
         {"global_hex": "01 7F 00 23 00 0B"},
         "global-index-out-of-bounds", 0),
        ("const-global-forward", "01 60 00 00", "00 0B",
         {"global_hex": "02 7F 00 23 01 0B 7F 00 41 00 0B"},
         "global-index-out-of-bounds", 1),
        ("const-global-backward-valid", "01 60 00 00", "00 0B",
         {"global_hex": "02 7F 00 41 00 0B 7F 00 23 00 0B"}, None, 0),
        ("const-global-mutable", "01 60 00 00", "00 0B",
         {"global_hex": "02 7F 01 41 00 0B 7F 00 23 00 0B"},
         "mutable-global-reference", 0),
        ("table-global-import-valid", "01 60 00 00", "00 0B",
         {"import_hex": "01 01 6D 01 67 03 70 00",
          "table_hex": "01 40 00 70 00 01 23 00 0B"}, None, 0),
        ("table-global-import-mutable", "01 60 00 00", "00 0B",
         {"import_hex": "01 01 6D 01 67 03 70 01",
          "table_hex": "01 40 00 70 00 01 23 00 0B"},
         "mutable-global-reference", 0),
        ("table-global-defined-unavailable", "01 60 00 00", "00 0B",
         {"global_hex": "01 7F 00 41 00 0B",
          "table_hex": "01 40 00 70 00 01 23 00 0B"},
         "global-index-out-of-bounds", 0),
        ("elem-expr-global-mutable", "01 60 00 00", "00 0B",
         {"global_hex": "01 70 01 D0 70 0B",
          "elem_hex": "01 05 70 01 23 00 0B"},
         "mutable-global-reference", 0),
        ("data-offset-global-valid", "01 60 00 00", "00 0B",
         {"memory_hex": "01 00 01",
          "global_hex": "01 7F 00 41 00 0B",
          "datacount_hex": "01", "data_hex": "01 00 23 00 0B 00"},
         None, 0),
        ("const-global-type-mismatch", "01 60 00 00", "00 0B",
         {"global_hex": "01 70 00 41 00 0B"},
         "constant-expression-type-mismatch", 0),
        ("const-global-null-valid", "01 60 00 00", "00 0B",
         {"global_hex": "01 70 00 D0 70 0B"}, None, 0),
        ("const-global-nonnull-null", "01 60 00 00", "00 0B",
         {"global_hex": "01 64 70 00 D0 70 0B"},
         "constant-expression-type-mismatch", 0),
        ("const-global-nonnull-valid", "01 60 00 00", "00 0B",
         {"global_hex": "01 64 70 00 D2 00 0B"}, None, 0),
        ("const-global-two-values", "01 60 00 00", "00 0B",
         {"global_hex": "01 7F 00 41 00 41 01 0B"},
         "constant-expression-type-mismatch", 0),
        ("const-global-get-type", "01 60 00 00", "00 0B",
         {"global_hex": "02 7F 00 41 00 0B 7E 00 23 00 0B"},
         "constant-expression-type-mismatch", 0),
        ("table-init-type-mismatch", "01 60 00 00", "00 0B",
         {"table_hex": "01 40 00 70 00 01 41 00 0B"},
         "constant-expression-type-mismatch", 0),
        ("table-init-null-valid", "01 60 00 00", "00 0B",
         {"table_hex": "01 40 00 70 00 01 D0 70 0B"}, None, 0),
        ("data-offset-type-mismatch", "01 60 00 00", "00 0B",
         {"memory_hex": "01 00 01", "datacount_hex": "01",
          "data_hex": "01 00 42 00 0B 01 00"},
         "constant-expression-type-mismatch", 0),
        ("element-expr-type-mismatch", "01 60 00 00", "00 0B",
         {"elem_hex": "01 05 70 01 41 00 0B"},
         "constant-expression-type-mismatch", 0),
        ("element-expr-null-valid", "01 60 00 00", "00 0B",
         {"elem_hex": "01 05 70 01 D0 70 0B"}, None, 0),
        ("element-offset-type-mismatch", "01 60 00 00", "00 0B",
         {"table_hex": "01 70 00 01",
          "elem_hex": "01 00 42 00 0B 01 00"},
         "constant-expression-type-mismatch", 0),
        ("element-offset-valid", "01 60 00 00", "00 0B",
         {"table_hex": "01 70 00 01",
          "elem_hex": "01 00 41 00 0B 01 00"}, None, 0),
        ("global-set-immutable", "01 60 00 00", "00 41 00 24 00 0B",
         {"global_hex": "01 7F 00 41 00 0B"},
         "immutable-global", 0),
        ("global-set-mutable-valid", "01 60 00 00", "00 41 00 24 00 0B",
         {"global_hex": "01 7F 01 41 00 0B"}, None, 0),
        ("global-set-import-immutable", "01 60 00 00", "00 41 00 24 00 0B",
         {"import_hex": "01 01 6D 01 67 03 7F 00"},
         "immutable-global", 0),
        ("memory-load-no-memory", "01 60 00 00", "00 41 00 28 02 00 1A 0B",
         {}, "memory-index-out-of-bounds", 0),
        ("memory-size-no-memory", "01 60 00 00", "00 3F 00 1A 0B",
         {}, "memory-index-out-of-bounds", 0),
        ("memory-copy-no-memory", "01 60 00 00",
         "00 41 00 41 00 41 00 FC 0A 00 00 0B",
         {}, "memory-index-out-of-bounds", 0),
        ("memory-init-no-memory", "01 60 00 00",
         "00 41 00 41 00 41 00 FC 08 00 00 0B",
         {"datacount_hex": "01", "data_hex": "01 01 00"},
         "memory-index-out-of-bounds", 0),
        ("memory-copy-valid", "01 60 00 00",
         "00 41 00 41 00 41 00 FC 0A 00 00 0B",
         {"memory_hex": "01 00 01"}, None, 0),
        ("data-drop-no-memory-valid", "01 60 00 00", "00 FC 09 00 0B",
         {"datacount_hex": "01", "data_hex": "01 01 00"}, None, 0),
        ("data-active-no-memory", "01 60 00 00", "00 0B",
         {"datacount_hex": "01", "data_hex": "01 00 41 00 0B 00"},
         "memory-index-out-of-bounds", 0),
        ("data-active-valid", "01 60 00 00", "00 0B",
         {"memory_hex": "01 00 01", "datacount_hex": "01",
          "data_hex": "01 00 41 00 0B 00"}, None, 0),
        ("local-get-oob", "01 60 00 00", "00 20 00 1A 0B",
         {}, "local-index-out-of-bounds", 0),
        ("local-get-valid", "01 60 00 00", "01 01 7F 20 00 1A 0B",
         {}, None, 0),
        ("local-set-oob", "01 60 00 00", "00 41 01 21 00 0B",
         {}, "local-index-out-of-bounds", 0),
        ("local-tee-oob", "01 60 00 00", "00 41 01 22 00 1A 0B",
         {}, "local-index-out-of-bounds", 0),
        ("local-param-valid", "01 60 01 7F 00", "00 20 00 1A 0B",
         {}, None, 0),
        ("local-param-oob", "01 60 01 7F 00", "00 20 01 1A 0B",
         {}, "local-index-out-of-bounds", 1),
        ("local-groups-valid", "01 60 00 00",
         "02 02 7F 01 7E 20 02 1A 0B", {}, None, 0),
        ("local-groups-oob", "01 60 00 00",
         "02 02 7F 01 7E 20 03 1A 0B", {},
         "local-index-out-of-bounds", 3),
        ("func-code-without-func", "01 60 00 00", "00 0B",
         {"omit_func_section": True}, "LF-E001", 0),
        ("func-code-missing-code", "01 60 00 00", "00 0B",
         {"func_count": 1, "code_count": 0}, "LF-E001", 0),
        ("func-code-2-vs-1", "01 60 00 00", "00 0B",
         {"func_count": 2, "code_count": 1}, "LF-E001", 0),
        ("func-code-1-vs-2", "01 60 00 00", "00 0B",
         {"func_count": 1, "code_count": 2}, "LF-E001", 0),
        ("func-code-empty-valid", "01 60 00 00", "00 0B",
         {"func_count": 0, "code_count": 0}, None, 0),
        ("func-code-one-valid", "01 60 00 00", "00 0B",
         {"func_count": 1, "code_count": 1}, None, 0),
        ("export-func-oob", "01 60 00 00", "00 0B",
         {"export_hex": "01 01 66 00 05"},
         "function-index-out-of-bounds", 5),
        ("export-func-valid", "01 60 00 00", "00 0B",
         {"export_hex": "01 01 66 00 00"}, None, 0),
        ("export-table-oob", "01 60 00 00", "00 0B",
         {"table_hex": "01 70 00 01", "export_hex": "01 01 74 01 05"},
         "table-index-out-of-bounds", 5),
        ("export-table-valid", "01 60 00 00", "00 0B",
         {"table_hex": "01 70 00 01", "export_hex": "01 01 74 01 00"},
         None, 0),
        ("export-memory-oob", "01 60 00 00", "00 0B",
         {"memory_hex": "01 00 01", "export_hex": "01 01 6D 02 05"},
         "memory-index-out-of-bounds", 5),
        ("export-memory-valid", "01 60 00 00", "00 0B",
         {"memory_hex": "01 00 01", "export_hex": "01 01 6D 02 00"},
         None, 0),
        ("export-global-oob", "01 60 00 00", "00 0B",
         {"global_hex": "01 7F 00 41 00 0B", "export_hex": "01 01 67 03 05"},
         "global-index-out-of-bounds", 5),
        ("export-global-valid", "01 60 00 00", "00 0B",
         {"global_hex": "01 7F 00 41 00 0B", "export_hex": "01 01 67 03 00"},
         None, 0),
        ("export-import-table-valid", "01 60 00 00", "00 0B",
         {"import_hex": "01 01 6D 01 74 01 70 00 01",
          "export_hex": "01 01 74 01 00"}, None, 0),
        ("export-import-table-oob", "01 60 00 00", "00 0B",
         {"import_hex": "01 01 6D 01 74 01 70 00 01",
          "export_hex": "01 01 74 01 05"},
         "table-index-out-of-bounds", 5),
        ("export-duplicate-name", "01 60 00 00", "00 0B",
         {"export_hex": "02 01 66 00 00 01 66 00 00"},
         "duplicate-export-name", 1),
        ("export-duplicate-cross-kind", "01 60 00 00", "00 0B",
         {"table_hex": "01 70 00 01",
          "export_hex": "02 01 78 00 00 01 78 01 00"},
         "duplicate-export-name", 1),
        ("export-duplicate-utf8-name", "01 60 00 00", "00 0B",
         {"export_hex": "02 06 E4 BD A0 E5 A5 BD 00 00 "
                        "06 E4 BD A0 E5 A5 BD 00 00"},
         "duplicate-export-name", 1),
        ("export-utf8-name-valid", "01 60 00 00", "00 0B",
         {"export_hex": "01 06 E4 BD A0 E5 A5 BD 00 00"}, None, 0),
        ("export-name-invalid-utf8", "01 60 00 00", "00 0B",
         {"export_hex": "01 01 FF 00 00"}, "LF-E001", 0),
        ("table-limit-min-gt-max", "01 60 00 00", "00 0B",
         {"table_hex": "01 70 01 02 01"},
         "table-limit-min-greater-than-max", 0),
        ("memory-limit-min-gt-max", "01 60 00 00", "00 0B",
         {"memory_hex": "01 01 02 01"},
         "memory-limit-min-greater-than-max", 0),
        ("import-table-limit-min-gt-max", "01 60 00 00", "00 0B",
         {"import_hex": "01 01 6D 01 74 01 70 01 02 01"},
         "table-limit-min-greater-than-max", 0),
        ("import-memory-limit-min-gt-max", "01 60 00 00", "00 0B",
         {"import_hex": "01 01 6D 01 74 02 01 02 01"},
         "memory-limit-min-greater-than-max", 0),
        ("table-limit-eq-max", "01 60 00 00", "00 0B",
         {"table_hex": "01 70 01 01 01"}, None, 0),
        ("memory-limit-eq-max", "01 60 00 00", "00 0B",
         {"memory_hex": "01 01 01 01"}, None, 0),
        ("table-limit-no-max", "01 60 00 00", "00 0B",
         {"table_hex": "01 70 00 02"}, None, 0),
        ("memory-limit-no-max", "01 60 00 00", "00 0B",
         {"memory_hex": "01 00 02"}, None, 0),
        ("memory-min-65537", "01 60 00 00", "00 0B",
         {"memory_hex": "01 00 81 80 04"},
         "memory-limit-too-large", 0),
        ("memory-max-65537", "01 60 00 00", "00 0B",
         {"memory_hex": "01 01 01 81 80 04"},
         "memory-limit-too-large", 0),
        ("memory-both-65537", "01 60 00 00", "00 0B",
         {"memory_hex": "01 01 81 80 04 81 80 04"},
         "memory-limit-too-large", 0),
        ("import-memory-min-65537", "01 60 00 00", "00 0B",
         {"import_hex": "01 01 6D 01 74 02 00 81 80 04"},
         "memory-limit-too-large", 0),
        ("memory-min-65536", "01 60 00 00", "00 0B",
         {"memory_hex": "01 00 80 80 04"}, None, 0),
        ("memory-min-eq-max-65536", "01 60 00 00", "00 0B",
         {"memory_hex": "01 01 80 80 04 80 80 04"}, None, 0),
        ("ref-func-global-init-declares", "01 60 00 00", "00 D2 00 1A 0B",
         {"global_hex": "01 70 00 D2 00 0B"}, None, 0),
        ("ref-func-table-init-declares", "01 60 00 00", "00 D2 00 1A 0B",
         {"table_hex": "01 40 00 64 70 00 01 D2 00 0B"}, None, 0),
        ("table-min-above-2p31-valid", "01 60 00 00", "00 0B",
         {"table_hex": "01 70 00 FF FF FF FF 0F"}, None, 0),
        ("table-max-above-2p31-valid", "01 60 00 00", "00 0B",
         {"table_hex": "01 70 01 01 FF FF FF FF 0F"}, None, 0),
        ("table-unsigned-min-greater-than-max", "01 60 00 00", "00 0B",
         {"table_hex": "01 70 01 FF FF FF FF 0F 01"},
         "table-limit-min-greater-than-max", 0),
        ("memory-max-above-ceiling", "01 60 00 00", "00 0B",
         {"memory_hex": "01 01 01 FF FF FF FF 0F"},
         "memory-limit-too-large", 0),
        ("import-table-min-above-2p31-valid", "01 60 00 00", "00 0B",
         {"import_hex": "01 01 6D 01 74 01 70 00 FF FF FF FF 0F"}, None, 0),
    )
    for label, type_hex, body_hex, extra, expected_code, expected_index in index_cases:
        path = write_module(
            "tc-" + label,
            code_module(type_hex, body_hex, **extra),
        )
        if expected_code == "LF-E001":
            rc, out, err = run(cli, "gc-type-check", path, "--json")
            case(
                f"index space is malformed: {label}",
                rc == 2 and "LF-E001" in out + err,
            )
            rc2, out2, err2 = run(cli, "gc-check-type", path, "--json")
            case(
                f"index space malformed recheck: {label}",
                rc2 == 2 and "LF-E001" in out2 + err2,
            )
            continue
        rc, report, _ = json_command("gc-type-check", path)
        validate("typecheck", report, "type-check-" + label)
        case(
            f"index space is checked: {label}",
            (rc == 0 and report["status"] == "valid"
             if expected_code is None else
             rc == 3 and report["status"] == "invalid"
             and len(report["issues"]) == 1
             and report["issues"][0]["code"] == expected_code
             and report["issues"][0]["type_index"] == expected_index),
        )
        rc2, recheck, _ = json_command("gc-check-type", path)
        validate("recheck", recheck, "recheck-" + label)
        case(
            f"index space rechecks: {label}",
            rc2 == 0 and recheck["status"] == "verified"
            and recheck["expected_status"] == report["status"]
            and len(recheck["actual_issues"]) == (0 if expected_code is None else 1),
        )

    for label in ("table-limit-min-gt-max", "memory-limit-min-gt-max"):
        path = work / f"tc-{label}.wasm"
        for command in ("gc-admit", "gc-type-graph", "gc-inventory",
                        "gc-metering-plan"):
            rc, _, _ = run(cli, command, path, "--json")
            case(f"limit order leaves {command} unchanged: {label}", rc == 0)

    for label in ("memory-min-65537", "memory-max-65537",
                  "memory-both-65537", "import-memory-min-65537",
                  "table-unsigned-min-greater-than-max",
                  "memory-max-above-ceiling"):
        path = work / f"tc-{label}.wasm"
        for command in ("gc-admit", "gc-type-graph", "gc-inventory",
                        "gc-metering-plan"):
            rc, _, _ = run(cli, command, path, "--json")
            case(f"type-only limits failure leaves {command} unchanged: {label}", rc == 0)

    def shape_module(parts):
        return b"\0asm\x01\0\0\0" + b"".join(section(i, p) for i, p in parts)

    def nm(text):
        raw = text.encode()
        return uleb(len(raw)) + raw

    func_struct = bytes.fromhex("02 60 00 00 5F 01 7F 00")
    func_only = bytes.fromhex("01 60 00 00")
    shape_cases = (
        ("func-struct", [(1, func_struct), (3, b"\x01\x01"),
                         (10, b"\x01\x02\x00\x0B")],
         "runtime-type-kind-mismatch", 1),
        ("func-oob", [(1, func_only), (3, b"\x01\x05"),
                      (10, b"\x01\x02\x00\x0B")],
         "runtime-type-index-out-of-bounds", 1),
        ("local-oob", [(1, func_only), (3, b"\x01\x00"),
                       (10, b"\x01\x05\x01\x01\x63\x05\x0B")],
         "runtime-type-index-out-of-bounds", 2),
        ("table-oob", [(1, func_only), (4, b"\x01\x63\x05\x00\x00")],
         "runtime-type-index-out-of-bounds", 1),
        ("table-struct", [(1, func_struct), (4, b"\x01\x63\x01\x00\x00")],
         None, 1),
        ("global-oob", [(1, func_only),
                        (6, b"\x01\x63\x05\x00\xD0\x00\x0B")],
         "runtime-type-index-out-of-bounds", 2),
        ("elem-oob", [(1, func_only), (9, b"\x01\x05\x63\x05\x00")],
         "runtime-type-index-out-of-bounds", 1),
        ("elem-expr-oob", [(1, func_only),
                           (9, b"\x01\x05\x70\x01\xD0\x05\x0B")],
         "runtime-type-index-out-of-bounds", 1),
        ("import-func-struct", [(1, func_struct),
                               (2, b"\x01" + nm("m") + nm("f") + b"\x00\x01")],
         "runtime-type-kind-mismatch", 1),
        ("valid-local", [(1, func_only), (3, b"\x01\x00"),
                         (10, b"\x01\x05\x01\x01\x63\x00\x0B")],
         None, 2),
    )
    for label, parts, expected_code, expected_uses in shape_cases:
        path = write_module("tc-shape-" + label, shape_module(parts))
        rc, report, _ = json_command("gc-type-check", path)
        validate("typecheck", report, "type-check-shape-" + label)
        case(
            f"module-shape type use is checked: {label}",
            report["module_type_uses"] == expected_uses
            and (rc == 0 and report["status"] == "valid"
                 if expected_code is None else
                 rc == 3 and report["status"] == "invalid"
                 and len(report["issues"]) == 1
                 and report["issues"][0]["code"] == expected_code),
        )
        rc2, recheck, _ = json_command("gc-check-type", path)
        case(
            f"module-shape type use rechecks: {label}",
            rc2 == 0 and recheck["status"] == "verified"
            and recheck["expected_module_type_uses"] == expected_uses
            and recheck["actual_module_type_uses"] == expected_uses,
        )

    # 2d. The second implementation rebuilds the type check and compares it.
    rc, recheck, _ = json_command("gc-check-type", tc_valid)
    validate("recheck", recheck, "type-recheck-valid")
    case(
        "valid type check verifies independently",
        rc == 0 and recheck["status"] == "verified"
        and recheck["expected_status"] == "valid" and recheck["actual_status"] == "valid"
        and recheck["expected_types"] == 2 and recheck["actual_types"] == 2
        and recheck["expected_supertype_edges"] == 1
        and recheck["actual_supertype_edges"] == 1
        and recheck["expected_concrete_refs"] == 0
        and recheck["actual_concrete_refs"] == 0
        and recheck["expected_runtime_type_uses"] == 0
        and recheck["actual_runtime_type_uses"] == 0
        and recheck["expected_module_type_uses"] == 0
        and recheck["actual_module_type_uses"] == 0
        and recheck["expected_issues"] == 0 and recheck["actual_issues"] == []
        and recheck["mismatches"] == [],
    )
    recheck_canonical = [
        "gc-type-recheck-v1",
        "profile_version=gc-restricted-0",
        f"status={recheck['status']}",
        f"module_sha256={recheck['module_sha256']}",
        f"check_sha256={recheck['check_sha256']}",
        f"expected_status={recheck['expected_status']}",
        f"actual_status={recheck['actual_status']}",
        f"expected_types={recheck['expected_types']}",
        f"actual_types={recheck['actual_types']}",
        f"expected_supertype_edges={recheck['expected_supertype_edges']}",
        f"actual_supertype_edges={recheck['actual_supertype_edges']}",
        f"expected_concrete_refs={recheck['expected_concrete_refs']}",
        f"actual_concrete_refs={recheck['actual_concrete_refs']}",
        f"expected_runtime_type_uses={recheck['expected_runtime_type_uses']}",
        f"actual_runtime_type_uses={recheck['actual_runtime_type_uses']}",
        f"expected_module_type_uses={recheck['expected_module_type_uses']}",
        f"actual_module_type_uses={recheck['actual_module_type_uses']}",
        f"expected_issues={recheck['expected_issues']}",
    ]
    recheck_canonical.extend(
        f"issue|{issue['code']}|{issue['type_index']}|{issue['offset']}"
        for issue in recheck["actual_issues"]
    )
    recheck_digest = hashlib.sha256(
        ("\n".join(recheck_canonical) + "\n").encode()
    ).hexdigest()
    case("type recheck digest recomputes", recheck["second_sha256"] == recheck_digest)
    case(
        "type recheck binds the first check digest",
        recheck["check_sha256"] == tc["check_sha256"],
    )

    recheck_final = write_module(
        "tc-recheck-final", b"\0asm\x01\0\0\0" + section(1, bytes.fromhex(
            "02 5F 01 7F 00 50 01 00 5F 01 7F 00"
        )),
    )
    rc, recheck, _ = json_command("gc-check-type", recheck_final)
    validate("recheck", recheck, "type-recheck-final")
    case(
        "invalid type check verifies as invalid",
        rc == 0 and recheck["status"] == "verified"
        and recheck["expected_status"] == "invalid"
        and recheck["actual_status"] == "invalid"
        and recheck["expected_issues"] == 1
        and recheck["actual_issues"][0]["code"] == "final-supertype"
        and recheck["actual_issues"][0]["type_index"] == 1
        and recheck["actual_issues"][0]["offset"] == 15,
    )

    rc, recheck, _ = json_command("gc-check-type", tc_mutual)
    validate("recheck", recheck, "type-recheck-mutual")
    case(
        "mutual references verify with two concrete refs",
        rc == 0 and recheck["status"] == "verified"
        and recheck["actual_concrete_refs"] == 2
        and recheck["actual_issues"] == [],
    )

    recheck_file = work / "type-recheck.json"
    rc, document, out = json_command("gc-check-type", tc_valid, "-o", recheck_file)
    case("type recheck output file matches stdout", json.loads(recheck_file.read_text()) == document)
    rc2, _, out2 = json_command("gc-check-type", tc_valid)
    case("repeated type rechecks are deterministic", rc2 == 0 and out2 == out)

    rc, out, err = run(cli, "gc-check-type", tc_forward, "--json")
    case("type recheck rejects malformed input", rc == 2 and "LF-E001" in err)

    # 2e. A published type-check report can be bound and rechecked.
    tc_report = work / "tc-report.json"
    rc, tc_doc, _ = json_command("gc-type-check", tc_valid, "-o", tc_report)
    rc, bound, bound_out = json_command("gc-check-type", tc_valid, "--type-check", tc_report)
    validate("recheck", bound, "type-bound")
    case(
        "published type check verifies",
        rc == 0 and bound["status"] == "verified"
        and bound["check_sha256"] == tc_doc["check_sha256"]
        and bound["expected_status"] == "valid"
        and bound["mismatches"] == [],
    )

    tc_tampered = json.loads(tc_report.read_text())
    tc_tampered["check_sha256"] = "0" * 64
    tc_tampered_path = work / "tc-report-tampered.json"
    tc_tampered_path.write_text(json.dumps(tc_tampered))
    rc, bound, _ = json_command("gc-check-type", tc_valid, "--type-check", tc_tampered_path)
    case(
        "a tampered report digest is a mismatch",
        rc == 3 and bound["status"] == "mismatch"
        and any(item["field"] == "check_sha256" for item in bound["mismatches"]),
    )

    tc_counted = json.loads(tc_report.read_text())
    tc_counted["type_count"] += 1
    canonical = [
        "gc-type-check-v1",
        f"profile_version={tc_counted['profile_version']}",
        f"status={tc_counted['status']}",
        f"module_sha256={tc_counted['module_sha256']}",
        f"type_count={tc_counted['type_count']}",
        f"supertype_edges={tc_counted['supertype_edges']}",
        f"concrete_refs={tc_counted['concrete_refs']}",
        f"runtime_type_uses={tc_counted['runtime_type_uses']}",
        f"module_type_uses={tc_counted['module_type_uses']}",
        "admission_unchanged=true",
        "receipt_ready=false",
    ]
    canonical.extend(f"check|{value}" for value in tc_counted["checks"])
    canonical.extend(f"not-checked|{value}" for value in tc_counted["not_checked"])
    canonical.extend(
        f"issue|{issue['code']}|{issue['type_index']}|{issue['offset']}|{issue['detail']}"
        for issue in tc_counted["issues"]
    )
    tc_counted["check_sha256"] = hashlib.sha256(
        ("\n".join(canonical) + "\n").encode()
    ).hexdigest()
    tc_counted_path = work / "tc-report-counted.json"
    tc_counted_path.write_text(json.dumps(tc_counted))
    rc, bound, _ = json_command("gc-check-type", tc_valid, "--type-check", tc_counted_path)
    case(
        "a recomputed-digest count mismatch is still rejected",
        rc == 3 and bound["status"] == "mismatch"
        and any(item["field"] == "type_count" for item in bound["mismatches"])
        and not any(item["field"] == "check_sha256" for item in bound["mismatches"]),
    )

    rc, bound, _ = json_command("gc-check-type", tc_mutual, "--type-check", tc_report)
    case(
        "a report from another module is rejected",
        rc == 3 and bound["status"] == "mismatch"
        and any(item["field"] == "module_sha256" for item in bound["mismatches"]),
    )

    tc_unknown = json.loads(tc_report.read_text())
    tc_unknown["schema_version"] = "gc-type-check-v0"
    tc_unknown_path = work / "tc-report-unknown.json"
    tc_unknown_path.write_text(json.dumps(tc_unknown))
    rc, out, err = run(cli, "gc-check-type", tc_valid, "--type-check", tc_unknown_path, "--json")
    case("an unknown report schema is rejected", rc == 2 and "LF-E002" in err)

    tc_bad_json = work / "tc-report-bad.json"
    tc_bad_json.write_text("{\"schema_version\":")
    rc, out, err = run(cli, "gc-check-type", tc_valid, "--type-check", tc_bad_json, "--json")
    case("a malformed report is rejected", rc == 2 and "LF-E001" in err)

    rc, out, err = run(cli, "gc-check-type", "-", "--type-check", "-")
    case("module and report cannot both use stdin", rc == 1 and "standard input" in err)

    rc2, _, out2 = json_command("gc-check-type", tc_valid, "--type-check", tc_report)
    case("repeated published checks are deterministic", rc2 == 0 and out2 == bound_out)

    # 2b. The second implementation rebuilds and verifies the type graph.
    rc, graphcheck, _ = json_command("gc-check-graph", rec_path)
    validate("graphcheck", graphcheck, "graph-check-rec")
    case(
        "rec graph verifies independently",
        rc == 0 and graphcheck["status"] == "verified"
        and graphcheck["expected_types"] == 2 and graphcheck["actual_types"] == 2
        and graphcheck["expected_fields"] == 2 and graphcheck["actual_fields"] == 2
        and graphcheck["mismatches"] == [],
    )
    case(
        "graph check binds both digests and first GC offset",
        graphcheck["graph_sha256"] == graph["graph_sha256"]
        and graphcheck["expected_first_gc_offset"] == graph["first_gc_offset"]
        and graphcheck["actual_first_gc_offset"] == graph["first_gc_offset"],
    )

    rc, graphcheck, _ = json_command("gc-check-graph", core_type_path)
    validate("graphcheck", graphcheck, "graph-check-core")
    case(
        "Core graph verifies with one function type",
        rc == 0 and graphcheck["status"] == "verified"
        and graphcheck["actual_types"] == 1 and graphcheck["actual_fields"] == 0,
    )

    graphcheck_file = work / "graph-check.json"
    rc, document, out = json_command("gc-check-graph", rec_path, "-o", graphcheck_file)
    case("graph check output file matches stdout", json.loads(graphcheck_file.read_text()) == document)
    rc2, document2, out2 = json_command("gc-check-graph", rec_path)
    case("repeated graph checks are deterministic", rc2 == 0 and out2 == out)

    rc, out, err = run(cli, "gc-check-graph", write_module("graphcheck-malformed", b"\0asm\x01\0\0\0\x01"), "--json")
    case("malformed graph check exits two", rc == 2 and "LF-E001" in err)

    rc, graphcheck, _ = json_command(
        "gc-check-graph", rec_path, "--graph", graph_file
    )
    validate("graphcheck", graphcheck, "graph-check-published")
    case(
        "published graph verifies against its module",
        rc == 0 and graphcheck["status"] == "verified"
        and graphcheck["graph_sha256"] == graph_doc["graph_sha256"]
        and graphcheck["expected_types"] == 2
        and graphcheck["mismatches"] == [],
    )

    stale_graph = json.loads(graph_file.read_text())
    stale_graph["graph_sha256"] = "0" * 64
    stale_graph_path = work / "graph-stale.json"
    stale_graph_path.write_text(json.dumps(stale_graph))
    rc, graphcheck, _ = json_command(
        "gc-check-graph", rec_path, "--graph", stale_graph_path
    )
    validate("graphcheck", graphcheck, "graph-check-stale")
    case(
        "stale graph digest is a mismatch",
        rc == 3 and graphcheck["status"] == "mismatch"
        and graphcheck["mismatches"][0]["field"] == "graph_sha256",
    )

    moved_graph = json.loads(graph_file.read_text())
    moved_graph["module_sha256"] = "0" * 64
    moved_graph_path = work / "graph-moved.json"
    moved_graph_path.write_text(json.dumps(moved_graph))
    rc, graphcheck, _ = json_command(
        "gc-check-graph", rec_path, "--graph", moved_graph_path
    )
    case(
        "graph bound to another module is a mismatch",
        rc == 3 and graphcheck["status"] == "mismatch"
        and any(m["field"] == "module_sha256" for m in graphcheck["mismatches"]),
    )

    junk_graph_path = work / "graph-junk.json"
    junk_graph_path.write_text("not json")
    rc, out, err = run(cli, "gc-check-graph", rec_path, "--graph", junk_graph_path)
    case("malformed published graph exits two", rc == 2 and "LF-E001" in err)

    rc, out, err = run(cli, "gc-check-graph", rec_path, "--graph")
    case("--graph without a value is a usage error", rc == 1)

    # 3. The instruction inventory records uses without admitting them.
    rc, inventory, _ = json_command("gc-inventory", core_type_path)
    validate("inventory", inventory, "inventory-core")
    case(
        "Core inventory has no GC instruction",
        rc == 0 and inventory["status"] == "no-gc-instructions"
        and inventory["instruction_count"] == 0,
    )

    inventory_body = bytes([
        0x00,
        0xFB, 0x00, 0x00,
        0xFB, 0x08, 0x00, 0x02,
        0xFB, 0x14, 0x6E,
        0xFB, 0x18, 0x00, 0x00, 0x6E, 0x6B,
        0x0B,
    ])
    inventory_path = write_module("gc-inventory", module_with_body(inventory_body))
    rc, inventory, inventory_out = json_command("gc-inventory", inventory_path)
    validate("inventory", inventory, "inventory-observed")
    case(
        "GC inventory is observed-unsupported",
        rc == 0 and inventory["status"] == "observed-unsupported",
    )
    case("GC inventory counts four instructions", inventory["instruction_count"] == 4)
    case(
        "GC inventory names and offsets",
        [item["name"] for item in inventory["instructions"]]
        == ["struct.new", "array.new_fixed", "ref.test", "br_on_cast"]
        and inventory["instructions"][0]["offset"]
        == inventory_path.read_bytes().index(b"\xfb"),
    )
    case(
        "GC inventory records immediate kinds",
        [imm["kind"] for imm in inventory["instructions"][1]["immediates"]]
        == ["typeidx", "u32"]
        and inventory["instructions"][2]["immediates"][0]["value"] == "any"
        and [imm["kind"] for imm in inventory["instructions"][3]["immediates"]]
        == ["castflags", "labelidx", "heaptype", "heaptype"]
        and [imm["value"] for imm in inventory["instructions"][3]["immediates"]]
        == ["0", "0", "any", "struct"],
    )

    canonical = [
        "gc-instruction-inventory-v1",
        "profile_version=gc-restricted-0",
        f"status={inventory['status']}",
        f"module_sha256={inventory['module_sha256']}",
        f"body_count={inventory['body_count']}",
    ]
    for item in inventory["instructions"]:
        canonical.append(
            f"instruction|{item['body_index']}|{item['offset']}|"
            f"{item['subopcode']}|{item['name']}"
        )
        for imm in item["immediates"]:
            canonical.append(
                f"imm|{imm['kind']}|{imm['value']}|{imm['offset']}"
            )
        canonical.append("end-instruction")
    digest = hashlib.sha256(("\n".join(canonical) + "\n").encode()).hexdigest()
    case("inventory digest recomputes", inventory["inventory_sha256"] == digest)

    inventory_file = work / "inventory.json"
    rc, document, out = json_command("gc-inventory", inventory_path, "-o", inventory_file)
    inventory_doc = document
    case("inventory output file matches stdout", json.loads(inventory_file.read_text()) == document)
    rc2, _, out2 = json_command("gc-inventory", inventory_path)
    case("repeated inventory runs are deterministic", rc2 == 0 and out2 == out)

    unknown_path = write_module("inventory-unknown", module_with_body(bytes([0x00, 0xFB, 0x7F, 0x0B])))
    rc, out, err = run(cli, "gc-inventory", unknown_path, "--json")
    case("unknown GC subopcode stops the inventory", rc == 2 and "LF-E002" in err)

    # struct.get encodes typeidx then fieldidx; both must be retained.
    struct_get_path = write_module(
        "inventory-struct-get",
        module_with_body(bytes([0x00, 0xFB, 0x02, 0x00, 0x01, 0x0B])),
    )
    rc, inventory, _ = json_command("gc-inventory", struct_get_path)
    validate("inventory", inventory, "inventory-struct-get")
    case(
        "struct.get records typeidx and fieldidx",
        rc == 0
        and inventory["instruction_count"] == 1
        and inventory["instructions"][0]["name"] == "struct.get"
        and [(imm["kind"], imm["value"]) for imm in inventory["instructions"][0]["immediates"]]
        == [("typeidx", "0"), ("fieldidx", "1")],
    )

    # A GC block type is a two-byte value type (0x63 + heap type); reading it as
    # one byte would misalign the rest of the body and report a false error.
    block_type_path = write_module(
        "inventory-gc-blocktype",
        module_with_body(bytes([
            0x00,
            0x04, 0x63, 0x6E,
            0xD0, 0x6E,
            0x05,
            0xD0, 0x70,
            0x0B, 0x0B,
        ])),
    )
    rc, inventory, err = json_command("gc-inventory", block_type_path)
    validate("inventory", inventory, "inventory-gc-blocktype")
    case(
        "GC block type is scanned without a false error",
        rc == 0 and inventory["status"] == "no-gc-instructions"
        and inventory["instruction_count"] == 0,
    )

    # 3b. A checked-in real MoonBit wasm-gc module is analysed without error.
    # The binary is fixed (examples/moonbit_gc/probe.wasm); its counts were
    # measured on the MoonBit toolchain that produced it, and run.sh rebuilds
    # the same source for a live cross-check.
    real_path = ROOT / "examples/moonbit_gc/probe.wasm"
    real_bytes = real_path.read_bytes()
    module_sha = hashlib.sha256(real_bytes).hexdigest()

    rc, admission, _ = json_command("gc-admit", real_path)
    validate("admission", admission, "real-probe")
    case(
        "real wasm-gc module is rejected as GC array type",
        rc == 3 and admission["status"] == "rejected"
        and admission["code"] == "LF-E002"
        and admission["feature"] == "GC (array type)"
        and admission["offset"] == 11,
    )
    case("real wasm-gc module digest is recorded", admission["module_sha256"] == module_sha)

    rc, graph, _ = json_command("gc-type-graph", real_path)
    validate("graph", graph, "real-probe")
    case(
        "real wasm-gc type graph parses 22 types",
        rc == 0 and graph["status"] == "parsed-unsupported"
        and len(graph["types"]) == 22 and graph["first_gc_offset"] == 11,
    )

    rc, typecheck, _ = json_command("gc-type-check", real_path)
    validate("typecheck", typecheck, "real-probe")
    case(
        "real wasm-gc types pass reference integrity",
        rc == 0 and typecheck["status"] == "valid"
        and typecheck["type_count"] == 22 and typecheck["supertype_edges"] == 0
        and typecheck["concrete_refs"] == 13 and typecheck["runtime_type_uses"] == 43
        and typecheck["module_type_uses"] == 28
        and typecheck["issues"] == []
        and typecheck["check_sha256"]
        == "4b7c1aa517293d57b1036193b63fde159889f070f2a030d422ebfaa4a818e13c",
    )

    rc, recheck, _ = json_command("gc-check-type", real_path)
    validate("recheck", recheck, "real-probe")
    case(
        "real wasm-gc type check verifies independently",
        rc == 0 and recheck["status"] == "verified"
        and recheck["expected_status"] == "valid"
        and recheck["actual_types"] == 22
        and recheck["actual_supertype_edges"] == 0
        and recheck["actual_concrete_refs"] == 13
        and recheck["actual_runtime_type_uses"] == 43
        and recheck["actual_module_type_uses"] == 28
        and recheck["actual_issues"] == []
        and recheck["check_sha256"] == typecheck["check_sha256"]
        and recheck["second_sha256"]
        == "a3f26727e01309d7c1c2715eb3b01ff8578193762c203d217418f14d7cda7d75",
    )

    rc, inventory, _ = json_command("gc-inventory", real_path)
    validate("inventory", inventory, "real-probe")
    case(
        "real wasm-gc inventory scans 17 bodies and 36 instructions",
        rc == 0 and inventory["status"] == "observed-unsupported"
        and inventory["body_count"] == 17 and inventory["instruction_count"] == 36,
    )
    case(
        "real wasm-gc inventory includes struct.get with two immediates",
        any(
            item["name"] == "struct.get"
            and [imm["kind"] for imm in item["immediates"]] == ["typeidx", "fieldidx"]
            for item in inventory["instructions"]
        ),
    )

    # 3c. The metering plan binds observed instructions to the cost model.
    rc, plan, _ = json_command("gc-metering-plan", core_type_path)
    validate("metering", plan, "metering-core")
    case(
        "Core module has an empty metering plan",
        rc == 0 and plan["status"] == "no-gc-instructions"
        and plan["instruction_count"] == 0
        and plan["static_precharge_total"] == 0
        and plan["static_complete"] is True
        and plan["receipt_ready"] is False,
    )

    meter_body = bytes([
        0x00,
        0xFB, 0x02, 0x00, 0x00,
        0xFB, 0x08, 0x00, 0x03,
        0xFB, 0x06, 0x00,
        0x0B,
    ])
    meter_path = write_module("gc-metering", module_with_body(meter_body))
    rc, plan, _ = json_command("gc-metering-plan", meter_path)
    validate("metering", plan, "metering-observed")
    case(
        "metering plan separates static, immediate and runtime sites",
        rc == 0 and plan["status"] == "planned-incomplete"
        and plan["static_sites"] == 1 and plan["immediate_sites"] == 1
        and plan["dynamic_sites"] == 1
        and plan["static_precharge_total"] == 7
        and plan["static_complete"] is False,
    )
    sites_by_name = {site["name"]: site for site in plan["sites"]}
    case(
        "metering plan marks the immediate count and runtime operand",
        sites_by_name["array.new_fixed"]["checkpoint"] == "precharge"
        and sites_by_name["array.new_fixed"]["units"] == 3
        and sites_by_name["array.new_fixed"]["static_cost"] == 6
        and sites_by_name["array.new"]["checkpoint"] == "runtime-charge"
        and sites_by_name["array.new"]["static_cost"] is None
        and sites_by_name["array.new"]["runtime_operand"] == "length",
    )

    rc, plan, _ = json_command("gc-metering-plan", real_path)
    validate("metering", plan, "metering-real")
    case(
        "real wasm-gc metering plan is incomplete and not receipt-ready",
        rc == 0 and plan["status"] == "planned-incomplete"
        and plan["instruction_count"] == 36
        and plan["static_sites"] == 31 and plan["immediate_sites"] == 1
        and plan["dynamic_sites"] == 4
        and plan["static_precharge_total"] == 41
        and plan["receipt_ready"] is False,
    )

    canonical = [
        "gc-metering-plan-v1",
        "profile_version=gc-restricted-0",
        "cost_model=gc-cost-v0",
        f"cost_model_sha256={plan['cost_model_sha256']}",
        f"module_sha256={plan['module_sha256']}",
        f"status={plan['status']}",
        f"body_count={plan['body_count']}",
        f"instruction_count={plan['instruction_count']}",
        f"static_sites={plan['static_sites']}",
        f"immediate_sites={plan['immediate_sites']}",
        f"dynamic_sites={plan['dynamic_sites']}",
        f"static_precharge_total={plan['static_precharge_total']}",
        f"static_complete={'true' if plan['static_complete'] else 'false'}",
        "receipt_ready=false",
    ]
    for site in plan["sites"]:
        units = "-" if site["units"] is None else str(site["units"])
        cost = "-" if site["static_cost"] is None else str(site["static_cost"])
        operand = "-" if site["runtime_operand"] is None else site["runtime_operand"]
        ready = "true" if site["receipt_ready"] else "false"
        canonical.append(
            f"site|{site['body_index']}|{site['offset']}|{site['subopcode']}|"
            f"{site['name']}|{site['source']}|{site['checkpoint']}|"
            f"{site['base']}|{site['per_unit']}|{site['unit']}|{units}|{cost}|"
            f"{operand}|{ready}"
        )
    digest = hashlib.sha256(("\n".join(canonical) + "\n").encode()).hexdigest()
    case("metering plan digest recomputes", plan["plan_sha256"] == digest)

    plan_file = work / "metering.json"
    rc, document, out = json_command("gc-metering-plan", real_path, "-o", plan_file)
    case("metering plan output file matches stdout", json.loads(plan_file.read_text()) == document)
    rc2, document2, out2 = json_command("gc-metering-plan", real_path)
    case("repeated metering plan runs are deterministic", rc2 == 0 and out2 == out)

    # 3d. The second implementation rebuilds and verifies the plan.
    rc, check, _ = json_command("gc-check-plan", real_path)
    validate("check", check, "plan-check-real")
    case(
        "real wasm-gc plan verifies independently",
        rc == 0 and check["status"] == "verified"
        and check["expected_sites"] == 36 and check["actual_sites"] == 36
        and len(check["mismatches"]) == 0,
    )
    case(
        "plan check binds the first and second digests",
        check["plan_sha256"] == plan["plan_sha256"]
        and check["second_sha256"]
        == "59c7983d912b17e2bec6dda2f1d6b97d238157c07875178701cb729425f28ee4",
    )

    rc, check, _ = json_command("gc-check-plan", core_type_path)
    validate("check", check, "plan-check-core")
    case(
        "Core plan verifies with zero sites",
        rc == 0 and check["status"] == "verified"
        and check["expected_sites"] == 0 and check["actual_sites"] == 0,
    )

    check_file = work / "plan-check.json"
    rc, document, out = json_command("gc-check-plan", real_path, "-o", check_file)
    case("plan check output file matches stdout", json.loads(check_file.read_text()) == document)
    rc2, document2, out2 = json_command("gc-check-plan", real_path)
    case("repeated plan checks are deterministic", rc2 == 0 and out2 == out)

    rc, out, err = run(cli, "gc-check-plan", write_module("check-malformed", b"\0asm\x01\0\0\0\x01"), "--json")
    case("malformed plan check exits two", rc == 2 and "LF-E001" in err)

    # 3d-2. A published plan is rebound to its module before comparison.
    rc, check, _ = json_command("gc-check-plan", real_path, "--plan", plan_file)
    validate("check", check, "plan-check-published")
    case(
        "published plan verifies against its module",
        rc == 0 and check["status"] == "verified"
        and check["plan_sha256"] == plan["plan_sha256"]
        and check["expected_sites"] == 36 and check["actual_sites"] == 36
        and len(check["mismatches"]) == 0,
    )

    stale = json.loads(plan_file.read_text())
    stale["plan_sha256"] = "0" * 64
    stale_path = work / "metering-stale.json"
    stale_path.write_text(json.dumps(stale))
    rc, check, _ = json_command("gc-check-plan", real_path, "--plan", stale_path)
    validate("check", check, "plan-check-stale")
    case(
        "stale plan digest is a mismatch",
        rc == 3 and check["status"] == "mismatch"
        and check["mismatches"][0]["field"] == "plan_sha256"
        and check["plan_sha256"] == plan["plan_sha256"],
    )

    moved = json.loads(plan_file.read_text())
    moved["module_sha256"] = "0" * 64
    moved_path = work / "metering-moved.json"
    moved_path.write_text(json.dumps(moved))
    rc, check, _ = json_command("gc-check-plan", real_path, "--plan", moved_path)
    case(
        "plan bound to another module is a mismatch",
        rc == 3 and check["status"] == "mismatch"
        and any(m["field"] == "module_sha256" for m in check["mismatches"]),
    )

    junk_path = work / "metering-junk.json"
    junk_path.write_text("not json")
    rc, out, err = run(cli, "gc-check-plan", real_path, "--plan", junk_path)
    case("malformed published plan exits two", rc == 2 and "LF-E001" in err)

    rc, out, err = run(cli, "gc-check-plan", real_path, "--plan")
    case("--plan without a value is a usage error", rc == 1)

    # 3e. The second implementation rebuilds and verifies the instruction list.
    rc, invcheck, _ = json_command("gc-check-inventory", real_path)
    validate("invcheck", invcheck, "inventory-check-real")
    case(
        "real wasm-gc inventory verifies independently",
        rc == 0 and invcheck["status"] == "verified"
        and invcheck["expected_instructions"] == 36
        and invcheck["actual_instructions"] == 36
        and invcheck["expected_immediates"] == 41
        and invcheck["actual_immediates"] == 41
        and len(invcheck["mismatches"]) == 0,
    )
    case(
        "inventory check binds both digests",
        invcheck["second_sha256"]
        == "6ee6c010e54fe6f0b28c2189bdc4c1b00b067b9136ce0d2e2980c49c8536fe11"
        and invcheck["inventory_sha256"]
        == "11d6526b47e6f226c639629a6683f202fb357e43dd9fbbb5e64fde9c6e69d0f1",
    )

    rc, invcheck, _ = json_command("gc-check-inventory", core_type_path)
    validate("invcheck", invcheck, "inventory-check-core")
    case(
        "Core inventory verifies with zero instructions",
        rc == 0 and invcheck["status"] == "verified"
        and invcheck["expected_instructions"] == 0
        and invcheck["actual_instructions"] == 0,
    )

    invcheck_file = work / "inventory-check.json"
    rc, document, out = json_command("gc-check-inventory", real_path, "-o", invcheck_file)
    case("inventory check output file matches stdout", json.loads(invcheck_file.read_text()) == document)
    rc2, document2, out2 = json_command("gc-check-inventory", real_path)
    case("repeated inventory checks are deterministic", rc2 == 0 and out2 == out)

    rc, out, err = run(cli, "gc-check-inventory", write_module("invcheck-malformed", b"\0asm\x01\0\0\0\x01"), "--json")
    case("malformed inventory check exits two", rc == 2 and "LF-E001" in err)

    rc, invcheck, _ = json_command(
        "gc-check-inventory", inventory_path, "--inventory", inventory_file
    )
    validate("invcheck", invcheck, "inventory-check-published")
    case(
        "published inventory verifies against its module",
        rc == 0 and invcheck["status"] == "verified"
        and invcheck["inventory_sha256"] == inventory_doc["inventory_sha256"]
        and invcheck["expected_instructions"] == 4
        and len(invcheck["mismatches"]) == 0,
    )

    stale_inv = json.loads(inventory_file.read_text())
    stale_inv["inventory_sha256"] = "0" * 64
    stale_inv_path = work / "inventory-stale.json"
    stale_inv_path.write_text(json.dumps(stale_inv))
    rc, invcheck, _ = json_command(
        "gc-check-inventory", inventory_path, "--inventory", stale_inv_path
    )
    validate("invcheck", invcheck, "inventory-check-stale")
    case(
        "stale inventory digest is a mismatch",
        rc == 3 and invcheck["status"] == "mismatch"
        and invcheck["mismatches"][0]["field"] == "inventory_sha256",
    )

    moved_inv = json.loads(inventory_file.read_text())
    moved_inv["module_sha256"] = "0" * 64
    moved_inv_path = work / "inventory-moved.json"
    moved_inv_path.write_text(json.dumps(moved_inv))
    rc, invcheck, _ = json_command(
        "gc-check-inventory", inventory_path, "--inventory", moved_inv_path
    )
    case(
        "inventory bound to another module is a mismatch",
        rc == 3 and invcheck["status"] == "mismatch"
        and any(
            m["field"] == "module_sha256" for m in invcheck["mismatches"]
        ),
    )

    junk_inv_path = work / "inventory-junk.json"
    junk_inv_path.write_text("not json")
    rc, out, err = run(
        cli, "gc-check-inventory", inventory_path, "--inventory", junk_inv_path
    )
    case("malformed published inventory exits two", rc == 2 and "LF-E001" in err)

    rc, out, err = run(cli, "gc-check-inventory", inventory_path, "--inventory")
    case("--inventory without a value is a usage error", rc == 1)

    rc, graphcheck, _ = json_command("gc-check-graph", real_path)
    validate("graphcheck", graphcheck, "graph-check-real")
    case(
        "real wasm-gc graph verifies independently",
        rc == 0 and graphcheck["status"] == "verified"
        and graphcheck["expected_types"] == 22 and graphcheck["actual_types"] == 22
        and graphcheck["expected_fields"] == 8 and graphcheck["actual_fields"] == 8
        and graphcheck["actual_first_gc_offset"] == 11,
    )
    case(
        "real graph check binds the second digest",
        graphcheck["second_sha256"]
        == "6e0c022bf3311756f130efd112b43d015ab307089919712d3eddd556a9eb8de9",
    )

    # 4. A Core module is not-GC.
    core_path = write_module("core", b"\0asm\x01\0\0\0")
    rc, admission, _ = json_command("gc-admit", core_path)
    validate("admission", admission, "core")
    case("Core module is not-gc", rc == 0 and admission["status"] == "not-gc")
    case("not-gc clears code and feature", admission["code"] is None and admission["feature"] is None)
    case("module digest recomputes", admission["module_sha256"] == hashlib.sha256(core_path.read_bytes()).hexdigest())
    case("admission binds the profile", admission["profile_sha256"] == profile["profile_sha256"])

    # 5. GC instructions are rejected by name at the absolute prefix offset.
    instruction_path = write_module("struct-new", module_with_body(gc_body(0x00)))
    rc, admission, _ = json_command("gc-admit", instruction_path)
    validate("admission", admission, "struct-new")
    offset = instruction_path.read_bytes().index(b"\xfb")
    case("GC instruction is rejected", rc == 3 and admission["status"] == "rejected")
    case("struct.new is named", admission["feature"] == "GC struct.new")
    case("instruction offset is absolute", admission["offset"] == offset)
    case("rejection uses LF-E002", admission["code"] == "LF-E002")

    array_path = write_module("array-new", module_with_body(gc_body(0x06)))
    rc, admission, _ = json_command("gc-admit", array_path)
    case("array.new is named", rc == 3 and admission["feature"] == "GC array.new")

    i31_path = write_module("ref-i31", module_with_body(gc_body(0x1C)))
    rc, admission, _ = json_command("gc-admit", i31_path)
    case("ref.i31 is named", rc == 3 and admission["feature"] == "GC ref.i31")

    unknown_path = write_module("unknown", module_with_body(gc_body(0x7F)))
    rc, admission, _ = json_command("gc-admit", unknown_path)
    case(
        "unknown GC subopcode is rejected",
        rc == 3 and admission["feature"] == "GC unknown opcode 0xfb 127",
    )

    # 6. GC type forms are unsupported, not malformed.
    for label, entry, feature in (
        ("rec", bytes([0x4E]), "GC (rec group)"),
        ("struct-type", bytes([0x5F]), "GC (struct type)"),
        ("array-type", bytes([0x5E]), "GC (array type)"),
        ("sub-type", bytes([0x50]), "GC (sub type)"),
        ("final-sub-type", bytes([0x4F]), "GC (final sub type)"),
        ("ref-null-type", bytes([0x60, 0x01, 0x63, 0x00]), "GC (ref null type)"),
    ):
        path = write_module(label, type_only(entry))
        rc, admission, _ = json_command("gc-admit", path)
        validate("admission", admission, label)
        case(
            f"{label} type form is rejected",
            rc == 3 and admission["status"] == "rejected" and admission["feature"] == feature,
        )
        tag = entry[0] if entry[0] != 0x60 else 0x63
        case(
            f"{label} offset is absolute",
            admission["offset"] == path.read_bytes().index(bytes([tag]), 8),
        )

    # 7. GC heap types are rejected at every decoded site.
    ref_null_path = write_module("ref-null-any", module_with_body(bytes([0x00, 0xD0, 0x6E, 0x0B])))
    rc, admission, _ = json_command("gc-admit", ref_null_path)
    validate("admission", admission, "ref-null-any")
    case(
        "ref.null any is rejected",
        rc == 3 and admission["feature"] == "GC (any heap type)",
    )
    case(
        "ref.null heap type offset is absolute",
        admission["offset"] == ref_null_path.read_bytes().index(b"\xd0\x6e") + 1,
    )

    core_ref_path = write_module("ref-null-func", module_with_body(bytes([0x00, 0xD0, 0x70, 0x0B])))
    rc, admission, _ = json_command("gc-admit", core_ref_path)
    case("ref.null func stays not-gc", rc == 0 and admission["status"] == "not-gc")

    global_path = write_module(
        "global-ref-null-any",
        b"\0asm\x01\0\0\0" + section(6, vec([bytes([0x70, 0x00, 0xD0, 0x6E, 0x0B])])),
    )
    rc, admission, _ = json_command("gc-admit", global_path)
    case(
        "global ref.null any is rejected",
        rc == 3 and admission["feature"] == "GC (any heap type)",
    )

    table_path = write_module(
        "table-anyref",
        b"\0asm\x01\0\0\0" + section(4, vec([bytes([0x6E, 0x00, 0x01])])),
    )
    rc, admission, _ = json_command("gc-admit", table_path)
    validate("admission", admission, "table-anyref")
    case(
        "anyref table is rejected",
        rc == 3 and admission["feature"] == "GC (any heap type)",
    )
    case(
        "table element type offset is absolute",
        admission["offset"] == table_path.read_bytes().index(b"\x6e", 8),
    )

    element_path = write_module(
        "element-ref-null-any",
        b"\0asm\x01\0\0\0"
        + section(4, vec([bytes([0x70, 0x00, 0x01])]))
        + section(9, vec([bytes([0x04, 0x41, 0x00, 0x0B, 0x01, 0xD0, 0x6E, 0x0B])])),
    )
    rc, admission, _ = json_command("gc-admit", element_path)
    case(
        "element expression ref.null any is rejected",
        rc == 3 and admission["feature"] == "GC (any heap type)",
    )

    element_type_path = write_module(
        "element-anyref",
        b"\0asm\x01\0\0\0" + section(9, vec([bytes([0x05, 0x6E, 0x00])])),
    )
    rc, admission, _ = json_command("gc-admit", element_type_path)
    case(
        "element anyref type is rejected",
        rc == 3 and admission["feature"] == "GC (any heap type)",
    )

    core_element_path = write_module(
        "core-element",
        b"\0asm\x01\0\0\0"
        + section(4, vec([bytes([0x70, 0x00, 0x01])]))
        + section(9, vec([bytes([0x04, 0x41, 0x00, 0x0B, 0x01, 0xD0, 0x70, 0x0B])])),
    )
    rc, admission, _ = json_command("gc-admit", core_element_path)
    case(
        "Core funcref table and element stay not-gc",
        rc == 0 and admission["status"] == "not-gc",
    )

    # 8. Non-GC unsupported features remain rejected, with their own feature.
    simd_path = write_module("simd", module_with_body(bytes([0x00, 0xFD, 0x0C, 0x0B])))
    rc, admission, _ = json_command("gc-admit", simd_path)
    validate("admission", admission, "simd")
    case(
        "SIMD is rejected before a GC verdict",
        rc == 3 and admission["feature"] == "SIMD" and "non-GC feature" in admission["reason"],
    )

    # 9. Standard input is equivalent to a file input.
    proc = subprocess.run(
        [str(cli), "gc-admit", "-", "--json"],
        input=core_path.read_bytes(),
        capture_output=True,
        check=False,
    )
    case(
        "standard input is accepted",
        proc.returncode == 0
        and json.loads(proc.stdout)["status"] == "not-gc",
    )

    # 10. Malformed bytes stay LF-E001.
    bad_path = write_module("malformed", b"\0asm\x01\0\0\0\x01")
    rc, admission, _ = json_command("gc-admit", bad_path)
    validate("admission", admission, "malformed")
    case("malformed module exits two", rc == 2 and admission["status"] == "malformed")
    case("malformed module uses LF-E001", admission["code"] == "LF-E001")

    print(f"gc-profile: {CASES}/{CASES} cases passed")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
