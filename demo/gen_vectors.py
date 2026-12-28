#!/usr/bin/env python3
"""Deterministic demo vectors: memory.fill, acyclic branch/call and a loop.

Usage: python3 demo/gen_vectors.py OUTDIR
Prints OUTDIR/fill.wasm, OUTDIR/gc_branch.wasm, OUTDIR/gc_call.wasm and
OUTDIR/loop.wasm paths.
"""
import os
import sys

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

def module(types, funcs, mem, exports, body):
    return (b"\0asm\x01\0\0\0" + section(1, vec(types)) + section(3, vec(funcs))
            + (section(5, vec(mem)) if mem else b"")
            + section(7, vec(exports))
            + section(10, vec([uleb(len(body)) + body])))

def fill():
    body = bytes([0x00, 0x41, 0x00, 0x41, 0x00, 0x20, 0x00,
                  0xFC, 0x0B, 0x00, 0x41, 0x00, 0x0B])
    return module([bytes([0x60, 1, 0x7F, 1, 0x7F])], [bytes([0])],
                  [bytes([0, 1])], [uleb(3) + b"run" + bytes([0]) + uleb(0)], body)

def loop():
    body = bytes([0x00, 0x03, 0x40, 0x0C, 0x00, 0x0B, 0x41, 0x00, 0x0B])
    return module([bytes([0x60, 0, 1, 0x7F])], [bytes([0])], [],
                  [uleb(3) + b"run" + bytes([0]) + uleb(0)], body)

def gc_branch():
    # run() -> () with one ref.test inside a block and a br_if; no loop or call.
    body = bytes([0x00, 0x02, 0x40, 0xD0, 0x70, 0xFB, 0x14, 0x70, 0x0D, 0x00,
                  0x0B, 0x0B])
    return module([bytes([0x60, 0, 0])], [bytes([0])], [],
                  [uleb(3) + b"run" + bytes([0]) + uleb(0)], body)

def gc_static():
    # resolved-fixed from tests/vectors/gc/vector-pack-v2.json: array.new_fixed 3
    return bytes.fromhex(
        "0061736d010000000109025e7f006000016400030201010707010372756e00"
        "000a0e010c00410141024103fb0800030b000b046e616d65040401000161")

def gc_call():
    # run() calls helper() once; helper() runs one ref.test. Bound 9.
    return bytes.fromhex(
        "0061736d0100000001040160000003030200000707010372756e00000a0f020400"
        "10010b0800d070fb14701a0b")

def main():
    out = sys.argv[1]
    os.makedirs(out, exist_ok=True)
    for name, data in (("fill.wasm", fill()), ("loop.wasm", loop()),
                       ("gc_array.wasm", gc_static()),
                       ("gc_branch.wasm", gc_branch()),
                       ("gc_call.wasm", gc_call())):
        path = os.path.join(out, name)
        with open(path, "wb") as f:
            f.write(data)
        print(path)
    return 0

if __name__ == "__main__":
    sys.exit(main())
