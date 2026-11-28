#!/usr/bin/env python3
"""CLI JSON contract check (P1-2).

Runs every machine-readable command once, then validates stdout against the
JSON Schema in docs/schema. The schemas themselves are meta-validated with
Draft 2020-12 first, so a broken schema cannot silently skip every case.

Missing optional tools (node / wasm5 / python3 levels generator) are recorded
as SKIP and never counted as passes. Any validation failure exits 1.

Usage: python3 script/schema_check.py [--cli PATH] [--schema-dir DIR] [--work DIR]
"""
import argparse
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
    schema_dir = Path(args.schema_dir).resolve() if args.schema_dir else root / "docs/schema"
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

    cases = []
    def add(case, argv, schema):
        cases.append((case, argv, schema))

    add("instrument", ["instrument", "examples/add.wasm", "--json", "-o", str(work / "add.metered.wasm")], "instrument-report.schema.json")
    add("verify", ["verify", str(work / "add.metered.wasm"), "--original", "examples/add.wasm", "--json"], "verify-report.schema.json")
    add("bound-bounded", ["bound", "examples/add.wasm", "--export", "run", "--json"], "bound-report.schema.json")
    add("bound-unbounded", ["bound", str(work / "loop.wasm"), "--json"], "bound-report.schema.json")
    add("bound-conditional", ["bound", str(work / "fill.wasm"), "--symbolic", "--param", "0:0:1024", "--export", "run", "--json"], "bound-report.schema.json")
    add("inspect", ["inspect", "examples/add.wasm", "--json"], "inspect-report.schema.json")
    add("cost-table", ["cost-table", "--json"], "cost-table.schema.json")
    add("spec", ["spec"], "spec.schema.json")
    add("capabilities", ["capabilities"], "capabilities.schema.json")
    add("run", ["run", str(work / "add.metered.wasm"), "--invoke", "run", "--engine", "v8", "--fuel", "100", "--json"], "run-report.schema.json")
    add("conform", ["conform", "--vectors", "tests/conform", "--json"], "conform-report.schema.json")
    add("conformance", ["conformance", "--vectors", "tests/lab_vectors", "--json"], "conformance-report.schema.json")

    have_node = shutil.which("node") is not None
    have_wasm5 = bool(os.environ.get("LIWENFUEL_WASM5"))
    if have_node:
        lv = work / "levels"
        rc, out, err = run(sys.executable, [str(root / "tests/levels/gen_levels.py"), str(lv), str(cli)], root)
        if rc == 0 and lv.exists():
            add("conformance-levels", ["conformance-levels", "--vectors", str(lv), "--json"], "conformance-levels.schema.json")

    failures = []
    skipped = []
    for case, argv, schema_name in cases:
        if case in ("conform", "conformance") and not have_wasm5:
            skipped.append((case, "LIWENFUEL_WASM5 unset"))
            continue
        if case == "run" and not have_node:
            skipped.append((case, "node unavailable"))
            continue
        if case == "conformance-levels" and case not in [c[0] for c in cases]:
            skipped.append((case, "node/python3 unavailable"))
            continue
        rc, out, err = run(cli, argv, root)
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

    for case, why in skipped:
        print(f"  {case}: not executed ({why})")
    if failures:
        for case, why in failures:
            print(f"  {case}: FAIL {why}")
        print(f"schema: FAIL {len(failures)} case(s)")
        return 1
    print(f"schema: {len(cases) - len(skipped)} case(s) validated, {len(skipped)} not executed")
    if skipped:
        return 0
    return 0

if __name__ == "__main__":
    sys.exit(main())
