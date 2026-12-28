#!/usr/bin/env python3
"""CLI JSON contract check (P1-2).

Runs every machine-readable command once, then validates stdout against the
JSON Schema in contracts/schemas. The schemas themselves are meta-validated with
Draft 2020-12 first, so a broken schema cannot silently skip every case.

Missing optional tools (node / wasm5 / python3 levels generator) are recorded
as SKIP and never counted as passes. Any validation failure exits 1.

Usage: python3 script/schema_check.py [--cli PATH] [--schema-dir DIR] [--work DIR]
"""
import argparse
import hashlib
import json
import os
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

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

def loop_module():
    """run() -> i32 { loop { br 0 } ; 0 }"""
    types = section(1, vec([bytes([0x60, 0x00, 0x01, 0x7F])]))
    funcs = section(3, vec([bytes([0x00])]))
    exports = section(7, vec([name("run") + bytes([0x00]) + uleb(0)]))
    body = bytes([0x00]) + bytes([
        0x03, 0x40,
        0x0C, 0x00,
        0x0B,
        0x41, 0x00,
        0x0B,
    ])
    code = section(10, vec([uleb(len(body)) + body]))
    return b"\0asm\x01\0\0\0" + types + funcs + exports + code

def fill_module():
    """run(n: i32) -> i32 { memory.fill(0, 0, n); 0 }"""
    types = section(1, vec([bytes([0x60, 0x01, 0x7F, 0x01, 0x7F])]))
    funcs = section(3, vec([bytes([0x00])]))
    mem = section(5, vec([bytes([0x00, 0x01])]))
    exports = section(7, vec([name("run") + bytes([0x00]) + uleb(0)]))
    body = bytes([0x00]) + bytes([
        0x41, 0x00,
        0x41, 0x00,
        0x20, 0x00,
        0xFC, 0x0B, 0x00,
        0x41, 0x00,
        0x0B,
    ])
    code = section(10, vec([uleb(len(body)) + body]))
    return b"\0asm\x01\0\0\0" + types + funcs + mem + exports + code

def gc_struct_module():
    """run() -> () whose body uses GC struct.new (unsupported, LF-E002)."""
    types = section(1, vec([bytes([0x60, 0x00, 0x00])]))
    funcs = section(3, vec([bytes([0x00])]))
    exports = section(7, vec([name("run") + bytes([0x00]) + uleb(0)]))
    body = bytes([0x00, 0xFB, 0x00, 0x0B])
    code = section(10, vec([uleb(len(body)) + body]))
    return b"\0asm\x01\0\0\0" + types + funcs + exports + code

def gc_cast_module():
    """run() -> () using ref.test func (admitted by gc-restricted-1)."""
    types = section(1, vec([bytes([0x60, 0x00, 0x00])]))
    funcs = section(3, vec([bytes([0x00])]))
    exports = section(7, vec([name("run") + bytes([0x00]) + uleb(0)]))
    body = bytes([0x00, 0xD0, 0x70, 0xFB, 0x14, 0x70, 0x1A, 0x0B])
    code = section(10, vec([uleb(len(body)) + body]))
    return b"\0asm\x01\0\0\0" + types + funcs + exports + code

def gc_call_module():
    """run() -> i32 calls a second body; both carry one ref.test site."""
    types = section(1, vec([bytes([0x60, 0x00, 0x01, 0x7F])]))
    funcs = section(3, vec([bytes([0x00]), bytes([0x00])]))
    exports = section(7, vec([name("run") + bytes([0x00]) + uleb(0)]))
    body0 = bytes([
        0x00, 0xD0, 0x70, 0xFB, 0x14, 0x70, 0x1A,
        0x10, 0x01, 0x1A, 0x41, 0x00, 0x0B,
    ])
    body1 = bytes([0x00, 0xD0, 0x70, 0xFB, 0x14, 0x70, 0x0B])
    code = section(10, vec([uleb(len(body0)) + body0, uleb(len(body1)) + body1]))
    return b"\0asm\x01\0\0\0" + types + funcs + exports + code

def gc_if_module():
    """run() -> i32 executes one ref.test site inside an if."""
    types = section(1, vec([bytes([0x60, 0x00, 0x01, 0x7F])]))
    funcs = section(3, vec([bytes([0x00])]))
    exports = section(7, vec([name("run") + bytes([0x00]) + uleb(0)]))
    body = bytes([
        0x00, 0x41, 0x01, 0x04, 0x40,
        0xD0, 0x70, 0xFB, 0x14, 0x70, 0x1A,
        0x0B, 0x41, 0x00, 0x0B,
    ])
    code = section(10, vec([uleb(len(body)) + body]))
    return b"\0asm\x01\0\0\0" + types + funcs + exports + code


def gc_loop_module():
    """run() -> i32 has a loop back edge; it terminates after one iteration."""
    types = section(1, vec([bytes([0x60, 0x00, 0x01, 0x7F])]))
    funcs = section(3, vec([bytes([0x00])]))
    exports = section(7, vec([name("run") + bytes([0x00]) + uleb(0)]))
    body = bytes([
        0x00, 0x03, 0x40,
        0xD0, 0x70, 0xFB, 0x14, 0x70, 0x1A,
        0x41, 0x00, 0x0D, 0x00,
        0x0B, 0x41, 0x00, 0x0B,
    ])
    code = section(10, vec([uleb(len(body)) + body]))
    return b"\0asm\x01\0\0\0" + types + funcs + exports + code

def gc_bounded_loop_module():
    """run() -> i32 runs one ref.test site inside a 3-trip countdown loop."""
    types = section(1, vec([bytes([0x60, 0x00, 0x01, 0x7F])]))
    funcs = section(3, vec([bytes([0x00])]))
    exports = section(7, vec([name("run") + bytes([0x00]) + uleb(0)]))
    body = bytes([
        0x01, 0x01, 0x7F,
        0x41, 0x03, 0x21, 0x00,
        0x03, 0x40,
        0xD0, 0x70, 0xFB, 0x14, 0x70, 0x1A,
        0x20, 0x00, 0x41, 0x01, 0x6B, 0x22, 0x00, 0x0D, 0x00,
        0x0B, 0x41, 0x00, 0x0B,
    ])
    code = section(10, vec([uleb(len(body)) + body]))
    return b"\0asm\x01\0\0\0" + types + funcs + exports + code

def gc_rec_module():
    """rec group: struct(mut i32) and array(sub struct, mut i32)."""
    payload = bytes([
        0x01, 0x4E, 0x02,
        0x5F, 0x01, 0x7F, 0x01,
        0x50, 0x01, 0x00, 0x5E, 0x7F, 0x01,
    ])
    return b"\0asm\x01\0\0\0" + section(1, payload)

def gc_type_check_valid_module():
    """rec group with two mutually recursive structs (all type checks pass)."""
    payload = bytes([
        0x01, 0x4E, 0x02,
        0x5F, 0x01, 0x63, 0x01, 0x00,
        0x5F, 0x01, 0x63, 0x00, 0x00,
    ])
    return b"\0asm\x01\0\0\0" + section(1, payload)

def gc_type_check_invalid_module():
    """type0 is a final struct; type1 tries to extend it."""
    payload = bytes([
        0x02, 0x5F, 0x01, 0x7F, 0x00,
        0x50, 0x01, 0x00, 0x5F, 0x01, 0x7F, 0x00,
    ])
    return b"\0asm\x01\0\0\0" + section(1, payload)

