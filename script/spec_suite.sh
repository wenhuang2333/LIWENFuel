#!/bin/sh
# §5.1 官方测试语料接入（路线图 §5.1）。
#
# 官方 WebAssembly 测试套件以 `.wast` 文本形式随 wasm5 mooncakes 分发。LIWENFuel
# 只接收二进制模块，因此这里用 `wabt` 把**经特性过滤后**的 WAT 转成 Wasm，
# 再走 instrument → verify 端到端。转换器可以是 `PATH` 里的原生 `wat2wasm`，
# 也可以是 npm 包提供的 `wat2wasm.mjs`。
#
# 默认遍历官方语料目录里的每一个 `.wast`，抽出首个 `(module ...)`。结果按
# 分母分类：ok（插桩并验证通过）、rejected（LF-E002，特性不支持）、
# wat_rejected（WABT 无法把首个模块转成二进制）、no_module（抽不出模块，
# 多为 quote/binary 形式）。**其它任何 instrument/verify 失败都是回归**
# （G-04）——尤其是导出名冲突（LF-E003）这类合法模块，必须让门禁变红。
# 只有 ok 计入通过，wat_rejected/no_module 不会被写成通过。
#
# `LIWENFUEL_SPEC_SEEDS="block br ..."` 可缩小到约定的种子集；此时缺失的
# 种子单列 missing_seeds 并计入分母。
#
# 未配置 wabt 或官方语料时脚本以 77 退出，表示“未执行”，由 check.sh 记入证据，
# 不能当作通过。
#
# `wabt` 只用于**生成测试输入**，不参与产品逻辑。可用环境变量覆盖：
#   WABT_DIR=/path/to/dir-with-node_modules/wabt   (containing wat2wasm.mjs)
# 没有 WABT_DIR 时回退到 PATH 上的原生 `wat2wasm`（brew install wabt）。
set -e
cd "$(dirname "$0")/.."

BIN="${LIWENFUEL_BIN:-_build/native/debug/build/cmd/liwenfuel/liwenfuel.exe}"
[ -x "$BIN" ] || { echo "spec: missing $BIN" >&2; exit 1; }

WABT_DIR="${WABT_DIR:-}"
CONVERT=unknown
if [ -n "$WABT_DIR" ] && [ -f "$WABT_DIR/wat2wasm.mjs" ]; then
  CONVERT=node
  command -v node >/dev/null 2>&1 || {
    echo "spec: NOT EXECUTED (WABT_DIR set but node not found)" >&2
    exit 77
  }
elif command -v wat2wasm >/dev/null 2>&1; then
  CONVERT=native
else
  echo "spec: NOT EXECUTED (wat2wasm not found; set WABT_DIR or install WABT)" >&2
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

UNSUPPORTED_RE="SIMD|atomics|threads|GC|exception handling|multi-memory|multiple tables|memory64|v128|typed function|value type 0x|tag section|constant expression"

if [ -n "${LIWENFUEL_SPEC_SEEDS:-}" ]; then
  SEEDS="$LIWENFUEL_SPEC_SEEDS"
else
  SEEDS=$(ls "$WASM5_TESTS"/*.wast 2>/dev/null | sed 's#.*/##; s#\.wast$##')
fi

total=0
ok=0
rej=0
compile_rej=0
no_module=0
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
  # 从 wast 抽取第一个 `(module ...)` 作为 WAT。没有 module 属于语料形式，
  # 不能让 `set -e` 直接终止整个脚本。
  set +e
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
  PY_RC=$?
  set -e
  if [ "$PY_RC" -ne 0 ] || [ ! -s "$wat" ]; then
    # 抽不出 module 是语料形式（quote/binary 等）或夹具限制，单列分母，
    # 不写成通过，也不当作产品回归。
    no_module=$((no_module + 1))
    return
  fi
  # 转二进制失败通常是 WABT 不支持该特性或断言语法；计入 rejected。
  if [ "$CONVERT" = "native" ]; then
    if ! wat2wasm "$wat" -o "$wasm" >/dev/null 2>&1; then
      compile_rej=$((compile_rej + 1))
      return
    fi
  else
    if ! node "$WABT_DIR/wat2wasm.mjs" "$wat" "$wasm" >/dev/null 2>&1; then
      compile_rej=$((compile_rej + 1))
      return
    fi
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

echo "spec: official suite -> files=$total ok=$ok rejected=$rej wat_rejected=$compile_rej no_module=$no_module fail=$fail missing=$missing (floor $MIN_TOTAL instrumented+verified)"
if [ "$fail" -ne 0 ]; then
  exit 1
fi
# 分母闭合：每个语料文件必须恰好落在一个分类里。
if [ $((ok + rej + compile_rej + no_module + fail)) -ne "$total" ]; then
  echo "spec: FAIL categories do not add up to the corpus size" >&2
  exit 1
fi
if [ "$total" -lt "$MIN_TOTAL" ]; then
  echo "spec: FAIL only $total corpus files found, below the floor $MIN_TOTAL" >&2
  exit 1
fi
if [ "$ok" -lt "$MIN_TOTAL" ]; then
  echo "spec: FAIL only $ok modules instrumented and verified, below the floor $MIN_TOTAL" >&2
  exit 1
fi
