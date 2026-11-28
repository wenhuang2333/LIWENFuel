// 第二运行时（V8/Node）执行器——同一实例上的 set → call → get。
//
// 为什么需要它：进程级 wasm5 适配器每次新起实例，trap 后读到的 `__lf_status`
// 属于新实例，无法区分 `fuel_exhausted` 与 `guest_trap`，也不能真正设置运行期
// 预算（路线图 R-02 / R-03）。V8 能在**同一实例**上完成 triples，因此可以：
// - 产出真实的四态分类；
// - 提供可比较的后置账本（`post_call_same_instance`）；
// - 支持 `liwenfuel run --fuel N` 的运行期预算。
//
// 用法：node v8_exec.mjs <module.wasm> <invoke> [arg...]
// 环境变量：
// - LF_BUDGET：调用前 `__lf_fuel_set` 的预算；缺省则不设置（用模块自带初值）。
// 输出：一行 JSON。字段见下方 out。

import fs from "node:fs";
import crypto from "node:crypto";

const [, , wasmPath, invoke, ...argStrs] = process.argv;
// LF_BUDGET 只在模块确实导出 __lf_fuel_set 时生效；原始模块没有该导出，
// 因此差分执行仍然只比较语义返回值。
const budgetEnv = process.env.LF_BUDGET;
// LF_SET_BUDGET=1 表示“调用方要求预算”，缺 ABI 时必须失败而不是退回初值。
const requireBudget = process.env.LF_SET_BUDGET === "1";
// LF_EXPECT_SHA256：调用方校验过的字节摘要。执行器在实例化前重算一次，
// 不一致就拒绝——临时文件即使被替换，被执行的也不会是未经校验的内容。
const expectSha = process.env.LF_EXPECT_SHA256;
const out = {
  engine: "v8",
  engineVersion: process.versions.v8,
  ok: false,
  budgetSet: false,
};

let bytes;
try {
  bytes = fs.readFileSync(wasmPath);
} catch (e) {
  out.stage = "read";
  out.error = String(e);
  console.log(JSON.stringify(out));
  process.exit(0);
}
if (expectSha) {
  const got = crypto.createHash("sha256").update(bytes).digest("hex");
  if (got !== expectSha) {
    out.stage = "digest";
    out.error =
      "module digest mismatch before instantiation: expected " +
      expectSha +
      ", got " +
      got;
    console.log(JSON.stringify(out));
    process.exit(0);
  }
}

let inst;
try {
  const mod = await WebAssembly.compile(bytes);
  inst = await WebAssembly.instantiate(mod, {});
} catch (e) {
  out.stage = "instantiate";
  out.error = String(e);
  console.log(JSON.stringify(out));
  process.exit(0);
}
out.ok = true;
out.exported = Object.keys(inst.exports);

// 调用前：若调用方给了预算，在同一实例上写入。
let fuelBefore = null;
if (typeof inst.exports.__lf_fuel_get === "function") {
  try {
    fuelBefore = String(inst.exports.__lf_fuel_get());
  } catch (e) {}
}
if (requireBudget && typeof inst.exports.__lf_fuel_set !== "function") {
  out.stage = "budget";
  out.error = "budget requested but the module does not export __lf_fuel_set";
  console.log(JSON.stringify(out));
  process.exit(0);
}
if (budgetEnv !== undefined && budgetEnv !== "" && typeof inst.exports.__lf_fuel_set === "function") {
  try {
    inst.exports.__lf_fuel_set(BigInt(budgetEnv));
    out.budgetSet = true;
    fuelBefore = String(inst.exports.__lf_fuel_get());
  } catch (e) {
    out.ok = false;
    out.error = "__lf_fuel_set failed: " + String(e);
    console.log(JSON.stringify(out));
    process.exit(0);
  }
}
out.fuelBefore = fuelBefore;

let trapped = false;
let result = null;
try {
  const fn = inst.exports[invoke];
  if (typeof fn !== "function") {
    out.ok = false;
    out.error = "export not found: " + invoke;
    console.log(JSON.stringify(out));
    process.exit(0);
  }
  result = fn(...argStrs.map((a) => Number(a)));
} catch (e) {
  trapped = true;
  out.error = String(e);
}

// trap 后在同一实例上读状态与剩余燃料——进程级适配器做不到这一点。
let status = null;
let fuel = null;
try {
  if (typeof inst.exports.__lf_status === "function") {
    status = inst.exports.__lf_status();
  }
} catch (e) {}
try {
  if (typeof inst.exports.__lf_fuel_get === "function") {
    fuel = String(inst.exports.__lf_fuel_get());
  }
} catch (e) {}

out.trapped = trapped;
out.result = result;
out.status = status;
out.fuel = fuel;
out.class =
  !trapped
    ? "completed"
    : status === 1
      ? "fuel_exhausted"
      : status === 0
        ? "guest_trap"
        : "unclassified_trap";
console.log(JSON.stringify(out));
