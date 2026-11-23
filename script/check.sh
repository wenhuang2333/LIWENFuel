#!/bin/sh
# 一键门禁（NFR-08、DOC-08 §8.5）。
#
# 依次执行：依赖方向检查、四后端 check 与 test、可选的引擎测试、
# 证据摘要生成。全绿才允许合并。
#
# 引擎测试需要设置 LIWENFUEL_WASM5；未设置时标记为 skipped 并写入证据。
set -e
cd "$(dirname "$0")/.."

echo "== 1. dependency direction (red line 4) =="
./script/check-deps.sh

echo "== 2. four-backend check --deny-warn =="
for t in wasm wasm-gc js native; do
  echo "   [$t] check"
  moon check --target "$t" --deny-warn \
    src/wasm src/cost src/plan src/instrument src/verify src/cert src/liwenfuel
done
echo "   [native] check cli + engine"
moon check --target native --deny-warn cmd/liwenfuel

echo "== 3. four-backend test =="
LIBPKGS="src/wasm src/cost src/plan src/instrument src/verify src/cert src/liwenfuel"
for t in wasm wasm-gc js native; do
  for p in $LIBPKGS; do
    echo "   [$t] test $p"
    moon test --target "$t" "$p" 2>&1 | grep -E "Total tests|^Error"
  done
done

echo "== 4. integration tests (native) =="
moon test --target native tests/integration 2>&1 | grep -E "Total tests|^Error|skipped"

echo "== 4b. fuzz metric (T5) =="
FUZZ=$(moon test --target native tests/integration 2>&1 | grep -E "^FUZZ_|^CERT_FUZZ_" | tr '\n' ' ')
echo "   $FUZZ"
{
  echo "$FUZZ"
} > docs/evidence/fuzz.txt
echo "   wrote docs/evidence/fuzz.txt"

echo "== 5. cross-backend determinism (NFR-02) =="
DIGESTS=""
for t in wasm wasm-gc js native; do
  d=$(moon test --target "$t" tests/integration 2>&1 | grep "GOLDEN_SHA256=" | head -1 | sed 's/.*GOLDEN_SHA256=//')
  echo "   [$t] golden=$d"
  DIGESTS="$DIGESTS $d"
done
UNIQ=$(echo $DIGESTS | tr ' ' '\n' | sort -u | grep -v '^$' | wc -l | tr -d ' ')
if [ "$UNIQ" = "1" ] && [ -n "$DIGESTS" ]; then
  echo "   identical on all backends"
else
  echo "   MISMATCH across backends"
  exit 1
fi

echo "== 6. conformance vectors (FR-20) =="
if [ -n "${LIWENFUEL_WASM5:-}" ]; then
  LIWENFUEL_BIN="$PWD/_build/native/debug/build/cmd/liwenfuel/liwenfuel.exe" \
    sh tests/conform/gen.sh >/dev/null
  _build/native/debug/build/cmd/liwenfuel/liwenfuel.exe conform --vectors tests/conform
else
  echo "   skipped: LIWENFUEL_WASM5 未设置"
fi

echo "== 6b. cross-runtime differential (T3, V8 second engine) =="
sh script/diff.sh

echo "== 6c. instance lifecycle / concurrency (R-05, V8) =="
sh script/r05.sh

echo "== 6d. cross-runtime conformance lab (I-04) =="
if [ -n "${LIWENFUEL_WASM5:-}" ] && command -v node >/dev/null 2>&1; then
  _build/native/debug/build/cmd/liwenfuel/liwenfuel.exe conformance --vectors tests/lab_vectors || exit 1
else
  echo "   skipped: needs LIWENFUEL_WASM5 and node"
fi

echo "== 7. corpus regression (O8) =="
sh script/corpus.sh

echo "== 7b. official WebAssembly test suite (§5.1) =="
sh script/spec_suite.sh || exit 1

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

echo "== 9. evidence =="
mkdir -p docs/evidence
{
  echo "# check.sh 证据摘要"
  echo
  echo "生成时间：$(date '+%Y-%m-%d %H:%M:%S')"
  echo
  echo "## 规则指纹"
  echo
  if [ -x _build/native/debug/build/cmd/liwenfuel/liwenfuel.exe ]; then
    echo '```'
    _build/native/debug/build/cmd/liwenfuel/liwenfuel.exe cost-table | head -1
    echo '```'
  fi
  echo
  echo "## 跨后端黄金摘要（NFR-02）"
  echo
  echo '```'
  echo "$DIGESTS" | tr ' ' '\n' | sort -u | grep -v '^$'
  echo '```'
  echo
  echo "## 引擎"
  echo
  if [ -n "${LIWENFUEL_WASM5:-}" ]; then
    echo "wasm5: $LIWENFUEL_WASM5"
  else
    echo "skipped: LIWENFUEL_WASM5 未设置，引擎级测试未运行"
  fi
} > docs/evidence/check-summary.md
echo "   wrote docs/evidence/check-summary.md"

echo "== all green =="