def gc_inventory_module():
    """One body with struct.new, array.new_fixed, ref.test and br_on_cast."""
    types = section(1, vec([bytes([0x60, 0x00, 0x00])]))
    funcs = section(3, vec([bytes([0x00])]))
    body = bytes([
        0x00,
        0xFB, 0x00, 0x00,
        0xFB, 0x08, 0x00, 0x02,
        0xFB, 0x14, 0x6A,
        0xFB, 0x18, 0x00, 0x00, 0x6A, 0x6D,
        0x0B,
    ])
    code = section(10, vec([uleb(len(body)) + body]))
    return b"\0asm\x01\0\0\0" + types + funcs + code

def abi_guest_module():
    """Canonical ABI shaped guest: realloc, lower, business and post-return."""
    types = section(1, vec([
        bytes([0x60, 4, 0x7F, 0x7F, 0x7F, 0x7F, 1, 0x7F]),
        bytes([0x60, 3, 0x7F, 0x7F, 0x7F, 0]),
        bytes([0x60, 2, 0x7F, 0x7F, 1, 0x7F]),
        bytes([0x60, 1, 0x7F, 0]),
    ]))
    funcs = section(3, vec([bytes([0x00]) for _ in range(4)]))
    mem = section(5, vec([bytes([0x00, 0x01])]))
    exports = section(7, vec([name("echo") + bytes([0x00]) + uleb(2)]))
    bodies = [
        bytes([0x00, 0x20, 0x03, 0x0B]),
        bytes([0x00, 0x41, 0x01, 0x40, 0x00, 0x1A, 0x0B]),
        bytes([0x00, 0x41, 0x00, 0x41, 0x00, 0x41, 0x00, 0x20, 0x01, 0x10, 0x00, 0x0B]),
        bytes([0x00, 0x20, 0x00, 0x1A, 0x0B]),
    ]
    code = section(10, vec([uleb(len(body)) + body for body in bodies]))
    return b"\0asm\x01\0\0\0" + types + funcs + mem + exports + code


def context_outer_module():
    """run() calls the host import env.call_b once."""
    types = section(1, vec([bytes([0x60, 0x00, 0x00])]))
    imp = section(2, vec([name("env") + name("call_b") + bytes([0x00]) + uleb(0)]))
    funcs = section(3, vec([bytes([0x00])]))
    exports = section(7, vec([name("run") + bytes([0x00]) + uleb(1)]))
    body = bytes([0x00, 0x10, 0x00, 0x0B])
    code = section(10, vec([uleb(len(body)) + body]))
    return b"\0asm\x01\0\0\0" + types + imp + funcs + exports + code

def context_inner_module():
    """run() -> i32 { 1 + 2 }"""
    types = section(1, vec([bytes([0x60, 0x00, 0x01, 0x7F])]))
    funcs = section(3, vec([bytes([0x00])]))
    exports = section(7, vec([name("run") + bytes([0x00]) + uleb(0)]))
    body = bytes([0x00, 0x41, 0x01, 0x41, 0x02, 0x6A, 0x0B])
    code = section(10, vec([uleb(len(body)) + body]))
    return b"\0asm\x01\0\0\0" + types + funcs + exports + code

def future_outer_module():
    """start() -> () and resume(i32) -> () without imports."""
    types = section(1, vec([bytes([0x60, 0x00, 0x00]), bytes([0x60, 0x01, 0x7F, 0x00])]))
    funcs = section(3, vec([bytes([0x00]), bytes([0x01])]))
    exports = section(7, vec([
        name("start") + bytes([0x00]) + uleb(0),
        name("resume") + bytes([0x00]) + uleb(1),
    ]))
    bodies = [bytes([0x00, 0x0B]), bytes([0x00, 0x20, 0x00, 0x1A, 0x0B])]
    code = section(10, vec([uleb(len(body)) + body for body in bodies]))
    return b"\0asm\x01\0\0\0" + types + funcs + exports + code

def future_inner_module():
    """poll() returns 0 once, then 1, using a mutable counter."""
    types = section(1, vec([bytes([0x60, 0x00, 0x01, 0x7F])]))
    glob = section(6, vec([bytes([0x7F, 0x01, 0x41, 0x00, 0x0B])]))
    funcs = section(3, vec([bytes([0x00])]))
    exports = section(7, vec([name("poll") + bytes([0x00]) + uleb(0)]))
    body = bytes([
        0x00,
        0x23, 0x00, 0x41, 0x01, 0x6A, 0x24, 0x00,
        0x23, 0x00, 0x41, 0x02, 0x4E,
        0x0B,
    ])
    code = section(10, vec([uleb(len(body)) + body]))
    return b"\0asm\x01\0\0\0" + types + funcs + glob + exports + code

def stream_outer_module():
    """start() -> () without imports."""
    types = section(1, vec([bytes([0x60, 0x00, 0x00])]))
    funcs = section(3, vec([bytes([0x00])]))
    exports = section(7, vec([name("start") + bytes([0x00]) + uleb(0)]))
    body = bytes([0x00, 0x0B])
    code = section(10, vec([uleb(len(body)) + body]))
    return b"\0asm\x01\0\0\0" + types + funcs + exports + code

def stream_inner_module():
    """poll() returns 0 once, then 2 (closed), using a mutable counter."""
    types = section(1, vec([bytes([0x60, 0x00, 0x01, 0x7F])]))
    glob = section(6, vec([bytes([0x7F, 0x01, 0x41, 0x00, 0x0B])]))
    funcs = section(3, vec([bytes([0x00])]))
    exports = section(7, vec([name("poll") + bytes([0x00]) + uleb(0)]))
    body = bytes([
        0x00,
        0x23, 0x00, 0x41, 0x01, 0x6A, 0x24, 0x00,
        0x23, 0x00, 0x41, 0x01, 0x46,
        0x04, 0x7F,
        0x41, 0x00,
        0x05,
        0x41, 0x02,
        0x0B,
        0x0B,
    ])
    code = section(10, vec([uleb(len(body)) + body]))
    return b"\0asm\x01\0\0\0" + types + funcs + glob + exports + code

def overflow_module():
    """run() -> () { f0 calls f1 twice through a 64-layer DAG. }"""
    depth = 64
    types = section(1, vec([bytes([0x60, 0x00, 0x00])]))
    funcs = section(3, vec([bytes([0x00]) for _ in range(depth)]))
    exports = section(7, vec([name("run") + bytes([0x00]) + uleb(0)]))
    bodies = []
    for index in range(depth):
        if index == depth - 1:
            body = bytes([0x00, 0x41, 0x01, 0x1A, 0x0B])
        else:
            target = uleb(index + 1)
            body = bytes([0x00, 0x10, *target, 0x10, *target, 0x0B])
        bodies.append(uleb(len(body)) + body)
    code = section(10, vec(bodies))
    return b"\0asm\x01\0\0\0" + types + funcs + exports + code

def check_strict_patterns(value, location="schema"):
    if isinstance(value, dict):
        for key, item in value.items():
            child = f"{location}.{key}"
            if key == "pattern" and isinstance(item, str) and item.endswith("$"):
                raise ValueError(f"{child}: use (?![\\s\\S]) instead of $ for a strict end")
            check_strict_patterns(item, child)
    elif isinstance(value, list):
        for index, item in enumerate(value):
            check_strict_patterns(item, f"{location}[{index}]")

def run(cli, argv, cwd):
    env = dict(os.environ)
    p = subprocess.run([cli] + argv, cwd=cwd, env=env,
                       stdout=subprocess.PIPE, stderr=subprocess.PIPE)
    return p.returncode, p.stdout.decode("utf-8", "replace"), p.stderr.decode("utf-8", "replace")

