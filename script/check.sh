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

gate_exit_handler() {
  rc=$?
  if [ -n "${GOLDEN_FILE:-}" ]; then
    rm -f "$GOLDEN_FILE"
  fi
  if [ "$rc" -ne 0 ]; then
    mkdir -p docs/evidence
    {
      echo "# check.sh 证据摘要"
      echo
      echo "生成时间：$(date '+%Y-%m-%d %H:%M:%S')"
      echo
      echo "gate: FAILED (exit $rc)"
      echo "stage: ${GATE_STAGE:-not recorded}"
      if [ -n "${TOTAL_N:-}" ]; then
        echo "- total: $TOTAL_N"
        echo "- not executed: $NOTEXEC_N"
        echo "- executed and passed: $EXECUTED_N"
      fi
      echo "toolchain-test: ${TOOLCHAIN_TEST_STATUS:-not reached}"
      echo "wasmoon-engine: ${WASMOON_STATUS:-not reached}"
      echo "audit: ${AUDIT_STATUS:-not reached}"
      echo "spec: ${SPEC_STATUS:-not reached}"
      echo "schema: ${SCHEMA_STATUS:-not reached}"
      echo "assurance: ${ASSURANCE_STATUS:-not reached}"
      echo "feature-profile: ${FEATURE_STATUS:-not reached}"
      echo "wasm5-engine: ${WASM5_STATUS:-not reached}"
      echo "cli-identity: ${CLI_IDENTITY_STATUS:-not reached}${CLI_VERSION_OUTPUT:+ ($CLI_VERSION_OUTPUT)}"
      echo "lia: ${LIA_STATUS:-not reached}"
      echo "moonbit-example: ${MOONBIT_EX_STATUS:-not reached}"
      echo "corpus: ${CORPUS_STATUS:-not reached}"
      echo "release-assets: ${RELEASE_ASSET_STATUS:-not reached}"
      echo "provenance: ${PROVENANCE_STATUS:-not reached}"
      echo "external-validator: ${EXTVAL_STATUS:-not reached}"
      echo
      echo "本次门禁未完成；历史通过记录不作为当前版本证据。"
    } > docs/evidence/check-summary.md
    refresh_failure_evidence "$rc"
  fi
}
trap gate_exit_handler EXIT

CLI="$PWD/_build/native/debug/build/cmd/liwenfuel/liwenfuel.exe"

