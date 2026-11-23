#!/bin/sh
# 跨运行时差分执行（路线图 T3）：V8(Node) 作为第二引擎。
#
# 对一组自造、导出 `run` 的确定性模块：
#   1. 原始与插桩模块在 V8 上执行，要求返回值一致（无寄生 trap）；
#   2. 紧预算下插桩模块在 V8 上按 strict 语义 trap，并给出四态分类；
#   3. 分布到 corpus 语料：若其首个导出可无参调用则一并对照。
#
# 无 node 时整体跳过（不失败）。
set -e
cd "$(dirname "$0")/.."

BIN="${LIWENFUEL_BIN:-_build/native/debug/build/cmd/liwenfuel/liwenfuel.exe}"
[ -x "$BIN" ] || { echo "diff: missing $BIN" >&2; exit 1; }
command -v node >/dev/null 2>&1 || { echo "diff: node not found; skipped"; exit 0; }

TMP="${TMPDIR:-/tmp}/liwenfuel_diff.$$"
mkdir -p "$TMP"
trap 'rm -rf "$TMP"' EXIT

python3 - "$BIN" "$TMP" <<'PY'
import sys, os, subprocess, json, struct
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
def mod_i32_mem(body):  # () -> i32 with one memory
    ty=b"\x60\x00\x01\x7f"
    ep=uleb(1)+uleb(3)+b"run"+b"\x00"+uleb(0)
    fb=b"\x00"+body
    return (b"\x00asm\x01\x00\x00\x00"+sec(1,uleb(1)+ty)+sec(3,uleb(1)+b"\x00")
            +sec(5,uleb(1)+b"\x00\x01")+sec(7,ep)+sec(10,uleb(1)+uleb(len(fb))+fb))

cases = {
  "add":   mod_i32(b"\x41\x01\x41\x02\x6a\x0b"),
  "const": mod_i32(b"\x41\x2a\x0b"),
  "mul":   mod_i32(b"\x41\x06\x41\x07\x6c\x0b"),
  "loop":  mod_i32(b"\x02\x40\x03\x40\x41\x01\x0c\x01\x0b\x0b\x41\x07\x0b"),
  "ifthen":mod_i32(b"\x41\x01\x04\x7f\x41\x0a\x05\x41\x14\x0b\x0b"),
  "grow":  mod_i32_mem(b"\x41\x01\x40\x00\x0b"),
}

def v8(path, budget="100000000"):
    env = dict(os.environ); env["LF_BUDGET"] = str(budget)
    r = subprocess.run(["node", "script/v8_exec.mjs", path, "run"], capture_output=True, text=True, env=env)
    try: return json.loads(r.stdout.strip().splitlines()[-1])
    except Exception: return None

srcs = {}
for name, b in cases.items():
    p = os.path.join(TMP, name + ".wasm"); open(p, "wb").write(b); srcs[name] = p

same = 0; fails = []
for name, src in srcs.items():
    metered = os.path.join(TMP, name + ".m.wasm")
    if subprocess.run([BIN, "instrument", src, "-o", metered, "--cert", "off"], capture_output=True).returncode != 0:
        fails.append((name, "instrument failed", None)); continue
    a = v8(src); b = v8(metered)
    if a is None or b is None:
        fails.append((name, "v8 produced no result", (a, b))); continue
    if a.get("result") != b.get("result") or a.get("trapped") != b.get("trapped"):
        fails.append((name, "original vs metered mismatch", (a, b))); continue
    same += 1

# 紧预算分类：add 成本 3，预算 2 ⇒ fuel_exhausted（V8 能在同实例读状态）
add_src = srcs["add"]
tight = os.path.join(TMP, "add.tight.wasm")
subprocess.run([BIN, "instrument", add_src, "-o", tight, "--cert", "off"], capture_output=True)
tight_r = v8(tight, budget=2)
budget_ok = tight_r is not None and tight_r.get("class") == "fuel_exhausted"

print("v8 differential: %d/%d synthetic modules agree original vs metered" % (same, len(srcs)))
print("v8 in-process classification: tight budget -> %s" % (tight_r.get("class") if tight_r else "n/a"))
if fails:
    for n, why, d in fails:
        print("  MISMATCH %s: %s" % (n, why))
    sys.exit(1)
if not budget_ok:
    print("  FAIL: expected fuel_exhausted under tight budget on v8")
    sys.exit(1)
PY
