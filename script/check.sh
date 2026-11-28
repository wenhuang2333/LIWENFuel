#!/bin/sh
# 一键门禁（NFR-08、DOC-08 §8.5）。
#
# 依次执行：依赖方向检查、四后端 check 与 test、可选的引擎测试、
# 证据摘要生成。全绿才允许合并。
#
# 判绿规则（2026-11-26 评审 G-01..G-06）：
#   - 每个测试进程的退出码都必须为 0，且输出里的 failed 计数为 0；
#   - golden 必须恰好四个后端、四个非空 64 位十六进制摘要、四个值相同；
#   - “CLI 未构建 / lab 向量缺失”是 required skip，直接失败；
#     wasm5 / node / python3 缺失是环境 skip，逐条记为 not executed，不算通过。
#
# 引擎测试需要设置 LIWENFUEL_WASM5；未设置时标记为 not executed 并写入证据。
set -e
cd "$(dirname "$0")/.."

CLI="$PWD/_build/native/debug/build/cmd/liwenfuel/liwenfuel.exe"

echo "== 0a. toolchain floor (moonc >= 1.0.0-rc1) =="
sh script/check-toolchain.sh

echo "== 0. build native CLI (required by CLI and integration tests) =="
moon build --target native cmd/liwenfuel
if [ ! -x "$CLI" ]; then
  echo "   FAIL: $CLI was not built"
  exit 1
fi
echo "   ok: $CLI"

echo "== 1. dependency direction (red line 4) =="
./script/check-deps.sh

echo "== 1b. embedded V8 executor is current =="
if command -v python3 >/dev/null 2>&1; then
  python3 script/embed_v8_exec.py --check || {
    echo "   FAIL: cmd/liwenfuel/v8_exec_embed.mbt is stale"
    exit 1
  }
else
  echo "   not executed: python3 missing"
fi

echo "== 2. four-backend check --deny-warn =="
for t in wasm wasm-gc js native; do
  echo "   [$t] check"
  moon check --target "$t" --deny-warn \
    src/wasm src/cost src/plan src/instrument src/verify src/cert src/lab src/liwenfuel
done
echo "   [native] check cli + engine"
moon check --target native --deny-warn cmd/liwenfuel

echo "== 3. four-backend test =="
LIBPKGS="src/wasm src/cost src/plan src/instrument src/verify src/cert src/lab src/symbolic src/engine src/liwenfuel"
for t in wasm wasm-gc js native; do
  for p in $LIBPKGS; do
    echo "   [$t] test $p"
    # 保留测试进程的退出码：runner 崩溃或输出格式变化不能被当成通过。
    if ! OUT=$(moon test --target "$t" "$p" 2>&1); then
      echo "$OUT" | tail -30
      echo "   FAIL: moon test exited non-zero for $p on $t"
      exit 1
    fi
    echo "$OUT" | grep -E "Total tests|^Error" || true
    if echo "$OUT" | grep -q 'failed: [1-9]'; then
      echo "$OUT" | tail -30
      echo "   FAIL: unit tests failed for $p on $t"
      exit 1
    fi
    if ! echo "$OUT" | grep -q 'Total tests'; then
      echo "   FAIL: no test summary for $p on $t"
      exit 1
    fi
  done
done

echo "== 4. integration tests (native) =="
if ! INTEG=$(moon test --target native tests/integration 2>&1); then
  echo "$INTEG" | tail -40
  echo "   FAIL: integration runner exited non-zero"
  exit 1
fi
echo "$INTEG" | grep -E "Total tests|^Error" || true
if echo "$INTEG" | grep -q 'failed: [1-9]'; then
  echo "$INTEG" | tail -40
  echo "   FAIL: integration tests failed"
  exit 1
fi
if ! echo "$INTEG" | grep -q 'Total tests'; then
  echo "   FAIL: no integration test summary"
  exit 1
fi
# required skip：这些输入在本仓库里，缺了就说明门禁自己没准备好。
REQ_SKIP=$(echo "$INTEG" | grep -E 'skipped: (CLI binary not built|lab vectors missing)' || true)
if [ -n "$REQ_SKIP" ]; then
  echo "$REQ_SKIP"
  echo "   FAIL: required test input missing (CLI / lab vectors)"
  exit 1
