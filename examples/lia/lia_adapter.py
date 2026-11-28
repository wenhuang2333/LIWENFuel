#!/usr/bin/env python3
"""LIA 0.1 reference adapter: map LIWENFuel and a second tool into one view.

The second source is deliberately a small reference instruction counter built
on `wasm-tools dump`, not a product and not a claim of adoption. Its cost model
(1 per instruction) is different from cost-v1, so the adapter reports the
module identity as identical, the rule identity as different, and fuel values
as not comparable.

Usage:
  python3 examples/lia/lia_adapter.py --module examples/add.wasm \
      --cli _build/native/debug/build/cmd/liwenfuel/liwenfuel.exe \
      --wasm-tools temp/tools/cargo-bin/bin/wasm-tools \
      --out docs/evidence/lia-example.json
"""
import argparse
import hashlib
import json
import re
import subprocess
import sys
import tempfile
from pathlib import Path

def run(cmd):
    p = subprocess.run(cmd, stdout=subprocess.PIPE, stderr=subprocess.PIPE)
    return p.returncode, p.stdout.decode("utf-8", "replace"), p.stderr.decode("utf-8", "replace")

def count_instructions(dump_text):
    in_func = False
    count = 0
    opcodes = {}
    for line in dump_text.splitlines():
        if line.startswith("===="):
            in_func = "func" in line
            continue
        if not in_func or "|" not in line:
            continue
        parts = [p.strip() for p in line.split("|")]
        if len(parts) < 3:
            continue
        mnemonic = parts[2].split()[0]
        if mnemonic in ("size", "of", "local", "blocks") or mnemonic[0].isdigit():
            continue
        count += 1
        opcodes[mnemonic] = opcodes.get(mnemonic, 0) + 1
    return count, opcodes

def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--module", required=True)
    ap.add_argument("--cli", required=True)
    ap.add_argument("--wasm-tools", required=True)
    ap.add_argument("--out", required=True)
    args = ap.parse_args()

    module = Path(args.module)
    data = module.read_bytes()
    mod_sha = hashlib.sha256(data).hexdigest()

    rc, spec_text, _ = run([args.cli, "spec"])
    spec = json.loads(spec_text) if rc == 0 else {}
    rc, bound_text, _ = run([args.cli, "bound", str(module), "--json"])
    bound = json.loads(bound_text) if rc == 0 else {}
    rc, caps_text, _ = run([args.cli, "capabilities"])
    caps = json.loads(caps_text) if rc == 0 else {}
    with tempfile.TemporaryDirectory(prefix="lia-") as td:
        metered = str(Path(td) / "module.metered.wasm")
        irc, instr_text, _ = run([args.cli, "instrument", str(module), "-o", metered, "--json"])
        instrument = json.loads(instr_text) if irc == 0 else {}
        vrc, verify_text, _ = run([args.cli, "verify", metered, "--original", str(module), "--json"])
        verify = json.loads(verify_text) if vrc == 0 else {}

    wt_rc, wt_out, wt_err = run([args.wasm_tools, "validate", str(module)])
    dump_rc, dump_text, _ = run([args.wasm_tools, "dump", str(module)])
    instrs, opcodes = count_instructions(dump_text) if dump_rc == 0 else (0, {})
    ric_rule = hashlib.sha256(b"ric-v0: 1 per instruction").hexdigest()

    manifest = {
        "lia_version": "0.1",
        "module": {"sha256": mod_sha, "bytes": len(data)},
        "sources": [
            {
                "tool": caps.get("tool", "liwenfuel"),
                "identity": {
                    "spec": spec.get("spec"),
                    "cost_model": spec.get("cost_model"),
                    "rule_id": spec.get("rule_id"),
                    "rule_sha256": spec.get("rule_sha256"),
                    "verification_level": verify.get("verification_level", "not-issued"),
                },
                "coverage": {
                    "opcodes_covered": spec.get("opcodes_covered"),
                    "charge_points": instrument.get("plan", {}).get("charge_points"),
                },
                "verification": {
                    "tool": "liwenfuel verify",
                    "ok": bool(verify.get("ok", False)),
                    "level": verify.get("verification_level"),
                },
                "bound": {
                    "type": bound.get("result", "unknown"),
                    "value": bound.get("bound"),
                },
            },
            {
                "tool": "wasm-tools-reference-counter@0.1",
                "identity": {
                    "spec": "none",
                    "cost_model": "ric-v0",
                    "rule_id": ric_rule[:16],
                    "rule_sha256": ric_rule,
                    "verification_level": "binary-validation",
                },
                "coverage": {
                    "instructions": instrs,
                    "top_opcodes": dict(sorted(opcodes.items(), key=lambda kv: -kv[1])[:5]),
                },
                "verification": {
                    "tool": "wasm-tools validate",
                    "ok": wt_rc == 0,
                    "detail": wt_err.strip()[:200],
                },
                "bound": {"type": "not-provided", "value": None},
            },
        ],
        "comparisons": [
            {"dimension": "format", "outcome": "parseable", "detail": "both descriptions are structured JSON"},
            {"dimension": "module_identity", "outcome": "identical", "detail": "same SHA-256"},
            {"dimension": "rule_identity", "outcome": "different", "detail": "cost-v1 vs ric-v0"},
            {"dimension": "semantics", "outcome": "not-assessed", "detail": "RIC does not execute modules"},
            {"dimension": "fuel_values", "outcome": "not-comparable", "detail": "different cost models"},
        ],
    }
    out = Path(args.out)
    out.parent.mkdir(parents=True, exist_ok=True)
    out.write_text(json.dumps(manifest, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
    print(f"wrote {out} ({instrs} instructions counted by the reference tool)")
    return 0

if __name__ == "__main__":
    sys.exit(main())
