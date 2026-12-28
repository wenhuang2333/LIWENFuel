///|
/// `gc-receipt-v1`：首个 Wasm-GC 运行期收据。
///
/// 收据只记录一次 V8 同实例观测，不把 `receipt_ready` 规则的状态改成 true。
/// 它绑定 Profile、成本模型、布局、原件/插桩件/擦除摘要、导出、实参、预算
/// 与运行期分类，并用规范编码的 SHA-256 封口。独立检查器重跑同一次调用，
/// 逐字段比较观测并重算余额算术；它证明“这份收据描述的运行可重放”，
/// 不证明 GC 静态上界或逐站点预扣的可证明性。

///|
pub const GC_RECEIPT_SCHEMA_VERSION : String = "gc-receipt-v1"

///|
pub const GC_RECEIPT_CHECK_SCHEMA_VERSION : String = "gc-receipt-check-v1"

///|
pub const GC_RECEIPT_MAX_BYTES : Int32 = 1048576

///|
pub(all) struct GcReceipt {
  schema_version : String
  profile_version : String
  cost_model : String
  cost_model_sha256 : String
  layout_id : String
  layout_sha256 : String
  original_sha256 : String
  metered_sha256 : String
  erased_sha256 : String
  erased_bytes_equal : Bool
  instrument_check : String
  export_name : String
  arguments : Array[String]
  budget : Int64
  budget_explicit : Bool
  start_fuel : Int64
  engine : String
  engine_version : String
  class_name : String
  trapped : Bool
  result : String
  printed : String
  status : String
  fuel_before : Int64
  fuel_after : Int64
  charged : Int64
  run_status : String
  receipt_sha256 : String
}

///|
fn gcr_escape(value : String) -> String {
  // 规范文本编码与 JSON 共用同一套 RFC 8259 转义：任何控制字符都不能
  // 插入新行或伪造 `key=value` 对。
  @cert.json_escape(value)
}

///|
/// 校验实参可以无歧义地编码进 `arguments=` 行：逗号会被当成数组分隔符，
/// 换行会伪造新字段，单独的 `-` 与空数组冲突。
fn gcr_args_validate(args : Array[String]) -> Unit raise @wasm.LfError {
  if args.length() == 1 && args[0] == "-" {
    raise @wasm.LfError::Malformed(
      "gc-receipt.arguments cannot be exactly '-' (ambiguous with an empty list)",
      -1,
    )
  }
  for arg in args {
    if arg.contains(",") || arg.contains("\n") || arg.contains("\r") {
      raise @wasm.LfError::Malformed(
        "gc-receipt.arguments must not contain ',', CR or LF", -1,
      )
    }
  }
}

///|
fn gcr_args_line(args : Array[String]) -> String {
  if args.length() == 0 {
    "-"
  } else {
    args.join(",")
  }
}

///|
/// 规范编码（不含 `receipt_sha256`）。
pub fn GcReceipt::canonical_body(self : GcReceipt) -> String {
  let b = StringBuilder()
  b.write_string(GC_RECEIPT_SCHEMA_VERSION + "\n")
  b.write_string("profile_version=" + gcr_escape(self.profile_version) + "\n")
  b.write_string("cost_model=" + gcr_escape(self.cost_model) + "\n")
  b.write_string(
    "cost_model_sha256=" + gcr_escape(self.cost_model_sha256) + "\n",
  )
  b.write_string("layout_id=" + gcr_escape(self.layout_id) + "\n")
  b.write_string("layout_sha256=" + gcr_escape(self.layout_sha256) + "\n")
  b.write_string("original_sha256=" + gcr_escape(self.original_sha256) + "\n")
  b.write_string("metered_sha256=" + gcr_escape(self.metered_sha256) + "\n")
  b.write_string("erased_sha256=" + gcr_escape(self.erased_sha256) + "\n")
  b.write_string(
    "erased_bytes_equal=" +
    (if self.erased_bytes_equal { "true" } else { "false" }) +
    "\n",
  )
  b.write_string("instrument_check=" + gcr_escape(self.instrument_check) + "\n")
  b.write_string("export=" + gcr_escape(self.export_name) + "\n")
  b.write_string(
    "arguments=" + gcr_escape(gcr_args_line(self.arguments)) + "\n",
  )
  b.write_string("budget=" + self.budget.to_string() + "\n")
  b.write_string(
    "budget_explicit=" +
    (if self.budget_explicit { "true" } else { "false" }) +
    "\n",
  )
  b.write_string("start_fuel=" + self.start_fuel.to_string() + "\n")
  b.write_string("engine=" + gcr_escape(self.engine) + "\n")
  b.write_string("engine_version=" + gcr_escape(self.engine_version) + "\n")
  b.write_string("class=" + gcr_escape(self.class_name) + "\n")
  b.write_string(
    "trapped=" + (if self.trapped { "true" } else { "false" }) + "\n",
  )
  b.write_string("result=" + gcr_escape(self.result) + "\n")
  b.write_string("printed=" + gcr_escape(self.printed) + "\n")
  b.write_string("status=" + gcr_escape(self.status) + "\n")
  b.write_string("fuel_before=" + self.fuel_before.to_string() + "\n")
  b.write_string("fuel_after=" + self.fuel_after.to_string() + "\n")
  b.write_string("charged=" + self.charged.to_string() + "\n")
  b.write_string("run_status=" + gcr_escape(self.run_status) + "\n")
  b.to_string()
}