# 证据中不记录本机绝对路径：仓库内路径改成相对形式，仓库外工具只留
# 文件名（`<external>/basename`）。
redact_path() {
  case "$1" in
    "$PWD"/*) printf '%s' "${1#"$PWD"/}" ;;
    *) printf '<external>/%s' "$(basename "$1")" ;;
  esac
}
GATE_STAGE="toolchain lock"

refresh_failure_evidence() {
  gate_rc=$1
  if ! command -v python3 >/dev/null 2>&1; then
    return
  fi
  if ! python3 script/release_assets.py >/dev/null; then
    echo "warning: release_assets.py failed while refreshing failure evidence" >&2
  fi
  if ! PYTHONDONTWRITEBYTECODE=1 python3 script/evidence_manifest.py \
    --gate-exit "$gate_rc" --command "sh script/check.sh" >/dev/null; then
    echo "warning: evidence_manifest.py failed while refreshing failure evidence" >&2
  fi
  if ! python3 script/release_identity.py >/dev/null 2>&1; then
    printf '%s\n' '{"schema_version":"release-identity-v1","release":{"status":"blocked","blockers":["release identity could not be refreshed after gate failure"]}}' \
      > docs/evidence/release-identity.json
  fi
}

echo "== 0a. exact toolchain lock =="
mkdir -p docs/evidence
MOON_HOME=${MOON_HOME:-"$PWD/_build/moonbit"}
case "$MOON_HOME" in
  /*) ;;
  *) MOON_HOME="$PWD/$MOON_HOME" ;;
esac
export MOON_HOME
{
  sh script/install_moonbit.sh
  PATH="$MOON_HOME/bin:$PATH" sh script/check-toolchain.sh
  # A freshly installed MOON_HOME has no registry index; dependency
  # resolution needs one, so populate it once here.
  if [ ! -d "$MOON_HOME/registry/index" ]; then
    echo "   updating registry index for a fresh toolchain"
    PATH="$MOON_HOME/bin:$PATH" moon update
  fi
} > docs/evidence/toolchain-lock.txt 2>&1
PATH="$MOON_HOME/bin:$PATH"
export PATH
cat docs/evidence/toolchain-lock.txt

GATE_STAGE="toolchain lock contract"
echo "== 0b. toolchain lock contract =="
TOOLCHAIN_TEST_STATUS="not executed (python3 missing)"
if command -v python3 >/dev/null 2>&1; then
  if python3 script/toolchain_test.py >> docs/evidence/toolchain-lock.txt 2>&1; then
    tail -n 1 docs/evidence/toolchain-lock.txt
    TOOLCHAIN_TEST_STATUS="ok"
  else
    cat docs/evidence/toolchain-lock.txt
    echo "   FAIL: toolchain lock contract failed"
    exit 1
  fi
else
  printf '%s\n' "$TOOLCHAIN_TEST_STATUS" >> docs/evidence/toolchain-lock.txt
  echo "   $TOOLCHAIN_TEST_STATUS"
fi

GATE_STAGE="wasm5 test engine"
echo "== 0c. wasm5 test engine =="
WASM5_STATUS="not executed (LIWENFUEL_WASM5 unset)"
WASMOON_STATUS="not executed (LIWENFUEL_WASMOON unset)"
if [ -n "${LIWENFUEL_WASM5:-}" ]; then
  if [ ! -x "$LIWENFUEL_WASM5" ]; then
    echo "   FAIL: LIWENFUEL_WASM5 is not executable: $LIWENFUEL_WASM5"
    exit 1
  fi
  if ! WASM5_SMOKE=$("$LIWENFUEL_WASM5" tests/lab_vectors/const.metered.wasm --invoke run); then
    echo "   FAIL: wasm5 smoke module could not be executed"
    exit 1
  fi
  if [ "$WASM5_SMOKE" != "42" ]; then
    echo "   FAIL: wasm5 smoke module returned '$WASM5_SMOKE', expected 42"
    exit 1
  fi
  WASM5_SHA=$(shasum -a 256 "$LIWENFUEL_WASM5" | sed 's/ .*//')
  {
    printf 'path=%s\n' "$(redact_path "$LIWENFUEL_WASM5")"
    printf 'sha256=%s\n' "$WASM5_SHA"
    printf 'smoke=%s\n' "$WASM5_SMOKE"
  } > docs/evidence/wasm5-engine.txt
  WASM5_STATUS="ok"
  echo "   $WASM5_STATUS: sha256=$WASM5_SHA smoke=$WASM5_SMOKE"
else
  printf '%s\n' "$WASM5_STATUS" > docs/evidence/wasm5-engine.txt
  echo "   $WASM5_STATUS"
fi

GATE_STAGE="native CLI build and identity"
echo "== 0. build native CLI (required by CLI and integration tests) =="
moon build --target native cmd/liwenfuel
if [ ! -x "$CLI" ]; then
  echo "   FAIL: $CLI was not built"
  exit 1
fi
echo "   ok: $CLI"
CLI_VERSION_OUTPUT=$("$CLI" --version)
PACKAGE_VERSION=$(sed -n 's/^version = "\([^"]*\)"/\1/p' moon.mod)
EXPECTED_SPEC=$(printf '%s\n' "$PACKAGE_VERSION" | LC_ALL=C awk -F. '
  NF==3 && $1 ~ /^[0-9]+$/ && $2 ~ /^[0-9]+$/ && $3 ~ /^[0-9]+$/ {
    maj=$1+0; min=$2+0; pat=$3+0
    if (maj > 0 || (maj == 0 && (min > 5 || (min == 5 && pat >= 1)))) print "LFS-1/LFS-2"
    else print "LFS-1"
  }')
[ -n "$EXPECTED_SPEC" ] && [ "$CLI_VERSION_OUTPUT" = "liwenfuel $PACKAGE_VERSION ($EXPECTED_SPEC)" ] || {
  echo "   FAIL: CLI version '$CLI_VERSION_OUTPUT' does not match moon.mod $PACKAGE_VERSION"
  exit 1
}
CLI_SHA256=$(shasum -a 256 "$CLI" | sed 's/ .*//')
# Native executables embed their build directory, so a registry install is never
# byte-identical. cost-table and spec carry the tool version and the frozen rule
# identity, and their digests are independent of the build path, the optimization
# mode and the host engine discovery that capabilities performs.
CLI_SELF_IDENTITY_SHA256=$({ "$CLI" cost-table; "$CLI" spec; } | shasum -a 256 | sed 's/ .*//')
{
  printf 'path=%s\n' "$(redact_path "$CLI")"
  printf 'version=%s\n' "$CLI_VERSION_OUTPUT"
  printf 'sha256=%s\n' "$CLI_SHA256"
  printf 'self_identity_sha256=%s\n' "$CLI_SELF_IDENTITY_SHA256"
} > docs/evidence/cli-identity.txt
CLI_IDENTITY_STATUS="ok"
echo "   cli-identity: $CLI_VERSION_OUTPUT sha256=$CLI_SHA256 self-identity=$CLI_SELF_IDENTITY_SHA256"

echo "== 1. dependency direction (red line 4) =="
./script/check-deps.sh

GATE_STAGE="embedded V8 executor"
echo "== 1b. embedded V8 executor is current =="
if command -v python3 >/dev/null 2>&1; then
  python3 script/embed_v8_exec.py --check || {
    echo "   FAIL: cmd/liwenfuel/v8_exec_embed.mbt is stale"
    exit 1
  }
else
  echo "   not executed: python3 missing"
fi

GATE_STAGE="four-backend check"
echo "== 2. four-backend check --deny-warn =="
for t in wasm wasm-gc js native; do
  echo "   [$t] check"
  moon check --target "$t" --deny-warn \
    src/wasm src/cost src/plan src/instrument src/verify src/cert src/lab src/symbolic src/engine src/identity src/liwenfuel src/proof src/proof_lemmas src/contract src/abi src/gate src/invocation src/component src/future src/stream src/gcprofile src/wcet src/cfg src/policy src/opt src/trace src/verify_v2 src/web_abi
done
echo "   [native] check cli"
moon check --target native --deny-warn cmd/liwenfuel
echo "   [four backends] check tests/integration"
for t in wasm wasm-gc js native; do
  moon check --target "$t" --deny-warn tests/integration
done

GATE_STAGE="four-backend unit tests"
echo "== 3. four-backend test =="
LIBPKGS="src/wasm src/cost src/plan src/instrument src/verify src/cert src/lab src/symbolic src/engine src/identity src/liwenfuel src/proof src/proof_lemmas src/contract src/abi src/gate src/invocation src/component src/future src/stream src/gcprofile src/wcet src/cfg src/policy src/opt src/trace src/verify_v2 src/web_abi"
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

GATE_STAGE="native integration tests"
echo "== 4. integration tests (native) =="
# The integration suite exercises `conform`, whose vectors are generated
# into tests/conform (ignored by git). Generate them before the suite so a
# clean checkout behaves like a reused working tree.
if [ -n "${LIWENFUEL_WASM5:-}" ] && command -v python3 >/dev/null 2>&1; then
  if ! LIWENFUEL_BIN="$CLI" sh tests/conform/gen.sh \
       > docs/evidence/conform-vectors.txt 2>&1; then
    cat docs/evidence/conform-vectors.txt
    echo "   FAIL: conformance vector generation failed"
    exit 1
  fi
fi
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
FUZZ=$(echo "$INTEG" | grep -E "^FUZZ_|^CERT_FUZZ_" | tr '\n' ' ' | sed 's/[[:space:]]*$//')
echo "   $FUZZ"
mkdir -p docs/evidence
{
  echo "$FUZZ"
} > docs/evidence/fuzz.txt
echo "   wrote docs/evidence/fuzz.txt"

echo "== 4c. mutation catalog M01-M27 (T4) =="
sh script/mutation.sh

GATE_STAGE="CLI JSON schema contract"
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

GATE_STAGE="assurance artifact contracts"
echo "== 4e. proof / cost baseline / release bundle / contract / ABI / gate / proof Action / version replay / cross-tool divergence / corpus history / failure vectors / perf trend / version Action / cost Action / calibration trend / identity Action / context / receipt status / future / stream / release declarations / gc profile / gc phase c / gc phase c2 / gc phase c3 / gc phase c4 / gc phase c5 / gc phase c6 / gc phase c7 / gc phase c8 / gc phase c9 / gc phase c10 / gc phase c11 / gc phase c12 / gc phase c13 / gc phase c14 / gc phase c15 / gc phase c16 / gc phase c17 / gc phase c18 / gc phase c19 / gc phase c20 / gc phase c21 / gc phase c22 / gc phase c23 / gc phase c24 / gc phase c25 / gc phase c26 / gc phase c27 / gc phase c28 / gc phase c29 / gc phase c30 / gc phase c31 / gc phase c32 / gc phase c33 / gc phase c91 / gc phase c92 / gc phase c93 / gc phase c94 / gc phase c95 / gc phase c96 / gc phase c97 / gc phase c98 / gc phase c99 / gc phase c100 / gc phase c101 / gc phase c102 / gc phase c103 / gc phase c104 / gc phase c105 / gc phase c106 / gc phase c107 / gc phase c108 / gc vectors / gc vector v2 / gc business corpus / gc real corpus / ref control / identity assurance contracts / gc receipt =="
ASSURANCE_STATUS="not executed (python3 missing)"
if command -v python3 >/dev/null 2>&1; then
  ASSURANCE_STATUS="ok"
  for assurance_script in proof_test proof_vector_test cost_baseline_test release_bundle_test contract_test abi_meter_test abi_boundary_test proof_gate_test proof_gate_action_test version_replay_test tool_divergence_test corpus_history_test failure_vector_test perf_trend_test version_gate_action_test cost_gate_action_test calibration_trend_test receipt_status_test invocation_context_test component_receipt_test future_context_test stream_context_test declaration_test gc_profile_test gc_phase_c_test gc_phase_c2_test gc_phase_c3_test gc_phase_c4_test gc_phase_c5_test gc_phase_c6_test gc_phase_c7_test gc_phase_c8_test gc_phase_c9_test gc_phase_c10_test gc_phase_c11_test gc_phase_c12_test gc_phase_c13_test gc_phase_c14_test gc_phase_c15_test gc_phase_c16_test gc_phase_c17_test gc_phase_c18_test gc_phase_c19_test gc_phase_c20_test gc_phase_c21_test gc_phase_c22_test gc_phase_c23_test gc_phase_c24_test gc_phase_c25_test gc_phase_c26_test gc_phase_c27_test gc_phase_c28_test gc_phase_c29_test gc_phase_c30_test gc_phase_c31_test gc_phase_c32_test gc_phase_c33_test gc_phase_c34_test gc_phase_c35_test gc_phase_c36_test gc_phase_c37_test gc_phase_c38_test gc_phase_c39_test gc_phase_c40_test gc_phase_c41_test gc_phase_c42_test gc_phase_c43_test gc_phase_c44_test gc_phase_c45_test gc_phase_c46_test gc_phase_c47_test gc_phase_c48_test gc_phase_c49_test gc_phase_c50_test gc_phase_c51_test gc_phase_c52_test gc_phase_c53_test gc_phase_c54_test gc_phase_c55_test gc_phase_c56_test gc_phase_c57_test gc_phase_c58_test gc_phase_c59_test gc_phase_c60_test gc_phase_c61_test gc_phase_c62_test gc_phase_c63_test gc_phase_c64_test gc_phase_c65_test gc_phase_c66_test gc_phase_c67_test gc_phase_c68_test gc_phase_c69_test gc_phase_c70_test gc_phase_c71_test gc_phase_c72_test gc_phase_c73_test gc_phase_c74_test gc_phase_c75_test gc_phase_c76_test gc_phase_c77_test gc_phase_c78_test gc_phase_c79_test gc_phase_c80_test gc_phase_c81_test gc_phase_c82_test gc_phase_c83_test gc_phase_c84_test gc_phase_c85_test gc_phase_c86_test gc_phase_c87_test gc_phase_c88_test gc_phase_c89_test gc_phase_c90_test gc_phase_c91_test gc_phase_c92_test gc_phase_c93_test gc_phase_c94_test gc_phase_c95_test gc_phase_c96_test gc_phase_c97_test gc_phase_c98_test gc_phase_c99_test gc_phase_c107_test gc_phase_c108_test gc_phase_c106_test gc_phase_c105_test gc_phase_c104_test gc_phase_c103_test gc_phase_c102_test gc_phase_c101_test gc_phase_c100_test gc_vector_v2_test gc_business_corpus_test gc_core_metering_test gc_vector_test gc_type_diff_test ref_control_test identity_test v8_printed_test help_coverage_test cli_group_test release_sign_test identity_gate_action_test gc_receipt_test component_check_test gc_bound_test reference_receipt_test gc_real_corpus_test; do
    ARC=0
    python3 -B "script/$assurance_script.py" --cli "$CLI" \
         > "docs/evidence/$assurance_script.txt" 2>&1 || ARC=$?
    case "$ARC" in
      0)
        tail -1 "docs/evidence/$assurance_script.txt"
        ;;
      77)
        echo "   not executed: $assurance_script (dependency missing)"
        ASSURANCE_STATUS="not executed ($assurance_script)"
        ;;
      *)
        cat "docs/evidence/$assurance_script.txt"
        echo "   FAIL: $assurance_script failed"
        ASSURANCE_STATUS="failed ($assurance_script)"
        exit 1
        ;;
    esac
  done
