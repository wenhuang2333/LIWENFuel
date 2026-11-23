// R-05 实例共享状态演示：同一实例上并发预算序列会互相覆盖。
//
// 本脚本不模拟真实线程（V8 单线程），而是直接演示**共享可变全局**的风险：
// 两个逻辑序列交错 set/call/get 时，后一个 set 会覆盖前一个的预算，导致
// 前一个序列读到错误消耗。这与语言/线程无关，是可变量共享的必然结果。
//
// 输出用于说明“同一实例同一时刻只允许一个预算调用序列”这一契约的必要性，
// 以及“一请求一实例/实例级互斥”是正确做法。
import fs from "node:fs";
const [, , wasmPath] = process.argv;
const bytes = fs.readFileSync(wasmPath);
const mod = await WebAssembly.compile(bytes);

async function fresh() { return WebAssembly.instantiate(mod, {}); }

// 场景 A：两个序列交错使用同一实例（违反契约）
{
  const instance = await fresh();
  const e = instance.exports;
  const B1 = 1000n, B2 = 3n;
  e.__lf_fuel_set(B1);            // 序列 1 设预算
  const before = e.__lf_fuel_get();
  e.__lf_fuel_set(B2);            // 序列 2 中途覆盖了预算
  e.run();                       // 序列 2 调用
  const after = e.__lf_fuel_get();
  const usedBySeq1 = before - after;  // 序列 1 以为的消耗：被污染
  console.log(JSON.stringify({
    scenario: "shared-instance",
    budget_seq1: String(B1),
    observed_before: String(before),
    observed_after: String(after),
    seq1_thinks_used: String(usedBySeq1),
    verdict: "corrupted: seq1 consumption reflects seq2's budget",
  }));
}

// 场景 B：一请求一实例（遵守契约）
{
  const a = await fresh();
  const b = await fresh();
  const A = 1000n, B = 3n;
  a.exports.__lf_fuel_set(A);
  b.exports.__lf_fuel_set(B);
  const aBefore = a.exports.__lf_fuel_get();
  b.exports.run();
  const aAfter = a.exports.__lf_fuel_get();
  console.log(JSON.stringify({
    scenario: "per-instance",
    budget_seq1: String(A),
    observed_before: String(aBefore),
    observed_after: String(aAfter),
    seq1_used: String(aBefore - aAfter),
    verdict: "isolated: seq1 budget untouched by seq2",
  }));
}
