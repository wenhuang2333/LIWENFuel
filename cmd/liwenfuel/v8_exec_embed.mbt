///|
/// Generated from script/v8_exec.mjs by script/embed_v8_exec.py.
/// Do not edit by hand; run the generator and commit the result.
const V8_EXEC_SOURCE : String =
  "// 第二运行时（V8/Node）执行器——同一实例上的 set → call → get。\n" +
  "//\n" +
  "// 为什么需要它：进程级 wasm5 适配器每次新起实例，trap 后读到的 `__lf_status`\n" +
  "// 属于新实例，无法区分 `fuel_exhausted` 与 `guest_trap`，也不能真正设置运行期\n" +
  "// 预算（路线图 R-02 / R-03）。V8 能在**同一实例**上完成 triples，因此可以：\n" +
  "// - 产出真实的四态分类；\n" +
  "// - 提供可比较的后置账本（`post_call_same_instance`）；\n" +
  "// - 支持 `liwenfuel run --fuel N` 的运行期预算。\n" +
  "//\n" +
  "// 用法：node v8_exec.mjs <module.wasm> <invoke> [arg...]\n" +
  "// 环境变量：\n" +
  "// - LF_BUDGET：调用前 `__lf_fuel_set` 的预算；缺省则不设置（用模块自带初值）。\n" +
  "// 输出：一行 JSON。字段见下方 out。\n" +
  "\n" +
  "import fs from \"node:fs\";\n" +
  "import crypto from \"node:crypto\";\n" +
  "\n" +
  "const [, , wasmPath, invoke, ...argStrs] = process.argv;\n" +
  "// LF_BUDGET 只在模块确实导出 __lf_fuel_set 时生效；原始模块没有该导出，\n" +
  "// 因此差分执行仍然只比较语义返回值。\n" +
  "const budgetEnv = process.env.LF_BUDGET;\n" +
  "// LF_SET_BUDGET=1 表示“调用方要求预算”，缺 ABI 时必须失败而不是退回初值。\n" +
  "const requireBudget = process.env.LF_SET_BUDGET === \"1\";\n" +
  "// LF_EXPECT_SHA256：调用方校验过的字节摘要。执行器在实例化前重算一次，\n" +
  "// 不一致就拒绝——临时文件即使被替换，被执行的也不会是未经校验的内容。\n" +
  "const expectSha = process.env.LF_EXPECT_SHA256;\n" +
  "const out = {\n" +
  "  engine: \"v8\",\n" +
  "  engineVersion: process.versions.v8,\n" +
  "  ok: false,\n" +
  "  budgetSet: false,\n" +
  "};\n" +
  "\n" +
  "let bytes;\n" +
  "try {\n" +
  "  bytes = fs.readFileSync(wasmPath);\n" +
  "} catch (e) {\n" +
  "  out.stage = \"read\";\n" +
  "  out.error = String(e);\n" +
  "  console.log(JSON.stringify(out));\n" +
  "  process.exit(0);\n" +
  "}\n" +
  "if (expectSha) {\n" +
  "  const got = crypto.createHash(\"sha256\").update(bytes).digest(\"hex\");\n" +
  "  if (got !== expectSha) {\n" +
  "    out.stage = \"digest\";\n" +
  "    out.error =\n" +
  "      \"module digest mismatch before instantiation: expected \" +\n" +
  "      expectSha +\n" +
  "      \", got \" +\n" +
  "      got;\n" +
  "    console.log(JSON.stringify(out));\n" +
  "    process.exit(0);\n" +
  "  }\n" +
  "}\n" +
  "\n" +
  "let inst;\n" +
  "try {\n" +
  "  const mod = await WebAssembly.compile(bytes);\n" +
  "  inst = await WebAssembly.instantiate(mod, {});\n" +
  "} catch (e) {\n" +
  "  out.stage = \"instantiate\";\n" +
  "  out.error = String(e);\n" +
  "  console.log(JSON.stringify(out));\n" +
  "  process.exit(0);\n" +
  "}\n" +
  "out.ok = true;\n" +
  "out.exported = Object.keys(inst.exports);\n" +
  "\n" +
  "// 调用前：若调用方给了预算，在同一实例上写入。\n" +
  "let fuelBefore = null;\n" +
  "if (typeof inst.exports.__lf_fuel_get === \"function\") {\n" +
  "  try {\n" +
  "    fuelBefore = String(inst.exports.__lf_fuel_get());\n" +
  "  } catch (e) {}\n" +
  "}\n" +
  "if (requireBudget && typeof inst.exports.__lf_fuel_set !== \"function\") {\n" +
  "  out.stage = \"budget\";\n" +
  "  out.error = \"budget requested but the module does not export __lf_fuel_set\";\n" +
  "  console.log(JSON.stringify(out));\n" +
  "  process.exit(0);\n" +
  "}\n" +
  "if (budgetEnv !== undefined && budgetEnv !== \"\" && typeof inst.exports.__lf_fuel_set === \"function\") {\n" +
  "  try {\n" +
  "    inst.exports.__lf_fuel_set(BigInt(budgetEnv));\n" +
  "    out.budgetSet = true;\n" +
  "    fuelBefore = String(inst.exports.__lf_fuel_get());\n" +
  "  } catch (e) {\n" +
  "    out.ok = false;\n" +
  "    out.error = \"__lf_fuel_set failed: \" + String(e);\n" +
  "    console.log(JSON.stringify(out));\n" +
  "    process.exit(0);\n" +
  "  }\n" +
  "}\n" +
  "out.fuelBefore = fuelBefore;\n" +
  "\n" +
  "let trapped = false;\n" +
  "let result = null;\n" +
  "try {\n" +
  "  const fn = inst.exports[invoke];\n" +
  "  if (typeof fn !== \"function\") {\n" +
  "    out.ok = false;\n" +
  "    out.error = \"export not found: \" + invoke;\n" +
  "    console.log(JSON.stringify(out));\n" +
  "    process.exit(0);\n" +
  "  }\n" +
  "  result = fn(...argStrs.map((a) => Number(a)));\n" +
  "} catch (e) {\n" +
  "  trapped = true;\n" +
  "  out.error = String(e);\n" +
  "}\n" +
  "\n" +
  "// trap 后在同一实例上读状态与剩余燃料——进程级适配器做不到这一点。\n" +
  "let status = null;\n" +
  "let fuel = null;\n" +
  "try {\n" +
  "  if (typeof inst.exports.__lf_status === \"function\") {\n" +
  "    status = inst.exports.__lf_status();\n" +
  "  }\n" +
  "} catch (e) {}\n" +
  "try {\n" +
  "  if (typeof inst.exports.__lf_fuel_get === \"function\") {\n" +
  "    fuel = String(inst.exports.__lf_fuel_get());\n" +
  "  }\n" +
  "} catch (e) {}\n" +
  "\n" +
  "out.trapped = trapped;\n" +
  "out.result = result;\n" +
  "out.status = status;\n" +
  "out.fuel = fuel;\n" +
  "out.class =\n" +
  "  !trapped\n" +
  "    ? \"completed\"\n" +
  "    : status === 1\n" +
  "      ? \"fuel_exhausted\"\n" +
  "      : status === 0\n" +
  "        ? \"guest_trap\"\n" +
  "        : \"unclassified_trap\";\n" +
  "console.log(JSON.stringify(out));\n"