fi
# 环境 skip：逐条列出，记为 not executed；不进入 passed 分母。
NOTEXEC=$(echo "$INTEG" | grep -E 'skipped: ' || true)
NOTEXEC_N=$(echo "$NOTEXEC" | grep -c 'skipped: ' || true)
if [ "$NOTEXEC_N" != "0" ]; then
  echo "   not executed: $NOTEXEC_N test(s) — $NOTEXEC" | head -3
fi
# G-03：passed 分母必须扣除 not executed。MoonBit 把 skipped 计入
# Total/passed，所以“实际执行并通过”要自己算出来，而不是引用 138。
TOTAL_N=$(echo "$INTEG" | sed -n 's/^Total tests: \([0-9][0-9]*\).*/\1/p' | head -1)
PASSED_N=$(echo "$INTEG" | sed -n 's/.*passed: \([0-9][0-9]*\).*/\1/p' | head -1)
if [ -z "$TOTAL_N" ] || [ -z "$PASSED_N" ]; then
  echo "   FAIL: cannot parse the integration test summary"
  exit 1
fi
EXECUTED_N=$((TOTAL_N - NOTEXEC_N))
EXEC_PASS=$((PASSED_N - NOTEXEC_N))
if [ "$EXECUTED_N" -lt 0 ] || [ "$EXEC_PASS" -lt 0 ]; then
  echo "   FAIL: skip count $NOTEXEC_N exceeds reported totals"
  exit 1
fi
if [ "$EXEC_PASS" -ne "$EXECUTED_N" ] || [ "$PASSED_N" -ne "$TOTAL_N" ]; then
  echo "   FAIL: executed denominator inconsistent: total=$TOTAL_N passed=$PASSED_N executed=$EXECUTED_N"
  exit 1
fi
echo "   integration: $TOTAL_N total = $EXECUTED_N executed/passed + $NOTEXEC_N not executed"

echo "== 4b. fuzz metric (T5) =="
FUZZ=$(echo "$INTEG" | grep -E "^FUZZ_|^CERT_FUZZ_" | tr '\n' ' ')
echo "   $FUZZ"
mkdir -p docs/evidence
{
  echo "$FUZZ"
} > docs/evidence/fuzz.txt
echo "   wrote docs/evidence/fuzz.txt"

echo "== 4c. mutation catalog M01-M27 (T4) =="
sh script/mutation.sh

echo "== 4d. CLI JSON schema contract (P1-2) =="
# 退出码 77 = 本机没有 python3 jsonschema，记为 not executed；
# 其它非零 = 契约真的坏了，必须失败。
SCHEMA_STATUS="not executed (python3 jsonschema unavailable)"
if command -v python3 >/dev/null 2>&1; then
  set +e
  python3 script/schema_check.py --cli "$CLI" > docs/evidence/schema-check.txt 2>&1
  SC_RC=$?
  set -e
  cat docs/evidence/schema-check.txt
  case "$SC_RC" in
    0) SCHEMA_STATUS="ok" ;;
    77) SCHEMA_STATUS="not executed (python3 jsonschema unavailable)" ;;
    *)
      echo "   FAIL: CLI JSON schema contract failed (exit $SC_RC)"
      exit 1
      ;;
  esac
else
  echo "   not executed: python3 missing"
fi

