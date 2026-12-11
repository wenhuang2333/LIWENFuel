#!/usr/bin/env python3
"""Copy a component and flip one byte in its core module.

Usage: python3 demo/tamper_component.py SRC DST [OFFSET]
The default offset (0x45) is inside the core module body of the checked-in
moonbit-add component; only the module digest changes, not the outer graph.
"""
import sys


def main():
    src, dst = sys.argv[1], sys.argv[2]
    offset = int(sys.argv[3], 0) if len(sys.argv) > 3 else 0x45
    data = bytearray(open(src, "rb").read())
    data[offset] ^= 0x01
    with open(dst, "wb") as handle:
        handle.write(data)
    print(f"{dst} (flipped byte {offset:#x})")
    return 0


if __name__ == "__main__":
    sys.exit(main())
