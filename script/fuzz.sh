#!/bin/sh
# 分级 fuzz 入口（第二轮基线 §7.3）。
#
#   script/fuzz.sh pr                 门禁级：固定种子、400 次
#   script/fuzz.sh nightly            夜间：10000 次，种子按日期
#   script/fuzz.sh release            发布：20000 次，种子按日期
#   script/fuzz.sh replay <file>      复现归档输入
#
# 迭代数与种子可用 LIWENFUEL_FUZZ_ITERS / LIWENFUEL_FUZZ_SEED 覆盖。
# 夜间与发布模式把最后一条输入写到 temp/fuzz-archive/（可用
# LIWENFUEL_FUZZ_SAVE_DIR 覆盖），崩溃后可用 replay 复现。
set -eu

ROOT=$(cd "$(dirname "$0")/.." && pwd)
cd "$ROOT"

MODE=${1:-pr}
case "$MODE" in
  pr)
    ITERS=${LIWENFUEL_FUZZ_ITERS:-400}
    SEED=${LIWENFUEL_FUZZ_SEED:-pr-fixed-v1}
    ARCHIVE=
    ;;
  nightly)
    ITERS=${LIWENFUEL_FUZZ_ITERS:-10000}
    SEED=${LIWENFUEL_FUZZ_SEED:-nightly-$(date +%Y%m%d)}
    ARCHIVE=${LIWENFUEL_FUZZ_SAVE_DIR:-$ROOT/temp/fuzz-archive}
    ;;
  release)
    ITERS=${LIWENFUEL_FUZZ_ITERS:-20000}
    SEED=${LIWENFUEL_FUZZ_SEED:-release-$(date +%Y%m%d)}
    ARCHIVE=${LIWENFUEL_FUZZ_SAVE_DIR:-$ROOT/temp/fuzz-archive}
    ;;
  replay)
    if [ $# -lt 2 ]; then
      echo "usage: script/fuzz.sh replay <file>" >&2
      exit 1
    fi
    FILE=$2
    RC=0
    OUT=$(LIWENFUEL_FUZZ_REPLAY="$FILE" moon test --target native tests/integration -f '*fuzz replay*' 2>&1) || RC=$?
    if [ "$RC" -ne 0 ] || echo "$OUT" | grep -q 'failed: [1-9]'; then
      echo "$OUT" | tail -30
      echo "replay failed (moon test exited $RC)" >&2
      exit 1
    fi
    echo "$OUT" | grep -E '^FUZZ_REPLAY=' || {
      echo "$OUT" | tail -20
      echo "replay produced no classification" >&2
      exit 1
    }
    exit 0
    ;;
  *)
    echo "usage: script/fuzz.sh [pr|nightly|release|replay <file>]" >&2
    exit 1
    ;;
esac

if [ -n "$ARCHIVE" ]; then
  case "$ARCHIVE" in
    /*) ;;
    *) ARCHIVE="$ROOT/$ARCHIVE" ;;
  esac
  mkdir -p "$ARCHIVE"
  export LIWENFUEL_FUZZ_SAVE_DIR="$ARCHIVE"
fi
export LIWENFUEL_FUZZ_ITERS="$ITERS"
export LIWENFUEL_FUZZ_SEED="$SEED"

RC=0
OUT=$(moon test --target native tests/integration 2>&1) || RC=$?
if [ "$RC" -ne 0 ] || echo "$OUT" | grep -q 'failed: [1-9]'; then
  echo "$OUT" | tail -40
  echo "fuzz ($MODE) failed (moon test exited $RC)" >&2
  exit 1
fi
LINES=$(echo "$OUT" | grep -E '^(FUZZ_|CERT_FUZZ_)' || true)
if [ -z "$LINES" ]; then
  echo "fuzz ($MODE) produced no metrics" >&2
  exit 1
fi
mkdir -p _build/evidence
REPORT="_build/evidence/fuzz-$MODE.txt"
{
  echo "mode=$MODE"
  echo "seed=$SEED"
  echo "iters=$ITERS"
  echo "moon=$(moon version 2>/dev/null | head -1)"
  echo "platform=$(uname -srm)"
  echo "$LINES"
} > "$REPORT"
echo "$LINES"
echo "wrote $REPORT"
