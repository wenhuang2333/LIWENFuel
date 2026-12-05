#!/bin/sh
# Phase 3 基准（可复现）：对语料逐个测 instrument / verify / bound 的耗时与体积。
#
# 采集口径（路线图 §5.2）：
# - 每个阶段取 9 次样本，报告 p50 与 p95（不只用中位数）；
# - 按输入模块大小分组（<1 KiB / 1–8 KiB / >8 KiB）给出分组 p50；
# - 记录机器、MoonBit 版本、构建目标与样本数，便于追溯；
# - peak RSS 由 /usr/bin/time -l（macOS）或 -v（Linux）采集，缺失时标注 n/a。
#
# 输出 Markdown，写入 docs/evidence/benchmark.md；数字不参与产品逻辑。
set -e
cd "$(dirname "$0")/.."

BIN="${LIWENFUEL_BIN:-_build/native/debug/build/cmd/liwenfuel/liwenfuel.exe}"
[ -x "$BIN" ] || { echo "bench: missing $BIN" >&2; exit 1; }

CORPUS=".mooncakes/moonbitlang/wasm5/smith .mooncakes/moonbitlang/wasm5/test/simple"
TMP="${TMPDIR:-/tmp}/liwenfuel_bench.$$"
mkdir -p "$TMP"
trap 'rm -rf "$TMP"' EXIT

# 规模样本：1 MiB 合成模块（确定性生成，见 tests/large/gen_large.py）。
# 它只用于测量工具随模块规模的增长，不代表真实工作负载。
LARGE_DIR="$TMP/large"
if command -v python3 >/dev/null 2>&1 \
   && python3 tests/large/gen_large.py "$LARGE_DIR" >/dev/null 2>&1; then
  CORPUS="$CORPUS $LARGE_DIR"
fi

MOON_VER=$(moon version 2>/dev/null | head -1)
OS_VER=$(uname -smr 2>/dev/null)
CPU=$(sysctl -n machdep.cpu.brand_string 2>/dev/null || grep -m1 'model name' /proc/cpuinfo 2>/dev/null | sed 's/.*: //')

echo "## 环境"
echo
echo '```'
echo "os:   ${OS_VER:-unknown}"
echo "cpu:  ${CPU:-unknown}"
echo "moon: ${MOON_VER:-unknown}"
echo "bin:  $BIN (debug target, native)"
echo "samples: 9 per stage, p50/p95"
echo '```'
echo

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

SAMPLES = 9

def timed(args):
    t0 = time.perf_counter()
    r = subprocess.run(args, capture_output=True)
    return (time.perf_counter() - t0) * 1000.0, r.returncode

def pct(xs, p):
    xs = sorted(xs); n = len(xs)
    if n == 0: return 0.0
    # 最近秩法：p95 取上界元素
    idx = min(n - 1, max(0, int(round((p / 100.0) * n + 0.5)) - 1))
    return xs[idx]

def bucket(size):
    if size < 1024: return "small(<1KiB)"
    if size <= 8192: return "medium(1-8KiB)"
    return "large(>8KiB)"

def peak_rss_kb(args):
    """用 time -l（macOS）/ -v（Linux）采集子进程峰值 RSS。

    macOS 的 `-l` 以**字节**报告，Linux 的 `-v` 以 KiB 报告；统一换算为 KiB。
    """
    if sys.platform == 'darwin':
        cmd = ['/usr/bin/time', '-l'] + args
        r = subprocess.run(cmd, capture_output=True, text=True)
        for line in r.stderr.splitlines():
            s = line.strip()
            if s.endswith('maximum resident set size'):
                try: return int(s.split()[0]) // 1024
                except: return None
        return None
    else:
        cmd = ['/usr/bin/time', '-v'] + args
        r = subprocess.run(cmd, capture_output=True, text=True)
        for line in r.stderr.splitlines():
            s = line.strip()
            if s.startswith('Maximum resident set size'):
                try: return int(s.split(':')[1].strip())
                except: return None
        return None

