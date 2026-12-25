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

const FUEL_MAX = 4611686018427387903n;
const I32_MAX = 2147483647;
const I64_MIN = -9223372036854775808n;
const I64_MAX = 9223372036854775807n;
const hasOwn = (obj, key) =>
  obj !== null &&
  obj !== undefined &&
  Object.prototype.hasOwnProperty.call(obj, key);
const getExportFn = (inst, name) => {
  if (typeof name !== "string" || !hasOwn(inst.exports, name)) return null;
  const fn = inst.exports[name];
  return typeof fn === "function" ? fn : null;
};
const parseStrictDecimalBigInt = (raw) => {
  if (typeof raw === "number") {
    if (!Number.isSafeInteger(raw)) return null;
    return BigInt(raw);
  }
  if (typeof raw === "bigint") return raw;
  if (typeof raw !== "string") return null;
  if (!/^-?[0-9]+$/.test(raw)) return null;
  try {
    return BigInt(raw);
  } catch {
    return null;
  }
};
const parseStrictWasmArg = (a) => {
  if (typeof a === "string" && a.startsWith("i64:")) {
    const v = parseStrictDecimalBigInt(a.slice(4));
    if (v === null || v < I64_MIN || v > I64_MAX) {
      throw new Error("invalid i64 argument: " + a);
    }
    return v;
  }
  if (typeof a === "number") {
    if (Number.isNaN(a)) {
      throw new Error("invalid numeric argument: NaN");
    }
    return a;
  }
  if (
    typeof a !== "string" ||
    !/^-?[0-9]+(?:\.[0-9]+)?(?:[eE][+-]?[0-9]+)?$/.test(a)
  ) {
    throw new Error("invalid numeric argument: " + String(a));
  }
  const n = Number(a);
  if (Number.isNaN(n)) {
    throw new Error("invalid numeric argument: " + a);
  }
  return n;
};

// 上下文模式：LF_CONTEXT_JOB 指向 CLI 写入的私有作业文件。设置后只执行
// 一次外层调用（可选地经导入桥接一次或多次内层调用），输出一条 JSON。
// 未设置时保持原有单模块执行路径。
if (process.env.LF_CONTEXT_JOB) {
  await runContext(process.env.LF_CONTEXT_JOB);
  process.exit(0);
}
// C5 模式：LF_FUTURE_JOB 指向 CLI 写入的 Future 作业。start / poll* / resume
// 共享同一预算；待定轮询之间的宿主等待不计燃料。
if (process.env.LF_FUTURE_JOB) {
  await runFuture(process.env.LF_FUTURE_JOB);
  process.exit(0);
}
// C5 模式：LF_STREAM_JOB 指向 CLI 写入的 Stream 作业。start / poll* 共享同一
// 预算；poll 返回 0 待定、1 交付一项、2 关闭；待定轮询之间的宿主等待不计燃料。
if (process.env.LF_STREAM_JOB) {
  await runStream(process.env.LF_STREAM_JOB);
  process.exit(0);
}

const [, , wasmPath, invoke, ...argStrs] = process.argv;
// LF_BUDGET 只在模块确实导出 __lf_fuel_set 时生效；原始模块没有该导出，
// 因此差分执行仍然只比较语义返回值。
const budgetEnv = process.env.LF_BUDGET;
// LF_SET_BUDGET=1 表示“调用方要求预算”，缺 ABI 时必须失败而不是退回初值。
const requireBudget = process.env.LF_SET_BUDGET === "1";
// LF_EXPECT_SHA256：调用方校验过的字节摘要。执行器在实例化前重算一次，
// 不一致就拒绝——临时文件即使被替换，被执行的也不会是未经校验的内容。
const expectSha = process.env.LF_EXPECT_SHA256;
// 多维预算：栈深 / 内存页 / 表元素，以及 trace-v1 摘要读取。
const depthEnv = process.env.LF_DEPTH;
const memPagesEnv = process.env.LF_MEM_PAGES;
const tblElemsEnv = process.env.LF_TBL_ELEMS;
const traceReq = process.env.LF_TRACE === "1";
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
// spectest output is an observable: capture it so a printing module without a
// return value is still compared across engines. The metered and original
// modules must print the same bytes; the string is also returned verbatim.
// Each print_char call delivers one UTF-8 byte (MoonBit prints through
// `spectest.print_char`). Collect bytes and decode once so multi-byte
// characters (e.g. Chinese) survive instead of being masked to `& 0xff`.
const printed = [];
const printedText = (value) => printed.push(Buffer.from(String(value), "utf8"));
const hostImports = {
  spectest: {
    print_char: (c) => {
      const value = Number(c);
      if (!Number.isInteger(value) || value < 0 || value > 0xff) {
        printed.push(Buffer.from("�", "utf8"));
      } else {
        printed.push(Buffer.from([value & 0xff]));
      }
    },
    print_i32: printedText,
    print_i64: printedText,
    print_f32: printedText,
    print_f64: printedText,
  },
};
try {
  const mod = await WebAssembly.compile(bytes);
  inst = await WebAssembly.instantiate(mod, hostImports);
} catch (e) {
  out.stage = "instantiate";
  out.error = String(e);
  console.log(JSON.stringify(out));
  process.exit(0);
}
out.ok = true;
out.exported = Object.keys(inst.exports);