else
  echo "   $ASSURANCE_STATUS"
fi

GATE_STAGE="feature profile boundary"
echo "== 4f. Wasm-GC and component feature boundary =="
FEATURE_STATUS="not executed (python3 missing)"
if command -v python3 >/dev/null 2>&1; then
  if python3 script/feature_profile_test.py --cli "$CLI" > docs/evidence/feature-profile.txt 2>&1; then
    cat docs/evidence/feature-profile.txt
    FEATURE_STATUS="ok"
  else
    cat docs/evidence/feature-profile.txt
    echo "   FAIL: feature profile boundary failed"
    exit 1
  fi
else
  printf '%s\n' "$FEATURE_STATUS" > docs/evidence/feature-profile.txt
  echo "   $FEATURE_STATUS"
fi

GATE_STAGE="cross-backend determinism"
echo "== 5. cross-backend determinism (NFR-02) =="
GOLDEN_FILE="$PWD/.golden-digests.$$"
: > "$GOLDEN_FILE"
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

GATE_STAGE="real MoonBit example"
echo "== 5c. real MoonBit example (build -> bound -> instrument -> verify -> run) =="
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

GATE_STAGE="facade consumer example"
echo "== 5d. facade consumer example (separate module, facade API only) =="
if sh examples/facade_consumer/run.sh > docs/evidence/facade-consumer.txt 2>&1; then
  tail -4 docs/evidence/facade-consumer.txt
