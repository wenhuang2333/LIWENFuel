#!/usr/bin/env python3
"""Phase C C97 extended constant expression in reference positions contract test.

C90 lists "table initializer and element expression extension: the
i32.add/sub/mul (0x6A..0x6C) vector left by C83, still rejected with LF-E002"
with the exit condition "per-opcode parsing and target enumeration, or an
explicit record that LF-E002 stays". C97 takes the second exit.

The two positions are reference-typed: a table initializer produces the
table's reftype, an element expression item produces the segment's reftype,
and gc-restricted-1 admits only func/extern reftypes. The arithmetic opcodes
produce i32, so every expression containing them fails WebAssembly type
checking. `wasm-tools validate` rejects the arithmetic fixtures and the plain
i32.const analogues with the same "type mismatch: expected funcref, found
i32"; the legal counterpart ref.func is already inside the strict decode set
and stays instrumentable. C97 keeps the strict scan unchanged and records the
boundary; no admission or metering behavior changes.

Cases:
- six rejection fixtures (add/sub/mul x table initializer / element
  expression): gc-instrument exit 2, LF-E002 "extended constant expression"
  at the pinned byte offset, no output file;
- two positive controls (ref.func table initializer / ref.func element
  expression): original and instrumented modules validate with wasm-tools,
  and instrumentation is deterministic;
- the external differential over the ten modules (six invalid, four valid).

Usage: python3 script/gc_phase_c97_test.py [--cli PATH] [--wasm-tools PATH]
Exit: 0 all cases passed; 1 failure; 77 dependency missing.
"""
import argparse
import hashlib
import os
import shutil
import subprocess
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
CASES = 0
FAILURES = []

MAGIC = b"\0asm\x01\0\0\0"
TABLE = b"\x01\x70\x00\x01"
FUNC_TYPE = b"\x60\x00\x00"
SITE = bytes([0xD0, 0x70, 0xFB, 0x14, 0x70, 0x1A])
BODY = b"\x00" + SITE + b"\x0b"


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


def table_arith(op):
    """Table section: 0x40 0x00 funcref min 1, initializer `4 2 <op>`."""
    return MAGIC + section(
        4, b"\x01\x40\x00\x70\x00\x01\x41\x04\x41\x02" + op + b"\x0b")


def elem_arith(op):
    """Active funcref segment (flags 4), one expression `4 2 <op>`."""
    return MAGIC + section(4, TABLE) + section(
        9, b"\x01\x04\x41\x00\x0b\x01\x41\x04\x41\x02" + op + b"\x0b")


def pos_table():
    """Legal counterpart: table initializer `ref.func 0`, site-bearing body."""
    return (
        MAGIC + section(1, vec([FUNC_TYPE])) + section(3, vec([b"\x00"]))
        + section(4, b"\x01\x40\x00\x70\x00\x01\xd2\x00\x0b")
        + section(10, vec([uleb(len(BODY)) + BODY]))
    )


def pos_elem():
    """Legal counterpart: element expression item `ref.func 0`."""
    return (
        MAGIC + section(1, vec([FUNC_TYPE])) + section(3, vec([b"\x00"]))
        + section(4, TABLE)
        + section(9, b"\x01\x04\x41\x00\x0b\x01\xd2\x00\x0b")
        + section(10, vec([uleb(len(BODY)) + BODY]))
    )