// 调用前：若调用方给了预算，在同一实例上写入。
//
// `WebAssembly.instantiate` 会立即执行模块的 `start`，此时使用的是模块内
// 硬编码的 GC_INSTRUMENT_START_FUEL，而不是调用方的 `--fuel`。因此先读取
// 实例化后的余额、算出 start 已消耗的燃料，再从 `--fuel` 中扣除；预算不足
// 时直接判 `fuel_exhausted` 并跳过导出调用。
// 调用方通过 LF_START_FUEL 告知模块的插桩期初始燃料（v1 默认 1e8，向量可
// 用 `--start-fuel` 指定更小的值）。未提供时退化为旧行为：直接把预算写入
// 实例，不扣除 start 的消耗。
const startFuelEnv = process.env.LF_START_FUEL;
let declaredStartFuel = null;
if (startFuelEnv !== undefined && startFuelEnv !== "") {
  const parsed = parseStrictDecimalBigInt(startFuelEnv);
  if (parsed === null || parsed < 0n || parsed > FUEL_MAX) {
    out.stage = "budget";
    out.error = "LF_START_FUEL is out of range [0, " + FUEL_MAX + "]: " + startFuelEnv;
    console.log(JSON.stringify(out));
    process.exit(0);
  }
  declaredStartFuel = parsed;
}
const hasLedger = getExportFn(inst, "__lf_fuel_get") !== null;
let initialFuel = null;
if (hasLedger) {
  try {
    initialFuel = BigInt(inst.exports.__lf_fuel_get());
  } catch (e) {
    initialFuel = null;
  }
}
let startCharged = 0n;
if (declaredStartFuel !== null && initialFuel !== null &&
    initialFuel < declaredStartFuel) {
  startCharged = declaredStartFuel - initialFuel;
}
let fuelBefore = initialFuel === null
  ? null
  : String(declaredStartFuel === null ? initialFuel : declaredStartFuel);
out.startCharged = String(startCharged);
if (requireBudget && getExportFn(inst, "__lf_fuel_set") === null) {
  out.stage = "budget";
  out.error = "budget requested but the module does not export __lf_fuel_set";
  console.log(JSON.stringify(out));
  process.exit(0);
}
if (budgetEnv !== undefined && budgetEnv !== "" && getExportFn(inst, "__lf_fuel_set") !== null) {
  try {
    const budget = parseStrictDecimalBigInt(budgetEnv);
    if (budget === null || budget < 0n || budget > FUEL_MAX) {
      out.ok = false;
      out.stage = "budget";
      out.error = "budget is out of range [0, " + FUEL_MAX + "]: " + budgetEnv;
      console.log(JSON.stringify(out));
      process.exit(0);
    }
    if (budget < startCharged) {
      out.trapped = true;
      out.printed = Buffer.concat(printed).toString("utf8");
      out.printed_hex = Buffer.concat(printed).toString("hex");
      out.result = null;
      out.status = 1;
      out.class = "fuel_exhausted";
      out.budgetSet = true;
      out.fuelBefore = String(budget);
      out.fuel = String(budget - startCharged);
      out.skippedByStart = true;
      out.error = "budget is smaller than the fuel consumed by the start function";
      console.log(JSON.stringify(out));
      process.exit(0);
    }
    inst.exports.__lf_fuel_set(budget - startCharged);
    out.budgetSet = true;
    fuelBefore = String(budget);
  } catch (e) {
    out.ok = false;
    out.error = "__lf_fuel_set failed: " + String(e);
    console.log(JSON.stringify(out));
    process.exit(0);
  }
}
out.fuelBefore = fuelBefore;

// 多维配额：在同一实例上、调用前写入。没有对应 ABI 导出时显式记录未设置，
// 不静默假装配额生效。
const setQuota = (label, env, exportName) => {
  if (env === undefined || env === "") return null;
  const setter = getExportFn(inst, exportName);
  if (setter === null) {
    out.quotaError = label + " requested but " + exportName + " is missing";
    return null;
  }
  try {
    const big = parseStrictDecimalBigInt(env);
    if (big === null || big < 0n || big > BigInt(I32_MAX)) {
      out.quotaError = label + " is not a non-negative i32 in [0, " + I32_MAX + "]: " + env;
      return null;
    }
    const value = Number(big);
    setter(value);
    return value;
  } catch (e) {
    out.quotaError = exportName + " failed: " + String(e);
    return null;
  }
};
out.depthLimit = setQuota("depth", depthEnv, "__lf_depth_limit_set");
out.memPages = setQuota("mem-pages", memPagesEnv, "__lf_mem_cap_set");
out.tblElems = setQuota("tbl-elems", tblElemsEnv, "__lf_tbl_cap_set");
if (out.quotaError !== undefined) {
  out.ok = false;
  out.stage = "quota";
  out.error = out.quotaError;
  console.log(JSON.stringify(out));
  process.exit(0);
}