///|
/// 写入规范摘要后的收据。
pub fn GcReceipt::seal(self : GcReceipt) -> GcReceipt {
  {
    ..self,
    receipt_sha256: @cert.sha256_hex(@utf8.encode(self.canonical_body())),
  }
}

///|
pub fn GcReceipt::to_json(self : GcReceipt) -> String {
  let b = StringBuilder()
  b.write_string("{\n")
  b.write_string("  \"schema_version\": " + json_q(self.schema_version) + ",\n")
  b.write_string(
    "  \"profile_version\": " + json_q(self.profile_version) + ",\n",
  )
  b.write_string("  \"cost_model\": " + json_q(self.cost_model) + ",\n")
  b.write_string(
    "  \"cost_model_sha256\": " + json_q(self.cost_model_sha256) + ",\n",
  )
  b.write_string("  \"layout_id\": " + json_q(self.layout_id) + ",\n")
  b.write_string("  \"layout_sha256\": " + json_q(self.layout_sha256) + ",\n")
  b.write_string(
    "  \"original_sha256\": " + json_q(self.original_sha256) + ",\n",
  )
  b.write_string("  \"metered_sha256\": " + json_q(self.metered_sha256) + ",\n")
  b.write_string("  \"erased_sha256\": " + json_q(self.erased_sha256) + ",\n")
  b.write_string(
    "  \"erased_bytes_equal\": " +
    (if self.erased_bytes_equal { "true" } else { "false" }) +
    ",\n",
  )
  b.write_string(
    "  \"instrument_check\": " + json_q(self.instrument_check) + ",\n",
  )
  b.write_string("  \"export\": " + json_q(self.export_name) + ",\n")
  b.write_string("  \"arguments\": [")
  let mut first = true
  for arg in self.arguments {
    if !first {
      b.write_string(", ")
    }
    b.write_string(json_q(arg))
    first = false
  }
  b.write_string("],\n")
  b.write_string("  \"budget\": " + self.budget.to_string() + ",\n")
  b.write_string(
    "  \"budget_explicit\": " +
    (if self.budget_explicit { "true" } else { "false" }) +
    ",\n",
  )
  b.write_string("  \"start_fuel\": " + self.start_fuel.to_string() + ",\n")
  b.write_string("  \"engine\": " + json_q(self.engine) + ",\n")
  b.write_string("  \"engine_version\": " + json_q(self.engine_version) + ",\n")
  b.write_string("  \"class\": " + json_q(self.class_name) + ",\n")
  b.write_string(
    "  \"trapped\": " + (if self.trapped { "true" } else { "false" }) + ",\n",
  )
  b.write_string("  \"result\": " + json_q(self.result) + ",\n")
  b.write_string("  \"printed\": " + json_q(self.printed) + ",\n")
  b.write_string("  \"status\": " + json_q(self.status) + ",\n")
  b.write_string("  \"fuel_before\": " + self.fuel_before.to_string() + ",\n")
  b.write_string("  \"fuel_after\": " + self.fuel_after.to_string() + ",\n")
  b.write_string("  \"charged\": " + self.charged.to_string() + ",\n")
  b.write_string("  \"run_status\": " + json_q(self.run_status) + ",\n")
  b.write_string("  \"receipt_sha256\": " + json_q(self.receipt_sha256) + "\n")
  b.write_string("}\n")
  b.to_string()
}

///|
fn gcr_string(
  fields : Map[String, Json],
  key : String,
  what : String,
  allow_empty : Bool,
) -> String raise @wasm.LfError {
  let value = match planr_field(fields, key, what) {
    String(v) => v
    _ =>
      raise @wasm.LfError::Malformed(what + "." + key + " must be a string", -1)
  }
  if !allow_empty && value.length() == 0 {
    raise @wasm.LfError::Malformed(what + "." + key + " must not be empty", -1)
  }
  if value.length() > 4096 {
    raise @wasm.LfError::LimitExceeded(what + "." + key + " is too long")
  }
  value
}