def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--cli", default=None)
    ap.add_argument("--schema-dir", default=None)
    ap.add_argument("--work", default=None)
    args = ap.parse_args()

    root = Path(__file__).resolve().parent.parent
    cli = Path(args.cli).resolve() if args.cli else root / "_build/native/debug/build/cmd/liwenfuel/liwenfuel.exe"
    schema_dir = Path(args.schema_dir).resolve() if args.schema_dir else root / "contracts/schemas"
    work = Path(args.work).resolve() if args.work else Path(tempfile.mkdtemp(prefix="lf_schema_"))

    if not cli.exists():
        print(f"schema: FAIL missing CLI {cli}")
        return 1
    try:
        from jsonschema import Draft202012Validator
    except Exception as e:
        print(f"schema: not executed (python3 jsonschema unavailable: {e})")
        return 77

    schemas = {}
    meta_fail = 0
    for path in sorted(schema_dir.glob("*.schema.json")):
        try:
            doc = json.loads(path.read_text(encoding="utf-8"))
            check_strict_patterns(doc, path.name)
            Draft202012Validator.check_schema(doc)
            schemas[path.name] = Draft202012Validator(doc)
        except Exception as e:
            print(f"  SCHEMA {path.name}: FAIL {e}")
            meta_fail += 1
    if meta_fail:
        print(f"schema: FAIL {meta_fail} schema(s) are invalid")
        return 1

    if not work.exists():
        work.mkdir(parents=True)
    (work / "loop.wasm").write_bytes(loop_module())
    (work / "fill.wasm").write_bytes(fill_module())
    (work / "countdown.wasm").write_bytes(bytes.fromhex(
        "0061736d0100000001060160017f017f030201000707010372756e0000"
        "0a1d011b00024003402000450d0141071a200041016b21000c000b0b20000b"
    ))
    (work / "overflow.wasm").write_bytes(overflow_module())
    (work / "malformed.wasm").write_bytes(b"not wasm")
    (work / "contract.json").write_text(json.dumps({
        "schema_version": "contract-description-v1",
        "canonicalization": "wit-canonical-v1",
        "package": {"namespace": "acme", "name": "demo", "version": "1.0.0"},
        "types": [{"name": "point", "definition": "record { x: u32, y: u32 }"}],
        "dependencies": [{"name": "dep:a", "contract_sha256": "1" * 64}],
        "worlds": [{
            "name": "demo",
            "imports": [{"name": "log", "signature": "(string) -> ()"}],
            "exports": [{"name": "run", "signature": "(u32) -> u32"}],
        }],
    }), encoding="utf-8")

    abi_original = work / "abi-guest.wasm"
    abi_original.write_bytes(abi_guest_module())
    abi_metered = work / "abi-guest.metered.wasm"
    rc, _, err = run(cli, ["instrument", str(abi_original), "-o", str(abi_metered), "--json"], root)
    if rc != 0:
        print(f"schema: FAIL could not prepare the abi-meter fixture: {err.strip()[:120]}")
        return 1
    rc, contract_out, err = run(cli, ["contract-id", str(work / "contract.json")], root)
    if rc != 0 or "contract_sha256=" not in contract_out:
        print(f"schema: FAIL could not compute the C0 identity: {err.strip()[:120]}")
        return 1
    contract_sha = contract_out.strip().split("contract_sha256=", 1)[1]
    abi_map = work / "abi-map.json"
    abi_map.write_text(json.dumps({
        "schema_version": "canonical-abi-map-v1",
        "canonicalization": "canonical-abi-map-v1",
        "contract_sha256": contract_sha,
        "abi_version": "canonical-abi-v1",
        "module_sha256": hashlib.sha256(abi_original.read_bytes()).hexdigest(),
        "functions": [
            {"index": 0, "role": "guest-alloc", "label": "cabi_realloc"},
            {"index": 1, "role": "guest-lower", "label": "copy_lower"},
            {"index": 2, "role": "guest-business", "label": "echo"},
            {"index": 3, "role": "guest-post-return", "label": "post_return"},
        ],
    }, indent=2) + "\n", encoding="utf-8")

    gate_original = root / "examples/add.wasm"
    gate_metered = work / "gate-add.metered.wasm"
    rc, _, err = run(cli, ["instrument", str(gate_original), "-o", str(gate_metered)], root)
    if rc != 0:
        print(f"schema: FAIL could not prepare the proof-gate fixture: {err.strip()[:120]}")
        return 1
    gate_proof = work / "gate-coverage.json"
    rc, _, err = run(cli, ["prove", str(gate_original), str(gate_metered), "-o", str(gate_proof)], root)
    if rc != 0:
        print(f"schema: FAIL could not emit the coverage proof: {err.strip()[:120]}")
        return 1
    gate_proof_doc = json.loads(gate_proof.read_text())
    common = ["cost_model_id", "rule_id", "rule_sha256", "ruleset_sha256",
              "support_profile", "support_profile_sha256", "abi_version", "abi_sha256"]
    gate_identities = {key: gate_proof_doc["artifact"][key] for key in common}
    gate_identities.update({
        "enforcement": gate_proof_doc["artifact"]["enforcement"],
        "policy": gate_proof_doc["artifact"]["policy"],
        "emit": gate_proof_doc["artifact"]["emit"],
    })
    gate_policy = work / "gate-policy.json"
    gate_policy.write_text(json.dumps({
        "schema_version": "proof-gate-policy-v1",
        "proposition": "coverage",
        "accepted_formats": ["coverage-v1"],
        "required_identities": gate_identities,
    }, indent=2) + "\n", encoding="utf-8")
    gate_drift = work / "gate-policy-drift.json"
    drift_identities = dict(gate_identities)
    drift_identities["rule_sha256"] = "0" * 64
    gate_drift.write_text(json.dumps({
        "schema_version": "proof-gate-policy-v1",
        "proposition": "coverage",
        "accepted_formats": ["coverage-v1"],
        "required_identities": drift_identities,
    }, indent=2) + "\n", encoding="utf-8")
    gate_broken = work / "gate-policy-broken.json"
    gate_broken.write_text("{not json", encoding="utf-8")
    gate_bound_proof = work / "gate-bound.json"
    gate_bound_original = work / "countdown.wasm"
    rc, _, err = run(cli, ["prove-bound", str(gate_bound_original), "--export", "run",
                           "--param", "0:0:8", "-o", str(gate_bound_proof)], root)
    if rc != 0:
        print(f"schema: FAIL could not emit the bound proof: {err.strip()[:120]}")
        return 1
    bound_doc = json.loads(gate_bound_proof.read_text())
    bound_identities = {key: bound_doc["artifact"][key] for key in common}
    gate_bound_policy = work / "gate-policy-bound.json"
    gate_bound_policy.write_text(json.dumps({
        "schema_version": "proof-gate-policy-v1",
        "proposition": "bound",
        "accepted_formats": ["bound-v1"],
        "required_identities": bound_identities,
    }, indent=2) + "\n", encoding="utf-8")

    boundary_original = root / "examples/add.wasm"
    boundary_metered = work / "boundary-add.metered.wasm"
    rc, _, err = run(cli, ["instrument", str(boundary_original), "-o", str(boundary_metered)], root)
    if rc != 0:
        print(f"schema: FAIL could not prepare the abi-boundary fixture: {err.strip()[:120]}")
        return 1
    boundary_map = work / "boundary-map.json"
    boundary_map.write_text(json.dumps({
        "schema_version": "canonical-abi-map-v1",
        "canonicalization": "canonical-abi-map-v1",
        "contract_sha256": contract_sha,
        "abi_version": "canonical-abi-v1",
        "module_sha256": hashlib.sha256(boundary_original.read_bytes()).hexdigest(),
        "functions": [{"index": 0, "role": "guest-business", "label": "run"}],
    }, indent=2) + "\n", encoding="utf-8")

    context_outer_raw = work / "context-outer.wasm"
    context_outer_raw.write_bytes(context_outer_module())
    context_outer_metered = work / "context-outer.m.wasm"
    rc, _, err = run(cli, ["instrument", str(context_outer_raw), "-o", str(context_outer_metered)], root)
    if rc != 0:
        print(f"schema: FAIL could not prepare the run-context outer fixture: {err.strip()[:120]}")
        return 1
    context_inner_raw = work / "context-inner.wasm"
    context_inner_raw.write_bytes(context_inner_module())
    context_inner_metered = work / "context-inner.m.wasm"
    rc, _, err = run(cli, ["instrument", str(context_inner_raw), "-o", str(context_inner_metered)], root)
    if rc != 0:
        print(f"schema: FAIL could not prepare the run-context inner fixture: {err.strip()[:120]}")
        return 1
    context_job = work / "context-job.json"
    context_job.write_text(json.dumps({
        "schema_version": "invocation-context-v1",
        "budget": "100",
        "outer": {"module": context_outer_metered.name, "export": "run"},
        "inner": {
            "module": context_inner_metered.name,
            "export": "run",
            "import_module": "env",
            "import_field": "call_b",
        },
    }, indent=2) + "\n", encoding="utf-8")
    context_exhaust = work / "context-exhaust.json"
    context_exhaust.write_text(json.dumps({
        "schema_version": "invocation-context-v1",
        "budget": "22",
        "outer": {"module": context_outer_metered.name, "export": "run"},
        "inner": {
            "module": context_inner_metered.name,
            "export": "run",
            "import_module": "env",
            "import_field": "call_b",
        },
    }, indent=2) + "\n", encoding="utf-8")

    future_outer_raw = work / "future-outer.wasm"
    future_outer_raw.write_bytes(future_outer_module())
    future_outer_metered = work / "future-outer.m.wasm"
    rc, _, err = run(cli, ["instrument", str(future_outer_raw), "-o", str(future_outer_metered)], root)
    if rc != 0:
        print(f"schema: FAIL could not prepare the run-future outer fixture: {err.strip()[:120]}")
        return 1
    future_inner_raw = work / "future-inner.wasm"
    future_inner_raw.write_bytes(future_inner_module())
    future_inner_metered = work / "future-inner.m.wasm"
    rc, _, err = run(cli, ["instrument", str(future_inner_raw), "-o", str(future_inner_metered)], root)
    if rc != 0:
        print(f"schema: FAIL could not prepare the run-future inner fixture: {err.strip()[:120]}")
        return 1
    future_job = work / "future-job.json"
    future_job.write_text(json.dumps({
        "schema_version": "future-context-v1",
        "budget": "1000",
        "max_polls": 4,
        "outer": {"module": future_outer_metered.name, "start": "start", "resume": "resume"},
        "inner": {"module": future_inner_metered.name, "poll": "poll"},
    }, indent=2) + "\n", encoding="utf-8")
    future_exhaust = work / "future-exhaust.json"
    future_exhaust.write_text(json.dumps({
        "schema_version": "future-context-v1",
        "budget": "1",
        "max_polls": 4,
        "outer": {"module": future_outer_metered.name, "start": "start", "resume": "resume"},
        "inner": {"module": future_inner_metered.name, "poll": "poll"},
    }, indent=2) + "\n", encoding="utf-8")
    future_cancel = work / "future-cancel.json"
    future_cancel.write_text(json.dumps({
        "schema_version": "future-context-v1",
        "budget": "1000",
        "max_polls": 4,
        "cancel_after_pending": 1,
        "release": True,
        "outer": {"module": future_outer_metered.name, "start": "start", "resume": "resume"},
        "inner": {"module": future_inner_metered.name, "poll": "poll"},
    }, indent=2) + "\n", encoding="utf-8")
    future_bad_job = work / "future-bad-job.json"
    future_bad_job.write_text(json.dumps({
        "schema_version": "future-context-v2",
        "budget": "1000",
        "outer": {"module": future_outer_metered.name, "start": "start", "resume": "resume"},
        "inner": {"module": future_inner_metered.name, "poll": "poll"},
    }, indent=2) + "\n", encoding="utf-8")

    stream_outer_raw = work / "stream-outer.wasm"
    stream_outer_raw.write_bytes(stream_outer_module())
    stream_outer_metered = work / "stream-outer.m.wasm"
    rc, _, err = run(cli, ["instrument", str(stream_outer_raw), "-o", str(stream_outer_metered)], root)
    if rc != 0:
        print(f"schema: FAIL could not prepare the run-stream outer fixture: {err.strip()[:120]}")
        return 1
    stream_inner_raw = work / "stream-inner.wasm"
    stream_inner_raw.write_bytes(stream_inner_module())
    stream_inner_metered = work / "stream-inner.m.wasm"
    rc, _, err = run(cli, ["instrument", str(stream_inner_raw), "-o", str(stream_inner_metered)], root)
    if rc != 0:
        print(f"schema: FAIL could not prepare the run-stream inner fixture: {err.strip()[:120]}")
        return 1
    stream_job = work / "stream-job.json"
    stream_job.write_text(json.dumps({
        "schema_version": "stream-context-v1",
        "budget": "1000",
        "max_polls": 4,
        "outer": {"module": stream_outer_metered.name, "start": "start"},
        "inner": {"module": stream_inner_metered.name, "poll": "poll"},
    }, indent=2) + "\n", encoding="utf-8")
    stream_exhaust = work / "stream-exhaust.json"
    stream_exhaust.write_text(json.dumps({
        "schema_version": "stream-context-v1",
        "budget": "1",
        "max_polls": 4,
        "outer": {"module": stream_outer_metered.name, "start": "start"},
        "inner": {"module": stream_inner_metered.name, "poll": "poll"},
    }, indent=2) + "\n", encoding="utf-8")
    stream_cancel = work / "stream-cancel.json"
    stream_cancel.write_text(json.dumps({
        "schema_version": "stream-context-v1",
        "budget": "1000",
        "max_polls": 4,
        "cancel_after_pending": 1,
        "release": True,
        "outer": {"module": stream_outer_metered.name, "start": "start"},
        "inner": {"module": stream_inner_metered.name, "poll": "poll"},
    }, indent=2) + "\n", encoding="utf-8")
    stream_bad_job = work / "stream-bad-job.json"
    stream_bad_job.write_text(json.dumps({
        "schema_version": "stream-context-v2",
        "budget": "1000",
        "outer": {"module": stream_outer_metered.name, "start": "start"},
        "inner": {"module": stream_inner_metered.name, "poll": "poll"},
    }, indent=2) + "\n", encoding="utf-8")

    component_artifact = work / "component.bin"
    component_artifact.write_bytes(
        b"\0asm\x0d\0\x01\0"
        + section(1, context_outer_metered.read_bytes())
        + section(1, context_inner_metered.read_bytes())
    )
    component_job = work / "component-job.json"
    component_job.write_text(json.dumps({
        "schema_version": "component-receipt-job-v1",
        "component": component_artifact.name,
        "contract": "contract.json",
        "canonical_abi_version": "canonical-abi-v1",
        "outer": {
            "name": "a",
            "module": context_outer_metered.name,
            "original": context_outer_raw.name,
            "export": "run",
        },
        "inner": {
            "name": "b",
            "module": context_inner_metered.name,
            "original": context_inner_raw.name,
            "export": "run",
        },
        "wiring": {"import_module": "env", "import_field": "call_b"},
    }, indent=2) + "\n", encoding="utf-8")
    component_receipt = work / "component.receipt.json"
    rc, _, err = run(cli, ["component-receipt", str(component_job),
                           "-o", str(component_receipt)], root)
    if rc != 0 or not component_receipt.exists():
        print(f"schema: FAIL could not prepare the component receipt fixture: {err.strip()[:120]}")
        return 1
    component_bad_job = work / "component-bad-job.json"
    component_bad_job.write_text(json.dumps({
        "schema_version": "component-receipt-job-v2",
        "component": component_artifact.name,
        "contract": "contract.json",
        "canonical_abi_version": "canonical-abi-v1",
        "outer": {
            "name": "a",
            "module": context_outer_metered.name,
            "original": context_outer_raw.name,
            "export": "run",
        },
        "inner": {
            "name": "b",
            "module": context_inner_metered.name,
            "original": context_inner_raw.name,
            "export": "run",
        },
        "wiring": {"import_module": "env", "import_field": "call_b"},
    }, indent=2) + "\n", encoding="utf-8")

    gc_struct = work / "gc-struct.wasm"
    gc_struct.write_bytes(gc_struct_module())
    gc_cast = work / "gc-cast.wasm"
    gc_cast.write_bytes(gc_cast_module())
    gc_rec = work / "gc-rec.wasm"
    gc_rec.write_bytes(gc_rec_module())
    gc_inv = work / "gc-inventory.wasm"
    gc_inv.write_bytes(gc_inventory_module())
    gc_type_ok = work / "gc-type-check-valid.wasm"
    gc_type_ok.write_bytes(gc_type_check_valid_module())
    gc_type_bad = work / "gc-type-check-invalid.wasm"
    gc_type_bad.write_bytes(gc_type_check_invalid_module())
    gc_metered = work / "gc-cast.metered.wasm"
    gc_instrument_report = work / "gc-cast.instrument.json"
    rc, _, err = run(cli, ["gc-instrument", str(gc_cast), "-o", str(gc_metered),
                           "--report", str(gc_instrument_report)], root)
    if rc != 0:
        print(f"schema: FAIL could not prepare the gc-instrument fixture: {err.strip()[:120]}")
        return 1
    gc_call = work / "gc-call.wasm"
    gc_call.write_bytes(gc_call_module())
    gc_call_metered = work / "gc-call.metered.wasm"
    rc, _, err = run(cli, ["gc-instrument", str(gc_call), "-o", str(gc_call_metered)], root)
    if rc != 0:
        print(f"schema: FAIL could not prepare the gc call fixture: {err.strip()[:120]}")
        return 1
    gc_if = work / "gc-if.wasm"
    gc_if.write_bytes(gc_if_module())
    gc_if_metered = work / "gc-if.metered.wasm"
    rc, _, err = run(cli, ["gc-instrument", str(gc_if), "-o", str(gc_if_metered)], root)
    if rc != 0:
        print(f"schema: FAIL could not prepare the gc if fixture: {err.strip()[:120]}")
        return 1
    gc_loop = work / "gc-loop.wasm"
    gc_loop.write_bytes(gc_loop_module())
    gc_loop_metered = work / "gc-loop.metered.wasm"
    rc, _, err = run(cli, ["gc-instrument", str(gc_loop), "-o", str(gc_loop_metered)], root)
    if rc != 0:
        print(f"schema: FAIL could not prepare the gc loop fixture: {err.strip()[:120]}")
        return 1
    gc_bounded = work / "gc-bounded-loop.wasm"
    gc_bounded.write_bytes(gc_bounded_loop_module())
    gc_bounded_metered = work / "gc-bounded-loop.metered.wasm"
    rc, _, err = run(cli, ["gc-instrument", str(gc_bounded), "-o", str(gc_bounded_metered)], root)
    if rc != 0:
        print(f"schema: FAIL could not prepare the gc bounded-loop fixture: {err.strip()[:120]}")
        return 1
    gc_erased = work / "gc-cast.erased.wasm"
    rc, _, err = run(cli, ["gc-erase", str(gc_metered), "-o", str(gc_erased)], root)
    if rc != 0:
        print(f"schema: FAIL could not prepare the gc-erase fixture: {err.strip()[:120]}")
        return 1
    gc_v2_source = "examples/moonbit_gc/probe.wasm"
    gc_v2_metered = work / "gc-probe-v2.metered.wasm"
    gc_v2_report = work / "gc-probe-v2.instrument.json"
    rc, _, err = run(cli, ["gc-instrument", gc_v2_source, "--profile",
                           "gc-restricted-2", "-o", str(gc_v2_metered),
                           "--report", str(gc_v2_report)], root)
    if rc != 0:
        print(f"schema: FAIL could not prepare the gc v2 fixture: {err.strip()[:120]}")
        return 1

    gc_v2_receipt = work / "gc-probe-v2.receipt.json"
    rc, _, err = run(cli, ["gc-run", gc_v2_source, str(gc_v2_metered), "--profile",
                           "gc-restricted-2", "--export", "_start", "--engine", "v8",
                           "--receipt", str(gc_v2_receipt), "--json"], root)
    if rc != 0 or not gc_v2_receipt.exists():
        print(f"schema: FAIL could not prepare the gc receipt fixture: {err.strip()[:120]}")
        return 1

    cases = []
    def add(case, argv, schema, expected_rc=0):
        cases.append((case, argv, schema, expected_rc))

    add("instrument", ["instrument", "examples/add.wasm", "--json", "-o", str(work / "add.metered.wasm")], "instrument-report.schema.json")
    add("verify", ["verify", str(work / "add.metered.wasm"), "--original", "examples/add.wasm", "--json"], "verify-report.schema.json")
    add("verify-rejected", ["verify", "examples/add.wasm", "--json"], "verify-report.schema.json", expected_rc=3)
    add("verify-malformed", ["verify", str(work / "malformed.wasm"), "--json"], "verify-report.schema.json", expected_rc=3)
    add("receipt-status", ["receipt-status", str(work / "add.metered.wasm"), "--original", "examples/add.wasm", "--json"], "receipt-status.schema.json")
    add("bound-bounded", ["bound", "examples/add.wasm", "--export", "run", "--json"], "bound-report.schema.json")
    add("bound-unbounded", ["bound", str(work / "loop.wasm"), "--json"], "bound-report.schema.json")
    add("bound-overflow", ["bound", str(work / "overflow.wasm"), "--json"], "bound-report.schema.json")
    add("bound-conditional", ["bound", str(work / "fill.wasm"), "--symbolic", "--param", "0:0:1024", "--export", "run", "--json"], "bound-report.schema.json")
    countdown = str(work / "countdown.wasm")
    countdown_claim = str(work / "countdown-claim.json")
    countdown_metered = str(work / "countdown.metered.wasm")
    add("bound-countdown", ["bound", countdown, "--export", "run", "--symbolic", "--param", "0:0:8", "--json", "--report", countdown_claim], "bound-report.schema.json")
    add("bound-unproven-countdown", ["bound", str(work / "loop.wasm"), "--symbolic", "--export", "run", "--json"], "bound-report.schema.json", expected_rc=1)
    add("instrument-countdown", ["instrument", countdown, "-o", countdown_metered, "--json"], "instrument-report.schema.json")
    admission = ["run", countdown_metered, "--original", countdown, "--under-bound", countdown_claim,
                 "--engine", "v8", "--invoke", "run", "--arg", "3", "--admission-only", "--json"]
    add("admit-countdown", [*admission, "--fuel", "41"], "bound-admission.schema.json")
    add("reject-countdown-budget", [*admission, "--fuel", "40"], "bound-admission.schema.json", expected_rc=20)
    add("inspect", ["inspect", "examples/add.wasm", "--json"], "inspect-report.schema.json")
    add("inspect-analysis", ["inspect", "examples/add.wasm", "--analysis", "--json"], "inspect-report.schema.json")
    add("inspect-analysis-dynamic", ["inspect", str(work / "fill.wasm"), "--analysis", "--json"], "inspect-report.schema.json")
    add("cost-table", ["cost-table", "--json"], "cost-table.schema.json")
    add("spec", ["spec"], "spec.schema.json")
    add("contract-id", ["contract-id", str(work / "contract.json"), "--json"], "contract-report.schema.json")
    add("abi-meter", ["abi-meter", str(abi_original), str(abi_metered), str(work / "contract.json"), str(abi_map), "--json"], "canonical-abi-report.schema.json")
    add("proof-gate-coverage", ["proof-gate", str(gate_policy), str(gate_proof),
                                str(gate_original), str(gate_metered), "--json"],
        "proof-gate-report.schema.json")
    add("proof-gate-bound", ["proof-gate", str(gate_bound_policy), str(gate_bound_proof),
                             str(gate_bound_original), "--json"],
        "proof-gate-report.schema.json")
    add("proof-gate-rejected", ["proof-gate", str(gate_drift), str(gate_proof),
                                str(gate_original), str(gate_metered), "--json"],
        "proof-gate-report.schema.json", expected_rc=3)
    add("proof-gate-malformed-policy", ["proof-gate", str(gate_broken), str(gate_proof),
                                       str(gate_original), str(gate_metered), "--json"],
        "proof-gate-error.schema.json", expected_rc=2)
    add("abi-boundary", ["abi-boundary", str(boundary_original), str(boundary_metered),
                          str(work / "contract.json"), str(boundary_map),
                          "--export", "run", "--fuel", "100", "--json"],
        "canonical-abi-boundary.schema.json")
    add("abi-boundary-rejected", ["abi-boundary", str(boundary_original), str(boundary_metered),
                                   str(work / "contract.json"), str(boundary_map),
                                   "--export", "run", "--fuel", "1", "--json"],
        "canonical-abi-boundary.schema.json", expected_rc=3)
    add("run-context", ["run-context", str(context_job), "--json"],
        "invocation-context-report.schema.json")
    add("run-context-exhausted", ["run-context", str(context_exhaust), "--json"],
        "invocation-context-report.schema.json", expected_rc=20)
    add("run-future", ["run-future", str(future_job), "--json"],
        "future-context-report.schema.json")
    add("run-future-exhausted", ["run-future", str(future_exhaust), "--json"],
        "future-context-report.schema.json", expected_rc=20)
    add("run-future-cancelled", ["run-future", str(future_cancel), "--json"],
        "future-context-report.schema.json")
    add("run-future-error", ["run-future", str(future_bad_job), "--json"],
        "future-context-error.schema.json", expected_rc=6)
    add("run-stream", ["run-stream", str(stream_job), "--json"],
        "stream-context-report.schema.json")
    add("run-stream-exhausted", ["run-stream", str(stream_exhaust), "--json"],
        "stream-context-report.schema.json", expected_rc=20)
    add("run-stream-cancelled", ["run-stream", str(stream_cancel), "--json"],
        "stream-context-report.schema.json")
    add("run-stream-error", ["run-stream", str(stream_bad_job), "--json"],
        "stream-context-error.schema.json", expected_rc=6)
    add("gc-profile", ["gc-profile", "--json"], "gc-profile.schema.json")
    add("gc-profile-v1", ["gc-profile", "--profile", "gc-restricted-1", "--json"],
        "gc-profile.schema.json")
    add("gc-cost", ["gc-cost", "--json"], "gc-cost-model.schema.json")
    add("gc-cost-v1", ["gc-cost", "--profile", "gc-restricted-1", "--json"],
        "gc-cost-model.schema.json")
    add("gc-cost-sites", ["gc-cost-sites", "examples/moonbit_gc/probe.wasm", "--json"],
        "gc-cost-sites.schema.json")
    add("gc-precharge-plan", ["gc-precharge-plan", "examples/moonbit_gc/probe.wasm",
        "--json"], "gc-precharge-plan.schema.json")
    add("gc-check-precharge-plan", ["gc-check-precharge-plan",
        "examples/moonbit_gc/probe.wasm", "--json"],
        "gc-precharge-check.schema.json")
    add("gc-check-cost-sites", ["gc-check-cost-sites", "examples/moonbit_gc/probe.wasm",
        "--json"], "gc-cost-sites-check.schema.json")
    add("gc-cost-check", ["gc-check-cost", "--json"], "gc-cost-recheck.schema.json")
    add("gc-cost-check-v1", ["gc-check-cost", "--profile", "gc-restricted-1", "--json"],
        "gc-cost-recheck.schema.json")
    add("gc-metering-plan", ["gc-metering-plan", "examples/moonbit_gc/probe.wasm", "--json"],
        "gc-metering-plan.schema.json")
    add("gc-metering-plan-v1", ["gc-metering-plan", str(gc_cast), "--profile",
        "gc-restricted-1", "--json"], "gc-metering-plan.schema.json")
    add("gc-plan-check", ["gc-check-plan", "examples/moonbit_gc/probe.wasm", "--json"],
        "gc-plan-check.schema.json")
    add("gc-plan-check-v1", ["gc-check-plan", str(gc_cast), "--profile",
        "gc-restricted-1", "--json"], "gc-plan-check.schema.json")
    add("gc-inventory-check", ["gc-check-inventory", "examples/moonbit_gc/probe.wasm", "--json"],
        "gc-inventory-check.schema.json")
    add("gc-inventory-check-v1", ["gc-check-inventory", str(gc_cast), "--profile",
        "gc-restricted-1", "--json"], "gc-inventory-check.schema.json")
    add("gc-instrument", ["gc-instrument", str(gc_cast), "-o", str(gc_metered),
        "--report", str(gc_instrument_report), "--json"],
        "gc-instrument.schema.json")
    add("gc-instrument-check", ["gc-check-instrument", str(gc_cast), str(gc_metered),
        "--report", str(gc_instrument_report), "--json"],
        "gc-instrument-check.schema.json")
    add("gc-instrument-check-mismatch", ["gc-check-instrument", str(gc_cast),
        str(gc_erased), "--json"], "gc-instrument-check.schema.json",
        expected_rc=3)
    add("gc-instrument-v2", ["gc-instrument", gc_v2_source, "--profile",
        "gc-restricted-2", "-o", str(gc_v2_metered),
        "--report", str(gc_v2_report), "--json"],
        "gc-instrument-v2.schema.json")
    add("gc-instrument-check-v2", ["gc-check-instrument", gc_v2_source,
        str(gc_v2_metered), "--profile", "gc-restricted-2", "--json"],
        "gc-instrument-check-v2.schema.json")
    add("gc-run-v2-v8", ["gc-run", gc_v2_source, str(gc_v2_metered),
        "--profile", "gc-restricted-2", "--export", "_start", "--engine", "v8",
        "--json"], "gc-run-report-v3.schema.json")
    add("gc-check-receipt", ["gc-check-receipt", str(gc_v2_receipt), gc_v2_source,
        str(gc_v2_metered), "--json"], "gc-receipt-check.schema.json")
    add("gc-run-v8", ["gc-run", str(gc_cast), str(gc_metered), "--export", "run",
        "--engine", "v8", "--json"], "gc-run-report-v2.schema.json")
    add("gc-run-v8-exhausted", ["gc-run", str(gc_cast), str(gc_metered), "--export",
        "run", "--engine", "v8", "--fuel", "1", "--json"],
        "gc-run-report-v2.schema.json")
    add("gc-run-both", ["gc-run", str(gc_cast), str(gc_metered), "--export", "run",
        "--engine", "both", "--json"], "gc-run-report-v2.schema.json")
    add("gc-run-call-graph", ["gc-run", str(gc_call), str(gc_call_metered),
        "--export", "run", "--engine", "v8", "--json"],
        "gc-run-report-v2.schema.json")
    add("gc-run-branch-graph", ["gc-run", str(gc_if), str(gc_if_metered),
        "--export", "run", "--engine", "v8", "--json"],
        "gc-run-report-v2.schema.json")
    add("gc-run-control-flow", ["gc-run", str(gc_loop), str(gc_loop_metered),
        "--export", "run", "--engine", "v8", "--json"],
        "gc-run-report-v2.schema.json")
    add("gc-run-bounded-loop", ["gc-run", str(gc_bounded), str(gc_bounded_metered),
        "--export", "run", "--engine", "v8", "--json"],
        "gc-run-report-v2.schema.json")
    add("gc-graph-check", ["gc-check-graph", "examples/moonbit_gc/probe.wasm", "--json"],
        "gc-graph-check.schema.json")
    add("gc-admit-core", ["gc-admit", "examples/add.wasm", "--json"],
        "gc-admission.schema.json")
    add("gc-admit-rejected", ["gc-admit", str(gc_struct), "--json"],
        "gc-admission.schema.json", expected_rc=3)
    add("gc-admit-accepted-analysis",
        ["gc-admit", str(gc_cast), "--profile", "gc-restricted-1", "--json"],
        "gc-admission.schema.json")
    add("gc-type-graph-core", ["gc-type-graph", "examples/add.wasm", "--json"],
        "gc-type-graph.schema.json")
    add("gc-type-graph-rec", ["gc-type-graph", str(gc_rec), "--json"],
        "gc-type-graph.schema.json")
    add("gc-type-check-valid", ["gc-type-check", str(gc_type_ok), "--json"],
        "gc-type-check.schema.json")
    add("gc-type-check-invalid", ["gc-type-check", str(gc_type_bad), "--json"],
        "gc-type-check.schema.json", expected_rc=3)
    add("gc-check-type-valid", ["gc-check-type", str(gc_type_ok), "--json"],
        "gc-type-recheck.schema.json")
    add("gc-check-type-invalid", ["gc-check-type", str(gc_type_bad), "--json"],
        "gc-type-recheck.schema.json")
    add("gc-inventory-core", ["gc-inventory", "examples/add.wasm", "--json"],
        "gc-instruction-inventory.schema.json")
    add("gc-inventory-observed", ["gc-inventory", str(gc_inv), "--json"],
        "gc-instruction-inventory.schema.json")
    add("gc-inventory-analysis", ["gc-inventory", str(gc_cast), "--profile",
        "gc-restricted-1", "--json"], "gc-instruction-inventory.schema.json")
    add("component-receipt", ["component-receipt", str(component_job), "--json"],
        "component-receipt.schema.json")
    gc_bound_static = work / "gc-bound-static.wasm"
    gc_bound_static.write_bytes(bytes.fromhex(
        "0061736d010000000109025e7f006000016400030201010707010372756e00"
        "000a0e010c00410141024103fb0800030b000b046e616d65040401000161"))
    gc_bound_dynamic = work / "gc-bound-dynamic.wasm"
    gc_bound_dynamic.write_bytes(bytes.fromhex(
        "0061736d010000000109025e7f0060017f017f030201010707010372756e00"
        "000a0d010b0041002000fb0600fb0f0b0013046e616d65020601000100016e"
        "040401000161"))
    add("gc-bound-static", ["gc-bound", str(gc_bound_static), "--json"],
        "gc-bound.schema.json")
    gc_bound_metered = work / "gc-bound-static.metered.wasm"
    rc, _, err = run(cli, ["gc-instrument", str(gc_bound_static), "--profile",
                           "gc-restricted-2", "-o", str(gc_bound_metered)], root)
    if rc != 0:
        print(f"schema: FAIL could not prepare the gc static-bound fixture: {err.strip()[:120]}")
        return 1
    add("gc-run-static-bound",
        ["gc-run", str(gc_bound_static), str(gc_bound_metered), "--export", "run",
         "--profile", "gc-restricted-2", "--fuel", "9", "--engine", "v8", "--json"],
        "gc-run-report-v3.schema.json")
    gc_bound_acyclic = work / "gc-bound-acyclic.wasm"
    gc_bound_acyclic.write_bytes(bytes.fromhex(
        "0061736d01000000010401600000030201000707010372756e00000a0e010c00"
        "0240d070fb14700d000b0b"))
    add("gc-bound-acyclic", ["gc-bound", str(gc_bound_acyclic), "--json"],
        "gc-bound.schema.json")
    gc_bound_acyclic_metered = work / "gc-bound-acyclic.metered.wasm"
    rc, _, err = run(cli, ["gc-instrument", str(gc_bound_acyclic), "--profile",
                           "gc-restricted-2", "-o", str(gc_bound_acyclic_metered)], root)
    if rc != 0:
        print(f"schema: FAIL could not prepare the gc acyclic-bound fixture: {err.strip()[:120]}")
        return 1
    add("gc-run-acyclic-bound",
        ["gc-run", str(gc_bound_acyclic), str(gc_bound_acyclic_metered),
         "--export", "run", "--profile", "gc-restricted-2", "--fuel", "100",
         "--engine", "v8", "--json"],
        "gc-run-report-v3.schema.json")
    gc_bound_call = work / "gc-bound-call.wasm"
    gc_bound_call.write_bytes(bytes.fromhex(
        "0061736d0100000001040160000003030200000707010372756e00000a0f020400"
        "10010b0800d070fb14701a0b"))
    add("gc-bound-call", ["gc-bound", str(gc_bound_call), "--json"],
        "gc-bound.schema.json")
    gc_bound_call_metered = work / "gc-bound-call.metered.wasm"
    rc, _, err = run(cli, ["gc-instrument", str(gc_bound_call), "--profile",
                           "gc-restricted-2", "-o", str(gc_bound_call_metered)], root)
    if rc != 0:
        print(f"schema: FAIL could not prepare the gc call-bound fixture: {err.strip()[:120]}")
        return 1
    add("gc-run-call-bound",
        ["gc-run", str(gc_bound_call), str(gc_bound_call_metered),
         "--export", "run", "--profile", "gc-restricted-2", "--fuel", "9",
         "--engine", "v8", "--json"],
        "gc-run-report-v3.schema.json")
    add("gc-bound-unbounded", ["gc-bound", str(gc_bound_dynamic), "--json"],
        "gc-bound.schema.json", expected_rc=3)
    add("component-graph", ["component-inspect",
                            "examples/component/moonbit-add.component.wasm", "--json"],
        "component-graph.schema.json")
    component_fixture = Path("examples/component/moonbit-add.component.wasm")
    component_tampered = work / "moonbit-add.tampered.component.wasm"
    component_bytes = bytearray(component_fixture.read_bytes())
    component_bytes[0x45] ^= 0x01
    component_tampered.write_bytes(bytes(component_bytes))
    add("component-graph-diff-identical",
        ["component-check", str(component_fixture), str(component_fixture), "--json"],
        "component-graph-diff.schema.json")
    add("component-graph-diff-changed",
        ["component-check", str(component_fixture), str(component_tampered), "--json"],
        "component-graph-diff.schema.json", expected_rc=3)
    add("check-component-receipt", ["check-component-receipt", str(component_receipt),
                                    str(component_job), "--json"],
        "component-receipt-check.schema.json")
    add("component-receipt-error", ["component-receipt", str(component_bad_job), "--json"],
        "component-receipt-error.schema.json", expected_rc=6)
    add("capabilities", ["capabilities"], "capabilities.schema.json")
    add("identity-manifest", ["identity-manifest", "--json"], "identity-manifest.schema.json")
    add("identity-compat", ["check-identity", "tests/vectors/identity/identity-manifest-v1.json", "--json"],
        "identity-compat.schema.json")
    add("run", ["run", str(work / "add.metered.wasm"), "--invoke", "run", "--engine", "v8", "--fuel", "100", "--json"], "run-report.schema.json")
    add("run-wasm5", ["run", str(work / "add.metered.wasm"), "--invoke", "run", "--engine", "wasm5", "--json"], "run-report.schema.json")
    add("conform", ["conform", "--vectors", "tests/conform", "--json"], "conform-report.schema.json")
    add("conformance", ["conformance", "--vectors", "tests/lab_vectors", "--json"], "conformance-report.schema.json")

    have_node = shutil.which("node") is not None
    have_wasm5 = bool(os.environ.get("LIWENFUEL_WASM5"))
    failures = []
    if have_node:
        lv = work / "levels"
        rc, out, err = run(sys.executable, [str(root / "tests/levels/gen_levels.py"), str(lv), str(cli)], root)
        if rc != 0 or not lv.exists():
            failures.append(("conformance-levels", f"generator exit={rc}; stderr={err.strip()[:120]}"))
        else:
            add("conformance-levels", ["conformance-levels", "--vectors", str(lv), "--json"], "conformance-levels.schema.json")

    skipped = []
    validated = 0
    valid_docs = {}
    if not have_node:
        skipped.append(("conformance-levels", "node unavailable"))
    for case, argv, schema_name, expected_rc in cases:
        if case in ("conform", "conformance") and not have_wasm5:
            skipped.append((case, "LIWENFUEL_WASM5 unset"))
            continue
        if case == "run" and not have_node:
            skipped.append((case, "node unavailable"))
            continue
        if case.startswith("run-context") and not have_node:
            skipped.append((case, "node unavailable"))
            continue
        if case.startswith("run-future") and not have_node:
            skipped.append((case, "node unavailable"))
            continue
        if case.startswith("run-stream") and not have_node:
            skipped.append((case, "node unavailable"))
            continue
        if case == "run-wasm5" and not have_wasm5:
            skipped.append((case, "LIWENFUEL_WASM5 unset"))
            continue
        if case.startswith("gc-run") and not have_node:
            skipped.append((case, "node unavailable"))
            continue
        if case == "gc-run-both" and not have_wasm5:
            skipped.append((case, "LIWENFUEL_WASM5 unset"))
            continue
        if case == "conformance-levels" and not have_node:
            skipped.append((case, "node unavailable"))
            continue
        rc, out, err = run(cli, argv, root)
        if rc != expected_rc:
            failures.append((case, f"exit={rc}, expected {expected_rc}; stderr={err.strip()[:120]}"))
            continue
        if not out.strip():
            failures.append((case, f"empty stdout (exit={rc}, stderr={err.strip()[:120]})"))
            continue
        try:
            doc = json.loads(out)
        except Exception as e:
            failures.append((case, f"stdout is not JSON: {e}"))
            continue
        errors = sorted(schemas[schema_name].iter_errors(doc), key=lambda e: list(e.path))
        if errors:
            failures.append((case, "; ".join(f"{list(e.path)}: {e.message}" for e in errors[:4])))
            continue
        print(f"  {case}: ok ({schema_name})")
        valid_docs[case] = (doc, schema_name)
        validated += 1

    if "identity-manifest" in valid_docs and "capabilities" in valid_docs:
        manifest_doc = valid_docs["identity-manifest"][0]
        capabilities_doc = valid_docs["capabilities"][0]
        manifest_adapters = {a["id"]: a for a in manifest_doc["adapters"]}
        drift = []
        for entry in capabilities_doc["adapters"]:
            adapter_id = entry["adapter_id"]
            caps = entry["capabilities"]
            row = manifest_adapters.get(adapter_id)
            if row is None:
                drift.append(f"{adapter_id}: missing")
                continue
            for field, value in caps.items():
                if row.get(field) != value:
                    drift.append(f"{adapter_id}.{field}: {row.get(field)} != {value}")
        if drift:
            failures.append(("identity-manifest-adapters", "; ".join(drift[:4])))
        else:
            print("  identity-manifest-adapters: ok (matches capabilities)")
            validated += 1

    job_schema = schemas.get("future-context-job.schema.json")
    if job_schema is not None and future_job.exists():
        errors = list(job_schema.iter_errors(json.loads(future_job.read_text())))
        if errors:
            failures.append(("future-context-job", "; ".join(f"{list(e.path)}: {e.message}" for e in errors[:4])))
        else:
            print("  future-context-job: ok (future-context-job.schema.json)")
            validated += 1

    stream_job_schema = schemas.get("stream-context-job.schema.json")
    if stream_job_schema is not None and stream_job.exists():
        errors = list(stream_job_schema.iter_errors(json.loads(stream_job.read_text())))
        if errors:
            failures.append(("stream-context-job", "; ".join(f"{list(e.path)}: {e.message}" for e in errors[:4])))
        else:
            print("  stream-context-job: ok (stream-context-job.schema.json)")
            validated += 1

    negative_controls = 0
    for case, field in (
        ("verify", "erased_sha256"),
        ("verify-rejected", "violation_code"),
    ):
        if case not in valid_docs:
            continue
        doc, actual_schema = valid_docs[case]
        negative = json.loads(json.dumps(doc))
        if field == "erased_sha256":
            negative[field] += "\n"
        else:
            negative["violations"][0]["code"] += "\n"
        if not list(schemas[actual_schema].iter_errors(negative)):
            failures.append((f"{case}-{field}-trailing-newline", "schema accepted a trailing newline"))
        else:
            print(f"  {case}-{field}-trailing-newline: ok (rejected)")
            negative_controls += 1

    for case, why in skipped:
        print(f"  {case}: not executed ({why})")
    if failures:
        for case, why in failures:
            print(f"  {case}: FAIL {why}")
        print(f"schema: FAIL {len(failures)} case(s)")
        return 1
    print(f"schema: {validated} case(s) validated, {negative_controls} strict-pattern negative control(s), {len(skipped)} not executed")
    if skipped:
        return 77
    return 0

if __name__ == "__main__":
    sys.exit(main())
