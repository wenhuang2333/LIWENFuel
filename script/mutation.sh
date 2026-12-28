#!/bin/sh
# M01–M27 变异目录映射（DOC-08 §8.3；2026-11-26 评审 G-06）。
#
# 做三件事，全部可直接核对：
#   1. 跑 T4 变异测试套件，测试进程的退出码与 failed 计数都必须为绿；
#   2. 从测试源码收集被标注的 M 编号，要求 01–27 一个不缺；
#   3. 对每个不健全编号，确认其测试块里存在“断言拒绝”的语句。
#      M04 是等价变异体（默认模式接受多扣），单独计数，不要求拒绝。
#
# 输出一行机器可读分母，并写入 _build/evidence/mutation.txt 供 DOC-14 引用。
set -e
cd "$(dirname "$0")/.."

OUT=$(moon test --target native tests/integration -f '*T4*' 2>&1) || {
  echo "$OUT" | tail -40
  echo "mutation: FAIL (T4 suite exited non-zero)" >&2
  exit 1
}
if echo "$OUT" | grep -q 'failed: [1-9]'; then
  echo "$OUT" | tail -40
  echo "mutation: FAIL (T4 suite reported failed tests)" >&2
  exit 1
fi
TESTS=$(echo "$OUT" | sed -n 's/^Total tests: \([0-9]*\).*/\1/p' | head -1)
[ -n "$TESTS" ] || { echo "mutation: FAIL (no test summary)" >&2; exit 1; }

# G-06 真实分母：来自语料上的逐计量点变异测试，不是写死的编号数。
CORPUS=$(echo "$OUT" | grep -E '^CORPUS_MUT ' | tail -1)
if [ -z "$CORPUS" ]; then
  echo "mutation: FAIL (no per-corpus/per-position denominator; the T4 corpus test did not run)" >&2
  exit 1
fi
c_modules=$(echo "$CORPUS" | sed -n 's/.*modules=\([0-9]*\).*/\1/p')
c_skipped=$(echo "$CORPUS" | sed -n 's/.*skipped=\([0-9]*\).*/\1/p')
c_positions=$(echo "$CORPUS" | sed -n 's/.*positions=\([0-9]*\).*/\1/p')
c_dynamic=$(echo "$CORPUS" | sed -n 's/.*dynamic=\([0-9]*\).*/\1/p')
c_unsound=$(echo "$CORPUS" | sed -n 's/.*unsound=\([0-9]*\).*/\1/p')
c_killed=$(echo "$CORPUS" | sed -n 's/.*killed=\([0-9]*\).*/\1/p')
c_equiv=$(echo "$CORPUS" | sed -n 's/.*equivalent=\([0-9]*\).*/\1/p')
c_accepted=$(echo "$CORPUS" | sed -n 's/.*accepted=\([0-9]*\).*/\1/p')
if [ "$c_modules" -lt 1 ] || [ "$c_positions" -lt 1 ] || [ "$c_unsound" -lt 1 ]; then
  echo "mutation: FAIL (empty corpus mutation denominator: $CORPUS)" >&2
  exit 1
fi
if [ "$c_killed" != "$c_unsound" ]; then
  echo "mutation: FAIL (corpus mutants survived: $c_killed / $c_unsound)" >&2
  exit 1
fi
if [ "$c_accepted" != "$c_equiv" ]; then
  echo "mutation: FAIL (equivalent corpus mutants rejected: accepted $c_accepted / $c_equiv)" >&2
  exit 1
fi
LINE2="corpus-mutation: modules=$c_modules skipped=$c_skipped positions=$c_positions dynamic=$c_dynamic unsound=$c_unsound killed=$c_killed/$c_unsound equivalent=$c_accepted/$c_equiv"

missing=""
undecided=""
equiv=0
killed=0
present=0
for i in $(seq 1 27); do
  tag=$(printf 'M%02d' "$i")
  n=$(grep -rhoE "test \"T4 (mutant )?M0*$i([^0-9]|$)" tests/integration/*.mbt | wc -l | tr -d ' ')
  if [ "$n" = "0" ]; then
    missing="$missing $tag"
    continue
  fi
  present=$((present + 1))
  if [ "$i" = "4" ]; then
    # 等价变异体：测试要求“接受”，不能要求拒绝。
    equiv=1
    continue
  fi
  hit=$(awk -v want="$i" '
    function flush() {
      if (id == want && block ~ /assert_false|assert_rejected|assert_violation|abort\(/) found = 1
      id = ""
    }
    FNR == 1 { flush() }
    /^test "T4 / {
      flush()
      if (match($0, /M[0-9]+/)) {
        num = substr($0, RSTART + 1, RLENGTH - 1) + 0
        if (num == want) { id = num; block = $0 }
      }
      next
    }
    { if (id != "") block = block "\n" $0 }
    END { flush(); print found + 0 }
  ' tests/integration/*.mbt)
  if [ "$hit" = "1" ]; then
    killed=$((killed + 1))
  else
    undecided="$undecided $tag"
  fi
done

unsound=$((present - equiv))
LINE="mutation: tests=$TESTS ids=$present/27 unsound=$unsound killed=$killed/$unsound equivalent=$equiv/1"
echo "$LINE"
echo "$LINE2"
mkdir -p _build/evidence
{
  echo "$LINE"
  echo "$LINE2"
  echo "missing_ids:${missing:- none}"
  echo "no_rejection_assertion:${undecided:- none}"
} > _build/evidence/mutation.txt
{
  echo "# 变异杀伤报告（DOC-08 §8.3，M01–M27）"
  echo
  echo '```'
  echo "$LINE"
  echo '```'
  echo
  echo "- 测试块：$TESTS"
  echo "- 有测试的编号：$present / 27"
  echo "- 不健全已杀：$killed / $unsound"
  echo "- 等价变异体接受：$equiv / 1（M04，默认模式）"
  echo "- 真实分母（G-06）：$c_modules 个可插桩语料模块、$c_positions 个可变位置（其中 $c_dynamic 个动态 helper 调用点）"
  echo "- 按位置的杀伤：$c_killed / $c_unsound 不健全被拒；$c_accepted / $c_equiv 等价被接受"
  echo "- 缺编号：${missing:- 无}"
  echo "- 缺拒绝断言：${undecided:- 无}"
} > _build/evidence/mutation-report.md

if [ -n "$missing" ] || [ -n "$undecided" ]; then
  echo "mutation: FAIL (missing or unasserted ids:$missing$undecided)" >&2
  exit 1
fi