else
  cat docs/evidence/facade-consumer.txt
  echo "   FAIL: examples/facade_consumer/run.sh failed"
  exit 1
fi

GATE_STAGE="seven review demos"
echo "== 5c. seven review demos =="
if sh script/demo.sh > docs/evidence/demos.txt 2>&1; then
  tail -3 docs/evidence/demos.txt
else
  cat docs/evidence/demos.txt
  echo "   FAIL: a review demo failed"
  exit 1
fi

GATE_STAGE="LIA interoperability"
echo "== 5d. LIA 0.1 reference mapping =="
LIA_WT="${WASM_TOOLS:-}"
if [ -z "$LIA_WT" ] && command -v wasm-tools >/dev/null 2>&1; then
  LIA_WT=$(command -v wasm-tools)
fi
if [ -z "$LIA_WT" ] && [ -x "$PWD/temp/tools/cargo-bin/bin/wasm-tools" ]; then
  LIA_WT="$PWD/temp/tools/cargo-bin/bin/wasm-tools"
fi
LIA_TEST_STATUS="not executed (python3 missing)"
LIA_REPORT_STATUS="not executed (needs python3 jsonschema, wasm-tools and node)"
LIA_STATUS="$LIA_REPORT_STATUS"
if command -v python3 >/dev/null 2>&1; then
  set +e
  WASM_TOOLS="$LIA_WT" python3 script/lia_test.py > docs/evidence/lia-test.txt 2>&1
  LIA_TEST_RC=$?
  set -e
  tail -1 docs/evidence/lia-test.txt
  case "$LIA_TEST_RC" in
    0)
      LIA_TEST_STATUS="ok"
      if grep -Eq '; [1-9][0-9]* skipped;' docs/evidence/lia-test.txt; then
        LIA_TEST_STATUS="not executed (real CLI/wasm-tools/node smoke skipped)"
      fi
      ;;
    77) LIA_TEST_STATUS="not executed (python3 jsonschema unavailable)" ;;
    *)
      cat docs/evidence/lia-test.txt
      echo "   FAIL: LIA regression contract failed (exit $LIA_TEST_RC)"
      exit 1
      ;;
  esac
  if [ "$LIA_TEST_RC" = "77" ]; then
    printf '%s\n' "$LIA_REPORT_STATUS" > docs/evidence/lia-report.txt
    echo "   $LIA_REPORT_STATUS"
  elif command -v node >/dev/null 2>&1 && [ -n "$LIA_WT" ] && [ -x "$LIA_WT" ]; then
    if env -u LIWENFUEL_WASMOON -u LIWENFUEL_WASM5 -u LIWENFUEL_WASMTIME \
         python3 examples/lia/build_report.py --cli "$CLI" --wasm-tools "$LIA_WT" \
         > docs/evidence/lia-report.txt 2>&1; then
      cat docs/evidence/lia-report.txt
      LIA_REPORT_STATUS="ok"
    else
      cat docs/evidence/lia-report.txt
      echo "   FAIL: LIA public vector report failed"
      exit 1
    fi
  else
    printf '%s\n' "$LIA_REPORT_STATUS" > docs/evidence/lia-report.txt
    echo "   $LIA_REPORT_STATUS"
  fi
