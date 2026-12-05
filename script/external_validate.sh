#!/bin/sh
# External validator differential (P0-4).
#
# Uses wasm-tools (bytecodealliance, Apache-2.0 WITH LLVM-exception) as an
# independent decoder/validator:
#   - every module we instrument must still validate, when the input was valid;
#   - inputs that wasm-tools rejects are counted as invalid-input, not as a
#     pass: LIWENFuel decodes structure and verifies metering, it is not a
#     Wasm type checker;
#   - shipped metered fixtures must validate;
#   - a truncated metered module must be rejected by both tools.
#
# If WABT's wasm-validate is installed, every output accepted by wasm-tools is
# also validated with `wasm-validate --enable-all`; disagreement is a mismatch.
# WABT is optional and reported as not-executed when missing.
#
# wasm-tools is optional: without it the step is NOT EXECUTED (exit 77),
# never a pass. Set WASM_TOOLS=/path/to/wasm-tools, or install it into
# temp/tools/cargo-bin/bin (see docs/toolchain.md).
set -eu
cd "$(dirname "$0")/.."

BIN="${LIWENFUEL_BIN:-_build/native/debug/build/cmd/liwenfuel/liwenfuel.exe}"
[ -x "$BIN" ] || { echo "external-validator: missing $BIN" >&2; exit 1; }

WT="${WASM_TOOLS:-}"
if [ -z "$WT" ] && [ -x "$PWD/temp/tools/cargo-bin/bin/wasm-tools" ]; then
  WT="$PWD/temp/tools/cargo-bin/bin/wasm-tools"
fi
if [ -z "$WT" ] && command -v wasm-tools >/dev/null 2>&1; then
  WT=$(command -v wasm-tools)
fi
if [ -z "$WT" ]; then
  echo "external-validator: not executed (wasm-tools not found; set WASM_TOOLS)" >&2
  exit 77
fi

WV="${WABT_VALIDATE:-}"
if [ -z "$WV" ] && command -v wasm-validate >/dev/null 2>&1; then
  WV=$(command -v wasm-validate)
fi

TMP="${TMPDIR:-/tmp}/liwenfuel_extval.$$"
mkdir -p "$TMP"
trap 'rm -rf "$TMP"' EXIT