print("| module | bucket | in(B) | out(B) | instrument p50/p95 | verify p50/p95 | bound p50/p95 |")
print("| --- | --- | --- | --- | --- | --- | --- |")
agg = {'ins': [], 'ver': [], 'bnd': []}
by_bucket = {}
rows = 0
for f in files:
    base = os.path.basename(f)[:-5]
    out = os.path.join(TMP, base + ".m.wasm")
    ins, ri = timed([BIN, "instrument", f, "-o", out, "--cert", "off"])
    if ri != 0:
        continue
    ins_s, ver_s, bnd_s = [], [], []
    for _ in range(SAMPLES):
        t, _ = timed([BIN, "instrument", f, "-o", out, "--cert", "off"])
        ins_s.append(t)
        t, _ = timed([BIN, "verify", out, "--original", f])
        ver_s.append(t)
        t, _ = timed([BIN, "bound", f])
        bnd_s.append(t)
    insz = os.path.getsize(f)
    outsz = os.path.getsize(out)
    b = bucket(insz)
    ip, ip95 = pct(ins_s, 50), pct(ins_s, 95)
    vp, vp95 = pct(ver_s, 50), pct(ver_s, 95)
    bp, bp95 = pct(bnd_s, 50), pct(bnd_s, 95)
    print("| %s | %s | %d | %d | %.2f / %.2f | %.2f / %.2f | %.2f / %.2f |" % (
        base, b, insz, outsz, ip, ip95, vp, vp95, bp, bp95))
    agg['ins'].append(ip); agg['ver'].append(vp); agg['bnd'].append(bp)
    by_bucket.setdefault(b, {'ins': [], 'ver': [], 'bnd': [], 'n': 0})
    by_bucket[b]['ins'].append(ip); by_bucket[b]['ver'].append(vp); by_bucket[b]['bnd'].append(bp)
    by_bucket[b]['n'] += 1
    rows += 1

print()
if rows:
    print("**Overall (p50 of per-module p50):** instrument %.2f ms, verify %.2f ms, bound %.2f ms over %d modules" % (
        pct(agg['ins'], 50), pct(agg['ver'], 50), pct(agg['bnd'], 50), rows))
    print()
    print("| bucket | modules | instrument p50 | verify p50 | bound p50 |")
    print("| --- | --- | --- | --- | --- |")
    for b in sorted(by_bucket):
        d = by_bucket[b]
        print("| %s | %d | %.2f ms | %.2f ms | %.2f ms |" % (
            b, d['n'], pct(d['ins'], 50), pct(d['ver'], 50), pct(d['bnd'], 50)))

# 峰值内存：取最大的一个模块跑 instrument，比较各阶段
if files:
    big = max(files, key=os.path.getsize)
    out = os.path.join(TMP, "peak.m.wasm")
    ri_ins = peak_rss_kb([BIN, "instrument", big, "-o", out, "--cert", "off"])
    ri_ver = peak_rss_kb([BIN, "verify", out, "--original", big])
    ri_bnd = peak_rss_kb([BIN, "bound", big])
    print()
    print("**Peak RSS** on largest module `%s` (%d B):" % (os.path.basename(big), os.path.getsize(big)))
    print()
    for stage, v in (("instrument", ri_ins), ("verify", ri_ver), ("bound", ri_bnd)):
        print("- %s: %s" % (stage, ("%d KiB" % v) if v is not None else "n/a"))

# 长时运行稳定性：对最大模块连续 instrument，比较前 1/4 与后 1/4 的 p50。
# 只观察漂移，不设阈值——阈值需要另一次校准，不能在这里发明。
if files:
    big = max(files, key=os.path.getsize)
    out = os.path.join(TMP, "longrun.m.wasm")
    runs = []
    for _ in range(40):
        t, _ = timed([BIN, "instrument", big, "-o", out, "--cert", "off"])
        runs.append(t)
    q = max(1, len(runs) // 4)
    first = pct(runs[:q], 50)
    last = pct(runs[-q:], 50)
    drift = ((last - first) / first * 100.0) if first else 0.0
    print()
    print("**Long-run stability** on the same module: %d consecutive instrument runs, "
          "first-quarter p50 %.2f ms, last-quarter p50 %.2f ms, drift %+.1f%%" % (
              len(runs), first, last, drift))
PY
