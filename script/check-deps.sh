#!/bin/sh
# 依赖方向检查（DOC-05 §5.1、NFR-09、红线 4）。
#
# verify 是独立验证器：只允许依赖 wasm（解码）、cost（成本表）与 cert
# （SHA-256 / 收据解析）。不得依赖 plan 或 instrument，也不得新增其它
# 项目内依赖。这里用允许列表而不是只黑名单两个包，避免“绕过 plan/instrument
# 却偷偷引入别的实现相关包”。
set -e
cd "$(dirname "$0")/.."

PKG="src/verify/moon.pkg"
ALLOWED='src/wasm|src/cost|src/cert'
EXTRA=$(grep -oE '"[^"]*src/[^"]*"' "$PKG" | tr -d '"' | grep -vE "^zhanshishan/liwenfuel/($ALLOWED)$" || true)
if [ -n "$EXTRA" ]; then
  echo "FAIL: src/verify has a dependency outside {wasm, cost, cert}:"
  echo "$EXTRA"
  exit 1
fi
echo "OK: src/verify depends only on wasm, cost, cert"
grep -E 'src/' "$PKG" || true