ORIGINALS="examples/add.wasm"
for d in .mooncakes/moonbitlang/wasm5/smith .mooncakes/moonbitlang/wasm5/test/simple; do
  if [ -d "$d" ]; then
    for f in "$d"/*.wasm; do
      [ -f "$f" ] && ORIGINALS="$ORIGINALS $f"
    done
  fi
done

LARGE=""
if command -v python3 >/dev/null 2>&1; then
  LARGE=$(python3 tests/large/gen_large.py "$TMP/large" 2>/dev/null | head -1 || true)
  if [ -n "$LARGE" ] && [ -f "$LARGE" ]; then
    ORIGINALS="$ORIGINALS $LARGE"
  fi
fi

total=0; originals_valid=0; invalid_input=0
instrumented=0; out_valid=0; unsupported=0; mismatches=0
wabt_orig_checked=0; wabt_orig_valid=0; wabt_orig_rejected=0
wabt_checked=0; wabt_valid=0; wabt_mismatches=0
large_in=0; large_out=0

for f in $ORIGINALS; do
  total=$((total + 1))
  if ! "$WT" validate "$f" >/dev/null 2>"$TMP/wt.err"; then
    invalid_input=$((invalid_input + 1))
    echo "  invalid-input: $f ($(head -1 "$TMP/wt.err"))"
    continue
  fi
  originals_valid=$((originals_valid + 1))
  # WABT 的启用特性集与 wasm-tools 不完全一致：只有 WABT 也接受的原模块
  # 才进入输出差分，否则记 wabt 不支持的输入，不计 mismatch。
  wv_orig_ok=0
  if [ -n "$WV" ]; then
    wabt_orig_checked=$((wabt_orig_checked + 1))
    if "$WV" --enable-all "$f" >/dev/null 2>"$TMP/wv0.err"; then
      wv_orig_ok=1
      wabt_orig_valid=$((wabt_orig_valid + 1))
    else
      wabt_orig_rejected=$((wabt_orig_rejected + 1))
      echo "  wabt-unsupported-input: $f ($(head -1 "$TMP/wv0.err"))"
    fi
  fi
  if err=$("$BIN" instrument "$f" -o "$TMP/out.m.wasm" --cert off 2>&1 >/dev/null); then
    instrumented=$((instrumented + 1))
    if "$WT" validate "$TMP/out.m.wasm" >/dev/null 2>"$TMP/wt2.err"; then
      out_valid=$((out_valid + 1))
      if [ -n "$WV" ] && [ "$wv_orig_ok" = "1" ]; then
        wabt_checked=$((wabt_checked + 1))
        if "$WV" --enable-all "$TMP/out.m.wasm" >/dev/null 2>"$TMP/wv.err"; then
          wabt_valid=$((wabt_valid + 1))
        else
          wabt_mismatches=$((wabt_mismatches + 1))
          mismatches=$((mismatches + 1))
          echo "  MISMATCH WABT rejected an output accepted by wasm-tools: $f ($(head -1 "$TMP/wv.err"))"
        fi
      fi
    else
      mismatches=$((mismatches + 1))
      echo "  MISMATCH instrumented output rejected: $f ($(head -1 "$TMP/wt2.err"))"
    fi
    if [ "$f" = "$LARGE" ]; then
      large_in=$(wc -c < "$f" | tr -d ' ')
      large_out=$(wc -c < "$TMP/out.m.wasm" | tr -d ' ')
    fi
  else
    if echo "$err" | grep -q "LF-E002"; then
      unsupported=$((unsupported + 1))
    else
      mismatches=$((mismatches + 1))
      echo "  MISMATCH instrument failed outside LF-E002: $f ($err)"
    fi
  fi
done

# 已发布的插桩夹具是产物，不是输入：只校验，不再次插桩。
fixtures=0; fixtures_valid=0
for f in tests/lab_vectors/*.metered.wasm tests/conform/*.metered.wasm; do
  [ -f "$f" ] || continue
  fixtures=$((fixtures + 1))
  if "$WT" validate "$f" >/dev/null 2>"$TMP/wt3.err"; then
    fixtures_valid=$((fixtures_valid + 1))
    if [ -n "$WV" ] && ! "$WV" --enable-all "$f" >/dev/null 2>"$TMP/wv3.err"; then
      wabt_mismatches=$((wabt_mismatches + 1))
      mismatches=$((mismatches + 1))
      echo "  MISMATCH WABT rejected a fixture accepted by wasm-tools: $f ($(head -1 "$TMP/wv3.err"))"
    fi
  else
    mismatches=$((mismatches + 1))
    echo "  MISMATCH fixture rejected: $f ($(head -1 "$TMP/wt3.err"))"
  fi
done

# 负向对照：截断的插桩产物必须被两个工具同时拒绝。
NEG="ok"
"$BIN" instrument examples/add.wasm -o "$TMP/neg.m.wasm" --cert off >/dev/null 2>&1
SZ=$(wc -c < "$TMP/neg.m.wasm" | tr -d ' ')
head -c $((SZ - 1)) "$TMP/neg.m.wasm" > "$TMP/neg.bad.wasm"
if "$WT" validate "$TMP/neg.bad.wasm" >/dev/null 2>&1; then
  NEG="failed: wasm-tools accepted a truncated module"
  mismatches=$((mismatches + 1))
fi
if "$BIN" verify "$TMP/neg.bad.wasm" >/dev/null 2>&1; then
  NEG="failed: liwenfuel verify accepted a truncated module"
  mismatches=$((mismatches + 1))
fi
if [ -n "$WV" ] && "$WV" --enable-all "$TMP/neg.bad.wasm" >/dev/null 2>&1; then
  NEG="failed: WABT accepted a truncated module"
  wabt_mismatches=$((wabt_mismatches + 1))
  mismatches=$((mismatches + 1))
fi

WT_VER=$("$WT" --version 2>/dev/null | head -1)
echo "external-validator: originals=$total valid=$originals_valid invalid-input=$invalid_input instrumented=$instrumented outputs-valid=$out_valid unsupported=$unsupported fixtures=$fixtures fixtures-valid=$fixtures_valid mismatches=$mismatches negative-control=$NEG"
echo "external-validator: tool=$WT_VER"
if [ -n "$WV" ]; then
  WV_VER=$("$WV" --version 2>/dev/null | head -1)
  echo "external-validator: wabt originals-checked=$wabt_orig_checked accepted=$wabt_orig_valid rejected=$wabt_orig_rejected outputs-checked=$wabt_checked valid=$wabt_valid mismatches=$wabt_mismatches tool=$WV_VER"
else
  echo "external-validator: wabt not executed (wasm-validate not found)"
fi
if [ -n "$LARGE" ]; then
  echo "large-module: in=$large_in out=$large_out"
fi
if [ "$mismatches" != "0" ]; then
  exit 1
fi
