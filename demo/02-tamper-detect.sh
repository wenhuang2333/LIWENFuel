#!/usr/bin/env bash
# 演示 2：对真实插桩模块做五类字节级篡改，验证器必须拒绝并给出稳定原因。
set -eu
ROOT=$(cd "$(dirname "$0")/.." && pwd)
CLI="${LIWENFUEL_BIN:-$ROOT/_build/native/debug/build/cmd/liwenfuel/liwenfuel.exe}"
[ -x "$CLI" ] || { echo "missing CLI: $CLI" >&2; exit 1; }
command -v python3 >/dev/null 2>&1 || { echo "python3 required" >&2; exit 1; }
TMP="${TMPDIR:-/tmp}/lf_demo2.$$"; mkdir -p "$TMP"; trap 'rm -rf "$TMP"' EXIT

"$CLI" instrument "$ROOT/examples/add.wasm" -o "$TMP/base.wasm" >/dev/null
python3 "$ROOT/demo/gen_vectors.py" "$TMP" >/dev/null
"$CLI" instrument "$TMP/fill.wasm" -o "$TMP/fill.metered.wasm" >/dev/null
"$CLI" verify "$TMP/base.wasm" --original "$ROOT/examples/add.wasm" >/dev/null
"$CLI" verify "$TMP/fill.metered.wasm" --original "$TMP/fill.wasm" >/dev/null
python3 "$ROOT/demo/tamper_vectors.py" "$TMP/base.wasm" "$TMP/fill.metered.wasm" "$TMP/tampered"

FAILED=0
for item in delete-charge:VF-201 dynamic-helper:VF-205 business:VF-301 rule:VF-401 fuel:VF-105; do
  case_name=${item%:*}; expected=${item#*:}
  original="$ROOT/examples/add.wasm"
  if [ "$case_name" = dynamic-helper ]; then original="$TMP/fill.wasm"; fi
  echo "== tamper: $case_name（预期 $expected）=="
  set +e
  OUT=$("$CLI" verify "$TMP/tampered/$case_name.wasm" --original "$original" --json 2>&1)
  RC=$?
  set -e
  echo "$OUT" | grep -E '"code"|"message"' | head -2
  if [ "$RC" != "3" ] || ! echo "$OUT" | grep -q "\"code\": \"$expected\""; then
    echo "  FAIL: expected verification rejection (exit 3 with $expected)"
    FAILED=1
  fi
done

if [ "$FAILED" != "0" ]; then exit 1; fi
echo "结论：删除计量点、修改动态 Helper、业务指令、规则摘要和 Fuel 初值五类篡改全部被拒绝。"
echo "限制：使用固定夹具与字节模式；模板变化时生成器fail-closed，不静默换用别的篡改。"
