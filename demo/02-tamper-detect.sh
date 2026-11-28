#!/usr/bin/env bash
# 演示 2：恶意篡改检测。
# 对同一个插桩模块做四类字节级篡改，验证器必须拒绝并给出原因。
# 说明：删除计量点、修改动态成本 Helper 两类在 M01–M27 变异套件中，
# 见 script/mutation.sh 与 tests/integration/mutation_test.mbt。
set -eu
ROOT=$(cd "$(dirname "$0")/.." && pwd)
CLI="${LIWENFUEL_BIN:-$ROOT/_build/native/debug/build/cmd/liwenfuel/liwenfuel.exe}"
[ -x "$CLI" ] || { echo "missing CLI: $CLI" >&2; exit 1; }
TMP="${TMPDIR:-/tmp}/lf_demo2.$$"; mkdir -p "$TMP"; trap 'rm -rf "$TMP"' EXIT

"$CLI" instrument "$ROOT/examples/add.wasm" -o "$TMP/base.wasm" >/dev/null

python3 - "$TMP" <<'PY'
import sys
from pathlib import Path
tmp = Path(sys.argv[1])
b = bytearray((tmp / "base.wasm").read_bytes())

def save(name, data):
    (tmp / name).write_bytes(data)

def uleb(buf, i):
    n = 0; sh = 0
    while True:
        x = buf[i]; i += 1; n |= (x & 0x7F) << sh; sh += 7
        if not x & 0x80:
            return n, i

# 1. 改小一个计量点的扣费：3 -> 2
i = b.find(bytes([0x23, 0x00, 0x42, 0x03]))
assert i > 0
c = bytearray(b); c[i + 3] = 0x02; save("charge.wasm", c)

# 2. 改业务指令的立即数：1 + 2 -> 1 + 5
i = b.find(bytes([0x41, 0x01, 0x41, 0x02, 0x6A]))
assert i > 0
d = bytearray(b); d[i + 3] = 0x05; save("business.wasm", d)

# 3. 改证书里的规则摘要
i = b.find(b'"rule_sha256":"')
assert i > 0
e = bytearray(b)
j = i + len(b'"rule_sha256":"')
e[j] = ord('0') if e[j] != ord('0') else ord('1')
save("rule.wasm", e)

# 4. 改 G_FUEL 初值 100000000 -> 99999999
i = 8
while i < len(b):
    sid = b[i]; i += 1
    n, i = uleb(b, i)
    payload = i
    if sid == 6:
        break
    i = payload + n
k = b.find(0x42, payload, payload + n)
end = b.index(0x0B, k + 1)
def sleb(v):
    out = []
    while True:
        x = v & 0x7F; v >>= 7
        if (v == 0 and not (x & 0x40)) or (v == -1 and (x & 0x40)):
            out.append(x); break
        out.append(x | 0x80)
    return bytes(out)
g = bytearray(b); g[k + 1:end] = sleb(99999999); save("fuel.wasm", g)
print("generated four tampered modules")
PY

FAILED=0
for case in charge business rule fuel; do
  echo "== tamper: $case =="
  set +e
  OUT=$("$CLI" verify "$TMP/$case.wasm" --original "$ROOT/examples/add.wasm" 2>&1)
  RC=$?
  set -e
  echo "$OUT" | head -3
  if [ "$RC" != "3" ] || ! echo "$OUT" | grep -q 'VF-'; then
    echo "  FAIL: expected verification rejection (exit 3 with a VF code)"
    FAILED=1
  fi
done

if [ "$FAILED" != "0" ]; then
  exit 1
fi
echo "结论：四类篡改全部被拒绝。删除计量点与修改动态成本 Helper 见变异套件 M01–M27。"
