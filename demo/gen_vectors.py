#!/usr/bin/env python3
"""Deterministic demo vectors: memory.fill module and an unbounded loop.

Usage: python3 demo/gen_vectors.py OUTDIR
Prints OUTDIR/fill.wasm and OUTDIR/loop.wasm paths.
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

def main():
    out = sys.argv[1]
    os.makedirs(out, exist_ok=True)
    for name, data in (("fill.wasm", fill()), ("loop.wasm", loop())):
        path = os.path.join(out, name)
        with open(path, "wb") as f:
            f.write(data)
        print(path)
    return 0

if __name__ == "__main__":
    sys.exit(main())
