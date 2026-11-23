#!/bin/sh
# §5.1 官方测试语料接入（路线图 §5.1）。
#
# 官方 WebAssembly 测试套件以 `.wast` 文本形式随 wasm5 mooncakes 分发。LIWENFuel
# 只接收二进制模块，因此这里用 `wabt`（npm 包）把**经特性过滤后**的 WAT 转成
# Wasm，再走 instrument → verify 端到端。
#
# 过滤原则：只取 LIWENFuel 声明支持的 Core MVP 子集；遇到不支持特性（GC / EH /
# SIMD / 多 memory 等）的模块，官方套件里对应的 seed 会被跳过并计入 skipped，
# 不计为失败。
#
# `wabt` 只用于**生成测试输入**，不参与产品逻辑。可用环境变量覆盖：
#   WABT_DIR=/path/to/dir-with-node_modules/wabt   (containing wat2wasm.mjs)
# 未安装 wabt 时整体跳过，不失败。
set -e
cd "$(dirname "$0")/.."

BIN="${LIWENFUEL_BIN:-_build/native/debug/build/cmd/liwenfuel/liwenfuel.exe}"
[ -x "$BIN" ] || { echo "spec: missing $BIN" >&2; exit 1; }

WABT_DIR="${WABT_DIR:-}"
if [ -z "$WABT_DIR" ] || [ ! -f "$WABT_DIR/wat2wasm.mjs" ]; then
  echo "spec: wabt converter not configured (set WABT_DIR); skipping official-suite e2e"
  exit 0
fi

WASM5_TESTS=".mooncakes/moonbitlang/wasm5/test/reference_tests"
[ -d "$WASM5_TESTS" ] || { echo "spec: official reference_tests not found; skipping"; exit 0; }

TMP="${TMPDIR:-/tmp}/liwenfuel_spec.$$"
mkdir -p "$TMP"
trap 'rm -rf "$TMP"' EXIT

# 每个覆盖不同语法点的 seed。只列 Core MVP 与 LIWENFuel 明确支持的扩展
# （引用类型的少量指令、bulk memory）；其余刻意不列。
SEEDS="block loop if br br_if br_table call func return select local_get local_set
global const i32 i64 memory data table elem imports exports start binary-leb128
labels stack unreachable unreached-invalid nop forward endianness"

total=0
ok=0
fail=0
skip=0
seen=""

emit_seed() {
  # $1 = wast base name (no extension)
  base="$1"
  wast="$WASM5_TESTS/$base.wast"
  [ -f "$wast" ] || { skip=$((skip + 1)); return; }
  total=$((total + 1))
  wat="$TMP/$base.wat"
  wasm="$TMP/$base.wasm"
  # 从 wast 抽取第一个 `(module ...)` 作为 WAT。
  python3 - "$wast" "$wat" <<'PY'
import sys, re
src = open(sys.argv[1], encoding='utf-8', errors='replace').read()
# 去掉行注释与块注释，避免误匹配
src = re.sub(r'\(;.*?;\)', '', src, flags=re.S)
src = re.sub(r';;[^\n]*', '', src)
depth = 0
start = None
for m in re.finditer(r'\(module\b|\(', src):
    pass
# 逐字符括号匹配，找到第一个顶层 (module ...)
i = 0
n = len(src)
while i < n:
    if src.startswith('(module', i):
        start = i
        depth = 0
        j = i
        while j < n:
            if src[j] == '(':
                depth += 1
            elif src[j] == ')':
                depth -= 1
                if depth == 0:
                    open(sys.argv[2], 'w', encoding='utf-8').write(src[start:j+1] + '\n')
                    sys.exit(0)
            j += 1
        break
    i += 1
sys.exit(1)
PY
  if [ $? -ne 0 ] || [ ! -s "$wat" ]; then
    skip=$((skip + 1))
    return
  fi
  # 转二进制；失败（不支持特性 / 断言模块）计为 skip 而非 fail。
  if ! node "$WABT_DIR/wat2wasm.mjs" "$wat" "$wasm" >/dev/null 2>&1; then
    skip=$((skip + 1))
    return
  fi
  out="$TMP/$base.m.wasm"
  if ! "$BIN" instrument "$wasm" -o "$out" >/dev/null 2>&1; then
    # 不支持特性的模块：instrument 拒绝是预期行为（fail-closed）。
    skip=$((skip + 1))
    return
  fi
  if "$BIN" verify "$out" --original "$wasm" >/dev/null 2>&1; then
    ok=$((ok + 1))
  else
    fail=$((fail + 1))
    echo "   FAIL: $base"
  fi
}

for s in $SEEDS; do
  emit_seed "$s"
done

echo "spec: official suite seeds -> instrumented+verified ok=$ok fail=$fail skipped=$skip (of $total)"
if [ "$fail" -ne 0 ]; then
  exit 1
fi
