#!/usr/bin/env python3
"""Phase B step 1 contract: GC type forms, typed references, heap types and
the 0xFB 0x00-0x13 array/struct instructions decode under gc-restricted-2.

The real MoonBit wasm-gc artifact `examples/moonbit_gc/probe.wasm` is decoded
end to end (36 GC instructions, 6 GC type entries) and admitted as
`accepted-decode`. The closed profiles keep rejecting it at the first GC type
form (offset 11). Decoding is not metering: `gc-instrument` still accepts only
gc-restricted-1 and the cost model v2 is `defined-decode` with no receipt-ready
rules.

Fixtures are assembled from WAT with `wasm-tools parse` so each positive is
validated by the external validator before admission. Two byte-level fixtures
pin the decoder's own checks (type-index bounds, supertype ordering).

Usage: python3 script/gc_phase_c100_test.py [--cli PATH] [--wasm-tools PATH]
Exit: 0 all cases passed; 1 failure; 77 dependency missing.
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

ROOT = Path(__file__).resolve().parent.parent
CASES = 0
FAILURES = []

MAGIC = b"\0asm\x01\0\0\0"
PROBE = ROOT / "examples/moonbit_gc/probe.wasm"
PROBE_SHA256 = "04ab268be8f47696ae15c0de15d2dfabef49ae1a7cba7f0b55e8747c60039493"
PROBE_SIZE = 4053
V2_PROFILE = "gc-restricted-2"
V2_PROFILE_SHA = "e6c4ff91ec16b70b655b826d0d68fd433e0cbf6d6a5a55a7a43c0b2061f00222"
V2_COST_SHA = "0f942b9e8eed783ff6192e86231e02e51f408857a33fbe29b46857285823dd97"
V1_PROFILE_SHA = "14d52844bcf801e963ace37b92b0a2198f67003a0bd4b64a0900d6b2849150fc"

WAT = {
    "pos-types": """
(module
  (type $s (struct (field i32) (field (mut i16))))
  (type $a (array (mut (ref null $s))))
  (func (export "_start")
    (local $x (ref null $a))
    ref.null $a
    local.set $x))
""",
    "pos-rec": """
(module
  (rec
    (type $node (struct (field (ref null $node))))
    (type $list (array (mut (ref null $node)))))
  (func (export "_start")))
""",
    "pos-ops": """
(module
  (type $s (struct (field i32)))
  (type $a (array (mut i32)))
  (memory 1)
  (data $d "abcd")
  (func (export "_start") (result i32)
    (local $r (ref null $s))
    (local $v (ref null $a))
    i32.const 1
    i32.const 2
    array.new_fixed $a 2
    local.set $v
    local.get $v
    array.len
    drop
    local.get $v
    i32.const 0
    array.get $a
    drop
    local.get $v
    i32.const 1
    i32.const 7
    array.set $a
    i32.const 0
    i32.const 4
    array.new_data $a $d
    drop
    i32.const 5
    struct.new $s
    local.set $r
    local.get $r
    struct.get $s 0
    drop
    i32.const 1
    i32.const 3
    array.new $a
    drop
    i32.const 0))
""",
    "pos-ops2": """
(module
  (type $b (array (mut i8)))
  (type $s (struct (field (mut i32))))
  (func (export "_start") (result i32)
    (local $v (ref null $b))
    (local $r (ref null $s))
    i32.const 0
    i32.const 2
    array.new $b
    local.set $v
    local.get $v
    i32.const 0
    array.get_u $b
    drop
    i32.const 1
    struct.new $s
    local.set $r
    local.get $r
    i32.const 9
    struct.set $s 0
    i32.const 0))
""",
    "pos-core": """
(module (func (export "_start")))
""",
    "neg-refi31": """
(module (func (export "_start") i32.const 1 ref.i31 drop))
""",
    "pos-gctable": """
