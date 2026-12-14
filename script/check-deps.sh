#!/bin/sh
# 依赖方向检查（DOC-02 §TCB 隔离、DOC-06 Red Line 4）。
#
# TCB 包只允许白名单内的项目内依赖。这里用允许列表而不是黑名单，
# 避免“绕过 plan/instrument 却引入别的实现相关包”。
#
#   src/verify     仅 wasm, cost, cert
#   src/verify_v2  仅 wasm, cost, cert, verify（测试块同样受限）
#   src/proof      仅 wasm, cost, cert, verify, verify_v2, symbolic
#                  （测试块允许 instrument，生产代码不允许）
set -e
cd "$(dirname "$0")/.."

STATUS=0

check_pkg() {
  PKG="$1"
  NAME="$2"
  ALLOWED="$3"
  ALLOW_TEST_ONLY="$4"
  if [ ! -f "$PKG" ]; then
    echo "FAIL: $PKG 不存在"
    STATUS=1
    return
  fi
  OUT=$(awk -v allowed="^zhanshishan/liwenfuel/($ALLOWED)$" \
             -v name="$NAME" \
             -v allow_test="$ALLOW_TEST_ONLY" '
    function flush(   i, dep) {
      if (!inblock) return
      for (i = 1; i <= n; i++) {
        dep = items[i]
        if (dep !~ allowed) {
          if (testblock && allow_test == "1") {
            printf "NOTE: %s 仅在测试块依赖 %s\n", name, dep
          } else {
            printf "FAIL: %s 依赖白名单外的 %s\n", name, dep
            bad = 1
          }
        }
      }
      n = 0
    }
    BEGIN { inblock = 0; testblock = 0; n = 0; bad = 0 }
    /^[[:space:]]*import[[:space:]]*\{/ { inblock = 1; testblock = 0; n = 0; next }
    inblock && /^[[:space:]]*\}/ {
      if ($0 ~ /for[[:space:]]*"test"/) testblock = 1
      flush()
      inblock = 0
      next
    }
    inblock && match($0, /"zhanshishan\/liwenfuel\/src\/[^"]*"/) {
      items[++n] = substr($0, RSTART + 1, RLENGTH - 2)
    }
    END { if (bad) exit 1 }
  ' "$PKG") || STATUS=1
  if [ -n "$OUT" ]; then
    echo "$OUT"
  fi
}

check_pkg src/verify/moon.pkg    src/verify    'src/wasm|src/cost|src/cert' 0
check_pkg src/verify_v2/moon.pkg src/verify_v2 'src/wasm|src/cost|src/cert|src/verify' 0
check_pkg src/proof/moon.pkg     src/proof     'src/wasm|src/cost|src/cert|src/verify|src/verify_v2|src/symbolic' 1

if [ "$STATUS" -ne 0 ]; then
  echo "FAIL: TCB 依赖白名单被破坏"
  exit 1
fi
echo "OK: src/verify 仅依赖 wasm, cost, cert"
echo "OK: src/verify_v2 仅依赖 wasm, cost, cert, verify"
echo "OK: src/proof 仅依赖 wasm, cost, cert, verify, verify_v2, symbolic（测试除外）"
