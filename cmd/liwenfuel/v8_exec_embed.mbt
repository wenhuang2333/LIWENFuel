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
  "const FUEL_MAX = 4611686018427387903n;\n" +
  "const I32_MAX = 2147483647;\n" +
  "const I64_MIN = -9223372036854775808n;\n" +
  "const I64_MAX = 9223372036854775807n;\n" +
  "const hasOwn = (obj, key) =>\n" +
  "  obj !== null &&\n" +
  "  obj !== undefined &&\n" +
  "  Object.prototype.hasOwnProperty.call(obj, key);\n" +
  "const getExportFn = (inst, name) => {\n" +
  "  if (typeof name !== \"string\" || !hasOwn(inst.exports, name)) return null;\n" +
  "  const fn = inst.exports[name];\n" +
  "  return typeof fn === \"function\" ? fn : null;\n" +
  "};\n" +
  "const parseStrictDecimalBigInt = (raw) => {\n" +
  "  if (typeof raw === \"number\") {\n" +
  "    if (!Number.isSafeInteger(raw)) return null;\n" +
  "    return BigInt(raw);\n" +
  "  }\n" +
  "  if (typeof raw === \"bigint\") return raw;\n" +
  "  if (typeof raw !== \"string\") return null;\n" +
  "  if (!/^-?[0-9]+$/.test(raw)) return null;\n" +
  "  try {\n" +
  "    return BigInt(raw);\n" +
  "  } catch {\n" +
  "    return null;\n" +
  "  }\n" +
  "};\n" +
  "const parseStrictWasmArg = (a) => {\n" +
  "  if (typeof a === \"string\" && a.startsWith(\"i64:\")) {\n" +
  "    const v = parseStrictDecimalBigInt(a.slice(4));\n" +
  "    if (v === null || v < I64_MIN || v > I64_MAX) {\n" +
  "      throw new Error(\"invalid i64 argument: \" + a);\n" +
  "    }\n" +
  "    return v;\n" +
  "  }\n" +
  "  if (typeof a === \"number\") {\n" +
  "    if (Number.isNaN(a)) {\n" +
  "      throw new Error(\"invalid numeric argument: NaN\");\n" +
  "    }\n" +
  "    return a;\n" +
  "  }\n" +
  "  if (\n" +
  "    typeof a !== \"string\" ||\n" +
  "    !/^-?[0-9]+(?:\\.[0-9]+)?(?:[eE][+-]?[0-9]+)?$/.test(a)\n" +
  "  ) {\n" +
  "    throw new Error(\"invalid numeric argument: \" + String(a));\n" +
  "  }\n" +
  "  const n = Number(a);\n" +
  "  if (Number.isNaN(n)) {\n" +
  "    throw new Error(\"invalid numeric argument: \" + a);\n" +
  "  }\n" +
  "  return n;\n" +
  "};\n" +
  "\n" +
  "// 上下文模式：LF_CONTEXT_JOB 指向 CLI 写入的私有作业文件。设置后只执行\n" +
  "// 一次外层调用（可选地经导入桥接一次或多次内层调用），输出一条 JSON。\n" +
  "// 未设置时保持原有单模块执行路径。\n" +
  "if (process.env.LF_CONTEXT_JOB) {\n" +
  "  await runContext(process.env.LF_CONTEXT_JOB);\n" +
  "  process.exit(0);\n" +
  "}\n" +
  "// C5 模式：LF_FUTURE_JOB 指向 CLI 写入的 Future 作业。start / poll* / resume\n" +
  "// 共享同一预算；待定轮询之间的宿主等待不计燃料。\n" +
  "if (process.env.LF_FUTURE_JOB) {\n" +
  "  await runFuture(process.env.LF_FUTURE_JOB);\n" +
  "  process.exit(0);\n" +
  "}\n" +
  "// C5 模式：LF_STREAM_JOB 指向 CLI 写入的 Stream 作业。start / poll* 共享同一\n" +
  "// 预算；poll 返回 0 待定、1 交付一项、2 关闭；待定轮询之间的宿主等待不计燃料。\n" +
  "if (process.env.LF_STREAM_JOB) {\n" +
  "  await runStream(process.env.LF_STREAM_JOB);\n" +
  "  process.exit(0);\n" +
  "}\n" +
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
  "// 多维预算：栈深 / 内存页 / 表元素，以及 trace-v1 摘要读取。\n" +
  "const depthEnv = process.env.LF_DEPTH;\n" +
  "const memPagesEnv = process.env.LF_MEM_PAGES;\n" +
  "const tblElemsEnv = process.env.LF_TBL_ELEMS;\n" +
  "const traceReq = process.env.LF_TRACE === \"1\";\n" +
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
  "// spectest output is an observable: capture it so a printing module without a\n" +
  "// return value is still compared across engines. The metered and original\n" +
  "// modules must print the same bytes; the string is also returned verbatim.\n" +
  "// Each print_char call delivers one UTF-8 byte (MoonBit prints through\n" +
  "// `spectest.print_char`). Collect bytes and decode once so multi-byte\n" +
  "// characters (e.g. Chinese) survive instead of being masked to `& 0xff`.\n" +
  "const printed = [];\n" +
  "const printedText = (value) => printed.push(Buffer.from(String(value), \"utf8\"));\n" +
  "const hostImports = {\n" +
  "  spectest: {\n" +
  "    print_char: (c) => {\n" +
  "      const value = Number(c);\n" +
  "      if (!Number.isInteger(value) || value < 0 || value > 0xff) {\n" +
  "        printed.push(Buffer.from(\"�\", \"utf8\"));\n" +
  "      } else {\n" +
  "        printed.push(Buffer.from([value & 0xff]));\n" +
  "      }\n" +
  "    },\n" +
  "    print_i32: printedText,\n" +
  "    print_i64: printedText,\n" +
  "    print_f32: printedText,\n" +
  "    print_f64: printedText,\n" +
  "  },\n" +
  "};\n" +
  "try {\n" +
  "  const mod = await WebAssembly.compile(bytes);\n" +
  "  inst = await WebAssembly.instantiate(mod, hostImports);\n" +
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
  "//\n" +
  "// `WebAssembly.instantiate` 会立即执行模块的 `start`，此时使用的是模块内\n" +
  "// 硬编码的 GC_INSTRUMENT_START_FUEL，而不是调用方的 `--fuel`。因此先读取\n" +
  "// 实例化后的余额、算出 start 已消耗的燃料，再从 `--fuel` 中扣除；预算不足\n" +
  "// 时直接判 `fuel_exhausted` 并跳过导出调用。\n" +
  "// 调用方通过 LF_START_FUEL 告知模块的插桩期初始燃料（v1 默认 1e8，向量可\n" +
  "// 用 `--start-fuel` 指定更小的值）。未提供时退化为旧行为：直接把预算写入\n" +
  "// 实例，不扣除 start 的消耗。\n" +
  "const startFuelEnv = process.env.LF_START_FUEL;\n" +
  "let declaredStartFuel = null;\n" +
  "if (startFuelEnv !== undefined && startFuelEnv !== \"\") {\n" +
  "  const parsed = parseStrictDecimalBigInt(startFuelEnv);\n" +
  "  if (parsed === null || parsed < 0n || parsed > FUEL_MAX) {\n" +
  "    out.stage = \"budget\";\n" +
  "    out.error = \"LF_START_FUEL is out of range [0, \" + FUEL_MAX + \"]: \" + startFuelEnv;\n" +
  "    console.log(JSON.stringify(out));\n" +
  "    process.exit(0);\n" +
  "  }\n" +
  "  declaredStartFuel = parsed;\n" +
  "}\n" +
  "const hasLedger = getExportFn(inst, \"__lf_fuel_get\") !== null;\n" +
  "let initialFuel = null;\n" +
  "if (hasLedger) {\n" +
  "  try {\n" +
  "    initialFuel = BigInt(inst.exports.__lf_fuel_get());\n" +
  "  } catch (e) {\n" +
  "    initialFuel = null;\n" +
  "  }\n" +
  "}\n" +
  "let startCharged = 0n;\n" +
  "if (declaredStartFuel !== null && initialFuel !== null &&\n" +
  "    initialFuel < declaredStartFuel) {\n" +
  "  startCharged = declaredStartFuel - initialFuel;\n" +
  "}\n" +
  "let fuelBefore = initialFuel === null\n" +
  "  ? null\n" +
  "  : String(declaredStartFuel === null ? initialFuel : declaredStartFuel);\n" +
  "out.startCharged = String(startCharged);\n" +
  "if (requireBudget && getExportFn(inst, \"__lf_fuel_set\") === null) {\n" +
  "  out.stage = \"budget\";\n" +
  "  out.error = \"budget requested but the module does not export __lf_fuel_set\";\n" +
  "  console.log(JSON.stringify(out));\n" +
  "  process.exit(0);\n" +
  "}\n" +
  "if (budgetEnv !== undefined && budgetEnv !== \"\" && getExportFn(inst, \"__lf_fuel_set\") !== null) {\n" +
  "  try {\n" +
  "    const budget = parseStrictDecimalBigInt(budgetEnv);\n" +
  "    if (budget === null || budget < 0n || budget > FUEL_MAX) {\n" +
  "      out.ok = false;\n" +
  "      out.stage = \"budget\";\n" +
  "      out.error = \"budget is out of range [0, \" + FUEL_MAX + \"]: \" + budgetEnv;\n" +
  "      console.log(JSON.stringify(out));\n" +
  "      process.exit(0);\n" +
  "    }\n" +
  "    if (budget < startCharged) {\n" +
  "      out.trapped = true;\n" +
  "      out.printed = Buffer.concat(printed).toString(\"utf8\");\n" +
  "      out.printed_hex = Buffer.concat(printed).toString(\"hex\");\n" +
  "      out.result = null;\n" +
  "      out.status = 1;\n" +
  "      out.class = \"fuel_exhausted\";\n" +
  "      out.budgetSet = true;\n" +
  "      out.fuelBefore = String(budget);\n" +
  "      out.fuel = String(budget - startCharged);\n" +
  "      out.skippedByStart = true;\n" +
  "      out.error = \"budget is smaller than the fuel consumed by the start function\";\n" +
  "      console.log(JSON.stringify(out));\n" +
  "      process.exit(0);\n" +
  "    }\n" +
  "    inst.exports.__lf_fuel_set(budget - startCharged);\n" +
  "    out.budgetSet = true;\n" +
  "    fuelBefore = String(budget);\n" +
  "  } catch (e) {\n" +
  "    out.ok = false;\n" +
  "    out.error = \"__lf_fuel_set failed: \" + String(e);\n" +
  "    console.log(JSON.stringify(out));\n" +
  "    process.exit(0);\n" +
  "  }\n" +
  "}\n" +
  "out.fuelBefore = fuelBefore;\n" +
  "\n" +
  "// 多维配额：在同一实例上、调用前写入。没有对应 ABI 导出时显式记录未设置，\n" +
  "// 不静默假装配额生效。\n" +
  "const setQuota = (label, env, exportName) => {\n" +
  "  if (env === undefined || env === \"\") return null;\n" +
  "  const setter = getExportFn(inst, exportName);\n" +
  "  if (setter === null) {\n" +
  "    out.quotaError = label + \" requested but \" + exportName + \" is missing\";\n" +
  "    return null;\n" +
  "  }\n" +
  "  try {\n" +
  "    const big = parseStrictDecimalBigInt(env);\n" +
  "    if (big === null || big < 0n || big > BigInt(I32_MAX)) {\n" +
  "      out.quotaError = label + \" is not a non-negative i32 in [0, \" + I32_MAX + \"]: \" + env;\n" +
  "      return null;\n" +
  "    }\n" +
  "    const value = Number(big);\n" +
  "    setter(value);\n" +
  "    return value;\n" +
  "  } catch (e) {\n" +
  "    out.quotaError = exportName + \" failed: \" + String(e);\n" +
  "    return null;\n" +
  "  }\n" +
  "};\n" +
  "out.depthLimit = setQuota(\"depth\", depthEnv, \"__lf_depth_limit_set\");\n" +
  "out.memPages = setQuota(\"mem-pages\", memPagesEnv, \"__lf_mem_cap_set\");\n" +
  "out.tblElems = setQuota(\"tbl-elems\", tblElemsEnv, \"__lf_tbl_cap_set\");\n" +
  "if (out.quotaError !== undefined) {\n" +
  "  out.ok = false;\n" +
  "  out.stage = \"quota\";\n" +
  "  out.error = out.quotaError;\n" +
  "  console.log(JSON.stringify(out));\n" +
  "  process.exit(0);\n" +
  "}\n" +
  "\n" +
  "let trapped = false;\n" +
  "let result = null;\n" +
  "const fn = getExportFn(inst, invoke);\n" +
  "if (fn === null) {\n" +
  "  out.ok = false;\n" +
  "  out.error = \"export not found: \" + invoke;\n" +
  "  console.log(JSON.stringify(out));\n" +
  "  process.exit(0);\n" +
  "}\n" +
  "let parsedArgs;\n" +
  "try {\n" +
  "  parsedArgs = argStrs.map(parseStrictWasmArg);\n" +
  "} catch (e) {\n" +
  "  out.ok = false;\n" +
  "  out.stage = \"args\";\n" +
  "  out.error = String(e);\n" +
  "  console.log(JSON.stringify(out));\n" +
  "  process.exit(0);\n" +
  "}\n" +
  "try {\n" +
  "  result = fn(...parsedArgs);\n" +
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
  "out.printed = Buffer.concat(printed).toString(\"utf8\");\n" +
  "out.printed_hex = Buffer.concat(printed).toString(\"hex\");\n" +
  "if ((result === null || result === undefined) && printed.length > 0) {\n" +
  "  // No return value: the printed stream is the semantic result.\n" +
  "  result = out.printed;\n" +
  "}\n" +
  "out.result = typeof result === \"bigint\" ? result.toString() : result;\n" +
  "out.status = status;\n" +
  "out.fuel = fuel;\n" +
  "// trace-v1：同一实例上读取摘要与边计数。没有 trace 注入时字段保持 null。\n" +
  "if (traceReq) {\n" +
  "  try {\n" +
  "    if (typeof inst.exports.__lf_trace_get === \"function\") {\n" +
  "      out.traceHash = String(inst.exports.__lf_trace_get());\n" +
  "    }\n" +
  "  } catch (e) {}\n" +
  "  try {\n" +
  "    if (typeof inst.exports.__lf_trace_edges_get === \"function\") {\n" +
  "      out.traceEdges = String(inst.exports.__lf_trace_edges_get());\n" +
  "    }\n" +
  "  } catch (e) {}\n" +
  "}\n" +
  "// G_STATUS 0..5：0 为普通 guest trap，1 燃料，2 栈深，3 内存配额，\n" +
  "// 4 表配额，5 策略拒绝。未识别的状态保持 unclassified_trap。\n" +
  "out.class =\n" +
  "  !trapped\n" +
  "    ? \"completed\"\n" +
  "    : status === 1\n" +
  "      ? \"fuel_exhausted\"\n" +
  "      : status === 2\n" +
  "        ? \"stack_exceeded\"\n" +
  "        : status === 3\n" +
  "          ? \"memory_quota\"\n" +
  "          : status === 4\n" +
  "            ? \"table_quota\"\n" +
  "            : status === 5\n" +
  "              ? \"policy_trap\"\n" +
  "              : status === 0\n" +
  "                ? \"guest_trap\"\n" +
  "                : \"unclassified_trap\";\n" +
  "console.log(JSON.stringify(out));\n" +
  "\n" +
  "// ---------------------------------------------------------------------------\n" +
  "// C3 invocation context: one outer call sharing its remaining budget with an\n" +
  "// inner metered module through a declared import. The host is the budget\n" +
  "// authority: before every boundary it writes the outer's current remaining\n" +
  "// balance into the inner instance, and after the inner returns it writes the\n" +
  "// settled inner remainder back. A terminal inner event aborts the outer call;\n" +
  "// no boundary re-initialises a full budget.\n" +
  "//\n" +
  "// The private job file is written by the CLI and contains module paths, their\n" +
  "// expected SHA-256 digests, exports, arguments and the import point. The CLI\n" +
  "// already verified both modules; this executor re-checks digests before\n" +
  "// instantiation and fails closed on any mismatch.\n" +
  "async function runContext(jobPath) {\n" +
  "  const out = {\n" +
  "    engine: \"v8\",\n" +
  "    engine_version: process.versions.v8,\n" +
  "    ok: false,\n" +
  "    stage: null,\n" +
  "    error: null,\n" +
  "    budget: \"0\",\n" +
  "    class: \"incomplete\",\n" +
  "    outer: null,\n" +
  "    inner_calls: [],\n" +
  "  };\n" +
  "  const finish = () => {\n" +
  "    console.log(JSON.stringify(out));\n" +
  "  };\n" +
  "  const fail = (stage, message) => {\n" +
  "    out.ok = false;\n" +
  "    out.stage = stage;\n" +
  "    out.error = String(message);\n" +
  "    finish();\n" +
  "  };\n" +
  "\n" +
  "  let job;\n" +
  "  try {\n" +
  "    job = JSON.parse(fs.readFileSync(jobPath, \"utf8\"));\n" +
  "  } catch (e) {\n" +
  "    return fail(\"job\", e);\n" +
  "  }\n" +
  "  if (!job || typeof job !== \"object\") {\n" +
  "    return fail(\"job\", \"context job must be a JSON object\");\n" +
  "  }\n" +
  "  const budget = parseStrictDecimalBigInt(job.budget);\n" +
  "  if (budget === null) {\n" +
  "    return fail(\"job\", \"context budget is not a decimal integer\");\n" +
  "  }\n" +
  "  if (budget < 0n || budget > FUEL_MAX) {\n" +
  "    return fail(\"job\", \"context budget is out of range [0, \" + FUEL_MAX + \"]\");\n" +
  "  }\n" +
  "  out.budget = budget.toString();\n" +
  "\n" +
  "  const readModule = (spec, label) => {\n" +
  "    let bytes;\n" +
  "    try {\n" +
  "      bytes = fs.readFileSync(spec.path);\n" +
  "    } catch (e) {\n" +
  "      throw new Error(label + \" read: \" + String(e));\n" +
  "    }\n" +
  "    if (typeof spec.sha256 !== \"string\") {\n" +
  "      throw new Error(label + \" digest is missing\");\n" +
  "    }\n" +
  "    const got = crypto.createHash(\"sha256\").update(bytes).digest(\"hex\");\n" +
  "    if (got !== spec.sha256) {\n" +
  "      throw new Error(label + \" digest mismatch before instantiation\");\n" +
  "    }\n" +
  "    return bytes;\n" +
  "  };\n" +
  "  const hasAbi = (inst) =>\n" +
  "    typeof inst.exports.__lf_fuel_get === \"function\" &&\n" +
  "    typeof inst.exports.__lf_fuel_set === \"function\" &&\n" +
  "    typeof inst.exports.__lf_status === \"function\";\n" +
  "\n" +
  "  let innerSpec = null;\n" +
  "  let innerInst = null;\n" +
  "  let outerInst = null;\n" +
  "  const innerCalls = [];\n" +
  "  let boundarySignal = null;\n" +
  "  try {\n" +
  "    if (job.inner) {\n" +
  "      innerSpec = job.inner;\n" +
  "      const innerBytes = readModule(innerSpec, \"inner\");\n" +
  "      const innerMod = await WebAssembly.compile(innerBytes);\n" +
  "      innerInst = await WebAssembly.instantiate(innerMod, {});\n" +
  "      if (!hasAbi(innerInst)) {\n" +
  "        return fail(\"abi\", \"inner module does not export the metering ABI\");\n" +
  "      }\n" +
  "      if (getExportFn(innerInst, innerSpec.export) === null) {\n" +
  "        return fail(\"export\", \"inner export not found: \" + innerSpec.export);\n" +
  "      }\n" +
  "    }\n" +
  "    const outerBytes = readModule(job.outer, \"outer\");\n" +
  "    const outerMod = await WebAssembly.compile(outerBytes);\n" +
  "    if (typeof job.outer.export !== \"string\" || job.outer.export === \"\") {\n" +
  "      return fail(\"job\", \"outer export is missing\");\n" +
  "    }\n" +
  "    if (innerSpec) {\n" +
  "      const imports = WebAssembly.Module.imports(outerMod);\n" +
  "      const found = imports.some(\n" +
  "        (item) =>\n" +
  "          item.module === innerSpec.import_module &&\n" +
  "          item.name === innerSpec.import_field &&\n" +
  "          item.kind === \"function\",\n" +
  "      );\n" +
  "      if (!found) {\n" +
  "        return fail(\n" +
  "          \"boundary\",\n" +
  "          \"outer does not import \" +\n" +
  "            innerSpec.import_module +\n" +
  "            \".\" +\n" +
  "            innerSpec.import_field,\n" +
  "        );\n" +
  "      }\n" +
  "    }\n" +
  "    const importObject = {};\n" +
  "    if (innerSpec) {\n" +
  "      const shim = (...callArgs) => {\n" +
  "        const boundary = BigInt(outerInst.exports.__lf_fuel_get());\n" +
  "        innerInst.exports.__lf_fuel_set(boundary);\n" +
  "        const entry = BigInt(innerInst.exports.__lf_fuel_get());\n" +
  "        let trapped = false;\n" +
  "        let error = null;\n" +
  "        let result = null;\n" +
  "        try {\n" +
  "          result = getExportFn(innerInst, innerSpec.export)(...callArgs);\n" +
  "        } catch (e) {\n" +
  "          trapped = true;\n" +
  "          error = String(e);\n" +
  "        }\n" +
  "        let status = null;\n" +
  "        try {\n" +
  "          status = innerInst.exports.__lf_status();\n" +
  "        } catch (e) {}\n" +
  "        const rawExit = BigInt(innerInst.exports.__lf_fuel_get());\n" +
  "        const settled = rawExit < 0n ? 0n : rawExit;\n" +
  "        // The inner remainder is the only budget the outer may continue with.\n" +
  "        outerInst.exports.__lf_fuel_set(settled);\n" +
  "        const cls = !trapped\n" +
  "          ? \"completed\"\n" +
  "          : status === 1\n" +
  "            ? \"fuel_exhausted\"\n" +
  "            : status === 0\n" +
  "              ? \"guest_trap\"\n" +
  "              : \"unclassified_trap\";\n" +
  "        innerCalls.push({\n" +
  "          invocation: innerCalls.length,\n" +
  "          entry_balance: entry.toString(),\n" +
  "          boundary_balance: boundary.toString(),\n" +
  "          exit_balance: rawExit.toString(),\n" +
  "          status,\n" +
  "          trapped,\n" +
  "          class: cls,\n" +
  "          error,\n" +
  "        });\n" +
  "        if (trapped) {\n" +
  "          boundarySignal = cls;\n" +
  "          const event = new Error(\"LIWENFUEL_BOUNDARY:\" + cls);\n" +
  "          event.__lf_boundary = cls;\n" +
  "          throw event;\n" +
  "        }\n" +
  "        return result;\n" +
  "      };\n" +
  "      importObject[innerSpec.import_module] = {\n" +
  "        [innerSpec.import_field]: shim,\n" +
  "      };\n" +
  "    }\n" +
  "    outerInst = await WebAssembly.instantiate(outerMod, importObject);\n" +
  "    if (!hasAbi(outerInst)) {\n" +
  "      return fail(\"abi\", \"outer module does not export the metering ABI\");\n" +
  "    }\n" +
  "    if (getExportFn(outerInst, job.outer.export) === null) {\n" +
  "      return fail(\"export\", \"outer export not found: \" + job.outer.export);\n" +
  "    }\n" +
  "    outerInst.exports.__lf_fuel_set(budget);\n" +
  "    const outerEntry = BigInt(outerInst.exports.__lf_fuel_get());\n" +
  "    let trapped = false;\n" +
  "    let error = null;\n" +
  "    let result = null;\n" +
  "    try {\n" +
  "      const args = Array.isArray(job.outer.args) ? job.outer.args : [];\n" +
  "      result = getExportFn(outerInst, job.outer.export)(\n" +
  "        ...args.map(parseStrictWasmArg),\n" +
  "      );\n" +
  "    } catch (e) {\n" +
  "      trapped = true;\n" +
  "      error = String(e);\n" +
  "    }\n" +
  "    let outerStatus = null;\n" +
  "    try {\n" +
  "      outerStatus = outerInst.exports.__lf_status();\n" +
  "    } catch (e) {}\n" +
  "    const outerExit = BigInt(outerInst.exports.__lf_fuel_get());\n" +
  "    let cls;\n" +
  "    if (!trapped) {\n" +
  "      cls = \"completed\";\n" +
  "    } else if (boundarySignal === \"fuel_exhausted\") {\n" +
  "      cls = \"nested_fuel_exhausted\";\n" +
  "    } else if (boundarySignal === \"guest_trap\") {\n" +
  "      cls = \"nested_guest_trap\";\n" +
  "    } else if (boundarySignal === \"unclassified_trap\") {\n" +
  "      cls = \"nested_unclassified_trap\";\n" +
  "    } else if (outerStatus === 1) {\n" +
  "      cls = \"outer_fuel_exhausted\";\n" +
  "    } else if (outerStatus === 0) {\n" +
  "      cls = \"outer_guest_trap\";\n" +
  "    } else {\n" +
  "      cls = \"outer_unclassified_trap\";\n" +
  "    }\n" +
  "    let frameClass;\n" +
  "    if (!trapped) {\n" +
  "      frameClass = \"completed\";\n" +
  "    } else if (boundarySignal !== null) {\n" +
  "      frameClass = \"aborted_at_boundary\";\n" +
  "    } else if (outerStatus === 1) {\n" +
  "      frameClass = \"fuel_exhausted\";\n" +
  "    } else if (outerStatus === 0) {\n" +
  "      frameClass = \"guest_trap\";\n" +
  "    } else {\n" +
  "      frameClass = \"unclassified_trap\";\n" +
  "    }\n" +
  "    if (innerSpec && innerCalls.length === 0 && cls === \"completed\") {\n" +
  "      return fail(\n" +
  "        \"boundary\",\n" +
  "        \"the declared import was never called; the nested budget context is unexercised\",\n" +
  "      );\n" +
  "    }\n" +
  "    out.ok = true;\n" +
  "    out.class = cls;\n" +
  "    out.outer = {\n" +
  "      entry_balance: outerEntry.toString(),\n" +
  "      exit_balance: outerExit.toString(),\n" +
  "      status: outerStatus,\n" +
  "      trapped,\n" +
  "      class: frameClass,\n" +
  "      error,\n" +
  "    };\n" +
  "    out.inner_calls = innerCalls;\n" +
  "    finish();\n" +
  "  } catch (e) {\n" +
  "    return fail(out.stage === null ? \"instantiate\" : out.stage, e);\n" +
  "  }\n" +
  "}\n" +
  "\n" +
  "// ---------------------------------------------------------------------------\n" +
  "// C5 Future/Stream budget propagation: one host-driven continuation. The outer\n" +
  "// module exports start() and resume(ready). The inner module exports poll()\n" +
  "// returning 0 (pending) or 1 (ready). Every step shares the same balance: the\n" +
  "// host writes the settled balance into the next instance and reads it back.\n" +
  "// A pending poll is followed by a host wait that is recorded with zero fuel;\n" +
  "// the next poll begins from the same settled balance. Exactly one ready poll\n" +
  "// is allowed and it is the last poll; resume runs once, after it.\n" +
  "//\n" +
  "// 只有宿主写完作业并校验摘要后才会进入这里；执行器在实例化前重新核对摘要。\n" +
  "async function runFuture(jobPath) {\n" +
  "  const out = {\n" +
  "    engine: \"v8\",\n" +
  "    engine_version: process.versions.v8,\n" +
  "    ok: false,\n" +
  "    stage: null,\n" +
  "    error: null,\n" +
  "    budget: \"0\",\n" +
  "    class: \"incomplete\",\n" +
  "    frames: [],\n" +
  "    waits: [],\n" +
  "    events: [],\n" +
  "  };\n" +
  "  let releaseRequested = false;\n" +
  "  const finish = () => {\n" +
  "    // A requested release is recorded once, after the final frame, and never\n" +
  "    // consumes fuel. It is skipped when the execution is incomplete.\n" +
  "    if (\n" +
  "      out.ok &&\n" +
  "      releaseRequested &&\n" +
  "      out.frames.length > 0 &&\n" +
  "      !out.events.some((event) => event.kind === \"release\")\n" +
  "    ) {\n" +
  "      out.events.push({\n" +
  "        after_frame: out.frames.length - 1,\n" +
  "        kind: \"release\",\n" +
  "        charged_fuel: 0,\n" +
  "      });\n" +
  "    }\n" +
  "    console.log(JSON.stringify(out));\n" +
  "  };\n" +
  "  const fail = (stage, message) => {\n" +
  "    out.ok = false;\n" +
  "    out.stage = stage;\n" +
  "    out.error = String(message);\n" +
  "    finish();\n" +
  "  };\n" +
  "\n" +
  "  let job;\n" +
  "  try {\n" +
  "    job = JSON.parse(fs.readFileSync(jobPath, \"utf8\"));\n" +
  "  } catch (e) {\n" +
  "    return fail(\"job\", e);\n" +
  "  }\n" +
  "  if (!job || typeof job !== \"object\") {\n" +
  "    return fail(\"job\", \"future job must be a JSON object\");\n" +
  "  }\n" +
  "  const budget = parseStrictDecimalBigInt(job.budget);\n" +
  "  if (budget === null) {\n" +
  "    return fail(\"job\", \"future budget is not a decimal integer\");\n" +
  "  }\n" +
  "  if (budget < 0n || budget > FUEL_MAX) {\n" +
  "    return fail(\"job\", \"future budget is out of range [0, \" + FUEL_MAX + \"]\");\n" +
  "  }\n" +
  "  out.budget = budget.toString();\n" +
  "  const maxPolls = job.max_polls;\n" +
  "  if (\n" +
  "    typeof maxPolls !== \"number\" ||\n" +
  "    !Number.isInteger(maxPolls) ||\n" +
  "    maxPolls < 1 ||\n" +
  "    maxPolls > 64\n" +
  "  ) {\n" +
  "    return fail(\"job\", \"future max_polls is not an integer between 1 and 64\");\n" +
  "  }\n" +
  "  const cancelAfter = job.cancel_after_pending;\n" +
  "  if (\n" +
  "    cancelAfter !== undefined &&\n" +
  "    cancelAfter !== null &&\n" +
  "    (!Number.isInteger(cancelAfter) || cancelAfter < 1 || cancelAfter > maxPolls)\n" +
  "  ) {\n" +
  "    return fail(\n" +
  "      \"job\",\n" +
  "      \"future cancel_after_pending is not an integer between 1 and max_polls\",\n" +
  "    );\n" +
  "  }\n" +
  "  if (job.release !== undefined && typeof job.release !== \"boolean\") {\n" +
  "    return fail(\"job\", \"future release is not a boolean\");\n" +
  "  }\n" +
  "  releaseRequested = job.release === true;\n" +
  "  if (cancelAfter !== undefined && cancelAfter !== null && !releaseRequested) {\n" +
  "    return fail(\n" +
  "      \"job\",\n" +
  "      \"future release must be true when cancel_after_pending is set\",\n" +
  "    );\n" +
  "  }\n" +
  "\n" +
  "  const readModule = (spec, label) => {\n" +
  "    let bytes;\n" +
  "    try {\n" +
  "      bytes = fs.readFileSync(spec.path);\n" +
  "    } catch (e) {\n" +
  "      throw new Error(label + \" read: \" + String(e));\n" +
  "    }\n" +
  "    if (typeof spec.sha256 !== \"string\") {\n" +
  "      throw new Error(label + \" digest is missing\");\n" +
  "    }\n" +
  "    const got = crypto.createHash(\"sha256\").update(bytes).digest(\"hex\");\n" +
  "    if (got !== spec.sha256) {\n" +
  "      throw new Error(label + \" digest mismatch before instantiation\");\n" +
  "    }\n" +
  "    return bytes;\n" +
  "  };\n" +
  "  const hasAbi = (inst) =>\n" +
  "    typeof inst.exports.__lf_fuel_get === \"function\" &&\n" +
  "    typeof inst.exports.__lf_fuel_set === \"function\" &&\n" +
  "    typeof inst.exports.__lf_status === \"function\";\n" +
  "  const frameClass = (trapped, status) =>\n" +
  "    !trapped\n" +
  "      ? \"completed\"\n" +
  "      : status === 1\n" +
  "        ? \"fuel_exhausted\"\n" +
  "        : status === 0\n" +
  "          ? \"guest_trap\"\n" +
  "          : \"unclassified_trap\";\n" +
  "  const readStatus = (inst) => {\n" +
  "    try {\n" +
  "      return inst.exports.__lf_status();\n" +
  "    } catch (e) {\n" +
  "      return null;\n" +
  "    }\n" +
  "  };\n" +
  "\n" +
  "  let outerInst = null;\n" +
  "  let innerInst = null;\n" +
  "  try {\n" +
  "    const innerBytes = readModule(job.inner, \"inner\");\n" +
  "    const innerMod = await WebAssembly.compile(innerBytes);\n" +
  "    innerInst = await WebAssembly.instantiate(innerMod, {});\n" +
  "    if (!hasAbi(innerInst)) {\n" +
  "      return fail(\"abi\", \"inner module does not export the metering ABI\");\n" +
  "    }\n" +
  "    if (getExportFn(innerInst, job.inner.poll) === null) {\n" +
  "      return fail(\"export\", \"inner poll export not found: \" + job.inner.poll);\n" +
  "    }\n" +
  "    const outerBytes = readModule(job.outer, \"outer\");\n" +
  "    const outerMod = await WebAssembly.compile(outerBytes);\n" +
  "    outerInst = await WebAssembly.instantiate(outerMod, {});\n" +
  "    if (!hasAbi(outerInst)) {\n" +
  "      return fail(\"abi\", \"outer module does not export the metering ABI\");\n" +
  "    }\n" +
  "    if (getExportFn(outerInst, job.outer.start) === null) {\n" +
  "      return fail(\"export\", \"outer start export not found: \" + job.outer.start);\n" +
  "    }\n" +
  "    if (getExportFn(outerInst, job.outer.resume) === null) {\n" +
  "      return fail(\"export\", \"outer resume export not found: \" + job.outer.resume);\n" +
  "    }\n" +
  "\n" +
  "    outerInst.exports.__lf_fuel_set(budget);\n" +
  "    let trapped = false;\n" +
  "    let error = null;\n" +
  "    const startEntry = BigInt(outerInst.exports.__lf_fuel_get());\n" +
  "    try {\n" +
  "      getExportFn(outerInst, job.outer.start)();\n" +
  "    } catch (e) {\n" +
  "      trapped = true;\n" +
  "      error = String(e);\n" +
  "    }\n" +
  "    const startStatus = readStatus(outerInst);\n" +
  "    const startExit = BigInt(outerInst.exports.__lf_fuel_get());\n" +
  "    const startClass = frameClass(trapped, startStatus);\n" +
  "    out.frames.push({\n" +
  "      frame: 0,\n" +
  "      role: \"start\",\n" +
  "      poll: -1,\n" +
  "      entry_balance: startEntry.toString(),\n" +
  "      exit_balance: startExit.toString(),\n" +
  "      status: startStatus,\n" +
  "      trapped,\n" +
  "      class: startClass,\n" +
  "      ready: null,\n" +
  "      error,\n" +
  "    });\n" +
  "    if (trapped || startClass !== \"completed\") {\n" +
  "      out.ok = true;\n" +
  "      out.class = \"start_\" + startClass;\n" +
  "      return finish();\n" +
  "    }\n" +
  "    let settled = startExit < 0n ? 0n : startExit;\n" +
  "    innerInst.exports.__lf_fuel_set(settled);\n" +
  "\n" +
  "    let pollIndex = 0;\n" +
  "    let pendingCount = 0;\n" +
  "    let readyValue = 1;\n" +
  "    while (true) {\n" +
  "      if (pollIndex >= maxPolls) {\n" +
  "        return fail(\n" +
  "          \"poll-limit\",\n" +
  "          \"the future did not become ready within \" +\n" +
  "            maxPolls +\n" +
  "            \" polls\",\n" +
  "        );\n" +
  "      }\n" +
  "      let pollTrapped = false;\n" +
  "      let pollError = null;\n" +
  "      let result = null;\n" +
  "      const pollEntry = BigInt(innerInst.exports.__lf_fuel_get());\n" +
  "      try {\n" +
  "        result = getExportFn(innerInst, job.inner.poll)();\n" +
  "      } catch (e) {\n" +
  "        pollTrapped = true;\n" +
  "        pollError = String(e);\n" +
  "      }\n" +
  "      const pollStatus = readStatus(innerInst);\n" +
  "      const pollExit = BigInt(innerInst.exports.__lf_fuel_get());\n" +
  "      let ready = null;\n" +
  "      if (!pollTrapped) {\n" +
  "        if (result !== 0 && result !== 1) {\n" +
  "          return fail(\n" +
  "            \"poll-status\",\n" +
  "            \"poll returned \" + String(result) + \"; expected 0 or 1\",\n" +
  "          );\n" +
  "        }\n" +
  "        ready = result;\n" +
  "      }\n" +
  "      const pollClass = frameClass(pollTrapped, pollStatus);\n" +
  "      out.frames.push({\n" +
  "        frame: out.frames.length,\n" +
  "        role: \"poll\",\n" +
  "        poll: pollIndex,\n" +
  "        entry_balance: pollEntry.toString(),\n" +
  "        exit_balance: pollExit.toString(),\n" +
  "        status: pollStatus,\n" +
  "        trapped: pollTrapped,\n" +
  "        class: pollClass,\n" +
  "        ready,\n" +
  "        error: pollError,\n" +
  "      });\n" +
  "      settled = pollExit < 0n ? 0n : pollExit;\n" +
  "      // 外层始终只持有本轮结算后的余额；下一次轮询从同一余额开始。\n" +
  "      outerInst.exports.__lf_fuel_set(settled);\n" +
  "      if (pollTrapped || pollClass !== \"completed\") {\n" +
  "        out.ok = true;\n" +
  "        out.class = \"poll_\" + pollClass;\n" +
  "        return finish();\n" +
  "      }\n" +
  "      if (ready === 1) {\n" +
  "        readyValue = 1;\n" +
  "        break;\n" +
  "      }\n" +
  "      pendingCount += 1;\n" +
  "      if (\n" +
  "        cancelAfter !== undefined &&\n" +
  "        cancelAfter !== null &&\n" +
  "        pendingCount === cancelAfter\n" +
  "      ) {\n" +
  "        // 宿主在请求的待定轮询处取消：不再轮询或恢复，取消事件不计燃料。\n" +
  "        out.events.push({\n" +
  "          after_frame: out.frames.length - 1,\n" +
  "          kind: \"cancel\",\n" +
  "          charged_fuel: 0,\n" +
  "        });\n" +
  "        out.ok = true;\n" +
  "        out.class = \"cancelled\";\n" +
  "        return finish();\n" +
  "      }\n" +
  "      // 待定轮询之后的宿主等待不计燃料，也不改变余额。\n" +
  "      out.waits.push({\n" +
  "        after_frame: out.frames.length - 1,\n" +
  "        kind: \"host-wait\",\n" +
  "        charged_fuel: 0,\n" +
  "      });\n" +
  "      innerInst.exports.__lf_fuel_set(settled);\n" +
  "      pollIndex += 1;\n" +
  "    }\n" +
  "\n" +
  "    let resumeTrapped = false;\n" +
  "    let resumeError = null;\n" +
  "    const resumeEntry = BigInt(outerInst.exports.__lf_fuel_get());\n" +
  "    try {\n" +
  "      getExportFn(outerInst, job.outer.resume)(readyValue);\n" +
  "    } catch (e) {\n" +
  "      resumeTrapped = true;\n" +
  "      resumeError = String(e);\n" +
  "    }\n" +
  "    const resumeStatus = readStatus(outerInst);\n" +
  "    const resumeExit = BigInt(outerInst.exports.__lf_fuel_get());\n" +
  "    const resumeClass = frameClass(resumeTrapped, resumeStatus);\n" +
  "    out.frames.push({\n" +
  "      frame: out.frames.length,\n" +
  "      role: \"resume\",\n" +
  "      poll: -1,\n" +
  "      entry_balance: resumeEntry.toString(),\n" +
  "      exit_balance: resumeExit.toString(),\n" +
  "      status: resumeStatus,\n" +
  "      trapped: resumeTrapped,\n" +
  "      class: resumeClass,\n" +
  "      ready: null,\n" +
  "      error: resumeError,\n" +
  "    });\n" +
  "    out.ok = true;\n" +
  "    out.class = resumeClass === \"completed\" ? \"completed\" : \"resume_\" + resumeClass;\n" +
  "    finish();\n" +
  "  } catch (e) {\n" +
  "    return fail(out.stage === null ? \"instantiate\" : out.stage, e);\n" +
  "  }\n" +
  "}\n" +
  "\n" +
  "// ---------------------------------------------------------------------------\n" +
  "// C5 Stream budget propagation: one host-driven stream continuation. The outer\n" +
  "// module exports start(). The inner module exports poll() returning 0 (pending),\n" +
  "// 1 (one item) or 2 (closed). Every poll shares the same balance: the host\n" +
  "// writes the previous settled balance into the inner instance and copies the\n" +
  "// new settled balance back to the outer instance. A pending poll is followed by\n" +
  "// a host wait that is recorded with zero fuel. An item poll is charged and the\n" +
  "// next poll continues; exactly one poll may return 2 and it must be the last.\n" +
  "//\n" +
  "// 只有宿主写完作业并校验摘要后才会进入这里；执行器在实例化前重新核对摘要。\n" +
  "async function runStream(jobPath) {\n" +
  "  const out = {\n" +
  "    engine: \"v8\",\n" +
  "    engine_version: process.versions.v8,\n" +
  "    ok: false,\n" +
  "    stage: null,\n" +
  "    error: null,\n" +
  "    budget: \"0\",\n" +
  "    class: \"incomplete\",\n" +
  "    frames: [],\n" +
  "    waits: [],\n" +
  "    events: [],\n" +
  "  };\n" +
  "  let releaseRequested = false;\n" +
  "  const finish = () => {\n" +
  "    // A requested release is recorded once, after the final frame, and never\n" +
  "    // consumes fuel. It is skipped when the execution is incomplete.\n" +
  "    if (\n" +
  "      out.ok &&\n" +
  "      releaseRequested &&\n" +
  "      out.frames.length > 0 &&\n" +
  "      !out.events.some((event) => event.kind === \"release\")\n" +
  "    ) {\n" +
  "      out.events.push({\n" +
  "        after_frame: out.frames.length - 1,\n" +
  "        kind: \"release\",\n" +
  "        charged_fuel: 0,\n" +
  "      });\n" +
  "    }\n" +
  "    console.log(JSON.stringify(out));\n" +
  "  };\n" +
  "  const fail = (stage, message) => {\n" +
  "    out.ok = false;\n" +
  "    out.stage = stage;\n" +
  "    out.error = String(message);\n" +
  "    finish();\n" +
  "  };\n" +
  "\n" +
  "  let job;\n" +
  "  try {\n" +
  "    job = JSON.parse(fs.readFileSync(jobPath, \"utf8\"));\n" +
  "  } catch (e) {\n" +
  "    return fail(\"job\", e);\n" +
  "  }\n" +
  "  if (!job || typeof job !== \"object\") {\n" +
  "    return fail(\"job\", \"stream job must be a JSON object\");\n" +
  "  }\n" +
  "  const budget = parseStrictDecimalBigInt(job.budget);\n" +
  "  if (budget === null) {\n" +
  "    return fail(\"job\", \"stream budget is not a decimal integer\");\n" +
  "  }\n" +
  "  if (budget < 0n || budget > FUEL_MAX) {\n" +
  "    return fail(\"job\", \"stream budget is out of range [0, \" + FUEL_MAX + \"]\");\n" +
  "  }\n" +
  "  out.budget = budget.toString();\n" +
  "  const maxPolls = job.max_polls;\n" +
  "  if (\n" +
  "    typeof maxPolls !== \"number\" ||\n" +
  "    !Number.isInteger(maxPolls) ||\n" +
  "    maxPolls < 1 ||\n" +
  "    maxPolls > 128\n" +
  "  ) {\n" +
  "    return fail(\"job\", \"stream max_polls is not an integer between 1 and 128\");\n" +
  "  }\n" +
  "  const cancelAfter = job.cancel_after_pending;\n" +
  "  if (\n" +
  "    cancelAfter !== undefined &&\n" +
  "    cancelAfter !== null &&\n" +
  "    (!Number.isInteger(cancelAfter) || cancelAfter < 1 || cancelAfter > maxPolls)\n" +
  "  ) {\n" +
  "    return fail(\n" +
  "      \"job\",\n" +
  "      \"stream cancel_after_pending is not an integer between 1 and max_polls\",\n" +
  "    );\n" +
  "  }\n" +
  "  if (job.release !== undefined && typeof job.release !== \"boolean\") {\n" +
  "    return fail(\"job\", \"stream release is not a boolean\");\n" +
  "  }\n" +
  "  releaseRequested = job.release === true;\n" +
  "  if (cancelAfter !== undefined && cancelAfter !== null && !releaseRequested) {\n" +
  "    return fail(\n" +
  "      \"job\",\n" +
  "      \"stream release must be true when cancel_after_pending is set\",\n" +
  "    );\n" +
  "  }\n" +
  "\n" +
  "  const readModule = (spec, label) => {\n" +
  "    let bytes;\n" +
  "    try {\n" +
  "      bytes = fs.readFileSync(spec.path);\n" +
  "    } catch (e) {\n" +
  "      throw new Error(label + \" read: \" + String(e));\n" +
  "    }\n" +
  "    if (typeof spec.sha256 !== \"string\") {\n" +
  "      throw new Error(label + \" digest is missing\");\n" +
  "    }\n" +
  "    const got = crypto.createHash(\"sha256\").update(bytes).digest(\"hex\");\n" +
  "    if (got !== spec.sha256) {\n" +
  "      throw new Error(label + \" digest mismatch before instantiation\");\n" +
  "    }\n" +
  "    return bytes;\n" +
  "  };\n" +
  "  const hasAbi = (inst) =>\n" +
  "    typeof inst.exports.__lf_fuel_get === \"function\" &&\n" +
  "    typeof inst.exports.__lf_fuel_set === \"function\" &&\n" +
  "    typeof inst.exports.__lf_status === \"function\";\n" +
  "  const frameClass = (trapped, status) =>\n" +
  "    !trapped\n" +
  "      ? \"completed\"\n" +
  "      : status === 1\n" +
  "        ? \"fuel_exhausted\"\n" +
  "        : status === 0\n" +
  "          ? \"guest_trap\"\n" +
  "          : \"unclassified_trap\";\n" +
  "  const readStatus = (inst) => {\n" +
  "    try {\n" +
  "      return inst.exports.__lf_status();\n" +
  "    } catch (e) {\n" +
  "      return null;\n" +
  "    }\n" +
  "  };\n" +
  "\n" +
  "  let outerInst = null;\n" +
  "  let innerInst = null;\n" +
  "  try {\n" +
  "    const innerBytes = readModule(job.inner, \"inner\");\n" +
  "    const innerMod = await WebAssembly.compile(innerBytes);\n" +
  "    innerInst = await WebAssembly.instantiate(innerMod, {});\n" +
  "    if (!hasAbi(innerInst)) {\n" +
  "      return fail(\"abi\", \"inner module does not export the metering ABI\");\n" +
  "    }\n" +
  "    if (getExportFn(innerInst, job.inner.poll) === null) {\n" +
  "      return fail(\"export\", \"inner poll export not found: \" + job.inner.poll);\n" +
  "    }\n" +
  "    const outerBytes = readModule(job.outer, \"outer\");\n" +
  "    const outerMod = await WebAssembly.compile(outerBytes);\n" +
  "    outerInst = await WebAssembly.instantiate(outerMod, {});\n" +
  "    if (!hasAbi(outerInst)) {\n" +
  "      return fail(\"abi\", \"outer module does not export the metering ABI\");\n" +
  "    }\n" +
  "    if (getExportFn(outerInst, job.outer.start) === null) {\n" +
  "      return fail(\"export\", \"outer start export not found: \" + job.outer.start);\n" +
  "    }\n" +
  "\n" +
  "    outerInst.exports.__lf_fuel_set(budget);\n" +
  "    let trapped = false;\n" +
  "    let error = null;\n" +
  "    const startEntry = BigInt(outerInst.exports.__lf_fuel_get());\n" +
  "    try {\n" +
  "      getExportFn(outerInst, job.outer.start)();\n" +
  "    } catch (e) {\n" +
  "      trapped = true;\n" +
  "      error = String(e);\n" +
  "    }\n" +
  "    const startStatus = readStatus(outerInst);\n" +
  "    const startExit = BigInt(outerInst.exports.__lf_fuel_get());\n" +
  "    const startClass = frameClass(trapped, startStatus);\n" +
  "    out.frames.push({\n" +
  "      frame: 0,\n" +
  "      role: \"start\",\n" +
  "      poll: -1,\n" +
  "      entry_balance: startEntry.toString(),\n" +
  "      exit_balance: startExit.toString(),\n" +
  "      status: startStatus,\n" +
  "      trapped,\n" +
  "      class: startClass,\n" +
  "      poll_result: null,\n" +
  "      error,\n" +
  "    });\n" +
  "    if (trapped || startClass !== \"completed\") {\n" +
  "      out.ok = true;\n" +
  "      out.class = \"start_\" + startClass;\n" +
  "      return finish();\n" +
  "    }\n" +
  "    let settled = startExit < 0n ? 0n : startExit;\n" +
  "    innerInst.exports.__lf_fuel_set(settled);\n" +
  "\n" +
  "    let pollIndex = 0;\n" +
  "    let pendingCount = 0;\n" +
  "    while (pollIndex < maxPolls) {\n" +
  "      let pollTrapped = false;\n" +
  "      let pollError = null;\n" +
  "      let result = null;\n" +
  "      const pollEntry = BigInt(innerInst.exports.__lf_fuel_get());\n" +
  "      try {\n" +
  "        result = getExportFn(innerInst, job.inner.poll)();\n" +
  "      } catch (e) {\n" +
  "        pollTrapped = true;\n" +
  "        pollError = String(e);\n" +
  "      }\n" +
  "      const pollStatus = readStatus(innerInst);\n" +
  "      const pollExit = BigInt(innerInst.exports.__lf_fuel_get());\n" +
  "      let pollResult = null;\n" +
  "      if (!pollTrapped) {\n" +
  "        if (result !== 0 && result !== 1 && result !== 2) {\n" +
  "          return fail(\n" +
  "            \"poll-status\",\n" +
  "            \"poll returned \" + String(result) + \"; expected 0, 1 or 2\",\n" +
  "          );\n" +
  "        }\n" +
  "        pollResult = result;\n" +
  "      }\n" +
  "      const pollClass = frameClass(pollTrapped, pollStatus);\n" +
  "      out.frames.push({\n" +
  "        frame: out.frames.length,\n" +
  "        role: \"poll\",\n" +
  "        poll: pollIndex,\n" +
  "        entry_balance: pollEntry.toString(),\n" +
  "        exit_balance: pollExit.toString(),\n" +
  "        status: pollStatus,\n" +
  "        trapped: pollTrapped,\n" +
  "        class: pollClass,\n" +
  "        poll_result: pollResult,\n" +
  "        error: pollError,\n" +
  "      });\n" +
  "      settled = pollExit < 0n ? 0n : pollExit;\n" +
  "      // 外层和内层都只持有本轮结算后的余额；下一次轮询从同一余额开始。\n" +
  "      outerInst.exports.__lf_fuel_set(settled);\n" +
  "      innerInst.exports.__lf_fuel_set(settled);\n" +
  "      if (pollTrapped || pollClass !== \"completed\") {\n" +
  "        out.ok = true;\n" +
  "        out.class = \"poll_\" + pollClass;\n" +
  "        return finish();\n" +
  "      }\n" +
  "      if (pollResult === 2) {\n" +
  "        out.ok = true;\n" +
  "        out.class = \"completed\";\n" +
  "        return finish();\n" +
  "      }\n" +
  "      if (pollResult === 0) {\n" +
  "        pendingCount += 1;\n" +
  "        if (\n" +
  "          cancelAfter !== undefined &&\n" +
  "          cancelAfter !== null &&\n" +
  "          pendingCount === cancelAfter\n" +
  "        ) {\n" +
  "          // 宿主在请求的待定轮询处取消：不再轮询，取消事件不计燃料。\n" +
  "          out.events.push({\n" +
  "            after_frame: out.frames.length - 1,\n" +
  "            kind: \"cancel\",\n" +
  "            charged_fuel: 0,\n" +
  "          });\n" +
  "          out.ok = true;\n" +
  "          out.class = \"cancelled\";\n" +
  "          return finish();\n" +
  "        }\n" +
  "        // 待定轮询之后的宿主等待不计燃料，也不改变余额。\n" +
  "        out.waits.push({\n" +
  "          after_frame: out.frames.length - 1,\n" +
  "          kind: \"host-wait\",\n" +
  "          charged_fuel: 0,\n" +
  "        });\n" +
  "      }\n" +
  "      pollIndex += 1;\n" +
  "    }\n" +
  "    return fail(\n" +
  "      \"poll-limit\",\n" +
  "      \"the stream did not close within \" + maxPolls + \" polls\",\n" +
  "    );\n" +
  "  } catch (e) {\n" +
  "    return fail(out.stage === null ? \"instantiate\" : out.stage, e);\n" +
  "  }\n" +
  "}\n"
