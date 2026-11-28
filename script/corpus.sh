#!/bin/sh
# 语料回归（O8）：对 each 真实 .wasm 跑 decode → instrument → verify --original。
#
# 语料来自 moonbitlang/wasm5 的 smith/ 与 test/simple/（Apache-2.0，见 SOURCES），
# 由 `moon` 依赖拉到 .mooncakes 下，不复制进本仓库。
#
# 判定规则（fail-closed）：
#   - instrument + verify 通过：记为 ok。
#   - 解码阶段以 LF-E002 拒绝，且原因属于下列“已声明不支持”集合：记为 reject（可接受）。
#   - 其它任何失败（包括 verify 不通过、或以 LF-E001 拒绝）：视为回归，门禁失败。
#
# 未设置 LIWENFUEL_WASM5 时仍会跑（语料回归不依赖引擎）。
set -e
cd "$(dirname "$0")/.."

BIN="${LIWENFUEL_BIN:-_build/native/debug/build/cmd/liwenfuel/liwenfuel.exe}"
if [ ! -x "$BIN" ]; then
  echo "corpus: missing $BIN (build cmd/liwenfuel first)" >&2
  exit 1
fi

CORPUS_DIRS=".mooncakes/moonbitlang/wasm5/smith .mooncakes/moonbitlang/wasm5/test/simple"
MIN_TOTAL="${LIWENFUEL_CORPUS_MIN:-20}"
TMP="${TMPDIR:-/tmp}/liwenfuel_corpus.$$"
mkdir -p "$TMP"
trap 'rm -rf "$TMP"' EXIT

# 缺语料目录是“没跑”，不是“全过”（G-04）：干净 checkout 必须先拉依赖。
for d in $CORPUS_DIRS; do
  if [ ! -d "$d" ]; then
    echo "corpus: missing corpus directory $d (run \`moon install\`/build to fetch wasm5)" >&2
    exit 1
  fi
done

total=0; ok=0; rej=0; fail=0
for d in $CORPUS_DIRS; do
  for f in "$d"/*.wasm; do
    [ -f "$f" ] || continue
    total=$((total + 1))
    base=$(basename "$f" .wasm)
    if err=$("$BIN" inspect "$f" 2>&1 >/dev/null); then
      if "$BIN" instrument "$f" -o "$TMP/$base.m.wasm" --cert off >/dev/null 2>"$TMP/$base.err" \
         && "$BIN" verify "$TMP/$base.m.wasm" --original "$f" >/dev/null 2>"$TMP/$base.ver"; then
        ok=$((ok + 1))
      else
        fail=$((fail + 1))
        echo "  REGRESSION $base: $(cat "$TMP/$base.err" "$TMP/$base.ver" 2>/dev/null | head -1)"
      fi
    else
      # 解码被拒：只接受“已声明不支持”特性的 LF-E002
      if echo "$err" | grep -q "LF-E002" && echo "$err" | grep -qE "SIMD|atomics|threads|GC|exception handling|multi-memory|memory64|v128|typed function|constant expression"; then
        rej=$((rej + 1))
      else
        fail=$((fail + 1))
        echo "  REGRESSION $base: $err"
      fi
    fi
  done
done

echo "corpus: $ok ok, $rej declared-unsupported, $fail regression (total $total, floor $MIN_TOTAL)"
if [ "$fail" -ne 0 ]; then
  exit 1
fi
if [ "$total" -lt "$MIN_TOTAL" ]; then
  echo "corpus: FAIL total $total is below the floor $MIN_TOTAL (empty or incomplete corpus)" >&2
  exit 1
fi
if [ "$ok" -eq 0 ]; then
  echo "corpus: FAIL no module was instrumented+verified" >&2
  exit 1
fi