REJECT = (
    ("reject-table-init-add", table_arith(b"\x6a"), "at byte 0x14"),
    ("reject-table-init-sub", table_arith(b"\x6b"), "at byte 0x14"),
    ("reject-table-init-mul", table_arith(b"\x6c"), "at byte 0x14"),
    ("reject-elem-expr-add", elem_arith(b"\x6a"), "at byte 0x1a"),
    ("reject-elem-expr-sub", elem_arith(b"\x6b"), "at byte 0x1a"),
    ("reject-elem-expr-mul", elem_arith(b"\x6c"), "at byte 0x1a"),
)
POSITIVES = (
    ("pos-table-init-ref-func", pos_table()),
    ("pos-elem-expr-ref-func", pos_elem()),
)
TYPE_ERROR = "type mismatch: expected funcref, found i32"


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
        print(f"gc-phase-c97: FAIL CLI not found: {cli}")
        return 1
    external = shutil.which(args.wasm_tools)
    if os.sep in args.wasm_tools and Path(args.wasm_tools).is_file():
        external = args.wasm_tools
    if not external:
        print("gc-phase-c97: not executed: wasm-tools unavailable")
        return 77

    work = Path(tempfile.mkdtemp(prefix="lf_gc_c97_"))
    invalid = 0
    valid = 0

    # 1. Arithmetic in the two reference-typed positions stays LF-E002 before
    #    analysis, at the pinned opcode offset, with no output file.
    for fixture, payload, position in REJECT:
        original = work / f"{fixture}.wasm"
        original.write_bytes(payload)
        target = work / f"{fixture}.metered.wasm"
        rc, _, err = run(cli, "gc-instrument", original, "-o", target)
        check(f"{fixture} rejected", rc == 2, f"exit={rc}")
        check(
            f"{fixture} LF-E002 extended constant expression",
            "LF-E002" in err and "extended constant expression" in err,
            err.strip()[:120],
        )
        check(
            f"{fixture} opcode offset", position in err,
            f"missing {position!r}: {err.strip()[:120]}",
        )
        check(f"{fixture} no output file", not target.exists(), str(target))
        verdict, detail = validate(external, original)
        check(
            f"{fixture} wasm-tools type error",
            verdict != 0 and TYPE_ERROR in detail,
            f"exit={verdict} {detail.strip()[:120]}",
        )
        if verdict != 0:
            invalid += 1

    # 2. The legal counterpart class at both positions is accepted and
    #    instrumentable; instrumentation is deterministic and validates.
    for fixture, payload in POSITIVES:
        original = work / f"{fixture}.wasm"
        original.write_bytes(payload)
        verdict, detail = validate(external, original)
        check(
            f"{fixture} wasm-tools accepts the original",
            verdict == 0, f"exit={verdict} {detail.strip()[:120]}",
        )
        if verdict == 0:
            valid += 1
        target = work / f"{fixture}.metered.wasm"
        rc, _, err = run(cli, "gc-instrument", original, "-o", target)
        check(f"{fixture} instrumented", rc == 0, f"exit={rc} {err.strip()[:120]}")
        check(f"{fixture} output file exists", target.exists(), str(target))
        if target.exists():
            verdict2, detail2 = validate(external, target)
            check(
                f"{fixture} wasm-tools accepts the instrumented module",
                verdict2 == 0, f"exit={verdict2} {detail2.strip()[:120]}",
            )
            if verdict2 == 0:
                valid += 1
            second = work / f"{fixture}.metered2.wasm"
            rc2, _, _ = run(cli, "gc-instrument", original, "-o", second)
            check(
                f"{fixture} deterministic instrumentation",
                rc2 == 0 and second.exists() and sha256(target) == sha256(second),
                f"second exit={rc2}",
            )
        else:
            check(f"{fixture} instrumented module validates", False, "no output")
            check(f"{fixture} deterministic instrumentation", False, "no output")

    # 3. The recorded external differential: every module's verdict matches
    #    the boundary class (six arithmetic originals invalid, four ref.func
    #    originals/instrumented valid).
    total = invalid + valid
    check(
        "external differential complete",
        invalid == len(REJECT) and valid == 2 + 2,
        f"invalid={invalid} valid={valid}",
    )

    if FAILURES:
        print(f"gc-phase-c97: {len(FAILURES)} failure(s), "
              f"{CASES - len(FAILURES)}/{CASES} cases passed")
        return 1
    print("gc-phase-c97: six rejection classes (add/sub/mul x table initializer / "
          "element expression) rejected before analysis; the ref.func counterpart "
          "class instruments at both positions")
    print(f"gc-phase-c97: external wasm-tools validate {total}/{total} modules "
          f"agreed ({valid} valid, {invalid} invalid)")
    print(f"gc-phase-c97: {CASES}/{CASES} cases passed")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