let trapped = false;
let result = null;
const fn = getExportFn(inst, invoke);
if (fn === null) {
  out.ok = false;
  out.error = "export not found: " + invoke;
  console.log(JSON.stringify(out));
  process.exit(0);
}
let parsedArgs;
try {
  parsedArgs = argStrs.map(parseStrictWasmArg);
} catch (e) {
  out.ok = false;
  out.stage = "args";
  out.error = String(e);
  console.log(JSON.stringify(out));
  process.exit(0);
}
try {
  result = fn(...parsedArgs);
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
out.printed = Buffer.concat(printed).toString("utf8");
out.printed_hex = Buffer.concat(printed).toString("hex");
if ((result === null || result === undefined) && printed.length > 0) {
  // No return value: the printed stream is the semantic result.
  result = out.printed;
}
out.result = typeof result === "bigint" ? result.toString() : result;
out.status = status;
out.fuel = fuel;
// trace-v1：同一实例上读取摘要与边计数。没有 trace 注入时字段保持 null。
if (traceReq) {
  try {
    if (typeof inst.exports.__lf_trace_get === "function") {
      out.traceHash = String(inst.exports.__lf_trace_get());
    }
  } catch (e) {}
  try {
    if (typeof inst.exports.__lf_trace_edges_get === "function") {
      out.traceEdges = String(inst.exports.__lf_trace_edges_get());
    }
  } catch (e) {}
}
// G_STATUS 0..5：0 为普通 guest trap，1 燃料，2 栈深，3 内存配额，
// 4 表配额，5 策略拒绝。未识别的状态保持 unclassified_trap。
out.class =
  !trapped
    ? "completed"
    : status === 1
      ? "fuel_exhausted"
      : status === 2
        ? "stack_exceeded"
        : status === 3
          ? "memory_quota"
          : status === 4
            ? "table_quota"
            : status === 5
              ? "policy_trap"
              : status === 0
                ? "guest_trap"
                : "unclassified_trap";
console.log(JSON.stringify(out));

// ---------------------------------------------------------------------------
// C3 invocation context: one outer call sharing its remaining budget with an
// inner metered module through a declared import. The host is the budget
// authority: before every boundary it writes the outer's current remaining
// balance into the inner instance, and after the inner returns it writes the
// settled inner remainder back. A terminal inner event aborts the outer call;
// no boundary re-initialises a full budget.
//
// The private job file is written by the CLI and contains module paths, their
// expected SHA-256 digests, exports, arguments and the import point. The CLI
// already verified both modules; this executor re-checks digests before
// instantiation and fails closed on any mismatch.
async function runContext(jobPath) {
  const out = {
    engine: "v8",
    engine_version: process.versions.v8,
    ok: false,
    stage: null,
    error: null,
    budget: "0",
    class: "incomplete",
    outer: null,
    inner_calls: [],
  };
  const finish = () => {
    console.log(JSON.stringify(out));
  };
  const fail = (stage, message) => {
    out.ok = false;
    out.stage = stage;
    out.error = String(message);
    finish();
  };

  let job;
  try {
    job = JSON.parse(fs.readFileSync(jobPath, "utf8"));
  } catch (e) {
    return fail("job", e);
  }
  if (!job || typeof job !== "object") {
    return fail("job", "context job must be a JSON object");
  }
  const budget = parseStrictDecimalBigInt(job.budget);
  if (budget === null) {
    return fail("job", "context budget is not a decimal integer");
  }
  if (budget < 0n || budget > FUEL_MAX) {
    return fail("job", "context budget is out of range [0, " + FUEL_MAX + "]");
  }
  out.budget = budget.toString();

  const readModule = (spec, label) => {
    let bytes;
    try {
      bytes = fs.readFileSync(spec.path);
    } catch (e) {
      throw new Error(label + " read: " + String(e));
    }
    if (typeof spec.sha256 !== "string") {
      throw new Error(label + " digest is missing");
    }
    const got = crypto.createHash("sha256").update(bytes).digest("hex");
    if (got !== spec.sha256) {
      throw new Error(label + " digest mismatch before instantiation");
    }
    return bytes;
  };
  const hasAbi = (inst) =>
    typeof inst.exports.__lf_fuel_get === "function" &&
    typeof inst.exports.__lf_fuel_set === "function" &&
    typeof inst.exports.__lf_status === "function";

  let innerSpec = null;
  let innerInst = null;
  let outerInst = null;
  const innerCalls = [];
  let boundarySignal = null;
  try {
    if (job.inner) {
      innerSpec = job.inner;
      const innerBytes = readModule(innerSpec, "inner");
      const innerMod = await WebAssembly.compile(innerBytes);
      innerInst = await WebAssembly.instantiate(innerMod, {});
      if (!hasAbi(innerInst)) {
        return fail("abi", "inner module does not export the metering ABI");
      }
      if (getExportFn(innerInst, innerSpec.export) === null) {
        return fail("export", "inner export not found: " + innerSpec.export);
      }
    }
    const outerBytes = readModule(job.outer, "outer");
    const outerMod = await WebAssembly.compile(outerBytes);
    if (typeof job.outer.export !== "string" || job.outer.export === "") {
      return fail("job", "outer export is missing");
    }
    if (innerSpec) {
      const imports = WebAssembly.Module.imports(outerMod);
      const found = imports.some(
        (item) =>
          item.module === innerSpec.import_module &&
          item.name === innerSpec.import_field &&
          item.kind === "function",
      );
      if (!found) {
        return fail(
          "boundary",
          "outer does not import " +
            innerSpec.import_module +
            "." +
            innerSpec.import_field,
        );
      }
    }
    const importObject = {};
    if (innerSpec) {
      const shim = (...callArgs) => {
        const boundary = BigInt(outerInst.exports.__lf_fuel_get());
        innerInst.exports.__lf_fuel_set(boundary);
        const entry = BigInt(innerInst.exports.__lf_fuel_get());
        let trapped = false;
        let error = null;
        let result = null;
        try {
          result = getExportFn(innerInst, innerSpec.export)(...callArgs);
        } catch (e) {
          trapped = true;
          error = String(e);
        }
        let status = null;
        try {
          status = innerInst.exports.__lf_status();
        } catch (e) {}
        const rawExit = BigInt(innerInst.exports.__lf_fuel_get());
        const settled = rawExit < 0n ? 0n : rawExit;
        // The inner remainder is the only budget the outer may continue with.
        outerInst.exports.__lf_fuel_set(settled);
        const cls = !trapped
          ? "completed"
          : status === 1
            ? "fuel_exhausted"
            : status === 0
              ? "guest_trap"
              : "unclassified_trap";
        innerCalls.push({
          invocation: innerCalls.length,
          entry_balance: entry.toString(),
          boundary_balance: boundary.toString(),
          exit_balance: rawExit.toString(),
          status,
          trapped,
          class: cls,
          error,
        });
        if (trapped) {
          boundarySignal = cls;
          const event = new Error("LIWENFUEL_BOUNDARY:" + cls);
          event.__lf_boundary = cls;
          throw event;
        }
        return result;
      };
      importObject[innerSpec.import_module] = {
        [innerSpec.import_field]: shim,
      };
    }
    outerInst = await WebAssembly.instantiate(outerMod, importObject);
    if (!hasAbi(outerInst)) {
      return fail("abi", "outer module does not export the metering ABI");
    }
    if (getExportFn(outerInst, job.outer.export) === null) {
      return fail("export", "outer export not found: " + job.outer.export);
    }
    outerInst.exports.__lf_fuel_set(budget);
    const outerEntry = BigInt(outerInst.exports.__lf_fuel_get());
    let trapped = false;
    let error = null;
    let result = null;
    try {
      const args = Array.isArray(job.outer.args) ? job.outer.args : [];
      result = getExportFn(outerInst, job.outer.export)(
        ...args.map(parseStrictWasmArg),
      );
    } catch (e) {
      trapped = true;
      error = String(e);
    }
    let outerStatus = null;
    try {
      outerStatus = outerInst.exports.__lf_status();
    } catch (e) {}
    const outerExit = BigInt(outerInst.exports.__lf_fuel_get());
    let cls;
    if (!trapped) {
      cls = "completed";
    } else if (boundarySignal === "fuel_exhausted") {
      cls = "nested_fuel_exhausted";
    } else if (boundarySignal === "guest_trap") {
      cls = "nested_guest_trap";
    } else if (boundarySignal === "unclassified_trap") {
      cls = "nested_unclassified_trap";
    } else if (outerStatus === 1) {
      cls = "outer_fuel_exhausted";
    } else if (outerStatus === 0) {
      cls = "outer_guest_trap";
    } else {
      cls = "outer_unclassified_trap";
    }
    let frameClass;
    if (!trapped) {
      frameClass = "completed";
    } else if (boundarySignal !== null) {
      frameClass = "aborted_at_boundary";
    } else if (outerStatus === 1) {
      frameClass = "fuel_exhausted";
    } else if (outerStatus === 0) {
      frameClass = "guest_trap";
    } else {
      frameClass = "unclassified_trap";
    }
    if (innerSpec && innerCalls.length === 0 && cls === "completed") {
      return fail(
        "boundary",
        "the declared import was never called; the nested budget context is unexercised",
      );
    }
    out.ok = true;
    out.class = cls;
    out.outer = {
      entry_balance: outerEntry.toString(),
      exit_balance: outerExit.toString(),
      status: outerStatus,
      trapped,
      class: frameClass,
      error,
    };
    out.inner_calls = innerCalls;
    finish();
  } catch (e) {
    return fail(out.stage === null ? "instantiate" : out.stage, e);
  }
}

// ---------------------------------------------------------------------------
// C5 Future/Stream budget propagation: one host-driven continuation. The outer
// module exports start() and resume(ready). The inner module exports poll()
// returning 0 (pending) or 1 (ready). Every step shares the same balance: the
// host writes the settled balance into the next instance and reads it back.
// A pending poll is followed by a host wait that is recorded with zero fuel;
// the next poll begins from the same settled balance. Exactly one ready poll
// is allowed and it is the last poll; resume runs once, after it.
//
// 只有宿主写完作业并校验摘要后才会进入这里；执行器在实例化前重新核对摘要。
async function runFuture(jobPath) {
  const out = {
    engine: "v8",
    engine_version: process.versions.v8,
    ok: false,
    stage: null,
    error: null,
    budget: "0",
    class: "incomplete",
    frames: [],
    waits: [],
    events: [],
  };
  let releaseRequested = false;
  const finish = () => {
    // A requested release is recorded once, after the final frame, and never
    // consumes fuel. It is skipped when the execution is incomplete.
    if (
      out.ok &&
      releaseRequested &&
      out.frames.length > 0 &&
      !out.events.some((event) => event.kind === "release")
    ) {
      out.events.push({
        after_frame: out.frames.length - 1,
        kind: "release",
        charged_fuel: 0,
      });
    }
    console.log(JSON.stringify(out));
  };
  const fail = (stage, message) => {
    out.ok = false;
    out.stage = stage;
    out.error = String(message);
    finish();
  };

  let job;
  try {
    job = JSON.parse(fs.readFileSync(jobPath, "utf8"));
  } catch (e) {
    return fail("job", e);
  }
  if (!job || typeof job !== "object") {
    return fail("job", "future job must be a JSON object");
  }
  const budget = parseStrictDecimalBigInt(job.budget);
  if (budget === null) {
    return fail("job", "future budget is not a decimal integer");
  }
  if (budget < 0n || budget > FUEL_MAX) {
    return fail("job", "future budget is out of range [0, " + FUEL_MAX + "]");
  }
  out.budget = budget.toString();
  const maxPolls = job.max_polls;
  if (
    typeof maxPolls !== "number" ||
    !Number.isInteger(maxPolls) ||
    maxPolls < 1 ||
    maxPolls > 64
  ) {
    return fail("job", "future max_polls is not an integer between 1 and 64");
  }
  const cancelAfter = job.cancel_after_pending;
  if (
    cancelAfter !== undefined &&
    cancelAfter !== null &&
    (!Number.isInteger(cancelAfter) || cancelAfter < 1 || cancelAfter > maxPolls)
  ) {
    return fail(
      "job",
      "future cancel_after_pending is not an integer between 1 and max_polls",
    );
  }
  if (job.release !== undefined && typeof job.release !== "boolean") {
    return fail("job", "future release is not a boolean");
  }
  releaseRequested = job.release === true;
  if (cancelAfter !== undefined && cancelAfter !== null && !releaseRequested) {
    return fail(
      "job",
      "future release must be true when cancel_after_pending is set",
    );
  }

  const readModule = (spec, label) => {
    let bytes;
    try {
      bytes = fs.readFileSync(spec.path);
    } catch (e) {
      throw new Error(label + " read: " + String(e));
    }
    if (typeof spec.sha256 !== "string") {
      throw new Error(label + " digest is missing");
    }
    const got = crypto.createHash("sha256").update(bytes).digest("hex");
    if (got !== spec.sha256) {
      throw new Error(label + " digest mismatch before instantiation");
    }
    return bytes;
  };
  const hasAbi = (inst) =>
    typeof inst.exports.__lf_fuel_get === "function" &&
    typeof inst.exports.__lf_fuel_set === "function" &&
    typeof inst.exports.__lf_status === "function";
  const frameClass = (trapped, status) =>
    !trapped
      ? "completed"
      : status === 1
        ? "fuel_exhausted"
        : status === 0
          ? "guest_trap"
          : "unclassified_trap";
  const readStatus = (inst) => {
    try {
      return inst.exports.__lf_status();
    } catch (e) {
      return null;
    }
  };

  let outerInst = null;
  let innerInst = null;
  try {
    const innerBytes = readModule(job.inner, "inner");
    const innerMod = await WebAssembly.compile(innerBytes);
    innerInst = await WebAssembly.instantiate(innerMod, {});
    if (!hasAbi(innerInst)) {
      return fail("abi", "inner module does not export the metering ABI");
    }
    if (getExportFn(innerInst, job.inner.poll) === null) {
      return fail("export", "inner poll export not found: " + job.inner.poll);
    }
    const outerBytes = readModule(job.outer, "outer");
    const outerMod = await WebAssembly.compile(outerBytes);
    outerInst = await WebAssembly.instantiate(outerMod, {});
    if (!hasAbi(outerInst)) {
      return fail("abi", "outer module does not export the metering ABI");
    }
    if (getExportFn(outerInst, job.outer.start) === null) {
      return fail("export", "outer start export not found: " + job.outer.start);
    }
    if (getExportFn(outerInst, job.outer.resume) === null) {
      return fail("export", "outer resume export not found: " + job.outer.resume);
    }

    outerInst.exports.__lf_fuel_set(budget);
    let trapped = false;
    let error = null;
    const startEntry = BigInt(outerInst.exports.__lf_fuel_get());
    try {
      getExportFn(outerInst, job.outer.start)();
    } catch (e) {
      trapped = true;
      error = String(e);
    }
    const startStatus = readStatus(outerInst);
    const startExit = BigInt(outerInst.exports.__lf_fuel_get());
    const startClass = frameClass(trapped, startStatus);
    out.frames.push({
      frame: 0,
      role: "start",
      poll: -1,
      entry_balance: startEntry.toString(),
      exit_balance: startExit.toString(),
      status: startStatus,
      trapped,
      class: startClass,
      ready: null,
      error,
    });
    if (trapped || startClass !== "completed") {
      out.ok = true;
      out.class = "start_" + startClass;
      return finish();
    }
    let settled = startExit < 0n ? 0n : startExit;
    innerInst.exports.__lf_fuel_set(settled);

    let pollIndex = 0;
    let pendingCount = 0;
    let readyValue = 1;
    while (true) {
      if (pollIndex >= maxPolls) {
        return fail(
          "poll-limit",
          "the future did not become ready within " +
            maxPolls +
            " polls",
        );
      }
      let pollTrapped = false;
      let pollError = null;
      let result = null;
      const pollEntry = BigInt(innerInst.exports.__lf_fuel_get());
      try {
        result = getExportFn(innerInst, job.inner.poll)();
      } catch (e) {
        pollTrapped = true;
        pollError = String(e);
      }
      const pollStatus = readStatus(innerInst);
      const pollExit = BigInt(innerInst.exports.__lf_fuel_get());
      let ready = null;
      if (!pollTrapped) {
        if (result !== 0 && result !== 1) {
          return fail(
            "poll-status",
            "poll returned " + String(result) + "; expected 0 or 1",
          );
        }
        ready = result;
      }
      const pollClass = frameClass(pollTrapped, pollStatus);
      out.frames.push({
        frame: out.frames.length,
        role: "poll",
        poll: pollIndex,
        entry_balance: pollEntry.toString(),
        exit_balance: pollExit.toString(),
        status: pollStatus,
        trapped: pollTrapped,
        class: pollClass,
        ready,
        error: pollError,
      });
      settled = pollExit < 0n ? 0n : pollExit;
      // 外层始终只持有本轮结算后的余额；下一次轮询从同一余额开始。
      outerInst.exports.__lf_fuel_set(settled);
      if (pollTrapped || pollClass !== "completed") {
        out.ok = true;
        out.class = "poll_" + pollClass;
        return finish();
      }
      if (ready === 1) {
        readyValue = 1;
        break;
      }
      pendingCount += 1;
      if (
        cancelAfter !== undefined &&
        cancelAfter !== null &&
        pendingCount === cancelAfter
      ) {
        // 宿主在请求的待定轮询处取消：不再轮询或恢复，取消事件不计燃料。
        out.events.push({
          after_frame: out.frames.length - 1,
          kind: "cancel",
          charged_fuel: 0,
        });
        out.ok = true;
        out.class = "cancelled";
        return finish();
      }
      // 待定轮询之后的宿主等待不计燃料，也不改变余额。
      out.waits.push({
        after_frame: out.frames.length - 1,
        kind: "host-wait",
        charged_fuel: 0,
      });
      innerInst.exports.__lf_fuel_set(settled);
      pollIndex += 1;
    }

    let resumeTrapped = false;
    let resumeError = null;
    const resumeEntry = BigInt(outerInst.exports.__lf_fuel_get());
    try {
      getExportFn(outerInst, job.outer.resume)(readyValue);
    } catch (e) {
      resumeTrapped = true;
      resumeError = String(e);
    }
    const resumeStatus = readStatus(outerInst);
    const resumeExit = BigInt(outerInst.exports.__lf_fuel_get());
    const resumeClass = frameClass(resumeTrapped, resumeStatus);
    out.frames.push({
      frame: out.frames.length,
      role: "resume",
      poll: -1,
      entry_balance: resumeEntry.toString(),
      exit_balance: resumeExit.toString(),
      status: resumeStatus,
      trapped: resumeTrapped,
      class: resumeClass,
      ready: null,
      error: resumeError,
    });
    out.ok = true;
    out.class = resumeClass === "completed" ? "completed" : "resume_" + resumeClass;
    finish();
  } catch (e) {
    return fail(out.stage === null ? "instantiate" : out.stage, e);
  }
}

// ---------------------------------------------------------------------------
// C5 Stream budget propagation: one host-driven stream continuation. The outer
// module exports start(). The inner module exports poll() returning 0 (pending),
// 1 (one item) or 2 (closed). Every poll shares the same balance: the host
// writes the previous settled balance into the inner instance and copies the
// new settled balance back to the outer instance. A pending poll is followed by
// a host wait that is recorded with zero fuel. An item poll is charged and the
// next poll continues; exactly one poll may return 2 and it must be the last.
//
// 只有宿主写完作业并校验摘要后才会进入这里；执行器在实例化前重新核对摘要。
async function runStream(jobPath) {
  const out = {
    engine: "v8",
    engine_version: process.versions.v8,
    ok: false,
    stage: null,
    error: null,
    budget: "0",
    class: "incomplete",
    frames: [],
    waits: [],
    events: [],
  };
  let releaseRequested = false;
  const finish = () => {
    // A requested release is recorded once, after the final frame, and never
    // consumes fuel. It is skipped when the execution is incomplete.
    if (
      out.ok &&
      releaseRequested &&
      out.frames.length > 0 &&
      !out.events.some((event) => event.kind === "release")
    ) {
      out.events.push({
        after_frame: out.frames.length - 1,
        kind: "release",
        charged_fuel: 0,
      });
    }
    console.log(JSON.stringify(out));
  };
  const fail = (stage, message) => {
    out.ok = false;
    out.stage = stage;
    out.error = String(message);
    finish();
  };

  let job;
  try {
    job = JSON.parse(fs.readFileSync(jobPath, "utf8"));
  } catch (e) {
    return fail("job", e);
  }
  if (!job || typeof job !== "object") {
    return fail("job", "stream job must be a JSON object");
  }
  const budget = parseStrictDecimalBigInt(job.budget);
  if (budget === null) {
    return fail("job", "stream budget is not a decimal integer");
  }
  if (budget < 0n || budget > FUEL_MAX) {
    return fail("job", "stream budget is out of range [0, " + FUEL_MAX + "]");
  }
  out.budget = budget.toString();
  const maxPolls = job.max_polls;
  if (
    typeof maxPolls !== "number" ||
    !Number.isInteger(maxPolls) ||
    maxPolls < 1 ||
    maxPolls > 128
  ) {
    return fail("job", "stream max_polls is not an integer between 1 and 128");
  }
  const cancelAfter = job.cancel_after_pending;
  if (
    cancelAfter !== undefined &&
    cancelAfter !== null &&
    (!Number.isInteger(cancelAfter) || cancelAfter < 1 || cancelAfter > maxPolls)
  ) {
    return fail(
      "job",
      "stream cancel_after_pending is not an integer between 1 and max_polls",
    );
  }
  if (job.release !== undefined && typeof job.release !== "boolean") {
    return fail("job", "stream release is not a boolean");
  }
  releaseRequested = job.release === true;
  if (cancelAfter !== undefined && cancelAfter !== null && !releaseRequested) {
    return fail(
      "job",
      "stream release must be true when cancel_after_pending is set",
    );
  }

  const readModule = (spec, label) => {
    let bytes;
    try {
      bytes = fs.readFileSync(spec.path);
    } catch (e) {
      throw new Error(label + " read: " + String(e));
    }
    if (typeof spec.sha256 !== "string") {
      throw new Error(label + " digest is missing");
    }
    const got = crypto.createHash("sha256").update(bytes).digest("hex");
    if (got !== spec.sha256) {
      throw new Error(label + " digest mismatch before instantiation");
    }
    return bytes;
  };
  const hasAbi = (inst) =>
    typeof inst.exports.__lf_fuel_get === "function" &&
    typeof inst.exports.__lf_fuel_set === "function" &&
    typeof inst.exports.__lf_status === "function";
  const frameClass = (trapped, status) =>
    !trapped
      ? "completed"
      : status === 1
        ? "fuel_exhausted"
        : status === 0
          ? "guest_trap"
          : "unclassified_trap";
  const readStatus = (inst) => {
    try {
      return inst.exports.__lf_status();
    } catch (e) {
      return null;
    }
  };

  let outerInst = null;
  let innerInst = null;
  try {
    const innerBytes = readModule(job.inner, "inner");
    const innerMod = await WebAssembly.compile(innerBytes);
    innerInst = await WebAssembly.instantiate(innerMod, {});
    if (!hasAbi(innerInst)) {
      return fail("abi", "inner module does not export the metering ABI");
    }
    if (getExportFn(innerInst, job.inner.poll) === null) {
      return fail("export", "inner poll export not found: " + job.inner.poll);
    }
    const outerBytes = readModule(job.outer, "outer");
    const outerMod = await WebAssembly.compile(outerBytes);
    outerInst = await WebAssembly.instantiate(outerMod, {});
    if (!hasAbi(outerInst)) {
      return fail("abi", "outer module does not export the metering ABI");
    }
    if (getExportFn(outerInst, job.outer.start) === null) {
      return fail("export", "outer start export not found: " + job.outer.start);
    }

    outerInst.exports.__lf_fuel_set(budget);
    let trapped = false;
    let error = null;
    const startEntry = BigInt(outerInst.exports.__lf_fuel_get());
    try {
      getExportFn(outerInst, job.outer.start)();
    } catch (e) {
      trapped = true;
      error = String(e);
    }
    const startStatus = readStatus(outerInst);
    const startExit = BigInt(outerInst.exports.__lf_fuel_get());
    const startClass = frameClass(trapped, startStatus);
    out.frames.push({
      frame: 0,
      role: "start",
      poll: -1,
      entry_balance: startEntry.toString(),
      exit_balance: startExit.toString(),
      status: startStatus,
      trapped,
      class: startClass,
      poll_result: null,
      error,
    });
    if (trapped || startClass !== "completed") {
      out.ok = true;
      out.class = "start_" + startClass;
      return finish();
    }
    let settled = startExit < 0n ? 0n : startExit;
    innerInst.exports.__lf_fuel_set(settled);

    let pollIndex = 0;
    let pendingCount = 0;
    while (pollIndex < maxPolls) {
      let pollTrapped = false;
      let pollError = null;
      let result = null;
      const pollEntry = BigInt(innerInst.exports.__lf_fuel_get());
      try {
        result = getExportFn(innerInst, job.inner.poll)();
      } catch (e) {
        pollTrapped = true;
        pollError = String(e);
      }
      const pollStatus = readStatus(innerInst);
      const pollExit = BigInt(innerInst.exports.__lf_fuel_get());
      let pollResult = null;
      if (!pollTrapped) {
        if (result !== 0 && result !== 1 && result !== 2) {
          return fail(
            "poll-status",
            "poll returned " + String(result) + "; expected 0, 1 or 2",
          );
        }
        pollResult = result;
      }
      const pollClass = frameClass(pollTrapped, pollStatus);
      out.frames.push({
        frame: out.frames.length,
        role: "poll",
        poll: pollIndex,
        entry_balance: pollEntry.toString(),
        exit_balance: pollExit.toString(),
        status: pollStatus,
        trapped: pollTrapped,
        class: pollClass,
        poll_result: pollResult,
        error: pollError,
      });
      settled = pollExit < 0n ? 0n : pollExit;
      // 外层和内层都只持有本轮结算后的余额；下一次轮询从同一余额开始。
      outerInst.exports.__lf_fuel_set(settled);
      innerInst.exports.__lf_fuel_set(settled);
      if (pollTrapped || pollClass !== "completed") {
        out.ok = true;
        out.class = "poll_" + pollClass;
        return finish();
      }
      if (pollResult === 2) {
        out.ok = true;
        out.class = "completed";
        return finish();
      }
      if (pollResult === 0) {
        pendingCount += 1;
        if (
          cancelAfter !== undefined &&
          cancelAfter !== null &&
          pendingCount === cancelAfter
        ) {
          // 宿主在请求的待定轮询处取消：不再轮询，取消事件不计燃料。
          out.events.push({
            after_frame: out.frames.length - 1,
            kind: "cancel",
            charged_fuel: 0,
          });
          out.ok = true;
          out.class = "cancelled";
          return finish();
        }
        // 待定轮询之后的宿主等待不计燃料，也不改变余额。
        out.waits.push({
          after_frame: out.frames.length - 1,
          kind: "host-wait",
          charged_fuel: 0,
        });
      }
      pollIndex += 1;
    }
    return fail(
      "poll-limit",
      "the stream did not close within " + maxPolls + " polls",
    );
  } catch (e) {
    return fail(out.stage === null ? "instantiate" : out.stage, e);
  }
}
