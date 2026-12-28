#!/usr/bin/env python3
"""C4 component receipt contract test.

Builds two instrumented Core modules, a C0 contract description and a Component
Model artifact containing those Core modules, then runs
`liwenfuel component-receipt` and `check-component-receipt`. Checks the
complete receipt, canonical digest recomputation, and rejection when any bound
part is replaced or rewritten.

Usage: python3 script/component_receipt_test.py [--cli PATH]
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
except ImportError:  # schema validation is skipped, execution checks still run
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


def name(s):
    raw = s.encode()
    return uleb(len(raw)) + raw


def module(func_types, exports, bodies, imports=()):
    types = section(
        1,
        vec(
            [
                bytes([0x60, len(params), *params, len(results), *results])
                for params, results in func_types
            ]
        ),
    )
    imp = b""
    if imports:
        imp = section(
            2,
            vec(
                [
                    name(mod) + name(field) + bytes([0x00]) + uleb(type_index)
                    for mod, field, type_index in imports
                ]
            ),
        )
    funcs = section(3, vec([bytes([0x00]) for _ in bodies]))
    exps = section(
        7,
        vec([name(n) + bytes([0x00]) + uleb(index) for n, index in exports]),
    )
    code = section(10, vec([uleb(len(b)) + b for b in bodies]))
    return b"\0asm\x01\0\0\0" + types + imp + funcs + exps + code


def outer_with_calls(calls):
    # One function import env.call_b at index 0; run at index 1 calls it.
    body = bytes([0x00] + [0x10, 0x00] * calls + [0x0B])
    return module(
        [([], [])],
        [("run", 1)],
        [body],
        imports=[("env", "call_b", 0)],
    )


def inner_ok():
    # run() -> i32 { 1 + 2 }
    return module(
        [([], [0x7F])],
        [("run", 0)],
        [bytes([0x00, 0x41, 0x01, 0x41, 0x02, 0x6A, 0x0B])],
    )


def plain_module():
    return module(
        [([], [0x7F])],
        [("run", 0)],
        [bytes([0x00, 0x41, 0x01, 0x41, 0x02, 0x6A, 0x0B])],
    )


def const_module(value):
    # run() -> i32 { value }
    return module(
        [([], [0x7F])],
        [("run", 0)],
        [bytes([0x00, 0x41, value, 0x0B])],
    )


def run(cli, *argv):
    proc = subprocess.run(
        [str(cli), *map(str, argv)], capture_output=True, text=True, check=False
    )
    return proc.returncode, proc.stdout, proc.stderr


def contract_json(version="0.1.0", export="run"):
    return json.dumps(
        {
            "schema_version": "contract-description-v1",
            "canonicalization": "wit-canonical-v1",
            "package": {"namespace": "test", "name": "component", "version": version},
            "types": [],
            "dependencies": [],
            "worlds": [
                {
                    "name": "w",
                    "imports": [],
                    "exports": [{"name": export, "signature": "func()"}],
                }
            ],
        },
        indent=2,
    )


CORE_FIELDS = [
    "name",
    "export",
    "original_sha256",
    "metered_sha256",
    "erased_sha256",
    "verification_level",
    "certificate_sha256",
    "cost_model_id",
    "rule_id",
    "rule_sha256",
    "ruleset_sha256",
    "support_profile",
    "support_profile_sha256",
    "lfs_abi_version",
    "lfs_abi_sha256",
    "start_fuel",
    "max_segment_cost",
    "max_overrun_fuel",
]


def canonical_body(doc):
    """Rebuild the receipt's canonical encoding from its fields.

    This mirrors the documented field order; it does not rely on the file's
    whitespace, key order or the receipt's own digest.
    """

    def q(value):
        return json.dumps(value, ensure_ascii=False)

    def core(core):
        lines = []
        for key in CORE_FIELDS:
            lines.append(f'    "{key}": {q(core[key])}')
        return ",\n".join(lines) + "\n"

    checks = ",\n".join(
        '    { "id": %s, "status": %s, "detail": %s }'
        % (q(c["id"]), q(c["status"]), q(c["detail"]))
        for c in doc["checks"]
    )
    return (
        "{\n"
        f'  "schema_version": "component-receipt-v1",\n'
        f'  "result": {q(doc["result"])},\n'
        f'  "contract_sha256": {q(doc["contract_sha256"])},\n'
        f'  "canonical_abi_version": {q(doc["canonical_abi_version"])},\n'
        '  "component": {\n'
        f'    "sha256": {q(doc["component"]["sha256"])},\n'
        f'    "size_bytes": {doc["component"]["size_bytes"]}\n'
        "  },\n"
        '  "outer": {\n' + core(doc["outer"]) + "  },\n"
        '  "inner": {\n' + core(doc["inner"]) + "  },\n"
        '  "wiring": {\n'
        f'    "import_module": {q(doc["wiring"]["import_module"])},\n'
        f'    "import_field": {q(doc["wiring"]["import_field"])}\n'
        "  },\n"
        '  "checks": [\n' + checks + "\n  ]\n}"
    )


def reseal(doc):
    doc["receipt_sha256"] = hashlib.sha256(
        canonical_body(doc).encode("utf-8")
    ).hexdigest()
    return doc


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

    validators = {}
    if jsonschema is not None:
        for key, file in [
            ("receipt", "component-receipt.schema.json"),
            ("check", "component-receipt-check.schema.json"),
            ("error", "component-receipt-error.schema.json"),
        ]:
            schema = json.loads((ROOT / "contracts/schemas" / file).read_text())
            validators[key] = jsonschema.Draft202012Validator(schema)

    work = Path(tempfile.mkdtemp(prefix="lf_component_receipt_"))

    def case(label, condition):
        global CASES
        if not condition:
            raise AssertionError(label)
        CASES += 1

    def validate(kind, document, label):
        validator = validators.get(kind)
        if validator is None:
            return
        errors = sorted(validator.iter_errors(document), key=lambda e: list(e.path))
        if errors:
            detail = "; ".join(f"{list(e.path)}: {e.message}" for e in errors[:4])
            raise AssertionError(f"{label} violates its schema: {detail}")

    def instrument(source, target):
        rc, out, err = run(cli, "instrument", source, "-o", target)
        if rc != 0:
            raise AssertionError(f"instrument failed for {source}: {err.strip()[:160]}")

    def write_raw(label, payload):
        path = work / f"{label}.wasm"
        path.write_bytes(payload)
        metered = work / f"{label}.m.wasm"
        instrument(path, metered)
        return path, metered

    outer_raw, outer = write_raw("outer", outer_with_calls(1))
    inner_raw, inner = write_raw("inner", inner_ok())
    plain_raw, plain = write_raw("plain", plain_module())
    other_inner_raw, other_inner = write_raw("other-inner", const_module(5))
    contract = work / "contract.json"
    contract.write_text(contract_json() + "\n")
    def write_component(label, *modules):
        path = work / f"{label}.bin"
        payload = b"\0asm\x0d\0\x01\0" + b"".join(
            section(1, m.read_bytes()) for m in modules
        )
        path.write_bytes(payload)
        return path

    component = write_component("component", outer, inner)
    plain_component = write_component("plain-component", plain, inner)
    unmetered_component = write_component("unmetered-component", outer_raw, inner)

    def job(
        label,
        outer_module=None,
        inner_module=None,
        outer_export="run",
        inner_export="run",
        import_module="env",
        import_field="call_b",
        original=True,
        outer_original=None,
        inner_original=None,
        abi_version="canonical-abi-v1",
        component_path=None,
        contract_path=None,
        schema="component-receipt-job-v1",
    ):
        document = {
            "schema_version": schema,
            "component": (component_path or component).name,
            "contract": (contract_path or contract).name,
            "canonical_abi_version": abi_version,
            "outer": {
                "name": "a",
                "module": (outer_module or outer).name,
                "export": outer_export,
            },
            "inner": {
                "name": "b",
                "module": (inner_module or inner).name,
                "export": inner_export,
            },
            "wiring": {
                "import_module": import_module,
                "import_field": import_field,
            },
        }
        if original:
            document["outer"]["original"] = (outer_original or outer_raw).name
            document["inner"]["original"] = (inner_original or inner_raw).name
        path = work / f"{label}.json"
        path.write_text(json.dumps(document, indent=2) + "\n")
        return path

    def generate(path, *extra):
        rc, out, err = run(cli, "component-receipt", path, "--json", *extra)
        try:
            document = json.loads(out)
        except json.JSONDecodeError:
            raise AssertionError(
                f"component-receipt did not emit JSON for {path.name}: "
                f"rc={rc} stdout={out[:200]!r} stderr={err[:200]!r}"
            )
        return rc, document, out

    def check(receipt_path, job_path):
        rc, out, err = run(
            cli, "check-component-receipt", receipt_path, job_path, "--json"
        )
        try:
            document = json.loads(out)
        except json.JSONDecodeError:
            raise AssertionError(
                f"check-component-receipt did not emit JSON: "
                f"rc={rc} stdout={out[:200]!r} stderr={err[:200]!r}"
            )
        return rc, document, out

    def status(document, check_id):
        for item in document["checks"]:
            if item["id"] == check_id:
                return item["status"]
        return "missing"

    def mismatch_fields(document):
        return [item["field"] for item in document["mismatches"]]

    # 1. Complete receipt.
    complete_job = job("complete")
    rc, doc, raw = generate(complete_job)
    complete_doc = doc
    validate("receipt", doc, "complete")
    case("complete exit", rc == 0)
    case(
        "complete result",
        doc["result"] == "complete"
        and all(item["status"] == "pass" for item in doc["checks"]),
    )
    case(
        "complete outer",
        doc["outer"]["original_sha256"] == hashlib.sha256(outer_raw.read_bytes()).hexdigest()
        and doc["outer"]["metered_sha256"] == hashlib.sha256(outer.read_bytes()).hexdigest()
        and doc["outer"]["verification_level"] == "original-bound"
        and len(doc["outer"]["certificate_sha256"]) == 64,
    )
    case(
        "complete inner",
        doc["inner"]["original_sha256"] == hashlib.sha256(inner_raw.read_bytes()).hexdigest()
        and doc["inner"]["verification_level"] == "original-bound",
    )
    case(
        "complete component",
        doc["component"]["sha256"] == hashlib.sha256(component.read_bytes()).hexdigest()
        and doc["component"]["size_bytes"] == component.stat().st_size,
    )
    case(
        "complete wiring",
        doc["wiring"] == {"import_module": "env", "import_field": "call_b"},
    )
    case(
        "receipt digest",
        doc["receipt_sha256"] == hashlib.sha256(canonical_body(doc).encode()).hexdigest(),
    )

    # 2. Check the receipt.
    receipt_path = work / "complete.receipt.json"
    receipt_path.write_text(raw)
    rc, check_doc, _ = check(receipt_path, complete_job)
    validate("check", check_doc, "checked receipt")
    case("check exit", rc == 0)
    case(
        "check verified",
        check_doc["result"] == "verified"
        and check_doc["digest_status"] == "pass"
        and check_doc["binding_status"] == "pass"
        and check_doc["mismatches"] == [],
    )

    # 3. Canonical encoding ignores JSON formatting and key order.
    reformatted = work / "reformatted.receipt.json"
    reformatted.write_text(json.dumps(doc, sort_keys=True, separators=(",", ":")))
    rc, check_doc, _ = check(reformatted, complete_job)
    case(
        "format independent",
        rc == 0 and check_doc["result"] == "verified",
    )

    # 4. Replace the component artifact.
    other_component = work / "other-component.bin"
    other_component.write_bytes(component.read_bytes() + b"x")
    tampered_job = job("tampered-component", component_path=other_component)
    rc, check_doc, _ = check(receipt_path, tampered_job)
    case(
        "component replacement rejected",
        rc == 3
        and check_doc["binding_status"] == "fail"
        and "component.sha256" in mismatch_fields(check_doc),
    )

    # 5. Replace the inner metered module.
    swapped_job = job(
        "swapped-inner",
        inner_module=other_inner,
        inner_original=other_inner_raw,
    )
    rc, check_doc, _ = check(receipt_path, swapped_job)
    case(
        "inner replacement rejected",
        rc == 3
        and "inner.metered_sha256" in mismatch_fields(check_doc)
        and "inner.certificate_sha256" in mismatch_fields(check_doc),
    )

    # 5b. Tamper the embedded Core certificate.
    cert_tampered = work / "cert-tampered.m.wasm"
    cert_bytes = outer.read_bytes()
    if b'"cost-v1"' not in cert_bytes:
        raise AssertionError("certificate payload does not contain cost-v1")
    cert_tampered.write_bytes(
        cert_bytes.replace(b'"cost-v1"', b'"cost-v2"', 1)
    )
    cert_job = job(
        "cert-tampered",
        outer_module=cert_tampered,
        outer_original=outer_raw,
    )
    rc, check_doc, _ = check(receipt_path, cert_job)
    case(
        "core certificate tamper rejected",
        rc == 3 and "outer.certificate_sha256" in mismatch_fields(check_doc),
    )

    # 6. Replace the outer original module.
    other_original = work / "other-original.wasm"
    other_original.write_bytes(inner_raw.read_bytes())
    tampered_original_job = job("tampered-original")
    text = json.loads(tampered_original_job.read_text())
    text["outer"]["original"] = other_original.name
    tampered_original_job.write_text(json.dumps(text, indent=2) + "\n")
    rc, check_doc, _ = check(receipt_path, tampered_original_job)
    case(
        "original replacement rejected",
        rc == 3 and "outer.original_sha256" in mismatch_fields(check_doc),
    )

    # 7. Change the contract descriptor.
    other_contract = work / "contract-v2.json"
    other_contract.write_text(contract_json(version="0.2.0") + "\n")
    contract_job = job("other-contract", contract_path=other_contract)
    rc, check_doc, _ = check(receipt_path, contract_job)
    case(
        "contract replacement rejected",
        rc == 3 and "contract_sha256" in mismatch_fields(check_doc),
    )

    # 8. Generation rejects a wiring point the outer does not import.
    rc, doc, _ = generate(job("bad-wiring", import_field="other"))
    validate("receipt", doc, "bad wiring")
    case(
        "unimported wiring rejected",
        rc == 3
        and doc["result"] == "rejected"
        and status(doc, "CR-405") == "fail",
    )

    # 9. Generation rejects an inner export that does not exist.
    rc, doc, _ = generate(job("bad-inner-export", inner_export="missing"))
    validate("receipt", doc, "bad inner export")
    case(
        "missing inner export rejected",
        rc == 3
        and doc["result"] == "rejected"
        and status(doc, "CR-405") == "fail",
    )

    # 10. Generation rejects a module that does not import the wiring point.
    rc, doc, _ = generate(
        job(
            "plain-outer",
            outer_module=plain,
            outer_original=plain_raw,
            component_path=plain_component,
        )
    )
    validate("receipt", doc, "plain outer")
    case(
        "plain outer rejected",
        rc == 3
        and status(doc, "CR-403") == "pass"
        and status(doc, "CR-405") == "fail",
    )

    # 11. Uninstrumented outer module fails the Core receipt check.
    rc, doc, _ = generate(
        job(
            "unmetered-outer",
            outer_module=outer_raw,
            outer_original=outer_raw,
            component_path=unmetered_component,
        )
    )
    validate("receipt", doc, "unmetered outer")
    case(
        "unmetered outer rejected",
        rc == 3
        and doc["result"] == "rejected"
        and status(doc, "CR-403") == "fail",
    )

    # 12. Empty or non-component artifacts fail the component header check.
    empty_component = work / "empty-component.bin"
    empty_component.write_bytes(b"")
    rc, doc, _ = generate(job("empty-component", component_path=empty_component))
    validate("receipt", doc, "empty component")
    case(
        "empty component rejected",
        rc == 3 and status(doc, "CR-401") == "fail",
    )

    core_component = work / "core-component.wasm"
    core_component.write_bytes(plain_raw.read_bytes())
    rc, doc, _ = generate(job("core-component", component_path=core_component))
    validate("receipt", doc, "core component")
    case(
        "core module is not accepted as a component",
        rc == 3 and doc["result"] == "rejected"
        and status(doc, "CR-401") == "fail",
    )

    short_component = work / "short-component.bin"
    short_component.write_bytes(b"\0asm\x0d\0")
    rc, doc, _ = generate(job("short-component", component_path=short_component))
    validate("receipt", doc, "short component")
    case(
        "truncated component header is rejected",
        rc == 3 and status(doc, "CR-401") == "fail",
    )

    wrong_layer_component = work / "wrong-layer-component.bin"
    wrong_layer_component.write_bytes(b"\0asm\x0d\0\x02\0payload")
    rc, doc, _ = generate(
        job("wrong-layer-component", component_path=wrong_layer_component)
    )
    validate("receipt", doc, "wrong-layer component")
    case(
        "wrong component layer is rejected",
        rc == 3 and status(doc, "CR-401") == "fail",
    )

    dummy_payload_component = work / "dummy-payload-component.bin"
    dummy_payload_component.write_bytes(
        b"\0asm\x0d\0\x01\0" + b"component-payload-v1"
    )
    rc, doc, _ = generate(
        job("dummy-payload-component", component_path=dummy_payload_component)
    )
    validate("receipt", doc, "dummy-payload component")
    case(
        "component with unparseable body is rejected",
        rc == 3 and doc["result"] == "rejected"
        and status(doc, "CR-401") == "fail",
    )

    missing_inner_component = write_component("missing-inner-component", outer)
    rc, doc, _ = generate(
        job("missing-inner-component", component_path=missing_inner_component)
    )
    validate("receipt", doc, "missing-inner component")
    case(
        "component missing inner core module is rejected",
        rc == 3 and doc["result"] == "rejected"
        and status(doc, "CR-401") == "fail",
    )

    # 13. Tamper a field without updating the digest.
    broken = json.loads(receipt_path.read_text())
    broken["outer"]["start_fuel"] += 1
    broken_path = work / "broken.receipt.json"
    broken_path.write_text(json.dumps(broken, indent=2))
    rc, check_doc, _ = check(broken_path, complete_job)
    case(
        "field tamper caught",
        rc == 3
        and check_doc["digest_status"] == "fail"
        and "outer.start_fuel" in mismatch_fields(check_doc),
    )

    # 14. Tamper a field and reseal it; only the artifact comparison catches it.
    resealed = json.loads(receipt_path.read_text())
    resealed["outer"]["start_fuel"] += 1
    reseal(resealed)
    resealed_path = work / "resealed.receipt.json"
    resealed_path.write_text(json.dumps(resealed, indent=2))
    rc, check_doc, _ = check(resealed_path, complete_job)
    case(
        "resealed tamper caught",
        rc == 3
        and check_doc["digest_status"] == "pass"
        and check_doc["binding_status"] == "fail"
        and "outer.start_fuel" in mismatch_fields(check_doc),
    )

    # 15. Change the result to rejected and reseal; binding still differs.
    flipped = json.loads(receipt_path.read_text())
    flipped["result"] = "rejected"
    reseal(flipped)
    flipped_path = work / "flipped.receipt.json"
    flipped_path.write_text(json.dumps(flipped, indent=2))
    rc, check_doc, _ = check(flipped_path, complete_job)
    case(
        "result flip rejected",
        rc == 3 and "result" in mismatch_fields(check_doc),
    )

    # 16. Unknown receipt schema.
    unknown_receipt = work / "unknown.receipt.json"
    unknown_doc = json.loads(receipt_path.read_text())
    unknown_doc["schema_version"] = "component-receipt-v2"
    unknown_receipt.write_text(json.dumps(unknown_doc))
    rc, out, err = run(cli, "check-component-receipt", unknown_receipt, complete_job, "--json")
    error_doc = json.loads(out)
    validate("error", error_doc, "unknown receipt schema")
    case(
        "unknown receipt schema",
        rc == 6 and error_doc["code"] == "CR-E002",
    )

    # 17. Missing required receipt field.
    missing = json.loads(receipt_path.read_text())
    del missing["outer"]["rule_sha256"]
    missing_path = work / "missing.receipt.json"
    missing_path.write_text(json.dumps(missing))
    rc, out, err = run(cli, "check-component-receipt", missing_path, complete_job, "--json")
    error_doc = json.loads(out)
    validate("error", error_doc, "missing receipt field")
    case(
        "missing receipt field",
        rc == 2 and error_doc["code"] == "CR-E001",
    )

    # 18. Unsupported Canonical ABI version in the job.
    rc, out, err = run(
        cli,
        "component-receipt",
        job("bad-abi", abi_version="canonical-abi-v2"),
        "--json",
    )
    error_doc = json.loads(out)
    validate("error", error_doc, "unsupported ABI version")
    case("unsupported ABI version", rc == 6 and error_doc["code"] == "CR-E002")

    # 19. Malformed job JSON.
    malformed = work / "malformed.json"
    malformed.write_text("{not json")
    rc, out, err = run(cli, "component-receipt", malformed, "--json")
    error_doc = json.loads(out)
    validate("error", error_doc, "malformed job")
    case("malformed job", rc == 2 and error_doc["code"] == "CR-E001")

    # 20. Duplicate key.
    duplicate = work / "duplicate.json"
    duplicate.write_text(
        '{"schema_version":"component-receipt-job-v1","schema_version":"component-receipt-job-v1"}'
    )
    rc, out, err = run(cli, "component-receipt", duplicate, "--json")
    error_doc = json.loads(out)
    validate("error", error_doc, "duplicate key")
    case("duplicate key", rc == 2 and error_doc["code"] == "CR-E001")

    # 21. Unknown job field.
    unknown_field = work / "unknown-field.json"
    unknown_field.write_text(
        json.dumps({**json.loads(complete_job.read_text()), "extra": 1})
    )
    rc, out, err = run(cli, "component-receipt", unknown_field, "--json")
    error_doc = json.loads(out)
    validate("error", error_doc, "unknown job field")
    case("unknown job field", rc == 2 and error_doc["code"] == "CR-E001")

    # 22. Malformed contract descriptor.
    bad_contract = work / "bad-contract.json"
    bad_contract.write_text("{not json")
    rc, out, err = run(
        cli,
        "component-receipt",
        job("bad-contract", contract_path=bad_contract),
        "--json",
    )
    error_doc = json.loads(out)
    validate("error", error_doc, "malformed contract")
    case("malformed contract", rc == 2 and error_doc["code"] == "CR-E004")

    # 23. Missing original path.
    rc, out, err = run(
        cli, "component-receipt", job("no-original", original=False), "--json"
    )
    error_doc = json.loads(out)
    validate("error", error_doc, "missing original")
    case("missing original", rc == 2 and error_doc["code"] == "CR-E001")

    # 23. Missing module file.
    missing_module_job = work / "missing-module.json"
    missing_module_job.write_text(
        json.dumps(
            {
                "schema_version": "component-receipt-job-v1",
                "component": component.name,
                "contract": contract.name,
                "canonical_abi_version": "canonical-abi-v1",
                "outer": {
                    "name": "a",
                    "module": "does-not-exist.wasm",
                    "original": outer_raw.name,
                    "export": "run",
                },
                "inner": {
                    "name": "b",
                    "module": inner.name,
                    "original": inner_raw.name,
                    "export": "run",
                },
                "wiring": {"import_module": "env", "import_field": "call_b"},
            }
        )
    )
    rc, out, err = run(
        cli, "component-receipt", missing_module_job, "--json"
    )
    error_doc = json.loads(out)
    validate("error", error_doc, "missing module")
    case("missing module", rc == 2 and error_doc["code"] == "CR-E005")

    # 24. Unknown job schema.
    rc, out, err = run(
        cli,
        "component-receipt",
        job("unknown-job-schema", schema="component-receipt-job-v2"),
        "--json",
    )
    error_doc = json.loads(out)
    validate("error", error_doc, "unknown job schema")
    case("unknown job schema", rc == 6 and error_doc["code"] == "CR-E002")

    # 25. Deterministic generation and -o output.
    deterministic_job = job("deterministic")
    rc1, doc1, raw1 = generate(deterministic_job)
    output_file = work / "receipt-output.json"
    rc2, out2, err2 = run(
        cli,
        "component-receipt",
        deterministic_job,
        "--json",
        "-o",
        output_file,
    )
    case(
        "deterministic receipt",
        rc1 == 0 and rc2 == 0 and raw1 == output_file.read_text(),
    )
    validate("receipt", json.loads(output_file.read_text()), "file receipt")

    print(f"component-receipt: {CASES} cases passed")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
