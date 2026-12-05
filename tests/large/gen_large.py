#!/usr/bin/env python3
"""Generate a deterministic, valid ~1 MiB Wasm module for scale benchmarks.

Every function has the same straight-line body; only `run` is exported. The
point is to measure instrument/verify/bound cost as a function of module size,
not to model a real workload. The output is reproducible from the parameters
and carries no random state.

Usage: python3 tests/large/gen_large.py OUTDIR [--functions N] [--ops M]
Prints the absolute path and byte size of the generated module.
"""
import argparse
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

def vec(items):
    return uleb(len(items)) + b"".join(items)

def section(sid, payload):
    return bytes([sid]) + uleb(len(payload)) + payload

def build(functions, ops):
    # type: () -> i32
    types = section(1, vec([bytes([0x60, 0x00, 0x01, 0x7F])]))
    # function section: all functions use type 0
    funcs = section(3, vec([bytes([0x00]) for _ in range(functions)]))
    exports = section(7, vec([uleb(3) + b"run" + bytes([0x00]) + uleb(0)]))
    bodies = []
    for i in range(functions):
        body = bytearray([0x00])  # no locals
        if i == 0:
            # The exported function is a single return of 0; the other
            # functions carry the bulk of the code.
            body += bytes([0x41, 0x00, 0x0B])
        else:
            body += bytes([0x41, 0x01, 0x1A]) * ops
            body += bytes([0x41, 0x00, 0x0B])
        bodies.append(uleb(len(body)) + bytes(body))
    code = section(10, vec(bodies))
    return b"\0asm\x01\0\0\0" + types + funcs + exports + code

def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("outdir")
    ap.add_argument("--functions", type=int, default=2200)
    ap.add_argument("--ops", type=int, default=160)
    args = ap.parse_args()
    os.makedirs(args.outdir, exist_ok=True)
    data = build(args.functions, args.ops)
    path = os.path.abspath(os.path.join(args.outdir, "large_1mib.wasm"))
    with open(path, "wb") as f:
        f.write(data)
    print(path)
    print(len(data))
    return 0

if __name__ == "__main__":
    sys.exit(main())
