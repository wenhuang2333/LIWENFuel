#!/usr/bin/env python3
"""Maintenance generator for tests/vectors/proof/vector-pack-v1.json.

Gate integration runs only the read-only replay script
`script/proof_vector_test.py`. This generator is run by a maintainer when the
public proof vectors must be reissued: it builds the fixed modules, calls the
local CLI, asserts every case's expected result class and check prefix, and
then writes the pack. A behavior change fails the assertions instead of
silently rewriting them; update the expectations here together with the
format, docs and vector policy.

Usage: python3 -B script/gen_proof_vectors.py [--cli PATH]
"""
import argparse
import copy
import hashlib
import json
import subprocess
import sys
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
PACK_PATH = ROOT / "tests/vectors/proof/vector-pack-v1.json"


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


def module(func_types, exports, bodies, memory=False):
    types = section(1, vec([bytes([0x60, len(p), *p, len(r), *r]) for p, r in func_types]))
    funcs = section(3, vec([bytes([0x00]) for _ in bodies]))
    mem = section(5, bytes([0x01, 0x00, 0x01])) if memory else b""
    exps = section(7, vec([name(n) + bytes([0x00]) + uleb(i) for n, i in exports]))
    code = section(10, vec([uleb(len(b)) + b for b in bodies]))
    return b"\0asm\x01\0\0\0" + types + funcs + mem + exps + code


def add_module():
    return module([([], [0x7F])], [("run", 0)],
                  [bytes([0x00, 0x41, 0x01, 0x41, 0x02, 0x6A, 0x0B])])


def two_func_module():
    return module([([], [])], [("a", 0), ("b", 1)],
                  [bytes([0x00, 0x41, 0x07, 0x1A, 0x0B]),
                   bytes([0x00, 0x41, 0x08, 0x1A, 0x0B])])


