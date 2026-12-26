#!/usr/bin/env python3
"""Regression cases for receipt_check.py cert-v2 / admit-v2 modes.

Generates canonical samples in a temporary directory, runs the zero-dependency
checker as a subprocess, and asserts the exit codes. Run from the repository
root or pass the checker path as argv[1].

  python3 -I script/reference_v2_test.py [CHECKER]
"""
import hashlib
import json
import subprocess
import sys
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
CHECKER = Path(sys.argv[1]) if len(sys.argv) > 1 else ROOT / "examples/reference_checker/receipt_check.py"
ZERO = "0" * 64


def sha(data):
    return hashlib.sha256(data).hexdigest()


def uleb(value):
    out = bytearray()
    while True:
        byte = value & 0x7F
        value >>= 7
        if value:
            out.append(byte | 0x80)
        else:
            out.append(byte)
            return bytes(out)


def witness():
    func = {
        # `opt-witness-v1` canonical JSON orders region keys
        # lexicographically (end_idx, hoisted_cost, max_cost, min_cost,
        # start_idx); `json.dumps` preserves this insertion order.
        "coalesced_regions": [
            {"end_idx": 5, "hoisted_cost": 4, "max_cost": 4,
             "min_cost": 4, "start_idx": 1},
        ],
        "elided_leaf_stack": False,
        "elided_nan_sites": [],
        "func_index": 0,
        "leaf_callee_margin": 0,
    }
    return {"functions": [func], "max_coalesce_slack": 0,
            "schema_version": "opt-witness-v1"}


def certificate(wit_text):
    body = (
        "ruleset:v2\n"
        "rule:" + ZERO + "\nsupport:" + ZERO + "\nabi:" + ZERO +
        "\npolicy:" + ZERO + "\nopt_profile:" + ZERO + "\ntrace:" + ZERO + "\n"
    )
    return {
        "schema_version": "cert-v2", "spec": "LFS-2", "spec_version": "2.0.0",
        "cost_model_id": "cost-v2", "rule_sha256": ZERO,
        "support_profile": "gc-restricted-2", "support_profile_sha256": ZERO,
        "abi_version": "lfs-abi-v2", "abi_sha256": ZERO, "policy_sha256": ZERO,
        "opt_profile_sha256": ZERO, "opt_witness_sha256": sha(wit_text.encode()),
        "trace_profile_sha256": ZERO,
        "ruleset_v2_sha256": sha(body.encode()),
        "enabled_passes": ["fuel", "stack-depth"], "start_fuel": 100000000,
        "max_segment_cost": 1000, "max_overrun_fuel": 0,
        "max_coalesce_slack": 0, "max_stack_limit": 128, "max_mem_pages": 16,
        "max_tbl_elems": 1024, "charge_points": 42, "orig_sha256": ZERO,
        "erased_sha256": ZERO, "tool": "reference-v2-test",
    }


def admit(decision="admit"):
    return {
        "schema_version": "admit-v2", "export": "run", "orig_sha256": ZERO,
        "args": [7], "budget_fuel": 1000, "budget_depth": 64,
        "budget_mem_pages": 4, "req_fuel": 900, "req_depth": 32,
        "req_mem_pages": 2, "decision": decision,
        "exit_code": 0 if decision == "admit" else 20,
        "violations": [] if decision == "admit" else ["tampered"],
    }


def run(checker, *argv):
    return subprocess.run(
        [sys.executable, "-I", str(checker), *map(str, argv)],
        capture_output=True, text=True,
    ).returncode


def main():
    if not CHECKER.is_file():
        print("reference-v2: missing checker " + str(CHECKER), file=sys.stderr)
        return 2
    cases = []
    with tempfile.TemporaryDirectory() as tmp:
        tmp = Path(tmp)
        wit = witness()
        wit_text = json.dumps(wit, ensure_ascii=False, separators=(",", ":"))
        (tmp / "witness.json").write_text(wit_text, encoding="utf-8")
        cert = certificate(wit_text)
        (tmp / "cert.json").write_text(
            json.dumps(cert, separators=(",", ":")), encoding="utf-8")
        name = b"liwenfuel.cert.v2"
        payload = json.dumps(cert, separators=(",", ":")).encode()
        content = uleb(len(name)) + name + payload
        (tmp / "cert.wasm").write_bytes(
            b"\x00asm\x01\x00\x00\x00" + b"\x00" + uleb(len(content)) + content)
        (tmp / "admit.json").write_text(
            json.dumps(admit(), separators=(",", ":")), encoding="utf-8")
        (tmp / "admit-bad.json").write_text(
            json.dumps(admit("reject"), separators=(",", ":")), encoding="utf-8")
        bad_cert = dict(cert, ruleset_v2_sha256=ZERO)
        (tmp / "cert-bad-ruleset.json").write_text(
            json.dumps(bad_cert, separators=(",", ":")), encoding="utf-8")
        bad_wit = dict(cert, opt_witness_sha256=ZERO)
        (tmp / "cert-bad-witness.json").write_text(
            json.dumps(bad_wit, separators=(",", ":")), encoding="utf-8")
        cases.append(("cert-v2 json", run(
            CHECKER, tmp / "cert.json", "--witness", tmp / "witness.json"), 0))
        cases.append(("cert-v2 wasm", run(
            CHECKER, tmp / "cert.wasm"), 0))
        cases.append(("cert-v2 bad ruleset", run(
            CHECKER, tmp / "cert-bad-ruleset.json"), 3))
        cases.append(("cert-v2 bad witness", run(
            CHECKER, tmp / "cert-bad-witness.json", "--witness",
            tmp / "witness.json"), 3))
        cases.append(("admit-v2 admit", run(CHECKER, tmp / "admit.json"), 0))
        cases.append(("admit-v2 decision tamper", run(
            CHECKER, tmp / "admit-bad.json"), 3))
    passed = 0
    for label, code, want in cases:
        if code == want:
            passed += 1
        else:
            print("FAIL: " + label + " exit " + str(code) + " != " + str(want))
    print("reference-v2: " + str(passed) + "/" + str(len(cases)) + " cases passed")
    return 0 if passed == len(cases) else 1


if __name__ == "__main__":
    raise SystemExit(main())