else
  printf '%s\n' "$LIA_TEST_STATUS" > docs/evidence/lia-test.txt
  printf '%s\n' "$LIA_REPORT_STATUS" > docs/evidence/lia-report.txt
  echo "   $LIA_TEST_STATUS"
  echo "   $LIA_REPORT_STATUS"
fi
if [ "$LIA_TEST_STATUS" = "ok" ] && [ "$LIA_REPORT_STATUS" = "ok" ]; then
  LIA_STATUS="ok"
else
  LIA_STATUS="$LIA_TEST_STATUS; public vectors: $LIA_REPORT_STATUS"
fi

GATE_STAGE="cross-runtime conformance"
exec 3>&1
{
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

echo "== 6i. second GC runtime (wasmoon interpreter differential) =="
if [ -n "${LIWENFUEL_WASMOON:-}" ] && [ -x "${LIWENFUEL_WASMOON}" ]; then
  GATE_STAGE="wasmoon differential"
  set +e
  python3 script/wasmoon_crosscheck_test.py --cli "$CLI" \
    --wasmoon "$LIWENFUEL_WASMOON" --out docs/evidence/wasmoon-crosscheck.txt
  WM_RC=$?
  set -e
  case "$WM_RC" in
    0) WASMOON_STATUS="ok" ;;
    77) WASMOON_STATUS="not executed (wasmoon unavailable)" ;;
    *)
      echo "   FAIL: wasmoon differential failed (exit $WM_RC)"
      exit 1
      ;;
  esac
else
  echo "   not executed: LIWENFUEL_WASMOON 未设置"
fi
GATE_STAGE="run --fuel"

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
  if "$CLI" conformance-levels --vectors "$LV_DIR" > docs/evidence/levels.txt 2>&1; then
    cat docs/evidence/levels.txt
  else
    LEVELS_RC=$?
    cat docs/evidence/levels.txt
    exit "$LEVELS_RC"
  fi
  rm -rf "$LV_DIR"
else
  printf '%s\n' "not executed: needs node and python3" > docs/evidence/levels.txt
  echo "   not executed: needs node and python3"
fi
} > docs/evidence/runtime.txt 2>&1
exec 1>&3 3>&-
cat docs/evidence/runtime.txt

GATE_STAGE="MWCBS corpus"
echo "== 7. corpus regression and MWCBS matrix =="
CORPUS_STATUS="not executed (python3 missing)"
if command -v python3 >/dev/null 2>&1; then
  if python3 script/corpus_report.py --self-test > docs/evidence/corpus-unit.txt 2>&1; then
    tail -1 docs/evidence/corpus-unit.txt
  else
    cat docs/evidence/corpus-unit.txt
    echo "   FAIL: corpus report contract failed"
    exit 1
  fi
  if LIWENFUEL_BIN="$CLI" WASM_TOOLS="$LIA_WT" sh script/corpus.sh \
       > docs/evidence/corpus.txt 2>&1; then
    cat docs/evidence/corpus.txt
    CORPUS_STATUS="ok"
  else
    cat docs/evidence/corpus.txt
    echo "   FAIL: MWCBS corpus regression failed"
    exit 1
  fi
else
  printf '%s\n' "$CORPUS_STATUS" > docs/evidence/corpus-unit.txt
  printf '%s\n' "$CORPUS_STATUS" > docs/evidence/corpus.txt
  echo "   $CORPUS_STATUS"
fi

# corpus_report.py rewrites docs/evidence/corpus.json with the current
# environment (including the CLI binary digest and start time). Rebind the
# checked-in history to that report so the next gate's pre-corpus history
# check sees a matched pair; the history tool exits 1 when changes exist.
if [ "$CORPUS_STATUS" = "ok" ]; then
  set +e
  python3 script/corpus_history.py \
    --previous docs/evidence/history/corpus-0.2.0.json \
    --current docs/evidence/corpus.json \
    --out docs/evidence/corpus-history.json \
    > docs/evidence/corpus-history.txt 2>&1
  ch_rc=$?
  set -e
  if [ "$ch_rc" -ne 0 ] && [ "$ch_rc" -ne 1 ]; then
    cat docs/evidence/corpus-history.txt
    echo "   FAIL: corpus_history.py crashed (exit $ch_rc)"
    exit 1
  fi
  if python3 script/corpus_history_test.py \
       > docs/evidence/corpus_history_test.txt 2>&1; then
    tail -1 docs/evidence/corpus_history_test.txt
  else
    cat docs/evidence/corpus_history_test.txt
    echo "   FAIL: corpus history refresh contract failed"
    exit 1
  fi
