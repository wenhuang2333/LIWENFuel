#!/usr/bin/env python3
"""Proof-Carrying Metering contract test: Coverage Proof v1 and Bound Proof v1.

Builds small Core modules, instruments them, emits coverage proofs, and checks
them. Negative controls tamper the proof object, substitute the wrong module,
delete or re-point a dynamic helper call in the metered module, and exercise
the unknown-format and resource-limit result classes. The bound
section proves a countdown loop and an unconditional constant, then tampers the
expression, parameter domain and loop witness.

Usage: python3 script/proof_test.py [--cli PATH]
"""
import argparse
import copy
import hashlib
import json
import subprocess
import tempfile
from pathlib import Path

try:
    import jsonschema
except ImportError:  # recorded as a skip; the proof checks still run
    jsonschema = None


def schema_validator(name):
    if jsonschema is None:
        return None
    root = Path(__file__).resolve().parent.parent
    schema = json.loads((root / "contracts/schemas" / name).read_text())
    jsonschema.Draft202012Validator.check_schema(schema)
    return jsonschema.Draft202012Validator(schema)


def validate(validator, value, label):
    if validator is None:
        return
    errors = sorted(validator.iter_errors(value), key=lambda e: list(e.path))
    if errors:
        detail = "\n".join(f"  {list(e.path)}: {e.message}" for e in errors[:5])
        raise AssertionError(f"{label} violates its schema:\n{detail}")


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


def read_uleb(data, offset):
    value = 0
    shift = 0
    while True:
        byte = data[offset]
        offset += 1
        value |= (byte & 0x7F) << shift
        if byte & 0x80 == 0:
            return value, offset
        shift += 7


def split_sections(data):
    if data[:8] != b"\0asm\x01\0\0\0":
        raise AssertionError("not a Core wasm module")
    sections = []
    offset = 8
    while offset < len(data):
        section_id = data[offset]
        offset += 1
        size, offset = read_uleb(data, offset)
        sections.append((section_id, data[offset : offset + size]))
        offset += size
    if offset != len(data):
        raise AssertionError("section sizes do not cover the module")
    return sections


def join_sections(sections):
    body = bytearray(b"\0asm\x01\0\0\0")
    for section_id, payload in sections:
        body += bytes([section_id]) + uleb(len(payload)) + payload
    return bytes(body)


def edit_code_body(data, body_index, edit):
    sections = split_sections(data)
    out = []
    for section_id, payload in sections:
        if section_id != 10:
            out.append((section_id, payload))
            continue
        offset = 0
        count, offset = read_uleb(payload, offset)
        bodies = []
        for _ in range(count):
            size, offset = read_uleb(payload, offset)
            bodies.append(payload[offset : offset + size])
            offset += size
        if offset != len(payload):
            raise AssertionError("code section body sizes do not add up")
        bodies[body_index] = edit(bodies[body_index])
        encoded = uleb(count) + b"".join(uleb(len(b)) + b for b in bodies)
        out.append((section_id, encoded))
    return join_sections(out)


def dynamic_call_before(body, site, label):
    start = body.find(site)
    if start < 0 or body.find(site, start + len(site)) >= 0:
        raise AssertionError(f"{label}: expected exactly one dynamic instruction")
    call_at = start - 2
    if call_at < 0 or body[call_at] != 0x10 or body[call_at + 1] & 0x80:
        raise AssertionError(f"{label}: expected a one-byte helper call target")
    return call_at, body[call_at + 1]


def tampered_metered_module(metered, variant):
    """Delete or re-point the helper call before memory.grow in the memory fixture."""

    def edit(body):
        grow_at, grow_helper = dynamic_call_before(body, b"\x40\x00", "memory.grow")
        if variant == "delete-grow":
            return body[:grow_at] + body[grow_at + 2 :]
        if variant == "wrong-kind":
            _, copy_helper = dynamic_call_before(
                body, b"\xfc\x0a\x00\x00", "memory.copy"
            )
            if grow_helper == copy_helper:
                raise AssertionError("both dynamic sites use the same helper")
            return body[: grow_at + 1] + bytes([copy_helper]) + body[grow_at + 2 :]
        raise AssertionError(f"unknown tamper variant: {variant}")

    return edit_code_body(metered, 0, edit)