(module (type $s (struct (field i32))) (table 1 (ref null $s)) (func (export "_start")))
""",
}

# expected admission for WAT fixtures: (status, gc instruction count,
# gc type entry count) or (rejected feature, offset) / (malformed reason, offset)
EXPECT = {
    "pos-types": ("accepted-decode", 0, 2),
    "pos-rec": ("accepted-decode", 0, 1),
    "pos-ops": ("accepted-decode", 8, 2),
    "pos-ops2": ("accepted-decode", 4, 2),
    "pos-core": ("not-gc", None, None),
    "neg-refi31": ("accepted-decode", 1, 0),
    # gc-restricted-2 accepts GC reference table initializers; metering stays off.
    "pos-gctable": ("accepted-decode", 0, 1),
}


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


def malformed_modules():
    bad_body = b"\x00\xfb\x0b\x05\x1a\x0b"
    bad_idx = (MAGIC + section(1, b"\x01\x60\x00\x00")
               + section(3, b"\x01\x00")
               + section(10, b"\x01" + uleb(len(bad_body)) + bad_body))
    bad_super = MAGIC + section(1, b"\x01\x50\x01\x01\x60\x00\x00")
    return {"mal-badidx": bad_idx, "mal-badsuper": bad_super}


def run(cli, *argv):
    proc = subprocess.run(
        [str(cli), *map(str, argv)], capture_output=True, text=True, check=False
    )
    return proc.returncode, proc.stdout, proc.stderr


def validate(wasm_tools, path):
    proc = subprocess.run(
        [wasm_tools, "validate", str(path)], capture_output=True, text=True,
        check=False,
    )
    return proc.returncode, proc.stderr


def check(name_, condition, detail=""):
    global CASES
    CASES += 1
    if condition:
        return True
    FAILURES.append((name_, detail))
    print(f"  FAIL {name_}: {detail}")
    return False


def sha256(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def json_stdout(cli, *argv):
    rc, out, err = run(cli, *argv)
    if not out.strip():
        return rc, None, err
    try:
        return rc, json.loads(out), err
    except json.JSONDecodeError:
        return rc, None, err


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument(
        "--cli",
        default=str(ROOT / "_build/native/debug/build/cmd/liwenfuel/liwenfuel.exe"),
    )
    parser.add_argument("--wasm-tools", default=os.environ.get("WASM_TOOLS", "wasm-tools"))
    args = parser.parse_args()
    cli = Path(args.cli).resolve()
    if not cli.exists():
        print(f"gc-phase-c100: FAIL CLI not found: {cli}")
        return 1
    external = shutil.which(args.wasm_tools)
    if os.sep in args.wasm_tools and Path(args.wasm_tools).is_file():
        external = args.wasm_tools
    if not external:
        print("gc-phase-c100: not executed: wasm-tools unavailable")
        return 77

    work = Path(tempfile.mkdtemp(prefix="lf_gc_c100_"))
    valid = 0
    invalid = 0

    # 1. The real artifact: sha and size pinned; both closed profiles reject at
    #    the first GC type form; the Phase B profile decodes it end to end.
    check("probe sha256", sha256(PROBE) == PROBE_SHA256, sha256(PROBE))
    check("probe size", PROBE.stat().st_size == PROBE_SIZE, str(PROBE.stat().st_size))
    verdict, detail = validate(external, PROBE)
    check("probe wasm-tools valid", verdict == 0, detail.strip()[:120])
    if verdict == 0:
        valid += 1
    for profile in ("gc-restricted-0", "gc-restricted-1"):
        rc, doc, err = json_stdout(
            cli, "gc-admit", PROBE, "--profile", profile, "--json")
        check(f"probe rejected under {profile}", rc == 3, f"exit={rc} {err.strip()[:120]}")
        if doc is not None:
            check(
                f"probe {profile} LF-E002 GC array type at 11",
                doc.get("status") == "rejected" and doc.get("code") == "LF-E002"
                and doc.get("feature") == "GC (array type)" and doc.get("offset") == 11,
                json.dumps(doc, ensure_ascii=False)[:200],
            )
            check(f"probe {profile} module sha", doc.get("module_sha256") == PROBE_SHA256)
    rc, doc, err = json_stdout(cli, "gc-admit", PROBE, "--profile", V2_PROFILE, "--json")
    check("probe accepted-decode under gc-restricted-2", rc == 0, f"exit={rc} {err.strip()[:120]}")
    if doc is not None:
        check("probe v2 status", doc.get("status") == "accepted-decode", str(doc.get("status")))
        check("probe v2 profile sha", doc.get("profile_sha256") == V2_PROFILE_SHA)
        check(
            "probe v2 counts 36 instructions / 6 type entries",
            "decoded 36 GC instruction(s) and 6 GC type entr" in doc.get("reason", ""),
            doc.get("reason", ""),
        )
        check("probe v2 no rejection code", doc.get("code") is None and doc.get("feature") is None)

    # 2. Synthetic WAT fixtures: valid modules; admission verdicts pinned.
    fixtures = {}
    for name, wat in WAT.items():
        wat_path = work / f"{name}.wat"
        wasm_path = work / f"{name}.wasm"
        wat_path.write_text(wat)
        proc = subprocess.run(
            [external, "parse", str(wat_path), "-o", str(wasm_path)],
            capture_output=True, text=True, check=False)
        check(f"{name} parses", proc.returncode == 0, proc.stderr.strip()[:120])
        if proc.returncode != 0:
            continue
        fixtures[name] = wasm_path
        verdict, detail = validate(external, wasm_path)
        check(f"{name} wasm-tools valid", verdict == 0, detail.strip()[:120])
        if verdict == 0:
            valid += 1
        rc, doc, err = json_stdout(
            cli, "gc-admit", wasm_path, "--profile", V2_PROFILE, "--json")
        expected = EXPECT[name]
        if expected[0] == "accepted-decode":
            check(f"{name} accepted-decode", rc == 0 and doc is not None, f"exit={rc} {err.strip()[:120]}")
            if doc is not None:
                check(
                    f"{name} counts {expected[1]}/{expected[2]}",
                    f"decoded {expected[1]} GC instruction(s) and {expected[2]} GC type entr" in doc.get("reason", ""),
                    doc.get("reason", ""),
                )
        elif expected[0] == "not-gc":
            check(f"{name} not-gc", rc == 0 and doc is not None and doc.get("status") == "not-gc",
                  f"exit={rc} {doc and doc.get('status')}")
        else:
            check(f"{name} rejected", rc == 3 and doc is not None, f"exit={rc}")
            if doc is not None:
                check(f"{name} feature {expected[1]}", doc.get("feature") == expected[1], str(doc.get("feature")))

    # 3. Byte-level decoder checks: out-of-range type index and supertype that
    #    does not precede its subtype are LF-E001, not silent acceptance.
    for name, payload in malformed_modules().items():
        path = work / f"{name}.wasm"
        path.write_bytes(payload)
        rc, doc, err = json_stdout(cli, "gc-admit", path, "--profile", V2_PROFILE, "--json")
        check(f"{name} malformed", rc == 2 and doc is not None and doc.get("status") == "malformed",
              f"exit={rc} {doc and doc.get('status')}")
        if doc is not None:
            check(f"{name} LF-E001", doc.get("code") == "LF-E001", str(doc.get("code")))
        verdict, detail = validate(external, path)
        check(f"{name} wasm-tools rejects", verdict != 0, detail.strip()[:120])
        if verdict != 0:
            invalid += 1

    expected_reason = {
        "mal-badidx": "type index out of range",
        "mal-badsuper": "supertype must precede the subtype",
    }
    for name, reason in expected_reason.items():
        rc, doc, err = json_stdout(cli, "gc-admit", work / f"{name}.wasm", "--profile", V2_PROFILE, "--json")
        if doc is not None:
            check(f"{name} reason", doc.get("reason") == reason, str(doc.get("reason")))

    # 4. Profile and cost identities: v2 is decode-only, old identities unchanged.
    rc, profile, err = json_stdout(cli, "gc-profile", "--profile", V2_PROFILE, "--json")
    check("gc-profile v2 exit", rc == 0, err.strip()[:120])
    if profile is not None:
        check("gc-profile v2 status", profile.get("status") == "defined-decode")
        check("gc-profile v2 cost model", profile.get("cost_model") == "gc-cost-v2")
        check("gc-profile v2 supported instructions 31",
              len(profile.get("supported_instructions", [])) == 31,
              str(len(profile.get("supported_instructions", []))))
        check("gc-profile v2 supported types 13",
              len(profile.get("supported_types", [])) == 13,
              str(len(profile.get("supported_types", []))))
        check("gc-profile v2 sha", profile.get("profile_sha256") == V2_PROFILE_SHA)
    rc, cost, err = json_stdout(cli, "gc-cost", "--profile", V2_PROFILE, "--json")
    check("gc-cost v2 exit", rc == 0, err.strip()[:120])
    if cost is not None:
        check("gc-cost v2 status", cost.get("status") == "defined-decode")
        check("gc-cost v2 defined rules 31", cost.get("defined_rules") == 31, str(cost.get("defined_rules")))
        check("gc-cost v2 no receipt-ready rule", cost.get("receipt_ready_rules") == 0)
        check("gc-cost v2 model sha", cost.get("model_sha256") == V2_COST_SHA,
              str(cost.get("model_sha256")))
    rc, profile1, err = json_stdout(cli, "gc-profile", "--profile", "gc-restricted-1", "--json")
    check("gc-restricted-1 sha unchanged", profile1 is not None and profile1.get("profile_sha256") == V1_PROFILE_SHA)
    rc, profile0, err = json_stdout(cli, "gc-profile", "--profile", "gc-restricted-0", "--json")
    check("gc-restricted-0 remains defined-unsupported",
          profile0 is not None and profile0.get("status") == "defined-unsupported")

    # 5. Metering under the Phase B profile is available since C107: the
    #    instrumented artifact and its report are written instead of refused.
    target = work / "probe-metered.wasm"
    report = work / "probe-metered.report.json"
    rc, out, err = run(cli, "gc-instrument", PROBE, "--profile", V2_PROFILE,
                       "-o", target, "--report", report)
    check("gc-instrument instruments gc-restricted-2", rc == 0,
          f"exit={rc} {err.strip()[:120]}")
    check("gc-instrument wrote the metered artifact", target.exists(), str(target))
    try:
        instrumented = json.loads(report.read_text())
    except (OSError, json.JSONDecodeError):
        instrumented = None
    check("gc-instrument report is instrumented",
          instrumented is not None
          and instrumented.get("status") in ("instrumented-static", "instrumented-dynamic"),
          str(instrumented.get("status") if instrumented else None))

    # 6. Structural inventory on the artifact is unchanged: 36 instructions,
    #    nine subopcodes.
    rc, inventory, err = json_stdout(cli, "gc-inventory", PROBE, "--json")
    check("gc-inventory exit", rc == 0, err.strip()[:120])
    if inventory is not None:
        check("gc-inventory 36 instructions", inventory.get("instruction_count") == 36)
        names = {item.get("name") for item in inventory.get("instructions", [])}
        check("gc-inventory nine subopcode names", len(names) == 9, str(sorted(names)))

    # 7. External differential over the whole set.
    total_valid = valid
    check("external differential counts", valid >= 7 and invalid == 2,
          f"valid={valid} invalid={invalid}")

    if FAILURES:
        print(f"gc-phase-c100: {len(FAILURES)} failure(s), "
              f"{CASES - len(FAILURES)}/{CASES} cases passed")
        return 1
    print("gc-phase-c100: probe.wasm decodes end to end under gc-restricted-2 "
          "(36 GC instructions, 6 GC type entries); closed profiles still reject at 0xb")
    print(f"gc-phase-c100: external wasm-tools validate {total_valid}/{total_valid + invalid} "
          f"modules agreed ({total_valid} valid, {invalid} invalid)")
    print(f"gc-phase-c100: {CASES}/{CASES} cases passed")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