def countdown_module():
    return module([([0x7F], [0x7F])], [("run", 0)],
                  [bytes([0x00, 0x02, 0x40, 0x03, 0x40, 0x20, 0x00, 0x45, 0x0D, 0x01,
                          0x41, 0x07, 0x1A, 0x20, 0x00, 0x41, 0x01, 0x6B, 0x21, 0x00,
                          0x0C, 0x00, 0x0B, 0x0B, 0x20, 0x00, 0x0B])])


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument(
        "--cli",
        default=str(ROOT / "_build/native/debug/build/cmd/liwenfuel/liwenfuel.exe"),
    )
    args = parser.parse_args()
    cli = Path(args.cli).resolve()
    if not cli.is_file():
        sys.exit(f"CLI not found: {cli}")

    def run(argv):
        return subprocess.run(
            [str(cli), *map(str, argv)], capture_output=True, text=True, check=False
        )

    def must(argv):
        proc = run(argv)
        if proc.returncode != 0:
            sys.exit(f"command failed: {argv}\n{proc.stdout}{proc.stderr}")
        return proc

    def sha(data):
        return hashlib.sha256(data).hexdigest()

    work = Path(tempfile.mkdtemp(prefix="lf_proofvec_"))

    def instrumented(module_bytes, label):
        original = work / f"{label}.wasm"
        metered = work / f"{label}.metered.wasm"
        original.write_bytes(module_bytes)
        must(["instrument", original, "-o", metered])
        must(["verify", metered, "--original", original])
        return original.read_bytes(), metered.read_bytes()

    add_original, add_metered = instrumented(add_module(), "coverage-add")
    _, two_metered = instrumented(two_func_module(), "coverage-two")
    add_proof_path = work / "coverage-add.proof.json"
    add_original_path = work / "coverage-add.wasm"
    add_metered_path = work / "coverage-add.metered.wasm"
    must(["prove", add_original_path, add_metered_path, "-o", add_proof_path])
    add_proof = json.loads(add_proof_path.read_text())

    count_original = countdown_module()
    count_original_path = work / "bound-countdown.wasm"
    count_original_path.write_bytes(count_original)
    bound_proof_path = work / "bound-countdown.proof.json"
    must(["prove-bound", count_original_path, "--export", "run",
          "--param", "0:0:8", "-o", bound_proof_path])
    bound_proof = json.loads(bound_proof_path.read_text())

    def witness_tampered():
        d = copy.deepcopy(add_proof)
        d["witness"]["functions"][0]["charges_sha256"] = "0" * 64
        return d

    def coverage_assumptions_tampered():
        d = copy.deepcopy(add_proof)
        d["checker"]["assumptions"]["parser"][0] = "lax-uleb128-width"
        return d

    def bound_expression_tampered():
        d = copy.deepcopy(bound_proof)
        d["claim"]["expression"] = "6"
        d["claim"]["expression_hash"] = sha(b"6")
        return d

    def bound_assumptions_tampered():
        d = copy.deepcopy(bound_proof)
        d["checker"]["assumptions"]["integer_arithmetic"][1] = "i32-expression-evaluation"
        return d

    def bound_domain_widened():
        d = copy.deepcopy(bound_proof)
        d["claim"]["parameters"][0]["maximum"] = 9
        return d

    cases = [
        ("coverage-add-verified", "coverage", add_proof, add_original, add_metered,
         0, "verified", ["PB-101", "PB-102", "PB-103", "PB-104", "PB-105", "PB-106"], None),
        ("coverage-witness-tampered", "coverage", witness_tampered(), add_original, add_metered,
         3, "counterexample", ["PB-101", "PB-102", "PB-103", "PB-104"], "PR-105"),
        ("coverage-assumptions-tampered", "coverage", coverage_assumptions_tampered(),
         add_original, add_metered, 6, "unknown-format", [], "PF-001"),
        ("coverage-metered-mismatch", "coverage", add_proof, add_original, two_metered,
         3, "counterexample", [], "PR-101"),
        ("bound-countdown-verified", "bound", bound_proof, count_original, None,
         0, "verified", ["PB-201", "PB-202", "PB-203", "PB-204", "PB-205", "PB-206"], None),
        ("bound-expression-tampered", "bound", bound_expression_tampered(), count_original, None,
         3, "counterexample", ["PB-201"], "PR-202"),
        ("bound-assumptions-tampered", "bound", bound_assumptions_tampered(), count_original, None,
         6, "unknown-format", [], "PF-001"),
        ("bound-domain-widened", "bound", bound_domain_widened(), count_original, None,
         3, "counterexample", ["PB-201"], "PR-203"),
    ]

    pack_cases = []
    for label, proposition, proof_obj, original_bytes, metered_bytes, want_rc, want_result, want_checks, want_code in cases:
        proof_path = work / f"{label}.proof.json"
        proof_path.write_text(json.dumps(proof_obj, indent=2) + "\n")
        original_path = work / f"{label}.orig.wasm"
        original_path.write_bytes(original_bytes)
        if proposition == "coverage":
            metered_path = work / f"{label}.metered.wasm"
            metered_path.write_bytes(metered_bytes)
            proc = run(["check-proof", proof_path, original_path, metered_path])
        else:
            proc = run(["check-bound-proof", proof_path, original_path])
        try:
            report = json.loads(proc.stdout)
        except json.JSONDecodeError:
            sys.exit(f"{label}: checker did not emit JSON: {proc.returncode} {proc.stdout!r}")
        if proc.returncode != want_rc:
            sys.exit(f"{label}: exit {proc.returncode} != {want_rc}: {json.dumps(report)[:300]}")
        if report.get("result") != want_result:
            sys.exit(f"{label}: result {report.get('result')} != {want_result}")
        if report.get("checks") != want_checks:
            sys.exit(f"{label}: checks {report.get('checks')} != {want_checks}")
        got_code = (
            report.get("counterexample", {}).get("code")
            if report.get("counterexample") else None
        )
        if got_code != want_code:
            sys.exit(f"{label}: counterexample {got_code} != {want_code}")
        case = {
            "name": label,
            "proposition": proposition,
            "original_module": "coverage-add" if proposition == "coverage" else "bound-countdown",
            "proof": proof_obj,
            "expected": {
                "exit": proc.returncode,
                "result": want_result,
                "checks": want_checks,
                "counterexample_code": want_code,
                "proof_sha256": report.get("proof_sha256"),
                "assumptions": report.get("assumptions"),
            },
        }
        if proposition == "coverage":
            case["metered_module"] = (
                "coverage-two" if label == "coverage-metered-mismatch" else "coverage-add"
            )
        pack_cases.append(case)

    def mod_entry(original=None, metered=None):
        entry = {}
        if original is not None:
            entry["original"] = {"sha256": sha(original), "hex": original.hex()}
        if metered is not None:
            entry["metered"] = {"sha256": sha(metered), "hex": metered.hex()}
        return entry

    pack = {
        "schema_version": "proof-vector-pack-v1",
        "description": "Replayable Coverage and Bound proof vectors. Positive cases must verify; negative cases pin counterexample and unknown-format classes. Checker assumptions are part of every expected result.",
        "modules": {
            "coverage-add": mod_entry(add_original, add_metered),
            "coverage-two": mod_entry(None, two_metered),
            "bound-countdown": mod_entry(count_original, None),
        },
        "cases": pack_cases,
    }
    PACK_PATH.parent.mkdir(parents=True, exist_ok=True)
    PACK_PATH.write_text(json.dumps(pack, ensure_ascii=False, indent=2) + "\n")
    print(f"wrote {PACK_PATH} cases={len(pack_cases)} bytes={PACK_PATH.stat().st_size}")


if __name__ == "__main__":
    main()