def calls_module():
    # run(n: i32) -> i32 { helper(n) }; helper(n) { n + 1 }
    return module(
        [([0x7F], [0x7F]), ([0x7F], [0x7F])],
        [("run", 0)],
        [
            bytes([0x00, 0x20, 0x00, 0x10, 0x01, 0x0B]),
            bytes([0x00, 0x20, 0x00, 0x41, 0x01, 0x6A, 0x0B]),
        ],
    )


def nested_calls_module():
    # run(n) -> helper1(n); helper1(n) -> helper2(n); helper2(n) -> n + 1
    return module(
        [([0x7F], [0x7F]), ([0x7F], [0x7F]), ([0x7F], [0x7F])],
        [("run", 0)],
        [
            bytes([0x00, 0x20, 0x00, 0x10, 0x01, 0x0B]),
            bytes([0x00, 0x20, 0x00, 0x10, 0x02, 0x0B]),
            bytes([0x00, 0x20, 0x00, 0x41, 0x01, 0x6A, 0x0B]),
        ],
    )


def module(func_types, exports, bodies, memory=False):
    types = section(
        1,
        vec(
            [
                bytes([0x60, len(params), *params, len(results), *results])
                for params, results in func_types
            ]
        ),
    )
    funcs = section(3, vec([bytes([0x00]) for _ in bodies]))
    mem = section(5, bytes([0x01, 0x00, 0x01])) if memory else b""
    exps = section(
        7,
        vec([name(n) + bytes([0x00]) + uleb(index) for n, index in exports]),
    )
    code = section(10, vec([uleb(len(b)) + b for b in bodies]))
    return b"\0asm\x01\0\0\0" + types + funcs + mem + exps + code


def add_module():
    # run() -> i32 { return 1 + 2 }
    return module(
        [([], [0x7F])],
        [("run", 0)],
        [bytes([0x00, 0x41, 0x01, 0x41, 0x02, 0x6A, 0x0B])],
    )


def two_func_module():
    # a() { 7 drop } ; b() { 8 drop }
    return module(
        [([], [])],
        [("a", 0), ("b", 1)],
        [
            bytes([0x00, 0x41, 0x07, 0x1A, 0x0B]),
            bytes([0x00, 0x41, 0x08, 0x1A, 0x0B]),
        ],
    )


def loop_module():
    # run() -> i32 { loop { br 0 }; 0 }
    return module(
        [([], [0x7F])],
        [("run", 0)],
        [bytes([0x00, 0x03, 0x40, 0x0C, 0x00, 0x0B, 0x41, 0x00, 0x0B])],
    )


def countdown_module():
    # run(n: i32) -> i32 { while (n != 0) { drop 7; n -= 1 }; n }
    return module(
        [([0x7F], [0x7F])],
        [("run", 0)],
        [bytes([0x00, 0x02, 0x40, 0x03, 0x40, 0x20, 0x00, 0x45, 0x0D, 0x01,
                0x41, 0x07, 0x1A, 0x20, 0x00, 0x41, 0x01, 0x6B, 0x21, 0x00,
                0x0C, 0x00, 0x0B, 0x0B, 0x20, 0x00, 0x0B])],
    )


def branch_module():
    # if/else plus an unconditional branch with dead code after it
    return module(
        [([], [])],
        [("run", 0)],
        [bytes([0x00, 0x41, 0x01, 0x04, 0x40, 0x41, 0x07, 0x1A, 0x05,
                0x41, 0x08, 0x1A, 0x0B, 0x02, 0x40, 0x41, 0x01, 0x0D, 0x00,
                0x41, 0x02, 0x1A, 0x0B, 0x41, 0x03, 0x1A, 0x0B])],
    )


def memory_module():
    # memory.grow and memory.copy exercise the dynamic cost sites
    return module(
        [([], [])],
        [("run", 0)],
        [bytes([0x00, 0x41, 0x01, 0x40, 0x00, 0x1A, 0x41, 0x00, 0x41, 0x00,
                0x41, 0x00, 0xFC, 0x0A, 0x00, 0x00, 0x41, 0x02, 0x1A, 0x0B])],
        memory=True,
    )


def run(cli, argv):
    return subprocess.run(
        [str(cli), *argv], text=True, capture_output=True, timeout=60
    )


def must_pass(cli, argv):
    result = run(cli, argv)
    if result.returncode != 0:
        raise AssertionError(
            f"{argv}: expected exit 0, got {result.returncode}\n{result.stdout}{result.stderr}"
        )
    return result


