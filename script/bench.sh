#!/bin/sh
# Phase 3 基准（可复现）：对语料逐个测 instrument / verify / bound 的耗时与体积。
#
# 不依赖外部工具；用 `date +%s%N` 不可用时退回秒级，但 macOS 默认无 %N，
# 因此用 python3 计时（仅用于测量，不参与产品逻辑）。
# 输出 Markdown 表，供升级文档引用；每行都给出模块名与规模，便于按规模分组。
set -e
cd "$(dirname "$0")/.."

BIN="${LIWENFUEL_BIN:-_build/native/debug/build/cmd/liwenfuel/liwenfuel.exe}"
[ -x "$BIN" ] || { echo "bench: missing $BIN" >&2; exit 1; }

CORPUS=".mooncakes/moonbitlang/wasm5/smith .mooncakes/moonbitlang/wasm5/test/simple"
TMP="${TMPDIR:-/tmp}/liwenfuel_bench.$$"
mkdir -p "$TMP"
trap 'rm -rf "$TMP"' EXIT

python3 - "$BIN" "$TMP" $CORPUS <<'PY'
import sys, os, subprocess, time
BIN, TMP = sys.argv[1], sys.argv[2]
dirs = sys.argv[3:]
files = []
for d in dirs:
    if os.path.isdir(d):
        for fn in sorted(os.listdir(d)):
            if fn.endswith('.wasm'):
                files.append(os.path.join(d, fn))

def timed(args):
    t0 = time.perf_counter()
    r = subprocess.run(args, capture_output=True)
    return (time.perf_counter() - t0) * 1000.0, r.returncode

def med(xs):
    xs = sorted(xs); n = len(xs)
    if n == 0: return 0.0
    return xs[n//2] if n % 2 else (xs[n//2-1]+xs[n//2])/2

print("| module | in(B) | out(B) | instrument(ms) | verify(ms) | bound(ms) |")
print("| --- | --- | --- | --- | --- | --- |")
rows = []
for f in files:
    base = os.path.basename(f)[:-5]
    out = os.path.join(TMP, base + ".m.wasm")
    ins, ri = timed([BIN, "instrument", f, "-o", out, "--cert", "off"])
    if ri != 0:
        continue
    # 多次取样取中位数，减少调度噪声
    ins_s = []
    for _ in range(3):
        t, _ = timed([BIN, "instrument", f, "-o", out, "--cert", "off"])
        ins_s.append(t)
    ver_s = []
    for _ in range(3):
        t, _ = timed([BIN, "verify", out, "--original", f])
        ver_s.append(t)
    bnd_s = []
    for _ in range(3):
        t, _ = timed([BIN, "bound", f])
        bnd_s.append(t)
    insz = os.path.getsize(f)
    outsz = os.path.getsize(out)
    print("| %s | %d | %d | %.2f | %.2f | %.2f |" % (
        base, insz, outsz, med(ins_s), med(ver_s), med(bnd_s)))
    rows.append((insz, outsz, med(ins_s), med(ver_s), med(bnd_s)))

if rows:
    print()
    print("Summary: %d modules; median instrument %.2f ms, verify %.2f ms, bound %.2f ms" % (
        len(rows), med([r[2] for r in rows]), med([r[3] for r in rows]), med([r[4] for r in rows])))
PY