fi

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

GATE_STAGE="official WebAssembly suite"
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

GATE_STAGE="versioned release assets"
echo "== 8c. versioned release assets =="
RELEASE_ASSET_STATUS="not executed (python3 missing)"
if command -v python3 >/dev/null 2>&1; then
  if python3 script/release_assets_test.py > docs/evidence/release-assets-test.txt 2>&1; then
    tail -1 docs/evidence/release-assets-test.txt
  else
    cat docs/evidence/release-assets-test.txt
    echo "   FAIL: release asset contract failed"
    exit 1
  fi
  if python3 script/release_assets.py > docs/evidence/release-assets.txt 2>&1 && \
     python3 script/release_assets.py --verify >> docs/evidence/release-assets.txt 2>&1; then
    cat docs/evidence/release-assets.txt
    RELEASE_ASSET_STATUS="ok"
  else
    cat docs/evidence/release-assets.txt
    echo "   FAIL: release asset inventory failed"
    exit 1
  fi
else
  printf '%s\n' "$RELEASE_ASSET_STATUS" > docs/evidence/release-assets-test.txt
  printf '%s\n' "$RELEASE_ASSET_STATUS" > docs/evidence/release-assets.txt
  echo "   $RELEASE_ASSET_STATUS"
fi

GATE_STAGE="release provenance"
echo "== 8c2. SLSA-style release provenance =="
PROVENANCE_STATUS="not executed (python3 missing)"
if command -v python3 >/dev/null 2>&1; then
  if python3 script/provenance_test.py > docs/evidence/provenance-test.txt 2>&1; then
    tail -1 docs/evidence/provenance-test.txt
    PROVENANCE_STATUS="ok"
  else
    ARC=$?
    cat docs/evidence/provenance-test.txt
    if [ "$ARC" -eq 77 ]; then
      PROVENANCE_STATUS="not executed (ssh-keygen missing)"
      echo "   $PROVENANCE_STATUS"
    else
      echo "   FAIL: provenance contract failed"
      exit 1
    fi
  fi
  if python3 script/provenance.py emit --root . \
       --assets docs/evidence/release-assets.json \
       --out docs/evidence/provenance.json > docs/evidence/provenance.txt 2>&1 && \
     python3 script/provenance.py verify --root . \
       --statement docs/evidence/provenance.json >> docs/evidence/provenance.txt 2>&1; then
    cat docs/evidence/provenance.txt
  else
    cat docs/evidence/provenance.txt
    echo "   FAIL: release provenance emission failed"
    exit 1
  fi
else
  printf '%s\n' "$PROVENANCE_STATUS" > docs/evidence/provenance-test.txt
  printf '%s\n' "$PROVENANCE_STATUS" > docs/evidence/provenance.txt
  echo "   $PROVENANCE_STATUS"
fi

GATE_STAGE="release identity contract"
echo "== 8d. release identity contract =="
if command -v python3 >/dev/null 2>&1; then
  if PYTHONDONTWRITEBYTECODE=1 python3 script/release_identity_test.py \
       > docs/evidence/release-identity-test.txt 2>&1; then
    tail -1 docs/evidence/release-identity-test.txt
  else
    cat docs/evidence/release-identity-test.txt
    echo "   FAIL: release identity contract failed"
    exit 1
  fi
else
  printf '%s\n' "not executed (python3 missing)" > docs/evidence/release-identity-test.txt
  echo "   not executed: python3 missing"
fi

echo "== 8e. consumer audit failure contract =="
GATE_STAGE="consumer audit failure contract"
AUDIT_STATUS="not reached"
if command -v python3 >/dev/null 2>&1; then
  if python3 script/audit_test.py "$CLI" > docs/evidence/audit-contract.txt 2>&1; then
    cat docs/evidence/audit-contract.txt
    AUDIT_STATUS="ok"
  else
    cat docs/evidence/audit-contract.txt
    AUDIT_STATUS="failed"
    echo "   FAIL: consumer audit contract failed"
    exit 1
  fi
else
  printf '%s\n' "$AUDIT_STATUS" > docs/evidence/audit-contract.txt
  echo "   $AUDIT_STATUS"
fi