def write_proof(work, name, proof):
    path = work / name
    path.write_text(json.dumps(proof, indent=2) + "\n")
    return path


CHECK_VALIDATOR = None
BOUND_PROOF_VALIDATOR = None


def check(cli, proof, original, metered):
    result = run(cli, ["check-proof", str(proof), str(original), str(metered)])
    try:
        report = json.loads(result.stdout)
    except json.JSONDecodeError as exc:
        raise AssertionError(
            f"check-proof did not emit JSON: {exc}\n{result.stdout}{result.stderr}"
        )
    validate(CHECK_VALIDATOR, report, f"{Path(proof).name} check result")
    return result.returncode, report


def check_bound_proof(cli, proof, original):
    result = run(cli, ["check-bound-proof", str(proof), str(original)])
    try:
        report = json.loads(result.stdout)
    except json.JSONDecodeError as exc:
        raise AssertionError(
            f"check-bound-proof did not emit JSON: {exc}\n{result.stdout}{result.stderr}"
        )
    validate(CHECK_VALIDATOR, report, f"{Path(proof).name} bound check result")
    return result.returncode, report


def expect_bound_counterexample(cli, proof, original, code):
    rc, report = check_bound_proof(cli, proof, original)
    if rc != 3 or report.get("result") != "counterexample":
        raise AssertionError(f"{proof.name}: expected counterexample, got {rc} {report}")
    if report.get("counterexample", {}).get("code") != code:
        raise AssertionError(
            f"{proof.name}: expected {code}, got {report.get('counterexample')}"
        )


def expect_counterexample(cli, proof, original, metered, code):
    rc, report = check(cli, proof, original, metered)
    if rc != 3 or report.get("result") != "counterexample":
        raise AssertionError(f"{proof.name}: expected counterexample, got {rc} {report}")
    if report.get("counterexample", {}).get("code") != code:
        raise AssertionError(
            f"{proof.name}: expected {code}, got {report.get('counterexample')}"
        )