///|
fn gcr_i64(
  fields : Map[String, Json],
  key : String,
  what : String,
) -> Int64 raise @wasm.LfError {
  gcr_i64_between(fields, key, what, 0.0)
}

///|
fn gcr_i64_between(
  fields : Map[String, Json],
  key : String,
  what : String,
  min : Double,
) -> Int64 raise @wasm.LfError {
  match planr_field(fields, key, what) {
    Number(d, ..) =>
      // `gc-receipt-v1` 用 JSON number 承载整数；能无损往返的整数上限是
      // 2^53-1。超界值一律拒绝而不是静默截断。
      if d < min || d > 9007199254740991.0 || d.to_int64().to_double() != d {
        raise @wasm.LfError::Malformed(
          what +
          "." +
          key +
          " must be an exact integer in the range [" +
          min.to_int64().to_string() +
          ", 9007199254740991]",
          -1,
        )
      } else {
        d.to_int64()
      }
    _ =>
      raise @wasm.LfError::Malformed(what + "." + key + " must be a number", -1)
  }
}

///|
/// 严格读取一份 `gc-receipt-v1` JSON；未知字段、缺失字段或类型错误都拒绝。
pub fn parse_gc_receipt(text : String) -> GcReceipt raise @wasm.LfError {
  if @utf8.encode(text).length() > GC_RECEIPT_MAX_BYTES {
    raise @wasm.LfError::LimitExceeded("GC receipt is too large")
  }
  let value = try @json.parse(text, reject_duplicate_keys=true) catch {
    _ => raise @wasm.LfError::Malformed("GC receipt is not valid JSON", -1)
  } noraise {
    v => v
  }
  let top = match value {
    Object(fields) => fields
    _ => raise @wasm.LfError::Malformed("GC receipt must be a JSON object", -1)
  }
  let what = "gc-receipt"
  planr_require_keys(
    top,
    [
      "schema_version", "profile_version", "cost_model", "cost_model_sha256", "layout_id",
      "layout_sha256", "original_sha256", "metered_sha256", "erased_sha256", "erased_bytes_equal",
      "instrument_check", "export", "arguments", "budget", "budget_explicit", "start_fuel",
      "engine", "engine_version", "class", "trapped", "result", "printed", "status",
      "fuel_before", "fuel_after", "charged", "run_status", "receipt_sha256",
    ],
    what,
  )
  let schema_version = gcr_string(top, "schema_version", what, false)
  if schema_version != GC_RECEIPT_SCHEMA_VERSION {
    raise @wasm.LfError::Unsupported(
      "unsupported GC receipt schema '" + schema_version + "'",
      0,
    )
  }
  let arguments : Array[String] = []
  match planr_field(top, "arguments", what) {
    Array(items) =>
      for item in items {
        match item {
          String(v) => arguments.push(v)
          _ =>
            raise @wasm.LfError::Malformed(
              what + ".arguments must be strings",
              -1,
            )
        }
      }
    _ =>
      raise @wasm.LfError::Malformed(what + ".arguments must be an array", -1)
  }
  gcr_args_validate(arguments)
  {
    schema_version,
    profile_version: gcr_string(top, "profile_version", what, false),
    cost_model: gcr_string(top, "cost_model", what, false),
    cost_model_sha256: gcr_string(top, "cost_model_sha256", what, false),
    layout_id: gcr_string(top, "layout_id", what, false),
    layout_sha256: gcr_string(top, "layout_sha256", what, false),
    original_sha256: gcr_string(top, "original_sha256", what, false),
    metered_sha256: gcr_string(top, "metered_sha256", what, false),
    erased_sha256: gcr_string(top, "erased_sha256", what, false),
    erased_bytes_equal: planr_bool(top, "erased_bytes_equal", what),
    instrument_check: gcr_string(top, "instrument_check", what, false),
    export_name: gcr_string(top, "export", what, false),
    arguments,
    budget: gcr_i64(top, "budget", what),
    budget_explicit: planr_bool(top, "budget_explicit", what),
    start_fuel: gcr_i64(top, "start_fuel", what),
    engine: gcr_string(top, "engine", what, false),
    engine_version: gcr_string(top, "engine_version", what, false),
    class_name: gcr_string(top, "class", what, false),
    trapped: planr_bool(top, "trapped", what),
    result: gcr_string(top, "result", what, true),
    printed: gcr_string(top, "printed", what, true),
    status: gcr_string(top, "status", what, false),
    fuel_before: gcr_i64(top, "fuel_before", what),
    fuel_after: gcr_i64_between(top, "fuel_after", what, -9007199254740991.0),
    charged: gcr_i64(top, "charged", what),
    run_status: gcr_string(top, "run_status", what, false),
    receipt_sha256: gcr_string(top, "receipt_sha256", what, false),
  }
}