echo "== 5. cross-backend determinism (NFR-02) =="
GOLDEN_FILE="$PWD/.golden-digests.$$"
: > "$GOLDEN_FILE"
trap 'rm -f "$GOLDEN_FILE"' EXIT
for t in wasm wasm-gc js native; do
  if ! GOUT=$(moon test --target "$t" tests/integration 2>&1); then
    echo "$GOUT" | tail -30
    echo "   FAIL: integration runner exited non-zero on $t"
    exit 1
  fi
  if echo "$GOUT" | grep -q 'failed: [1-9]'; then
    echo "$GOUT" | tail -30
    echo "   FAIL: integration tests failed on $t"
    exit 1
  fi
  d=$(echo "$GOUT" | sed -n 's/.*GOLDEN_SHA256=//p' | head -1 | tr -d '[:space:]')
  case "$d" in
    *[!0-9a-f]*|'') echo "   FAIL: [$t] missing or non-hex golden digest ('$d')"; exit 1 ;;
  esac
  if [ ${#d} -ne 64 ]; then
    echo "   FAIL: [$t] golden digest is ${#d} hex chars, expected 64"
    exit 1
  fi
  echo "   [$t] golden=$d"
  echo "$t $d" >> "$GOLDEN_FILE"
done
GOLDEN_N=$(wc -l < "$GOLDEN_FILE" | tr -d ' ')
GOLDEN_UNIQ=$(awk '{print $2}' "$GOLDEN_FILE" | sort -u | wc -l | tr -d ' ')
if [ "$GOLDEN_N" -ne 4 ] || [ "$GOLDEN_UNIQ" -ne 1 ]; then
  echo "   FAIL: expected 4 non-empty identical digests, got n=$GOLDEN_N uniq=$GOLDEN_UNIQ"
  cat "$GOLDEN_FILE"
  exit 1
fi
GOLDEN=$(awk 'NR==1{print $2}' "$GOLDEN_FILE")
echo "   identical on all backends"

echo "== 5b. real MoonBit example (build -> bound -> instrument -> verify -> run) =="
MOONBIT_EX_STATUS="ok"
if sh examples/moonbit_add/run.sh > docs/evidence/moonbit-example.txt 2>&1; then
  tail -3 docs/evidence/moonbit-example.txt
else
  cat docs/evidence/moonbit-example.txt
  echo "   FAIL: examples/moonbit_add/run.sh failed"
  exit 1
fi
if grep -q 'not executed: node unavailable' docs/evidence/moonbit-example.txt; then
  MOONBIT_EX_STATUS="executed without node (run step not executed)"
fi

echo "== 5c. five review demos =="
if sh script/demo.sh > docs/evidence/demos.txt 2>&1; then
  tail -3 docs/evidence/demos.txt
else
  cat docs/evidence/demos.txt
  echo "   FAIL: a review demo failed"
  exit 1
fi

echo "== 5d. LIA 0.1 reference mapping =="
LIA_WT="${WASM_TOOLS:-}"
if [ -z "$LIA_WT" ] && [ -x "$PWD/temp/tools/cargo-bin/bin/wasm-tools" ]; then
  LIA_WT="$PWD/temp/tools/cargo-bin/bin/wasm-tools"
fi
LIA_STATUS="not executed (wasm-tools unavailable)"
if command -v python3 >/dev/null 2>&1 && [ -n "$LIA_WT" ]; then
  if python3 examples/lia/lia_adapter.py --module examples/add.wasm --cli "$CLI" \
       --wasm-tools "$LIA_WT" --out docs/evidence/lia-example.json; then
    LIA_STATUS="ok"
  else
    echo "   FAIL: LIA adapter failed"
    exit 1
  fi
else
  echo "   $LIA_STATUS"
fi

echo "== 6. conformance vectors (FR-20) =="
if [ -n "${LIWENFUEL_WASM5:-}" ]; then
  LIWENFUEL_BIN="$CLI" sh tests/conform/gen.sh >/dev/null
  "$CLI" conform --vectors tests/conform
else
  echo "   not executed: LIWENFUEL_WASM5 未设置"
fi

echo "== 6b. cross-runtime differential (T3, V8 second engine) =="
sh script/diff.sh

echo "== 6c. instance lifecycle / concurrency (R-05, V8) =="
sh script/r05.sh

echo "== 6g. per-call staging isolation under concurrency (R-04, V8) =="
sh script/r04.sh

echo "== 6h. external validator differential (P0-4, wasm-tools) =="
EXTVAL_STATUS="not executed (wasm-tools unavailable)"
set +e
sh script/external_validate.sh > docs/evidence/external-validator.txt 2>&1
EXT_RC=$?
set -e
cat docs/evidence/external-validator.txt
case "$EXT_RC" in
  0) EXTVAL_STATUS="ok" ;;
  77) EXTVAL_STATUS="not executed (wasm-tools unavailable)" ;;
  *)
    echo "   FAIL: external validator differential failed (exit $EXT_RC)"
    exit 1
    ;;
esac