def main():
    global CHECK_VALIDATOR, BOUND_PROOF_VALIDATOR
    proof_validator = schema_validator("coverage-proof.schema.json")
    BOUND_PROOF_VALIDATOR = schema_validator("bound-proof.schema.json")
    CHECK_VALIDATOR = schema_validator("proof-check.schema.json")
    parser = argparse.ArgumentParser()
    parser.add_argument(
        "--cli", default="_build/native/debug/build/cmd/liwenfuel/liwenfuel.exe"
    )
    args = parser.parse_args()
    cli = Path(args.cli).resolve()
    if not cli.is_file():
        raise SystemExit(f"CLI not found: {cli}")

    cases = 0
    with tempfile.TemporaryDirectory(prefix="liwenfuel-proof-") as directory:
        work = Path(directory)
        modules = {
            "add": add_module(),
            "two": two_func_module(),
            "loop": loop_module(),
            "branches": branch_module(),
            "memory": memory_module(),
        }
        for label, original_bytes in modules.items():
            original = work / f"{label}.wasm"
            metered = work / f"{label}.metered.wasm"
            proof = work / f"{label}.proof.json"
            original.write_bytes(original_bytes)
            must_pass(cli, ["instrument", str(original), "-o", str(metered)])
            must_pass(cli, ["verify", str(metered), "--original", str(original)])
            result = must_pass(
                cli, ["prove", str(original), str(metered), "-o", str(proof)]
            )
            if "proof_sha256=" not in result.stdout:
                raise AssertionError(f"{label}: prove did not report proof_sha256")
            validate(
                proof_validator,
                json.loads(proof.read_text()),
                f"{label} coverage proof",
            )
            rc, report = check(cli, proof, original, metered)
            if rc != 0 or report.get("result") != "verified":
                raise AssertionError(f"{label}: proof did not verify: {rc} {report}")
            expected = ["PB-101", "PB-102", "PB-103", "PB-104", "PB-105", "PB-106"]
            if report.get("checks") != expected:
                raise AssertionError(f"{label}: checks {report.get('checks')} != {expected}")
            declared = json.loads(proof.read_text())["checker"]["assumptions"]
            if report.get("assumptions") != declared:
                raise AssertionError(
                    f"{label}: check assumptions {report.get('assumptions')} != {declared}"
                )
            cases += 1

        # Negative controls use the two-function module: function-level witness
        # tampering must be located, not hidden behind a whole-proof digest.
        original = work / "two.wasm"
        metered = work / "two.metered.wasm"
        base = json.loads((work / "two.proof.json").read_text())
        validate(proof_validator, base, "two-function coverage proof")

        def tampered(name, mutate):
            doc = copy.deepcopy(base)
            mutate(doc)
            return write_proof(work, name, doc)

        cases += 1
        expect_counterexample(
            cli,
            tampered(
                "tamper-witness.json",
                lambda d: d["witness"]["functions"][1].__setitem__(
                    "charges_sha256", "0" * 64
                ),
            ),
            original,
            metered,
            "PR-105",
        )
        cases += 1
        expect_counterexample(
            cli,
            tampered(
                "tamper-delete.json",
                lambda d: d["witness"]["functions"].pop(),
            ),
            original,
            metered,
            "PR-105",
        )
        cases += 1
        expect_counterexample(
            cli,
            tampered(
                "tamper-erased.json",
                lambda d: d["artifact"].__setitem__("erased_sha256", "0" * 64),
            ),
            original,
            metered,
            "PR-103",
        )
        cases += 1
        expect_counterexample(
            cli,
            tampered(
                "tamper-rule.json",
                lambda d: d["artifact"].__setitem__("rule_sha256", "0" * 64),
            ),
            original,
            metered,
            "PR-104",
        )
        cases += 1
        expect_counterexample(
            cli,
            tampered(
                "tamper-original.json",
                lambda d: d["artifact"].__setitem__("original_sha256", "0" * 64),
            ),
            original,
            metered,
            "PR-101",
        )
        cases += 1
        rc, report = check(cli, work / "two.proof.json", original, work / "add.metered.wasm")
        if rc != 3 or report.get("counterexample", {}).get("code") != "PR-101":
            raise AssertionError(f"wrong metered module: got {rc} {report}")

        cases += 1
        expect_counterexample(
            cli,
            tampered(
                "tamper-id.json",
                lambda d: d.__setitem__("proof_sha256", "0" * 64),
            ),
            original,
            metered,
            "PR-106",
        )

        cases += 1
        unknown = tampered(
            "unknown-format.json",
            lambda d: d.__setitem__("schema_version", "liwenfuel-proof-v2"),
        )
        rc, report = check(cli, unknown, original, metered)
        if rc != 6 or report.get("result") != "unknown-format":
            raise AssertionError(f"unknown format: got {rc} {report}")
        if report.get("counterexample", {}).get("code") != "PF-001":
            raise AssertionError(f"unknown format code: {report.get('counterexample')}")

        cases += 1
        rc, report = check(
            cli,
            tampered(
                "tamper-assumptions.json",
                lambda d: d["checker"]["assumptions"]["parser"].__setitem__(
                    0, "lax-uleb128-width"
                ),
            ),
            original,
            metered,
        )
        if rc != 6 or report.get("result") != "unknown-format":
            raise AssertionError(f"changed assumptions: got {rc} {report}")
        if report.get("counterexample", {}).get("code") != "PF-001":
            raise AssertionError(
                f"changed assumptions code: {report.get('counterexample')}"
            )

        cases += 1
        rc, report = check(
            cli,
            tampered(
                "missing-assumptions.json",
                lambda d: d["checker"].pop("assumptions"),
            ),
            original,
            metered,
        )
        if rc != 2 or report.get("result") != "malformed":
            raise AssertionError(f"missing assumptions: got {rc} {report}")

        cases += 1
        malformed = work / "malformed.json"
        malformed.write_text('{"schema_version": "liwenfuel-proof-v1"')
        rc, report = check(cli, malformed, original, metered)
        if rc != 2 or report.get("result") != "malformed":
            raise AssertionError(f"malformed proof: got {rc} {report}")

        cases += 1
        huge = copy.deepcopy(base)
        template = huge["witness"]["functions"][0]
        huge["witness"]["functions"] = [
            dict(template, func=index) for index in range(10001)
        ]
        rc, report = check(
            cli, write_proof(work, "resource-limit.json", huge), original, metered
        )
        if rc != 7 or report.get("result") != "resource-limit":
            raise AssertionError(f"resource limit: got {rc} {report}")

        # Deleting a dynamic charge must be rejected by independent scanning
        # and by artifact binding (long-term plan §3.2). The memory fixture has
        # memory.grow and memory.copy dynamic sites; the controls delete the
        # helper call before memory.grow and re-point it at the memory.copy
        # helper, rewriting the code section so the module stays syntactically
        # well formed.
        memory_original = work / "memory.wasm"
        memory_metered = work / "memory.metered.wasm"
        memory_proof = work / "memory.proof.json"
        metered_bytes = memory_metered.read_bytes()
        for variant, message in (
            ("delete-grow", "no helper call before it"),
            ("wrong-kind", "does not match the instruction kind"),
        ):
            tampered_metered = work / f"memory.{variant}.metered.wasm"
            tampered_metered.write_bytes(
                tampered_metered_module(metered_bytes, variant)
            )
            cases += 1
            result = run(
                cli,
                ["verify", str(tampered_metered), "--original",
                 str(memory_original), "--json"],
            )
            violations = json.loads(result.stdout).get("violations", [])
            if result.returncode != 3 or not any(
                item.get("code") == "VF-205" and message in item.get("message", "")
                for item in violations
            ):
                raise AssertionError(
                    f"{variant}: independent scan did not reject: "
                    f"{result.returncode} {violations}"
                )

            cases += 1
            refused = work / f"memory.{variant}.proof.json"
            result = run(
                cli,
                ["prove", str(memory_original), str(tampered_metered),
                 "-o", str(refused)],
            )
            combined = result.stdout + result.stderr
            if (
                result.returncode != 3
                or "cannot prove coverage" not in combined
                or "VF-205" not in combined
                or refused.exists()
            ):
                raise AssertionError(
                    f"{variant}: prove did not refuse: {result.returncode} "
                    f"{combined}"
                )

            cases += 1
            rc, report = check(cli, memory_proof, memory_original, tampered_metered)
            if (
                rc != 3
                or report.get("result") != "counterexample"
                or report.get("counterexample", {}).get("code") != "PR-101"
            ):
                raise AssertionError(
                    f"{variant}: artifact binding did not reject: {rc} {report}"
                )

            cases += 1
            forged = json.loads(memory_proof.read_text())
            forged["artifact"]["metered_sha256"] = hashlib.sha256(
                tampered_metered.read_bytes()
            ).hexdigest()
            rc, report = check(
                cli,
                write_proof(work, f"memory.{variant}.forged.json", forged),
                memory_original,
                tampered_metered,
            )
            counter = report.get("counterexample", {})
            if (
                rc != 3
                or counter.get("code") != "PR-102"
                or message not in counter.get("message", "")
            ):
                raise AssertionError(
                    f"{variant}: rebound proof was not rejected by verification: "
                    f"{rc} {counter}"
                )

        # Bound Proof v1: a conditional countdown bound.
        bound_original = work / "countdown.wasm"
        bound_original.write_bytes(countdown_module())
        bound_proof = work / "countdown.bound.json"
        must_pass(
            cli,
            ["prove-bound", str(bound_original), "--export", "run",
             "--param", "0:0:8", "-o", str(bound_proof)],
        )
        bound_base = json.loads(bound_proof.read_text())
        validate(BOUND_PROOF_VALIDATOR, bound_base, "countdown bound proof")
        rc, report = check_bound_proof(cli, bound_proof, bound_original)
        if rc != 0 or report.get("result") != "verified":
            raise AssertionError(f"countdown bound: got {rc} {report}")
        expected = ["PB-201", "PB-202", "PB-203", "PB-204", "PB-205", "PB-206"]
        if report.get("checks") != expected:
            raise AssertionError(f"countdown bound checks {report.get('checks')} != {expected}")
        if report.get("assumptions") != bound_base["checker"]["assumptions"]:
            raise AssertionError(
                f"bound assumptions {report.get('assumptions')} != "
                f"{bound_base['checker']['assumptions']}"
            )
        cases += 1

        def bound_tampered(name, mutate):
            doc = copy.deepcopy(bound_base)
            mutate(doc)
            return write_proof(work, name, doc)

        cases += 1
        rc, report = check_bound_proof(
            cli,
            bound_tampered(
                "bound-assumptions.json",
                lambda d: d["checker"]["assumptions"]["integer_arithmetic"].__setitem__(
                    1, "i32-expression-evaluation"
                ),
            ),
            bound_original,
        )
        if rc != 6 or report.get("result") != "unknown-format":
            raise AssertionError(f"bound changed assumptions: got {rc} {report}")
        if report.get("counterexample", {}).get("code") != "PF-001":
            raise AssertionError(
                f"bound changed assumptions code: {report.get('counterexample')}"
            )

        cases += 1
        expect_bound_counterexample(
            cli,
            bound_tampered(
                "bound-expression.json",
                lambda d: d["claim"].update(
                    expression="6",
                    expression_hash=hashlib.sha256(b"6").hexdigest(),
                ),
            ),
            bound_original,
            "PR-202",
        )
        cases += 1
        expect_bound_counterexample(
            cli,
            bound_tampered(
                "bound-expression-hash.json",
                lambda d: d["claim"].__setitem__("expression_hash", "0" * 64),
            ),
            bound_original,
            "PR-202",
        )
        cases += 1
        expect_bound_counterexample(
            cli,
            bound_tampered(
                "bound-domain.json",
                lambda d: d["claim"]["parameters"][0].__setitem__("maximum", 9),
            ),
            bound_original,
            "PR-203",
        )
        cases += 1
        expect_bound_counterexample(
            cli,
            bound_tampered(
                "bound-constraint-hash.json",
                lambda d: d["claim"].__setitem__("constraint_hash", "0" * 64),
            ),
            bound_original,
            "PR-203",
        )
        cases += 1
        expect_bound_counterexample(
            cli,
            bound_tampered(
                "bound-constraint-text.json",
                lambda d: d["claim"].update(
                    constraints="n0 in [0, 8] \n",
                    constraint_hash=hashlib.sha256(b"n0 in [0, 8] \n").hexdigest(),
                ),
            ),
            bound_original,
            "PR-203",
        )
        cases += 1
        expect_bound_counterexample(
            cli,
            bound_tampered(
                "bound-loop.json",
                lambda d: d["claim"]["loop_proofs"][0].__setitem__(
                    "max_over_domain", 7
                ),
            ),
            bound_original,
            "PR-204",
        )
        cases += 1
        expect_bound_counterexample(
            cli,
            bound_tampered(
                "bound-original.json",
                lambda d: d["artifact"].__setitem__("original_sha256", "0" * 64),
            ),
            bound_original,
            "PR-201",
        )
        cases += 1
        expect_bound_counterexample(
            cli,
            bound_tampered(
                "bound-id.json",
                lambda d: d.__setitem__("proof_sha256", "0" * 64),
            ),
            bound_original,
            "PR-206",
        )
        cases += 1
        expect_bound_counterexample(
            cli,
            bound_tampered(
                "bound-export.json",
                lambda d: d["claim"].__setitem__("export", "missing"),
            ),
            bound_original,
            "PR-207",
        )
        # B5: direct-call witnesses. Deleting or retargeting a call must be
        # detected by the independent reachability scan.
        call_original = work / "calls.wasm"
        call_original.write_bytes(calls_module())
        call_proof = work / "calls.bound.json"
        must_pass(
            cli,
            ["prove-bound", str(call_original), "--export", "run",
             "--param", "0:0:8", "-o", str(call_proof)],
        )
        call_base = json.loads(call_proof.read_text())
        validate(BOUND_PROOF_VALIDATOR, call_base, "call bound proof")
        if len(call_base["claim"]["calls"]) != 1:
            raise AssertionError(f"call witnesses: {call_base['claim']['calls']}")
        rc, report = check_bound_proof(cli, call_proof, call_original)
        if rc != 0 or report.get("result") != "verified":
            raise AssertionError(f"call bound: got {rc} {report}")
        cases += 1

        # A two-level call chain catches implementations that only record the
        # first hop; the reachability witness must contain both call sites.
        nested_original = work / "nested-calls.wasm"
        nested_original.write_bytes(nested_calls_module())
        nested_proof = work / "nested-calls.bound.json"
        must_pass(
            cli,
            ["prove-bound", str(nested_original), "--export", "run",
             "--param", "0:0:8", "-o", str(nested_proof)],
        )
        nested_base = json.loads(nested_proof.read_text())
        validate(BOUND_PROOF_VALIDATOR, nested_base, "nested call bound proof")
        if len(nested_base["claim"]["calls"]) != 2:
            raise AssertionError(
                f"nested call witnesses: {nested_base['claim']['calls']}"
            )
        rc, report = check_bound_proof(cli, nested_proof, nested_original)
        if rc != 0 or report.get("result") != "verified":
            raise AssertionError(f"nested call bound: got {rc} {report}")
        cases += 1

        cases += 1
        expect_bound_counterexample(
            cli,
            write_proof(
                work,
                "bound-call-delete.json",
                {**copy.deepcopy(call_base),
                 "claim": {**copy.deepcopy(call_base["claim"]), "calls": []}},
            ),
            call_original,
            "PR-204",
        )
        cases += 1
        expect_bound_counterexample(
            cli,
            write_proof(
                work,
                "bound-call-target.json",
                {**copy.deepcopy(call_base),
                 "claim": {**copy.deepcopy(call_base["claim"]), "calls": [{"func": 0, "offset": call_base["claim"]["calls"][0]["offset"], "target": 0}]}},
            ),
            call_original,
            "PR-204",
        )

        cases += 1
        huge = copy.deepcopy(call_base)
        huge["claim"]["calls"] = [
            {"func": 0, "offset": 0, "target": 1} for _ in range(10001)
        ]
        rc, report = check_bound_proof(
            cli, write_proof(work, "bound-resource-limit.json", huge), call_original
        )
        if rc != 7 or report.get("result") != "resource-limit":
            raise AssertionError(f"bound resource limit: got {rc} {report}")
        if report.get("counterexample", {}).get("code") != "PF-002":
            raise AssertionError(f"bound resource code: {report.get('counterexample')}")

        cases += 1
        unknown = bound_tampered(
            "bound-unknown.json",
            lambda d: d.__setitem__("format", "bound-v2"),
        )
        rc, report = check_bound_proof(cli, unknown, bound_original)
        if rc != 6 or report.get("result") != "unknown-format":
            raise AssertionError(f"bound unknown format: got {rc} {report}")
        if report.get("counterexample", {}).get("code") != "PF-001":
            raise AssertionError(f"bound unknown code: {report.get('counterexample')}")

        # Unconditional constant bound: no parameter, no precondition.
        add_original = work / "add.wasm"
        add_original.write_bytes(add_module())
        add_proof = work / "add.bound.json"
        must_pass(
            cli,
            ["prove-bound", str(add_original), "--export", "run", "-o", str(add_proof)],
        )
        add_doc = json.loads(add_proof.read_text())
        validate(BOUND_PROOF_VALIDATOR, add_doc, "unconditional bound proof")
        if add_doc["claim"]["bound_type"] != "unconditional":
            raise AssertionError(f"add bound type: {add_doc['claim']['bound_type']}")
        rc, report = check_bound_proof(cli, add_proof, add_original)
        if rc != 0 or report.get("result") != "verified":
            raise AssertionError(f"unconditional bound: got {rc} {report}")
        cases += 1

        # The second analyzer is deliberately narrower than the generator.
        # A module it cannot analyze must be reported as unknown-format, not
        # silently accepted and not mislabeled as a counterexample.
        indirect = work / "indirect.wasm"
        indirect_bytes = module(
            [([], [])],
            [("run", 0)],
            [bytes([0x00, 0x41, 0x00, 0x11, 0x00, 0x00, 0x0B])],
        )
        indirect.write_bytes(indirect_bytes)
        indirect_doc = copy.deepcopy(add_doc)
        indirect_doc["artifact"]["original_sha256"] = hashlib.sha256(
            indirect_bytes
        ).hexdigest()
        indirect_proof = write_proof(work, "indirect.bound.json", indirect_doc)
        rc, report = check_bound_proof(cli, indirect_proof, indirect)
        if rc != 6 or report.get("result") != "unknown-format":
            raise AssertionError(f"indirect bound: got {rc} {report}")
        if report.get("counterexample", {}).get("code") != "PF-004":
            raise AssertionError(f"indirect code: {report.get('counterexample')}")
        cases += 1

        result = run(
            cli,
            ["prove-bound", str(bound_original), "--export", "run"],
        )
        if result.returncode != 3:
            raise AssertionError(
                f"prove-bound without a domain should refuse: {result.returncode} {result.stderr}"
            )
        cases += 1

    print(f"proof: {cases} cases passed (coverage and bound proofs and counterexamples)")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
