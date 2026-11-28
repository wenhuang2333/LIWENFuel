#!/bin/sh
# R-04 并发回归：`run --engine v8` 的暂存目录必须按调用独占。
#
# 复核探针在 96 路并发下得到 5 次退出 4，原因是共享暂存文件名被其他进程
# 覆盖/删除后读到 ENOENT。现在每次调用用 `create_dir` 原子抢占自己的目录，
# 这里并发跑 N 次（默认 96），要求全部退出 0、且每次的 JSON 都显示预算已设置。
#
# 无 node 时跳过（与 r05.sh 一致）。
set -e
cd "$(dirname "$0")/.."
BIN="${LIWENFUEL_BIN:-_build/native/debug/build/cmd/liwenfuel/liwenfuel.exe}"
[ -x "$BIN" ] || { echo "r04: missing $BIN" >&2; exit 1; }
command -v node >/dev/null 2>&1 || { echo "r04: node not found; skipped"; exit 0; }

N="${LIWENFUEL_R04_N:-96}"
TMP="${TMPDIR:-/tmp}/liwenfuel_r04.$$"
mkdir -p "$TMP"
trap 'rm -rf "$TMP"' EXIT

python3 - "$TMP/src.wasm" <<'PY'
import sys
def uleb(n):
    o = []
    while True:
        b = n & 0x7f
        n >>= 7
        if n == 0:
            o.append(b)
            break
        o.append(b | 0x80)
    return bytes(o)
def sec(i, p):
    return bytes([i]) + uleb(len(p)) + p
ty = b"\x60\x00\x01\x7f"
ep = uleb(1) + uleb(3) + b"run" + b"\x00" + uleb(0)
fb = b"\x00" + b"\x41\x07\x0b"
m = (b"\x00asm\x01\x00\x00\x00" + sec(1, uleb(1) + ty) +
     sec(3, uleb(1) + b"\x00") + sec(7, ep) + sec(10, uleb(1) + uleb(len(fb)) + fb))
open(sys.argv[1], "wb").write(m)
PY
"$BIN" instrument "$TMP/src.wasm" -o "$TMP/m.wasm" >/dev/null 2>&1

i=0
PIDS=""
while [ "$i" -lt "$N" ]; do
  "$BIN" run "$TMP/m.wasm" --invoke run --engine v8 --fuel 100 --json \
    > "$TMP/out.$i" 2> "$TMP/err.$i" &
  PIDS="$PIDS $!"
  i=$((i + 1))
done

fail=0
spawned=0
for p in $PIDS; do
  spawned=$((spawned + 1))
  if ! wait "$p"; then
    fail=$((fail + 1))
  fi
done
if [ "$spawned" -ne "$N" ]; then
  echo "r04: FAIL spawned $spawned of $N runs" >&2
  exit 1
fi

# 退出 0 还不够：每次调用都必须真的设置了预算并完成。
i=0
while [ "$i" -lt "$N" ]; do
  if ! grep -q '"budget_set": true' "$TMP/out.$i" ||
     ! grep -q '"class": "completed"' "$TMP/out.$i"; then
    fail=$((fail + 1))
    if [ -s "$TMP/err.$i" ]; then
      echo "r04: run $i stderr: $(head -1 "$TMP/err.$i")"
    fi
  fi
  i=$((i + 1))
done

if [ "$fail" -ne 0 ]; then
  echo "r04: FAIL $fail of $N concurrent runs did not complete with a budget set" >&2
  exit 1
fi
echo "r04: $N concurrent runs, all exit 0 with budget_set=true (no staging collision)"
