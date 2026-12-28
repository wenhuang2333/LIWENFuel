#!/usr/bin/env python3
"""Embed script/v8_exec.mjs into the CLI binary.

The published CLI must be able to run `--engine v8` outside the repository,
so the executor source is compiled in as a MoonBit string and materialised
in a private staging directory at run time.

Usage:
    python3 script/embed_v8_exec.py            # write cmd/liwenfuel/v8_exec_embed.mbt
    python3 script/embed_v8_exec.py --check    # fail if the generated file is stale
"""
import argparse
import os
import sys
from pathlib import Path

HEADER = """///|
/// Generated from script/v8_exec.mjs by script/embed_v8_exec.py.
/// Do not edit by hand; run the generator and commit the result.
"""

def escape(line):
    return (line.replace("\\", "\\\\")
                .replace('"', '\\"')
                .replace("\r", "\\r")
                .replace("\t", "\\t"))

def generate(src):
    lines = src.split("\n")
    if lines and lines[-1] == "":
        lines = lines[:-1]
    if not lines:
        return HEADER + 'const V8_EXEC_SOURCE : String = ""\n'
    parts = ['"' + escape(lines[0]) + '\\n"']
    for line in lines[1:]:
        parts.append('  "' + escape(line) + '\\n"')
    body = " +\n".join(parts)
    return HEADER + "const V8_EXEC_SOURCE : String = " + body + "\n"

def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--check", action="store_true")
    ap.add_argument("--src", default=None)
    ap.add_argument("--out", default=None)
    args = ap.parse_args()
    root = Path(__file__).resolve().parent.parent
    src = Path(args.src) if args.src else root / "script/v8_exec.mjs"
    out = Path(args.out) if args.out else root / "cmd/liwenfuel/v8_exec_embed.mbt"
    content = generate(src.read_text(encoding="utf-8"))
    if args.check:
        if not out.exists():
            print(f"v8 embed: missing {out}")
            return 1
        if out.read_text(encoding="utf-8") != content:
            print("v8 embed: stale (rerun python3 script/embed_v8_exec.py)")
            return 1
        print("v8 embed: up to date")
        return 0
    tmp = out.with_suffix(".tmp")
    tmp.write_text(content, encoding="utf-8", newline="\n")
    os.replace(tmp, out)
    print(f"wrote {out}")
    return 0

if __name__ == "__main__":
    sys.exit(main())
