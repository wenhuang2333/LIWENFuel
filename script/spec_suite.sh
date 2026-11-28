#!/bin/sh
# §5.1 官方测试语料接入（路线图 §5.1）。
#
# 官方 WebAssembly 测试套件以 `.wast` 文本形式随 wasm5 mooncakes 分发。LIWENFuel
# 只接收二进制模块，因此这里用 `wabt`（npm 包）把**经特性过滤后**的 WAT 转成
# Wasm，再走 instrument → verify 端到端。
#
# 过滤原则：只取 LIWENFuel 声明支持的 Core MVP 子集；遇到不支持特性（GC / EH /
# SIMD / 多 memory 等）的模块，工具链会显式拒绝（LF-E002），计入 rejected，
# 不计为失败。**其它任何 instrument 失败都是回归**（G-04）——尤其是导出名
# 冲突（LF-E003）这类合法模块，必须让门禁变红。
#
# 未配置 wabt 或官方语料时脚本以 77 退出，表示“未执行”，由 check.sh 记入证据，
# 不能当作通过。
#
# `wabt` 只用于**生成测试输入**，不参与产品逻辑。可用环境变量覆盖：
#   WABT_DIR=/path/to/dir-with-node_modules/wabt   (containing wat2wasm.mjs)
set -e
cd "$(dirname "$0")/.."

BIN="${LIWENFUEL_BIN:-_build/native/debug/build/cmd/liwenfuel/liwenfuel.exe}"
[ -x "$BIN" ] || { echo "spec: missing $BIN" >&2; exit 1; }

WABT_DIR="${WABT_DIR:-}"
if [ -z "$WABT_DIR" ] || [ ! -f "$WABT_DIR/wat2wasm.mjs" ]; then
  echo "spec: NOT EXECUTED (wabt converter not configured; set WABT_DIR)" >&2
  exit 77
fi

WASM5_TESTS=".mooncakes/moonbitlang/wasm5/test/reference_tests"
if [ ! -d "$WASM5_TESTS" ]; then
  echo "spec: NOT EXECUTED (official reference_tests not found)" >&2
  exit 77
fi

MIN_TOTAL="${LIWENFUEL_SPEC_MIN:-25}"
TMP="${TMPDIR:-/tmp}/liwenfuel_spec.$$"
mkdir -p "$TMP"
trap 'rm -rf "$TMP"' EXIT

UNSUPPORTED_RE="SIMD|atomics|threads|GC|exception handling|multi-memory|memory64|v128|typed function|constant expression"

SEEDS="block loop if br br_if br_table call func return select local_get local_set
global const i32 i64 memory data table elem imports exports start binary-leb128
labels stack unreachable unreached-invalid nop forward endianness"

total=0
ok=0
rej=0
compile_rej=0
fail=0
missing=0

emit_seed() {
  base="$1"
  wast="$WASM5_TESTS/$base.wast"
  if [ ! -f "$wast" ]; then
    missing=$((missing + 1))
    return
  fi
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
    # 抽不出 module 是测试夹具问题，不是产品对合法输入的行为，计回归。
    fail=$((fail + 1))
    echo "   FAIL: $base (no module extracted)"
    return
  fi
  # 转二进制失败通常是 WABT 不支持该特性或断言语法；计入 rejected。
  if ! node "$WABT_DIR/wat2wasm.mjs" "$wat" "$wasm" >/dev/null 2>&1; then
    compile_rej=$((compile_rej + 1))
    return
  fi
  out="$TMP/$base.m.wasm"
  if ! "$BIN" instrument "$wasm" -o "$out" >/dev/null 2>"$TMP/$base.err"; then
    if grep -q 'LF-E002' "$TMP/$base.err" && grep -qE "$UNSUPPORTED_RE" "$TMP/$base.err"; then
      rej=$((rej + 1))
    else
      fail=$((fail + 1))
      echo "   FAIL: $base instrument: $(head -1 "$TMP/$base.err")"
    fi
    return
  fi
  if "$BIN" verify "$out" --original "$wasm" >/dev/null 2>"$TMP/$base.ver"; then
    ok=$((ok + 1))
  else
    fail=$((fail + 1))
    echo "   FAIL: $base verify: $(head -1 "$TMP/$base.ver")"
  fi
}

for s in $SEEDS; do
  emit_seed "$s"
done

echo "spec: official suite -> ok=$ok rejected=$rej wat_rejected=$compile_rej fail=$fail missing_seeds=$missing (executed $total of $((total + missing)) seeds, floor $MIN_TOTAL)"
if [ "$fail" -ne 0 ]; then
  exit 1
fi
if [ "$total" -lt "$MIN_TOTAL" ]; then
  echo "spec: FAIL only $total seeds found, below the floor $MIN_TOTAL" >&2
  exit 1
fi
if [ "$ok" -eq 0 ]; then
  echo "spec: FAIL no seed was instrumented and verified" >&2
  exit 1
fi