GATE_STAGE="evidence summary"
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
  echo "## CLI 身份"
  echo
  echo "cli-identity: ok"
  cat docs/evidence/cli-identity.txt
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
  echo "## 工具链锁定"
  echo
  echo "toolchain-test: $TOOLCHAIN_TEST_STATUS"
  echo
  echo "## 消费者审计"
  echo
  echo "audit: $AUDIT_STATUS"
  echo
  echo "## 证明与契约门禁"
  echo
  echo "assurance: $ASSURANCE_STATUS"
  echo
  echo '```'
  for assurance_script in proof_test proof_vector_test cost_baseline_test release_bundle_test contract_test abi_meter_test abi_boundary_test proof_gate_test proof_gate_action_test version_replay_test tool_divergence_test corpus_history_test failure_vector_test perf_trend_test version_gate_action_test cost_gate_action_test calibration_trend_test receipt_status_test invocation_context_test component_receipt_test future_context_test stream_context_test declaration_test gc_profile_test gc_phase_c_test gc_phase_c2_test gc_phase_c3_test gc_phase_c4_test gc_phase_c5_test gc_phase_c6_test gc_phase_c7_test gc_phase_c8_test gc_phase_c9_test gc_phase_c10_test gc_phase_c11_test gc_phase_c12_test gc_phase_c13_test gc_phase_c14_test gc_phase_c15_test gc_phase_c16_test gc_phase_c17_test gc_phase_c18_test gc_phase_c19_test gc_phase_c20_test gc_phase_c21_test gc_phase_c22_test gc_phase_c23_test gc_phase_c24_test gc_phase_c25_test gc_phase_c26_test gc_phase_c27_test gc_phase_c28_test gc_phase_c29_test gc_phase_c30_test gc_phase_c31_test gc_phase_c32_test gc_phase_c33_test gc_phase_c34_test gc_phase_c35_test gc_phase_c36_test gc_phase_c37_test gc_phase_c38_test gc_phase_c39_test gc_phase_c40_test gc_phase_c41_test gc_phase_c42_test gc_phase_c43_test gc_phase_c44_test gc_phase_c45_test gc_phase_c46_test gc_phase_c47_test gc_phase_c48_test gc_phase_c49_test gc_phase_c50_test gc_phase_c51_test gc_phase_c52_test gc_phase_c53_test gc_phase_c54_test gc_phase_c55_test gc_phase_c56_test gc_phase_c57_test gc_phase_c58_test gc_phase_c59_test gc_phase_c60_test gc_phase_c61_test gc_phase_c62_test gc_phase_c63_test gc_phase_c64_test gc_phase_c65_test gc_phase_c66_test gc_phase_c67_test gc_phase_c68_test gc_phase_c69_test gc_phase_c70_test gc_phase_c71_test gc_phase_c72_test gc_phase_c73_test gc_phase_c74_test gc_phase_c75_test gc_phase_c76_test gc_phase_c77_test gc_phase_c78_test gc_phase_c79_test gc_phase_c80_test gc_phase_c81_test gc_phase_c82_test gc_phase_c83_test gc_phase_c84_test gc_phase_c85_test gc_phase_c86_test gc_phase_c87_test gc_phase_c88_test gc_phase_c89_test gc_phase_c90_test gc_phase_c91_test gc_phase_c92_test gc_phase_c93_test gc_phase_c94_test gc_phase_c95_test gc_phase_c96_test gc_phase_c97_test gc_phase_c98_test gc_phase_c99_test gc_phase_c107_test gc_phase_c108_test gc_phase_c106_test gc_phase_c105_test gc_phase_c104_test gc_phase_c103_test gc_phase_c102_test gc_phase_c101_test gc_phase_c100_test gc_vector_v2_test gc_business_corpus_test gc_core_metering_test gc_vector_test gc_type_diff_test ref_control_test identity_test v8_printed_test help_coverage_test cli_group_test release_sign_test identity_gate_action_test gc_receipt_test component_check_test gc_bound_test reference_receipt_test gc_real_corpus_test; do
    tail -1 "docs/evidence/$assurance_script.txt" 2>/dev/null || true
  done
  echo '```'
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
  echo "## Wasm-GC / Component 特性边界"
  echo
  echo "feature-profile: $FEATURE_STATUS"
  echo
  echo "## 真实 MoonBit 示例"
  echo
  echo "moonbit-example: $MOONBIT_EX_STATUS"
  echo
  echo "## 门面库消费示例"
  echo
  echo "facade-consumer: ok"
  echo
  echo "## 七个评审演示"
  echo
  echo "demos: ran 01-07 (see docs/evidence/demos.txt)"
  echo
  echo "## LIA 0.1"
  echo
  echo "lia: $LIA_STATUS"
  if [ -s docs/evidence/lia-test.txt ]; then
    grep -E '^lia: ' docs/evidence/lia-test.txt || true
  fi
  if [ -s docs/evidence/lia-report.txt ]; then
    grep -E '^wrote ' docs/evidence/lia-report.txt || true
  fi
  echo
  echo "## MWCBS 语料"
  echo
  echo "corpus: $CORPUS_STATUS"
  if [ -s docs/evidence/corpus-unit.txt ]; then
    grep -E '^corpus-report: ' docs/evidence/corpus-unit.txt || true
  fi
  if [ -s docs/evidence/corpus.txt ]; then
    grep -E '^corpus: ' docs/evidence/corpus.txt || true
  fi
  echo
  echo "## 版本化发布资产"
  echo
  echo "release-assets: $RELEASE_ASSET_STATUS"
  if [ -s docs/evidence/release-assets.txt ]; then
    grep -E '^release-assets: ' docs/evidence/release-assets.txt || true
  fi
  echo
  echo "## 发布溯源（SLSA / in-toto）"
  echo
  echo "provenance: $PROVENANCE_STATUS"
  if [ -s docs/evidence/provenance.txt ]; then
    grep -E '^provenance: ' docs/evidence/provenance.txt || true
  fi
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
  echo "wasm5-engine: $WASM5_STATUS"
  if [ "$WASM5_STATUS" = "ok" ]; then
    grep -E '^(path|sha256|smoke)=' docs/evidence/wasm5-engine.txt
  fi
  echo
  echo "## 第三执行环境（wasmoon）"
  echo
  echo "wasmoon-engine: $WASMOON_STATUS"
  if [ "$WASMOON_STATUS" = "ok" ] && [ -s docs/evidence/wasmoon-crosscheck.txt ]; then
    grep -E '^(wasmoon:|cases:|summary:|component:)' docs/evidence/wasmoon-crosscheck.txt || true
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
  if [ "$FEATURE_STATUS" != "ok" ]; then
    echo "- Wasm-GC / Component 特性边界：$FEATURE_STATUS"
    UNEXEC=1
  fi
  if [ "$WASM5_STATUS" != "ok" ]; then
    echo "- wasm5 测试引擎：$WASM5_STATUS"
    UNEXEC=1
  fi
  if [ "$TOOLCHAIN_TEST_STATUS" != "ok" ]; then
    echo "- 工具链锁定测试：$TOOLCHAIN_TEST_STATUS"
    UNEXEC=1
  fi
  if [ "$AUDIT_STATUS" != "ok" ]; then
    echo "- 消费者审计契约：$AUDIT_STATUS"
    UNEXEC=1
  fi
  if [ "$LIA_STATUS" != "ok" ]; then
    echo "- LIA 回归与公开向量：$LIA_STATUS"
    UNEXEC=1
  fi
  if [ "$CORPUS_STATUS" != "ok" ]; then
    echo "- MWCBS 语料：$CORPUS_STATUS"
    UNEXEC=1
  fi
  if [ "$RELEASE_ASSET_STATUS" != "ok" ]; then
    echo "- 版本化发布资产：$RELEASE_ASSET_STATUS"
    UNEXEC=1
  fi
  if [ "$PROVENANCE_STATUS" != "ok" ]; then
    echo "- 发布溯源：$PROVENANCE_STATUS"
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

