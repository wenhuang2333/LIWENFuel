#!/bin/sh
# Phase 3：插桩后的运行时开销（V8），可复现。
#
# 在同一 V8 进程内重复调用 1e6 次，隔离进程启动开销，比较原始版与插桩版。
# 这是“同一引擎、同一输入”的相对开销，不跨引擎比较绝对值。
# 无 node 时跳过。
set -e
cd "$(dirname "$0")/.."
BIN="${LIWENFUEL_BIN:-_build/native/debug/build/cmd/liwenfuel/liwenfuel.exe}"
[ -x "$BIN" ] || { echo "reoh: missing $BIN" >&2; exit 1; }
command -v node >/dev/null 2>&1 || { echo "reoh: node not found; skipped"; exit 0; }

TMP="${TMPDIR:-/tmp}/liwenfuel_reoh.$$"
mkdir -p "$TMP"
trap 'rm -rf "$TMP"' EXIT

python3 - "$BIN" "$TMP" <<'PY'
import sys, os, subprocess, json
BIN, TMP = sys.argv[1], sys.argv[2]

def uleb(n):
    o=[]
    while True:
        b=n&0x7f;n>>=7
        if n==0:o.append(b);break
        o.append(b|0x80)
    return bytes(o)
def sec(i,p):return bytes([i])+uleb(len(p))+p
def mod_i32(body):  # () -> i32, export run
    ty=b"\x60\x00\x01\x7f"
    ep=uleb(1)+uleb(3)+b"run"+b"\x00"+uleb(0)
    fb=b"\x00"+body
    return b"\x00asm\x01\x00\x00\x00"+sec(1,uleb(1)+ty)+sec(3,uleb(1)+b"\x00")+sec(7,ep)+sec(10,uleb(1)+uleb(len(fb))+fb)

# 每调用一次做 10 个整数加，放大单调用工作量，让计量开销占比可观察。
body = b"\x41\x00" + b"\x41\x01\x6a" * 10 + b"\x0b"
src = os.path.join(TMP, "work.wasm"); open(src, "wb").write(mod_i32(body))
metered = os.path.join(TMP, "work.m.wasm")
r = subprocess.run([BIN, "instrument", src, "-o", metered, "--cert", "off"], capture_output=True)
if r.returncode != 0:
    print("reoh: instrument failed"); sys.exit(0)

N = 1000000
def bench(path):
    p = subprocess.run(["node", "script/v8_bench.mjs", path, "run", str(N)],
                       capture_output=True, text=True)
    try: return json.loads(p.stdout.strip().splitlines()[-1])
    except Exception: return None

o = bench(src); m = bench(metered)
if not o or not m:
    print("reoh: bench failed"); sys.exit(0)
ratio = (m["ms"]/o["ms"]) if o["ms"] > 0 else 0
print("runtime overhead (V8, %d calls, each doing 10 i32.add):" % N)
print("  original: %.1f ms" % o["ms"])
print("  metered:  %.1f ms" % m["ms"])
print("  ratio:    %.2fx" % ratio)
PY