///|
/// 从一次 V8 观测与静态身份构造收据。
pub fn gc_receipt_build(
  profile_version : String,
  cost_model : String,
  cost_model_sha256 : String,
  layout_id : String,
  layout_sha256 : String,
  original_sha256 : String,
  metered_sha256 : String,
  erased_sha256 : String,
  erased_bytes_equal : Bool,
  instrument_check : String,
  export_name : String,
  arguments : Array[String],
  budget : Int64,
  budget_explicit : Bool,
  start_fuel : Int64,
  engine_version : String,
  side : GcRunSide,
  run_status : String,
) -> GcReceipt raise @wasm.LfError {
  gcr_args_validate(arguments)
  if side.result.length() > 4096 {
    raise @wasm.LfError::LimitExceeded(
      "GC receipt result exceeds the 4096-character field limit",
    )
  }
  if side.printed.length() > 4096 {
    raise @wasm.LfError::LimitExceeded(
      "GC receipt printed exceeds the 4096-character field limit",
    )
  }
  let before = match gc_run_parse_i64(side.fuel_before) {
    Some(v) => v
    None => raise @wasm.LfError::Malformed("GC receipt needs a fuel ledger", -1)
  }
  let after = match gc_run_parse_i64(side.fuel_after) {
    Some(v) => v
    None => raise @wasm.LfError::Malformed("GC receipt needs a fuel ledger", -1)
  }
  let receipt : GcReceipt = {
    schema_version: GC_RECEIPT_SCHEMA_VERSION,
    profile_version,
    cost_model,
    cost_model_sha256,
    layout_id,
    layout_sha256,
    original_sha256,
    metered_sha256,
    erased_sha256,
    erased_bytes_equal,
    instrument_check,
    export_name,
    arguments,
    budget,
    budget_explicit,
    start_fuel,
    engine: "v8",
    engine_version,
    class_name: side.class_name,
    trapped: side.trapped,
    result: side.result,
    printed: side.printed,
    status: side.status,
    fuel_before: before,
    fuel_after: after,
    charged: before - after,
    run_status,
    receipt_sha256: "",
  }
  receipt.seal()
}

///|
/// 独立检查：重算摘要、余额算术，并逐字段比较重跑观测。
/// 返回空数组表示通过。
pub fn gc_receipt_check(
  receipt : GcReceipt,
  rerun : GcRunSide,
  rerun_engine_version : String,
) -> Array[String] {
  let mismatches : Array[String] = []
  let expected = receipt.seal()
  if expected.receipt_sha256 != receipt.receipt_sha256 {
    mismatches.push("receipt_sha256 does not match the canonical body")
  }
  if receipt.fuel_before - receipt.fuel_after != receipt.charged {
    mismatches.push("charged is not fuel_before - fuel_after")
  }
  if receipt.budget_explicit && receipt.fuel_before != receipt.budget {
    mismatches.push("fuel_before does not equal the explicit budget")
  }
  if !receipt.budget_explicit && receipt.fuel_before != receipt.start_fuel {
    mismatches.push("fuel_before does not equal the instrumented start fuel")
  }
  if receipt.charged < 0L {
    mismatches.push("charged is negative")
  }
  if rerun_engine_version != receipt.engine_version {
    mismatches.push("engine version changed between the receipt and the replay")
  }
  if rerun.class_name != receipt.class_name {
    mismatches.push("class changed between the receipt and the replay")
  }
  if rerun.trapped != receipt.trapped {
    mismatches.push("trap flag changed between the receipt and the replay")
  }
  if rerun.result != receipt.result {
    mismatches.push("result changed between the receipt and the replay")
  }
  if rerun.printed != receipt.printed {
    mismatches.push("printed changed between the receipt and the replay")
  }
  if rerun.status != receipt.status {
    mismatches.push("status changed between the receipt and the replay")
  }
  let rerun_before = gc_run_parse_i64(rerun.fuel_before)
  let rerun_after = gc_run_parse_i64(rerun.fuel_after)
  match (rerun_before, rerun_after) {
    (Some(before), Some(after)) =>
      if before != receipt.fuel_before || after != receipt.fuel_after {
        mismatches.push(
          "fuel ledger changed between the receipt and the replay",
        )
      }
    _ =>
      // 缺失或不可解析的重跑账本不能回退成哨兵值——-1 恰好是燃料耗尽的
      // 常见结果，会把不可比误判成一致。
      mismatches.push("replay did not report a parseable fuel ledger")
  }
  mismatches
}
