#!/bin/sh
# R-05 实例共享/隔离演示 + 断言（V8）。
#
# 期望：共享实例时序列 1 的消耗被污染；一请求一实例时不污染。
# 无 node 时跳过。
set -e
cd "$(dirname "$0")/.."
BIN="${LIWENFUEL_BIN:-_build/native/debug/build/cmd/liwenfuel/liwenfuel.exe}"
[ -x "$BIN" ] || { echo "r05: missing $BIN" >&2; exit 1; }
command -v node >/dev/null 2>&1 || { echo "r05: node not found; skipped"; exit 0; }

TMP="${TMPDIR:-/tmp}/liwenfuel_r05.$$"
mkdir -p "$TMP"
trap 'rm -rf "$TMP"' EXIT

python3 - "$TMP" <<'PY'
import sys
def uleb(n):
    o=[]
    while True:
        b=n&0x7f;n>>=7
        if n==0:o.append(b);break
        o.append(b|0x80)
    return bytes(o)
def sec(i,p):return bytes([i])+uleb(len(p))+p
ty=b"\x60\x00\x01\x7f"
ep=uleb(1)+uleb(3)+b"run"+b"\x00"+uleb(0)
fb=b"\x00"+b"\x41\x01\x41\x02\x6a\x0b"
m=(b"\x00asm\x01\x00\x00\x00"+sec(1,uleb(1)+ty)+sec(3,uleb(1)+b"\x00")+sec(7,ep)+sec(10,uleb(1)+uleb(len(fb))+fb))
open(sys.argv[1]+"/src.wasm","wb").write(m)
PY
"$BIN" instrument "$TMP/src.wasm" -o "$TMP/m.wasm" --cert off >/dev/null

OUT="$(node script/v8_shared.mjs "$TMP/m.wasm")"
echo "$OUT"
echo "$OUT" | grep -q '"scenario":"shared-instance"' || { echo "r05: missing shared scenario"; exit 1; }
echo "$OUT" | grep -q 'corrupted' || { echo "r05: expected corruption under shared instance"; exit 1; }
echo "$OUT" | grep -q 'isolated' || { echo "r05: expected isolation under per-instance"; exit 1; }
echo "r05: shared instance corrupts seq1 budget; per-instance isolates it (as the contract requires)"