GATE_STAGE="evidence manifest"
echo "== 9b. evidence manifest (P0-3) =="
if command -v python3 >/dev/null 2>&1; then
  if PYTHONDONTWRITEBYTECODE=1 python3 script/evidence_manifest_test.py \
       > docs/evidence/evidence-manifest-test.txt 2>&1; then
    tail -1 docs/evidence/evidence-manifest-test.txt
  else
    cat docs/evidence/evidence-manifest-test.txt
    echo "   FAIL: evidence manifest contract failed"
    exit 1
  fi
  python3 script/evidence_manifest.py --gate-exit 0 --command "sh script/check.sh" || {
    echo "   FAIL: evidence manifest generation failed"
    exit 1
  }
  python3 script/evidence_manifest.py --verify docs/evidence/evidence-manifest.json || {
    echo "   FAIL: evidence manifest does not match the evidence on disk"
    exit 1
  }
else
  printf '%s\n' "not executed (python3 missing)" > docs/evidence/evidence-manifest-test.txt
  echo "   not executed: python3 missing (evidence-manifest.json not refreshed)"
fi

GATE_STAGE="release identity verification"
echo "== 9c. release identity =="
RELEASE_IDENTITY_STATUS="not executed (python3 missing)"
if command -v python3 >/dev/null 2>&1; then
  if RELEASE_IDENTITY_RESULT=$(python3 script/release_identity.py \
       --consumer-evidence docs/evidence/consumer-install.json); then
    printf '%s\n' "$RELEASE_IDENTITY_RESULT"
  else
    echo "   FAIL: release identity generation failed"
    exit 1
  fi
  if RELEASE_IDENTITY_STATUS=$(python3 script/release_identity.py --verify); then
    printf '%s\n' "$RELEASE_IDENTITY_STATUS"
  else
    echo "   FAIL: release identity does not match current state"
    exit 1
  fi
else
  echo "   $RELEASE_IDENTITY_STATUS"
fi

if [ "$NOTEXEC_N" != "0" ] || [ "$SPEC_STATUS" != "ok" ] || [ "$SCHEMA_STATUS" != "ok" ] || \
   [ "$FEATURE_STATUS" != "ok" ] || [ "$TOOLCHAIN_TEST_STATUS" != "ok" ] || \
   [ "$AUDIT_STATUS" != "ok" ] || \
   [ "$MOONBIT_EX_STATUS" != "ok" ] || [ "$EXTVAL_STATUS" != "ok" ] || \
   [ "$LIA_STATUS" != "ok" ] || [ "$CORPUS_STATUS" != "ok" ] || \
   [ "$RELEASE_ASSET_STATUS" != "ok" ] || [ "$WASM5_STATUS" != "ok" ]; then
  echo "== gate INCOMPLETE; required checks were NOT EXECUTED (see docs/evidence/check-summary.md) =="
  exit 1
else
  case "$RELEASE_IDENTITY_STATUS" in
    *"release-identity: released;"*) echo "== all green ==" ;;
    *"release-identity: candidate;"*) echo "== core gate all green; release identity is CANDIDATE, not released ==" ;;
    *"release-identity: blocked;"*) echo "== core gate all green; release identity is BLOCKED, not released ==" ;;
    *) echo "== core gate all green; release identity not verified as released ==" ;;
  esac
fi