echo "== 6e. run --fuel on V8 same-instance adapter (Phase 3) =="
if command -v node >/dev/null 2>&1; then
  "$CLI" run tests/lab_vectors/const.metered.wasm \
    --invoke run --engine v8 --fuel 100 --json
else
  echo "   not executed: node not available"
fi

echo "== 6d. cross-runtime conformance lab (I-04) =="
if [ -n "${LIWENFUEL_WASM5:-}" ] && command -v node >/dev/null 2>&1; then
  "$CLI" conformance --vectors tests/lab_vectors || exit 1
else
  echo "   not executed: needs LIWENFUEL_WASM5 and node"
fi

echo "== 6f. C0-C4 graded conformance (I-04) =="
if command -v node >/dev/null 2>&1 && command -v python3 >/dev/null 2>&1; then
  LV_DIR="${TMPDIR:-/tmp}/lf_levels_$$"
  rm -rf "$LV_DIR"
  python3 tests/levels/gen_levels.py "$LV_DIR" "$CLI" >/dev/null
  "$CLI" conformance-levels --vectors "$LV_DIR" || exit 1
  rm -rf "$LV_DIR"
else
  echo "   not executed: needs node and python3"
fi

echo "== 7. corpus regression (O8) =="
sh script/corpus.sh

echo "== 7c. atomic write under concurrency =="
AW_DIR="$PWD/.atomic_probe"
rm -rf "$AW_DIR"
mkdir -p "$AW_DIR"
PIDS=""
for i in 1 2 3 4 5 6 7 8; do
  "$CLI" instrument examples/add.wasm -o "$AW_DIR/out.wasm" >/dev/null 2>&1 &
  PIDS="$PIDS $!"
done
AW_FAIL=0
for p in $PIDS; do
  wait "$p" || AW_FAIL=1
done
LEFT=$(find "$AW_DIR" -name '*.lwtmp.*' 2>/dev/null | wc -l | tr -d ' ')
"$CLI" verify "$AW_DIR/out.wasm" >/dev/null 2>&1 || AW_FAIL=1
rm -rf "$AW_DIR"
if [ "$AW_FAIL" != "0" ] || [ "$LEFT" != "0" ]; then
  echo "   FAIL: concurrent atomic write (exit=$AW_FAIL, temp-leftovers=$LEFT)"
  exit 1
fi
echo "   ok: 8 concurrent writers, valid output, no temp leftovers"

echo "== 7b. official WebAssembly test suite (§5.1) =="
set +e
sh script/spec_suite.sh > docs/evidence/spec-suite.txt 2>&1
SPEC_RC=$?
set -e
cat docs/evidence/spec-suite.txt
if [ "$SPEC_RC" = "77" ]; then
  SPEC_STATUS="not executed (wat2wasm / reference_tests unavailable)"
  echo "   NOT EXECUTED: $SPEC_STATUS"
elif [ "$SPEC_RC" != "0" ]; then
  echo "   FAIL: official suite exited $SPEC_RC"
  exit 1
else
  SPEC_STATUS="ok"
fi

echo "== 8. benchmark (Phase 3, evidence only) =="
sh script/bench.sh > docs/evidence/benchmark.md 2>&1 || echo "   benchmark skipped (missing corpus or python3)"
{
  echo
  echo "## 运行时开销（V8，Phase 3）"
  echo
  echo '```'
  sh script/reoh.sh 2>&1 || echo "skipped"
  echo '```'
} >> docs/evidence/benchmark.md
echo "   wrote docs/evidence/benchmark.md"

echo "== 8b. cost calibration (LIM-7, evidence only) =="
if command -v node >/dev/null 2>&1 && command -v python3 >/dev/null 2>&1; then
  python3 script/calibrate.py --samples 9 --out docs/evidence/calibration.md \
    && echo "   wrote docs/evidence/calibration.md"
else
  echo "   not executed: needs node and python3"
fi

echo "== 9. evidence =="
{
  echo "# check.sh 证据摘要"
  echo
  echo "生成时间：$(date '+%Y-%m-%d %H:%M:%S')"
  echo
  echo "## 规则指纹"
  echo
  if [ -x "$CLI" ]; then
    echo '```'
    "$CLI" cost-table | head -1
    echo '```'
  fi
  echo
  echo "## 跨后端黄金摘要（NFR-02）"
  echo
  echo '```'
  while read -r be dg; do
    echo "$be $dg"
  done < "$GOLDEN_FILE"
  echo '```'
  echo
  echo "并集：$GOLDEN_UNIQ 个不同值 / 4 个后端"
  echo
  echo "## 集成测试执行分母（G-03）"
  echo
  echo "- total: $TOTAL_N"
  echo "- not executed: $NOTEXEC_N"
  echo "- executed and passed: $EXECUTED_N"
  echo
  echo "## 变异目录（G-06）"
  echo
  echo '```'
  sed -n '1,2p' docs/evidence/mutation.txt
  echo '```'
  echo
  echo "## 官方套件"
  echo
  echo "spec: $SPEC_STATUS"
  if [ -s docs/evidence/spec-suite.txt ]; then
    echo
    echo '```'
    grep -E '^spec: ' docs/evidence/spec-suite.txt || true
    echo '```'
  fi
  echo
  echo "## CLI JSON 契约（P1-2）"
  echo
  echo "schema: $SCHEMA_STATUS"
  echo
  echo "## 真实 MoonBit 示例"
  echo
  echo "moonbit-example: $MOONBIT_EX_STATUS"
  echo
  echo "## 五个评审演示"
  echo
  echo "demos: ran 01-05 (see docs/evidence/demos.txt)"
  echo
  echo "## LIA 0.1"
  echo
  echo "lia: $LIA_STATUS"
  echo
  echo "## 外部验证器（P0-4）"
  echo
  echo "external-validator: $EXTVAL_STATUS"
  if [ -s docs/evidence/external-validator.txt ]; then
    echo
    echo '```'
    grep -E '^external-validator: originals=|^external-validator: wabt|^large-module:' docs/evidence/external-validator.txt || true
    echo '```'
  fi
  echo
  echo "## 第二执行环境"
  echo
  if [ -n "${LIWENFUEL_WASM5:-}" ]; then
    echo "- wasm5：已配置（${LIWENFUEL_WASM5}）"
  else
    echo "- wasm5：未配置，引擎级测试与 conformance lab 未执行"
  fi
  echo
  echo "## 未执行项"
  echo
  UNEXEC=0
  if [ "$NOTEXEC_N" != "0" ]; then
    printf '%s\n' "- 集成测试环境 skip：$NOTEXEC_N 条（引擎或可选依赖缺失）；执行并通过 $EXECUTED_N 条（total ${TOTAL_N}）"
    UNEXEC=1
  fi
  if [ "$SPEC_STATUS" != "ok" ]; then
    echo "- 官方 WebAssembly 套件：$SPEC_STATUS"
    UNEXEC=1
  fi
  if [ "$SCHEMA_STATUS" != "ok" ]; then
    echo "- CLI JSON 契约：$SCHEMA_STATUS"
    UNEXEC=1
  fi
  if [ "$EXTVAL_STATUS" != "ok" ]; then
    echo "- 外部验证器：$EXTVAL_STATUS"
    UNEXEC=1
  fi
  if [ "$MOONBIT_EX_STATUS" != "ok" ]; then
    echo "- 真实 MoonBit 示例：$MOONBIT_EX_STATUS"
    UNEXEC=1
  fi
  if [ "$UNEXEC" = "0" ]; then
    echo "- 无"
  fi
} > docs/evidence/check-summary.md
echo "   wrote docs/evidence/check-summary.md"

echo "== 9b. evidence manifest (P0-3) =="
if command -v python3 >/dev/null 2>&1; then
  python3 script/evidence_manifest.py --gate-exit 0 --command "sh script/check.sh" || {
    echo "   FAIL: evidence manifest generation failed"
    exit 1
  }
  python3 script/evidence_manifest.py --verify docs/evidence/evidence-manifest.json || {
    echo "   FAIL: evidence manifest does not match the evidence on disk"
    exit 1
  }
else
  echo "   not executed: python3 missing (evidence-manifest.json not refreshed)"
fi

if [ "$SPEC_STATUS" != "ok" ] || [ -z "${LIWENFUEL_WASM5:-}" ]; then
  echo "== gate passed; some checks were NOT EXECUTED (see docs/evidence/check-summary.md) =="
else
  echo "== all green =="
fi
