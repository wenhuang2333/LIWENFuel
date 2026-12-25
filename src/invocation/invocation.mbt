///|
/// C3：Invocation Budget Context（远期规划 §3.3 C3、§3.4 所有权）。
///
/// 一次 invocation 可以包含一个外层调用和一个经由宿主桥接的内层调用。
/// 宿主把外层入口余额交给内层，内层返回后把同一余额交回外层；边界只做
/// 一次检查，不重新给满预算。报告按帧记录入口余额、出口余额、状态和
/// 归属，并用 CT-301–CT-305 复核预算链、帧关闭、终止位置、总量守恒和
/// 账本完整性。
///
/// 本包只处理作业描述、执行读数和报告结算；模块读取、验证、V8 执行和
/// 文件输出留在 `cmd`。报告绑定作业原始字节与模块摘要，不绑定运行期
/// 读数的逐指令事件。

///|
pub const INVOCATION_JOB_SCHEMA_VERSION : String = "invocation-context-v1"

///|
pub const INVOCATION_REPORT_SCHEMA_VERSION : String = "invocation-context-report-v1"

///|
pub const INVOCATION_ERROR_SCHEMA_VERSION : String = "invocation-context-error-v1"

///|
pub const INVOCATION_MAX_JOB_BYTES : Int32 = 65536

///|
pub const INVOCATION_MAX_EXEC_OUTPUT_BYTES : Int32 = 1048576

///|
pub const INVOCATION_MAX_FIELD_BYTES : Int32 = 4096

///|
pub const INVOCATION_MAX_ARGS : Int32 = 16

///|
pub const INVOCATION_MAX_BUDGET : Int64 = 4611686018427387903L

///|
pub const INVOCATION_MAX_JSON_INTEGER : Double = 9007199254740991.0

///|
/// 作业或执行读数解析错误。
pub(all) suberror InvocationError {
  /// 作业或执行读数不是合法 JSON、字段缺失或语义非法
  InvocationMalformed(String)
  /// schema 或类别不被支持
  InvocationUnsupported(String)
  /// 超过输入或字段上限
  InvocationResourceLimit(String)
}

///|
/// 作业中的一个模块调用。
pub(all) struct InvocationCall {
  /// 插桩模块路径；由宿主相对作业文件解析
  module_path : String
  /// 可选的原模块路径，用于 `original-bound` 验证
  original_path : String?
  /// 导出函数名
  export_name : String
  /// 调用实参（十进制字符串）
  args : Array[String]
}

///|
/// 作业声明的内层调用及宿主桥接点。
pub(all) struct InvocationNestedCall {
  /// 插桩模块路径
  module_path : String
  /// 可选的原模块路径
  original_path : String?
  /// 导出函数名
  export_name : String
  /// 调用实参
  args : Array[String]
  /// 外层模块导入的模块名
  import_module : String
  /// 外层模块导入的字段名
  import_field : String
}

///|
/// `invocation-context-v1`：一次调用上下文的作业描述。
pub(all) struct InvocationJob {
  /// 本次 invocation 的初始预算
  budget : Int64
  /// 外层调用
  outer : InvocationCall
  /// 可选的内层调用
  inner : InvocationNestedCall?
  /// 作业原始字节的 SHA-256
  job_sha256 : String
}

///|
/// 报告绑定的模块身份。
pub(all) struct InvocationArtifact {
  /// 外层插桩模块摘要
  outer_module_sha256 : String
  /// 外层原模块摘要；未提供原模块时为 `None`
  outer_original_sha256 : String?
  /// `structural` 或 `original-bound`
  outer_verification : String
  /// 外层导出名
  outer_export : String
  /// 内层插桩模块摘要；无内层时为 `None`
  inner_module_sha256 : String?
  /// 内层原模块摘要
  inner_original_sha256 : String?
  /// 内层验证级别
  inner_verification : String?
  /// 内层导出名
  inner_export : String?
  /// 外层导入的模块名
  import_module : String?
  /// 外层导入的字段名
  import_field : String?
  /// 作业摘要
  job_sha256 : String
}

///|
/// 一帧的结算读数。
pub(all) struct InvocationFrame {
  /// 帧序号：外层为 0，内层按调用次序递增
  index : Int32
  /// `outer` 或 `inner`
  role : String
  /// 内层调用序号；外层为 -1
  invocation : Int32
  /// 模块摘要
  module_sha256 : String
  /// 导出名
  export_name : String
  /// 入口余额
  entry_balance : Int64
  /// 原始出口余额；耗尽时可能为负
  exit_balance : Int64
  /// 结算余额：`max(exit_balance, 0)`
  settled_balance : Int64
  /// 本帧消耗：`entry_balance - settled_balance`
  fuel_used : Int64
  /// 超出预算的尝试扣费：`max(-exit_balance, 0)`
  overrun : Int64
  /// `__lf_status`；缺失时为 `None`
  status : Int32?
  /// 是否 trap
  trapped : Bool
  /// 帧类别
  class : String
  /// 内层边界上读到的外层余额；外层为 `None`
  boundary_balance : Int64?
  /// 执行器错误文本
  error : String?
  /// 归属给本帧自身的燃料；外层扣除已归属内层的部分
  self_fuel : Int64
}

///|
/// 一条 C3 检查项。
pub(all) struct InvocationCheck {
  /// 稳定检查码
  id : String
  /// `pass` 或 `fail`
  status : String
  /// 说明
  detail : String
}

///|
/// `invocation-context-report-v1`：一次调用上下文的结算报告。
pub(all) struct InvocationReport {
  /// `completed` / `exhausted` / `trapped` / `incomplete`
  result : String
  /// 执行类别
  class : String
  /// 绑定作业、模块、预算和导入点的标识
  context_id : String
  /// 作业原始字节摘要
  job_sha256 : String
  /// 初始预算
  budget : Int64
  /// 已消耗燃料；账本不完整时为 `None`
  consumed : Int64?
  /// 剩余燃料；账本不完整时为 `None`
  remaining : Int64?
  /// 尝试超出预算的扣费；账本不完整时为 `None`
  overrun : Int64?
  /// `complete` 或 `incomplete`
  ledger : String
  /// `total-consumption` 或 `none`
  claim : String
  /// 模块身份
  artifact : InvocationArtifact
  /// 帧读数
  frames : Array[InvocationFrame]
  /// 检查项
  checks : Array[InvocationCheck]
}

///|
/// 执行器返回的一帧读数。
pub(all) struct InvocationReading {
  /// 入口余额
  entry_balance : Int64
  /// 原始出口余额
  exit_balance : Int64
  /// `__lf_status`
  status : Int32?
  /// 是否 trap
  trapped : Bool
  /// 帧类别
  class : String
  /// 执行器错误文本
  error : String?
  /// 内层边界上读到的外层余额；外层为 `None`
  boundary_balance : Int64?
  /// 内层调用序号；外层为 -1
  invocation : Int32
}

///|
/// 执行器返回的一次上下文执行。
pub(all) struct InvocationExecution {
  /// 执行器是否成功完成上下文
  ok : Bool
  /// 失败阶段
  stage : String?
  /// 失败文本
  error : String?
  /// 执行器看到的预算
  budget : Int64
  /// 总体类别
  class : String
  /// 外层帧；执行器未到达时为 `None`
  outer : InvocationReading?
  /// 内层调用帧
  inner_calls : Array[InvocationReading]
  /// 引擎版本
  engine_version : String
}

///|
/// 解析并严格校验作业文件。`job_sha256` 由原始文本字节计算。
pub fn parse_invocation_job(
  text : String,
) -> InvocationJob raise InvocationError {
  let raw = @utf8.encode(text)
  if raw.length() > INVOCATION_MAX_JOB_BYTES {
    raise InvocationError::InvocationResourceLimit(
      "job exceeds " + INVOCATION_MAX_JOB_BYTES.to_string() + " bytes",
    )
  }
  let value = try @json.parse(text, reject_duplicate_keys=true) catch {
    _ => raise InvocationError::InvocationMalformed("job is not valid JSON")
  } noraise {
    v => v
  }
  let top = match value {
    Object(fields) => fields
    _ => raise InvocationError::InvocationMalformed("job must be a JSON object")
  }
  require_keys(top, ["schema_version", "budget", "outer"], ["inner"], "job")
  let schema_version = require_string(top, "schema_version", "job")
  if schema_version != INVOCATION_JOB_SCHEMA_VERSION {
    raise InvocationError::InvocationUnsupported(
      "unsupported job schema '" + schema_version + "'",
    )
  }
  let budget = require_budget(top)
  let outer = parse_call(
    require_object(top, "outer", "job"),
    "job.outer",
    false,
  )
  let inner = match top.get("inner") {
    Some(Object(fields)) => {
      let nested = parse_nested(fields, "job.inner")
      Some(nested)
    }
    Some(Null) => None
    Some(_) =>
      raise InvocationError::InvocationMalformed("job.inner must be an object")
    None => None
  }
  { budget, outer, inner, job_sha256: @cert.sha256_hex(raw), }
}

///|
fn parse_call(
  fields : Map[String, Json],
  what : String,
  nested : Bool,
) -> InvocationCall raise InvocationError {
  let (required, optional) = if nested {
    (
      ["module", "export", "import_module", "import_field"],
      ["original", "args"],
    )
  } else {
    (["module", "export"], ["original", "args"])
  }
  require_keys(fields, required, optional, what)
  let module_path = require_path(fields, "module", what)
  let export_name = require_name(fields, "export", what)
  let original_path = match fields.get("original") {
    Some(String(value)) => Some(require_path_value(value, what + ".original"))
    Some(Null) => None
    Some(_) =>
      raise InvocationError::InvocationMalformed(
        what + ".original must be a string",
      )
    None => None
  }
  { module_path, original_path, export_name, args: parse_args(fields, what), }
}

///|
fn parse_nested(
  fields : Map[String, Json],
  what : String,
) -> InvocationNestedCall raise InvocationError {
  require_keys(
    fields,
    ["module", "export", "import_module", "import_field"],
    ["original", "args"],
    what,
  )
  let module_path = require_path(fields, "module", what)
  let export_name = require_name(fields, "export", what)
  let import_module = require_name(fields, "import_module", what)
  let import_field = require_name(fields, "import_field", what)
  let original_path = match fields.get("original") {
    Some(String(value)) => Some(require_path_value(value, what + ".original"))
    Some(Null) => None
    Some(_) =>
      raise InvocationError::InvocationMalformed(
        what + ".original must be a string",
      )
    None => None
  }
  {
    module_path,
    original_path,
    export_name,
    args: parse_args(fields, what),
    import_module,
    import_field,
  }
}

///|
fn parse_args(
  fields : Map[String, Json],
  what : String,
) -> Array[String] raise InvocationError {
  let args : Array[String] = []
  match fields.get("args") {
    None => ()
    Some(Array(items)) =>
      if items.length() > INVOCATION_MAX_ARGS {
        raise InvocationError::InvocationResourceLimit(
          what + ".args exceeds " + INVOCATION_MAX_ARGS.to_string() + " items",
        )
      } else {
        for item in items {
          match item {
            String(value) =>
              if value.length() > 256 {
                raise InvocationError::InvocationResourceLimit(
                  what + ".args entry is too long",
                )
              } else {
                reject_control(value, what + ".args")
                args.push(value)
              }
            _ =>
              raise InvocationError::InvocationMalformed(
                what + ".args entries must be strings",
              )
          }
        }
      }
    Some(_) =>
      raise InvocationError::InvocationMalformed(
        what + ".args must be an array",
      )
  }
  args
}

///|
fn require_budget(fields : Map[String, Json]) -> Int64 raise InvocationError {
  match fields.get("budget") {
    Some(String(value)) => parse_budget_decimal(value)
    Some(Number(d, ..)) =>
      if d < 0.0 ||
        d > INVOCATION_MAX_JSON_INTEGER ||
        d.to_int64().to_double() != d {
        raise InvocationError::InvocationMalformed(
          "job.budget must be a non-negative exact JSON integer or decimal string",
        )
      } else {
        d.to_int64()
      }
    _ =>
      raise InvocationError::InvocationMalformed(
        "job.budget must be a non-negative integer or decimal string",
      )
  }
}

///|
fn parse_budget_decimal(s : String) -> Int64 raise InvocationError {
  if s.length() == 0 || s.length() > 19 {
    raise InvocationError::InvocationMalformed(
      "job.budget must be a decimal integer",
    )
  }
  if s.length() > 1 && s[0].to_int() == 0x30 {
    raise InvocationError::InvocationMalformed(
      "job.budget must not have leading zeros",
    )
  }
  let mut value = 0L
  for i in 0..<s.length() {
    let c = s[i].to_int()
    if c < 0x30 || c > 0x39 {
      raise InvocationError::InvocationMalformed(
        "job.budget must be a decimal integer",
      )
    }
    let digit = (c - 0x30).to_int64()
    if value > (INVOCATION_MAX_BUDGET - digit) / 10L {
      raise InvocationError::InvocationMalformed("job.budget exceeds 2^62-1")
    }
    value = value * 10L + digit
  }
  value
}

///|
fn require_object(
  fields : Map[String, Json],
  key : String,
  what : String,
) -> Map[String, Json] raise InvocationError {
  match fields.get(key) {
    Some(Object(value)) => value
    _ =>
      raise InvocationError::InvocationMalformed(
        what + "." + key + " must be an object",
      )
  }
}

///|
fn require_string(
  fields : Map[String, Json],
  key : String,
  what : String,
) -> String raise InvocationError {
  match fields.get(key) {
    Some(String(value)) =>
      if value.length() == 0 {
        raise InvocationError::InvocationMalformed(
          what + "." + key + " must not be empty",
        )
      } else if @utf8.encode(value).length() > INVOCATION_MAX_FIELD_BYTES {
        raise InvocationError::InvocationResourceLimit(
          what +
          "." +
          key +
          " exceeds " +
          INVOCATION_MAX_FIELD_BYTES.to_string() +
          " bytes",
        )
      } else {
        reject_control(value, what + "." + key)
        value
      }
    _ =>
      raise InvocationError::InvocationMalformed(
        what + "." + key + " must be a string",
      )
  }
}

///|
fn require_path(
  fields : Map[String, Json],
  key : String,
  what : String,
) -> String raise InvocationError {
  require_path_value(require_string(fields, key, what), what + "." + key)
}

///|
fn require_path_value(
  value : String,
  what : String,
) -> String raise InvocationError {
  if value.length() == 0 {
    raise InvocationError::InvocationMalformed(what + " must not be empty")
  }
  if @utf8.encode(value).length() > INVOCATION_MAX_FIELD_BYTES {
    raise InvocationError::InvocationResourceLimit(
      what + " exceeds " + INVOCATION_MAX_FIELD_BYTES.to_string() + " bytes",
    )
  }
  reject_control(value, what)
  value
}

///|
fn require_name(
  fields : Map[String, Json],
  key : String,
  what : String,
) -> String raise InvocationError {
  let value = require_string(fields, key, what)
  if value.length() > 256 {
    raise InvocationError::InvocationResourceLimit(
      what + "." + key + " is too long",
    )
  }
  value
}

///|
fn require_keys(
  fields : Map[String, Json],
  required : Array[String],
  optional : Array[String],
  what : String,
) -> Unit raise InvocationError {
  for key in required {
    if !fields.contains(key) {
      raise InvocationError::InvocationMalformed(
        what + " is missing field '" + key + "'",
      )
    }
  }
  for key in fields.keys() {
    if !required.contains(key) && !optional.contains(key) {
      raise InvocationError::InvocationMalformed(
        what + " has unknown field '" + key + "'",
      )
    }
  }
}

///|
fn reject_control(value : String, what : String) -> Unit raise InvocationError {
  for i in 0..<value.length() {
    let c = value[i].to_int()
    if c < 0x20 || c == 0x7F {
      raise InvocationError::InvocationMalformed(
        what + " contains a control character",
      )
    }
  }
}

///|
/// 解析执行器输出。执行器由 CLI 内置脚本产生，字段闭合并逐项校验。
pub fn parse_invocation_execution(
  text : String,
) -> InvocationExecution raise InvocationError {
  let raw = @utf8.encode(text)
  if raw.length() > INVOCATION_MAX_EXEC_OUTPUT_BYTES {
    raise InvocationError::InvocationResourceLimit(
      "executor output exceeds " +
      INVOCATION_MAX_EXEC_OUTPUT_BYTES.to_string() +
      " bytes",
    )
  }
  let value = try @json.parse(text, reject_duplicate_keys=true) catch {
    _ =>
      raise InvocationError::InvocationMalformed(
        "executor output is not valid JSON",
      )
  } noraise {
    v => v
  }
  let top = match value {
    Object(fields) => fields
    _ =>
      raise InvocationError::InvocationMalformed(
        "executor output must be a JSON object",
      )
  }
  require_keys(
    top,
    [
      "engine", "engine_version", "ok", "stage", "error", "budget", "class", "outer",
      "inner_calls",
    ],
    [],
    "execution",
  )
  let _engine = require_string(top, "engine", "execution")
  let engine_version = require_string(top, "engine_version", "execution")
  let ok = require_bool(top, "ok", "execution")
  let stage = optional_string(top, "stage", "execution")
  let error = optional_string(top, "error", "execution")
  let budget = require_budget_value(top, "budget", "execution")
  let class = require_string(top, "class", "execution")
  if !valid_overall_class(class) && class != "incomplete" {
    raise InvocationError::InvocationUnsupported(
      "unsupported execution class '" + class + "'",
    )
  }
  let outer = match top.get("outer") {
    Some(Null) => None
    Some(Object(fields)) =>
      Some(parse_reading(fields, "execution.outer", false))
    Some(_) =>
      raise InvocationError::InvocationMalformed(
        "execution.outer must be an object or null",
      )
    None => None
  }
  if ok && outer is None {
    raise InvocationError::InvocationMalformed(
      "execution.outer is required when execution.ok is true",
    )
  }
  let inner_calls : Array[InvocationReading] = []
  match top.get("inner_calls") {
    Some(Array(items)) => {
      if items.length() > INVOCATION_MAX_ARGS * 64 {
        raise InvocationError::InvocationResourceLimit(
          "execution.inner_calls is too long",
        )
      }
      let mut i = 0
      for item in items {
        match item {
          Object(fields) => {
            let reading = parse_reading(
              fields,
              "execution.inner_calls[" + i.to_string() + "]",
              true,
            )
            inner_calls.push(reading)
          }
          _ =>
            raise InvocationError::InvocationMalformed(
              "execution.inner_calls entries must be objects",
            )
        }
        i = i + 1
      }
    }
    _ =>
      raise InvocationError::InvocationMalformed(
        "execution.inner_calls must be an array",
      )
  }
  { ok, stage, error, budget, class, outer, inner_calls, engine_version, }
}

///|
fn parse_reading(
  fields : Map[String, Json],
  what : String,
  inner : Bool,
) -> InvocationReading raise InvocationError {
  let required = if inner {
    [
      "invocation", "entry_balance", "boundary_balance", "exit_balance", "status",
      "trapped", "class", "error",
    ]
  } else {
    ["entry_balance", "exit_balance", "status", "trapped", "class", "error"]
  }
  require_keys(fields, required, [], what)
  let invocation = if inner {
    require_nonnegative_int(fields, "invocation", what)
  } else {
    -1
  }
  let entry_balance = require_balance(fields, "entry_balance", what)
  let boundary_balance = if inner {
    Some(require_balance(fields, "boundary_balance", what))
  } else {
    None
  }
  let exit_balance = require_balance(fields, "exit_balance", what)
  let status = optional_status(fields, "status", what)
  let trapped = require_bool(fields, "trapped", what)
  let class = require_string(fields, "class", what)
  let ok_class = if inner {
    valid_inner_frame_class(class)
  } else {
    valid_outer_frame_class(class)
  }
  if !ok_class {
    raise InvocationError::InvocationUnsupported(
      what + ".class '" + class + "' is not valid for this frame",
    )
  }
  let error = optional_string(fields, "error", what)
  {
    entry_balance,
    exit_balance,
    status,
    trapped,
    class,
    error,
    boundary_balance,
    invocation,
  }
}

///|
fn require_bool(
  fields : Map[String, Json],
  key : String,
  what : String,
) -> Bool raise InvocationError {
  match fields.get(key) {
    Some(True) => true
    Some(False) => false
    _ =>
      raise InvocationError::InvocationMalformed(
        what + "." + key + " must be a boolean",
      )
  }
}

///|
fn optional_string(
  fields : Map[String, Json],
  key : String,
  what : String,
) -> String? raise InvocationError {
  match fields.get(key) {
    Some(Null) => None
    Some(String(value)) => Some(value)
    _ =>
      raise InvocationError::InvocationMalformed(
        what + "." + key + " must be a string or null",
      )
  }
}

///|
fn require_budget_value(
  fields : Map[String, Json],
  key : String,
  what : String,
) -> Int64 raise InvocationError {
  match fields.get(key) {
    Some(String(value)) => parse_budget_decimal(value)
    Some(Number(d, ..)) =>
      if d < 0.0 ||
        d > INVOCATION_MAX_JSON_INTEGER ||
        d.to_int64().to_double() != d {
        raise InvocationError::InvocationMalformed(
          what + "." + key + " must be a non-negative exact integer",
        )
      } else {
        d.to_int64()
      }
    _ =>
      raise InvocationError::InvocationMalformed(
        what + "." + key + " must be an integer or decimal string",
      )
  }
}

///|
fn require_nonnegative_int(
  fields : Map[String, Json],
  key : String,
  what : String,
) -> Int32 raise InvocationError {
  match fields.get(key) {
    Some(Number(d, ..)) =>
      if d < 0.0 || d > 2147483647.0 || d.to_int().to_double() != d {
        raise InvocationError::InvocationMalformed(
          what + "." + key + " must be a non-negative integer",
        )
      } else {
        d.to_int().to_int()
      }
    _ =>
      raise InvocationError::InvocationMalformed(
        what + "." + key + " must be an integer",
      )
  }
}

///|
fn optional_status(
  fields : Map[String, Json],
  key : String,
  what : String,
) -> Int32? raise InvocationError {
  match fields.get(key) {
    Some(Null) => None
    Some(Number(d, ..)) =>
      if d < 0.0 || d > 2147483647.0 || d.to_int().to_double() != d {
        raise InvocationError::InvocationMalformed(
          what + "." + key + " must be a non-negative integer or null",
        )
      } else {
        Some(d.to_int().to_int())
      }
    _ =>
      raise InvocationError::InvocationMalformed(
        what + "." + key + " must be an integer or null",
      )
  }
}

///|
fn require_balance(
  fields : Map[String, Json],
  key : String,
  what : String,
) -> Int64 raise InvocationError {
  match fields.get(key) {
    Some(String(value)) => parse_signed_decimal(value, what + "." + key)
    _ =>
      raise InvocationError::InvocationMalformed(
        what + "." + key + " must be a decimal string",
      )
  }
}

///|
fn parse_signed_decimal(
  s : String,
  what : String,
) -> Int64 raise InvocationError {
  let mut i = 0
  let mut negative = false
  if s.length() > 0 && s[0].to_int() == 0x2D {
    negative = true
    i = 1
  }
  if i >= s.length() || s.length() - i > 19 {
    raise InvocationError::InvocationMalformed(
      what + " must be a decimal integer",
    )
  }
  let mut value = 0L
  while i < s.length() {
    let c = s[i].to_int()
    if c < 0x30 || c > 0x39 {
      raise InvocationError::InvocationMalformed(
        what + " must be a decimal integer",
      )
    }
    let digit = (c - 0x30).to_int64()
    if value > (INVOCATION_MAX_BUDGET - digit) / 10L {
      raise InvocationError::InvocationMalformed(what + " is out of range")
    }
    value = value * 10L + digit
    i = i + 1
  }
  if negative {
    -value
  } else {
    value
  }
}

///|
fn valid_overall_class(class : String) -> Bool {
  class == "completed" ||
  class == "outer_fuel_exhausted" ||
  class == "nested_fuel_exhausted" ||
  class == "outer_guest_trap" ||
  class == "nested_guest_trap" ||
  class == "outer_unclassified_trap" ||
  class == "nested_unclassified_trap"
}

///|
fn valid_outer_frame_class(class : String) -> Bool {
  class == "completed" ||
  class == "fuel_exhausted" ||
  class == "guest_trap" ||
  class == "unclassified_trap" ||
  class == "aborted_at_boundary"
}

///|
fn valid_inner_frame_class(class : String) -> Bool {
  class == "completed" ||
  class == "fuel_exhausted" ||
  class == "guest_trap" ||
  class == "unclassified_trap"
}

///|
/// 结算一次执行读数：构造帧、复核预算链与归属，并给出总消耗声明。
pub fn settle_invocation(
  job : InvocationJob,
  artifact : InvocationArtifact,
  execution : InvocationExecution,
) -> InvocationReport {
  let context_id = make_context_id(job, artifact)
  let outer = execution.outer
  if !execution.ok || outer is None {
    let checks = incomplete_checks(execution)
    return {
      result: "incomplete",
      class: "incomplete",
      context_id,
      job_sha256: job.job_sha256,
      budget: job.budget,
      consumed: None,
      remaining: None,
      overrun: None,
      ledger: "incomplete",
      claim: "none",
      artifact,
      frames: [],
      checks,
    }
  }
  let outer_reading = match outer {
    Some(value) => value
    None => abort("unreachable: outer was checked")
  }
  let frames = build_frames(artifact, outer_reading, execution.inner_calls)
  let closed = frames_closed(execution, outer_reading)
  let terminal = terminal_consistent(execution, outer_reading)
  let ledger_complete = closed.0 && terminal.0
  let checks : Array[InvocationCheck] = []
  checks.push(budget_chain_check(job, artifact, execution, outer_reading, frames))
  checks.push({
    id: "CT-302",
    status: if closed.0 {
      "pass"
    } else {
      "fail"
    },
    detail: closed.1,
  })
  checks.push({
    id: "CT-303",
    status: if terminal.0 {
      "pass"
    } else {
      "fail"
    },
    detail: terminal.1,
  })
  let conservation = conservation_check(frames)
  checks.push({
    id: "CT-304",
    status: if conservation.0 {
      "pass"
    } else {
      "fail"
    },
    detail: conservation.1,
  })
  checks.push({
    id: "CT-305",
    status: if ledger_complete {
      "pass"
    } else {
      "fail"
    },
    detail: if ledger_complete {
      "the ledger has terminal readings for every executed frame"
    } else {
      "the ledger is incomplete; no total-consumption claim is allowed"
    },
  })
  let allowed = all_checks_pass(checks)
  let settled_outer = settled_of(outer_reading.exit_balance)
  let overrun = total_overrun(frames)
  {
    result: if ledger_complete {
      result_of_class(execution.class)
    } else {
      "incomplete"
    },
    class: if ledger_complete {
      execution.class
    } else {
      "incomplete"
    },
    context_id,
    job_sha256: job.job_sha256,
    budget: job.budget,
    consumed: if ledger_complete {
      Some(outer_reading.entry_balance - settled_outer)
    } else {
      None
    },
    remaining: if ledger_complete {
      Some(settled_outer)
    } else {
      None
    },
    overrun: if ledger_complete {
      Some(overrun)
    } else {
      None
    },
    ledger: if ledger_complete {
      "complete"
    } else {
      "incomplete"
    },
    claim: if allowed {
      "total-consumption"
    } else {
      "none"
    },
    artifact,
    frames,
    checks,
  }
}

///|
fn make_context_id(
  job : InvocationJob,
  artifact : InvocationArtifact,
) -> String {
  let inner = match job.inner {
    Some(_) =>
      artifact.inner_module_sha256.unwrap_or("-") +
      "\n" +
      artifact.inner_export.unwrap_or("-") +
      "\n" +
      artifact.import_module.unwrap_or("-") +
      "." +
      artifact.import_field.unwrap_or("-")
    None => "-"
  }
  @cert.sha256_hex(
    @utf8.encode(
      INVOCATION_JOB_SCHEMA_VERSION +
      "\n" +
      job.job_sha256 +
      "\n" +
      artifact.outer_module_sha256 +
      "\n" +
      job.budget.to_string() +
      "\n" +
      job.outer.export_name +
      "\n" +
      inner,
    ),
  )
}

///|
fn incomplete_checks(execution : InvocationExecution) -> Array[InvocationCheck] {
  let reason = match (execution.stage, execution.error) {
    (Some(stage), Some(error)) => stage + ": " + error
    (Some(stage), None) => stage
    (None, Some(error)) => error
    (None, None) => "the executor did not return a terminal frame"
  }
  let checks : Array[InvocationCheck] = []
  for id in ["CT-301", "CT-302", "CT-303", "CT-304"] {
    checks.push({
      id,
      status: "fail",
      detail: "not evaluated: the execution is incomplete (" + reason + ")",
    })
  }
  checks.push({
    id: "CT-305",
    status: "fail",
    detail: "the ledger is incomplete: " + reason,
  })
  checks
}

///|
fn build_frames(
  artifact : InvocationArtifact,
  outer : InvocationReading,
  inner_calls : Array[InvocationReading],
) -> Array[InvocationFrame] {
  let inner_frames : Array[InvocationFrame] = []
  let mut inner_sum = 0L
  let mut i = 0
  for reading in inner_calls {
    let settled = settled_of(reading.exit_balance)
    let used = reading.entry_balance - settled
    inner_sum = inner_sum + used
    inner_frames.push({
      index: i + 1,
      role: "inner",
      invocation: reading.invocation,
      module_sha256: artifact.inner_module_sha256.unwrap_or(""),
      export_name: artifact.inner_export.unwrap_or(""),
      entry_balance: reading.entry_balance,
      exit_balance: reading.exit_balance,
      settled_balance: settled,
      fuel_used: used,
      overrun: overrun_of(reading.exit_balance),
      status: reading.status,
      trapped: reading.trapped,
      class: reading.class,
      boundary_balance: reading.boundary_balance,
      error: reading.error,
      self_fuel: used,
    })
    i = i + 1
  }
  let outer_settled = settled_of(outer.exit_balance)
  let outer_used = outer.entry_balance - outer_settled
  let outer_frame : InvocationFrame = {
    index: 0,
    role: "outer",
    invocation: -1,
    module_sha256: artifact.outer_module_sha256,
    export_name: artifact.outer_export,
    entry_balance: outer.entry_balance,
    exit_balance: outer.exit_balance,
    settled_balance: outer_settled,
    fuel_used: outer_used,
    overrun: overrun_of(outer.exit_balance),
    status: outer.status,
    trapped: outer.trapped,
    class: outer.class,
    boundary_balance: None,
    error: outer.error,
    self_fuel: outer_used - inner_sum,
  }
  let frames : Array[InvocationFrame] = [outer_frame]
  for frame in inner_frames {
    frames.push(frame)
  }
  frames
}

///|
fn inv_checked_add(a : Int64, b : Int64) -> Int64? {
  if b > 0L && a > 9223372036854775807L - b {
    return None
  }
  if b < 0L && a < -9223372036854775808L - b {
    return None
  }
  Some(a + b)
}

///|
fn inv_checked_sub(a : Int64, b : Int64) -> Int64? {
  if b < 0L && a > 9223372036854775807L + b {
    return None
  }
  if b > 0L && a < -9223372036854775808L + b {
    return None
  }
  Some(a - b)
}

///|
fn settled_of(value : Int64) -> Int64 {
  if value < 0L {
    0L
  } else {
    value
  }
}

///|
fn overrun_of(value : Int64) -> Int64 {
  if value == -9223372036854775808L {
    9223372036854775807L
  } else if value < 0L {
    -value
  } else {
    0L
  }
}

///|
fn total_overrun(frames : Array[InvocationFrame]) -> Int64 {
  let mut total = 0L
  for frame in frames {
    match inv_checked_add(total, frame.overrun) {
      Some(next) => total = next
      None => return 9223372036854775807L
    }
  }
  total
}

///|
fn budget_chain_check(
  job : InvocationJob,
  artifact : InvocationArtifact,
  execution : InvocationExecution,
  outer : InvocationReading,
  frames : Array[InvocationFrame],
) -> InvocationCheck {
  let mut ok = true
  let mut detail = "the outer call entered with the job budget"
  if artifact.job_sha256 != job.job_sha256 {
    ok = false
    detail = "artifact job_sha256 does not match the job"
  }
  if execution.budget != job.budget || outer.entry_balance != job.budget {
    ok = false
    detail = "the outer entry balance " +
      outer.entry_balance.to_string() +
      " does not equal the job budget " +
      job.budget.to_string()
  }
  if job.inner is None && execution.inner_calls.length() > 0 {
    ok = false
    detail = "unexpected inner calls when the job declares no inner module"
  }
  let mut previous = outer.entry_balance
  let mut i = 0
  let mut last_inner_settled : Int64? = None
  for frame in frames {
    if frame.role == "inner" {
      if frame.invocation != i {
        ok = false
        detail = "inner call " +
          i.to_string() +
          " has out-of-order invocation index " +
          frame.invocation.to_string()
      }
      match frame.boundary_balance {
        Some(boundary) =>
          if frame.entry_balance != boundary {
            ok = false
            detail = "inner call " +
              i.to_string() +
              " entered with " +
              frame.entry_balance.to_string() +
              " but the outer balance at the boundary was " +
              boundary.to_string()
          } else if frame.entry_balance > previous {
            ok = false
            detail = "inner call " +
              i.to_string() +
              " increased the budget from " +
              previous.to_string() +
              " to " +
              frame.entry_balance.to_string()
          }
        None => {
          ok = false
          detail = "inner call " +
            i.to_string() +
            " has no boundary balance, so budget propagation is unproven"
        }
      }
      previous = frame.settled_balance
      last_inner_settled = Some(frame.settled_balance)
      i = i + 1
    }
  }
  match last_inner_settled {
    Some(inner_settled) => {
      let outer_settled = settled_of(outer.exit_balance)
      if outer_settled > inner_settled {
        ok = false
        detail = "outer settled balance " +
          outer_settled.to_string() +
          " exceeds last inner settled balance " +
          inner_settled.to_string()
      } else if outer.class == "aborted_at_boundary" &&
        outer_settled != inner_settled {
        ok = false
        detail = "aborted outer settled balance " +
          outer_settled.to_string() +
          " does not equal last inner settled balance " +
          inner_settled.to_string()
      }
    }
    None => ()
  }
  if ok {
    detail = "every boundary carried the current remaining balance; no boundary reset the budget"
  }
  { id: "CT-301", status: if ok { "pass" } else { "fail" }, detail, }
}

///|
fn status_is_unclassified(status : Int32?) -> Bool {
  match status {
    Some(value) => value != 0 && value != 1
    None => false
  }
}

///|
fn reading_balance_ok(reading : InvocationReading) -> Bool {
  if reading.entry_balance < 0L || reading.exit_balance > reading.entry_balance {
    return false
  }
  if reading.exit_balance == -9223372036854775808L {
    return false
  }
  if reading.class == "completed" && reading.exit_balance < 0L {
    return false
  }
  if reading.class == "fuel_exhausted" && reading.exit_balance > 0L {
    return false
  }
  true
}

///|
fn frames_closed(
  execution : InvocationExecution,
  outer : InvocationReading,
) -> (Bool, String) {
  let outer_ok : Bool = match execution.class {
    "completed" =>
      outer.class == "completed" && !outer.trapped && outer.status == Some(0)
    "outer_fuel_exhausted" =>
      outer.class == "fuel_exhausted" &&
      outer.trapped &&
      outer.status == Some(1)
    "outer_guest_trap" =>
      outer.class == "guest_trap" && outer.trapped && outer.status == Some(0)
    "outer_unclassified_trap" =>
      outer.class == "unclassified_trap" &&
      outer.trapped &&
      status_is_unclassified(outer.status)
    _ =>
      outer.class == "aborted_at_boundary" &&
      outer.trapped &&
      outer.status == Some(0)
  }
  if !outer_ok || !reading_balance_ok(outer) {
    return (
      false,
      "the outer frame does not close consistently with class " +
      execution.class,
    )
  }
  let mut i = 0
  for reading in execution.inner_calls {
    let ok : Bool = match reading.class {
      "completed" => !reading.trapped && reading.status == Some(0)
      "fuel_exhausted" => reading.trapped && reading.status == Some(1)
      "guest_trap" => reading.trapped && reading.status == Some(0)
      "unclassified_trap" =>
        reading.trapped && status_is_unclassified(reading.status)
      _ => false
    }
    if !ok || !reading_balance_ok(reading) {
      return (
        false,
        "inner call " +
        i.to_string() +
        " does not close consistently with class " +
        reading.class,
      )
    }
    i = i + 1
  }
  (true, "every executed frame has a terminal balance, status and class")
}

///|
fn all_inner_completed(inners : Array[InvocationReading]) -> Bool {
  for reading in inners {
    if reading.class != "completed" {
      return false
    }
  }
  true
}

///|
fn terminal_consistent(
  execution : InvocationExecution,
  outer : InvocationReading,
) -> (Bool, String) {
  let inners = execution.inner_calls
  match execution.class {
    "completed" =>
      if outer.class == "completed" && all_inner_completed(inners) {
        (true, "the context completed and no later frame executed")
      } else {
        (false, "the context claims completion but a frame is terminal")
      }
    "outer_fuel_exhausted" | "outer_guest_trap" | "outer_unclassified_trap" =>
      if all_inner_completed(inners) {
        (
          true, "the outer frame is the terminal frame; no further inner call executed",
        )
      } else {
        (
          false, "an inner frame is terminal but the outer frame is reported as terminal",
        )
      }
    "nested_fuel_exhausted"
    | "nested_guest_trap"
    | "nested_unclassified_trap" => {
      if inners.length() == 0 {
        return (
          false, "the context reports a nested terminal event but no inner frame exists",
        )
      }
      let last = inners[inners.length() - 1]
      let expected = match execution.class {
        "nested_fuel_exhausted" => "fuel_exhausted"
        "nested_guest_trap" => "guest_trap"
        _ => "unclassified_trap"
      }
      let mut ok = last.class == expected
      for i in 0..<(inners.length() - 1) {
        if inners[i].class != "completed" {
          ok = false
        }
      }
      if ok {
        (
          true, "the terminal inner call is the last frame and no later frame executed",
        )
      } else {
        (
          false, "the terminal inner frame is not the last completed boundary, or an earlier inner frame is also terminal",
        )
      }
    }
    _ => (false, "unsupported execution class '" + execution.class + "'")
  }
}

///|
fn conservation_check(frames : Array[InvocationFrame]) -> (Bool, String) {
  let mut total_self = 0L
  let mut outer_used = 0L
  let mut inner_used = 0L
  for frame in frames {
    if frame.exit_balance > frame.entry_balance || frame.fuel_used < 0L {
      return (
        false,
        "frame " + frame.index.to_string() + " reports negative fuel usage",
      )
    }
    if frame.role == "outer" {
      outer_used = frame.fuel_used
    } else {
      match inv_checked_add(inner_used, frame.fuel_used) {
        Some(next) => inner_used = next
        None => return (false, "inner fuel usage overflows Int64")
      }
      match inv_checked_add(total_self, frame.self_fuel) {
        Some(next) => total_self = next
        None => return (false, "attributed fuel usage overflows Int64")
      }
    }
  }
  let outer_self = match inv_checked_sub(outer_used, inner_used) {
    Some(v) => v
    None => return (false, "outer self fuel calculation overflows Int64")
  }
  if outer_self < 0L {
    return (
      false,
      "inner calls used " +
      inner_used.to_string() +
      " fuel but the outer frame only accounts for " +
      outer_used.to_string(),
    )
  }
  let total_all = match inv_checked_add(total_self, outer_self) {
    Some(v) => v
    None => return (false, "total attributed usage overflows Int64")
  }
  if total_all != outer_used {
    return (
      false,
      "attributed usage " +
      total_all.to_string() +
      " does not equal the outer consumption " +
      outer_used.to_string(),
    )
  }
  (
    true,
    "outer self " +
    outer_self.to_string() +
    " + inner " +
    inner_used.to_string() +
    " = context consumption " +
    outer_used.to_string(),
  )
}

///|
fn result_of_class(class : String) -> String {
  match class {
    "completed" => "completed"
    "outer_fuel_exhausted" | "nested_fuel_exhausted" => "exhausted"
    _ => "trapped"
  }
}

///|
fn all_checks_pass(checks : Array[InvocationCheck]) -> Bool {
  for check in checks {
    if check.status != "pass" {
      return false
    }
  }
  true
}

///|
fn string_or_null(value : String?) -> String {
  match value {
    Some(value) => json_q(value)
    None => "null"
  }
}

///|
fn i64_or_null(value : Int64?) -> String {
  match value {
    Some(value) => value.to_string()
    None => "null"
  }
}

///|
fn int_or_null(value : Int32?) -> String {
  match value {
    Some(value) => value.to_string()
    None => "null"
  }
}

///|
fn json_q(s : String) -> String {
  let raw = @utf8.encode(s).to_array()
  let out : Array[Byte] = [b'"']
  let hex = "0123456789abcdef"
  let mut i = 0
  while i < raw.length() {
    let code = raw[i].to_int()
    match code {
      0x22 => {
        out.push(b'\\')
        out.push(b'"')
      }
      0x5C => {
        out.push(b'\\')
        out.push(b'\\')
      }
      0x08 => {
        out.push(b'\\')
        out.push(b'b')
      }
      0x0C => {
        out.push(b'\\')
        out.push(b'f')
      }
      0x0A => {
        out.push(b'\\')
        out.push(b'n')
      }
      0x0D => {
        out.push(b'\\')
        out.push(b'r')
      }
      0x09 => {
        out.push(b'\\')
        out.push(b't')
      }
      _ =>
        if code < 0x20 {
          out.push(b'\\')
          out.push(b'u')
          out.push(b'0')
          out.push(b'0')
          out.push(hex[code >> 4].to_int().to_byte())
          out.push(hex[code & 0x0F].to_int().to_byte())
        } else {
          out.push(raw[i])
        }
    }
    i = i + 1
  }
  out.push(b'"')
  @utf8.decode_lossy(Bytes::from_array(out))
}

///|
/// 规范 JSON 编码。
pub fn InvocationReport::to_json(self : InvocationReport) -> String {
  let b = StringBuilder()
  b.write_string("{\n")
  b.write_string(
    "  \"schema_version\": " + json_q(INVOCATION_REPORT_SCHEMA_VERSION) + ",\n",
  )
  b.write_string("  \"proposition\": \"invocation-budget-context\",\n")
  b.write_string("  \"result\": " + json_q(self.result) + ",\n")
  b.write_string("  \"class\": " + json_q(self.class) + ",\n")
  b.write_string("  \"context_id\": " + json_q(self.context_id) + ",\n")
  b.write_string("  \"job_sha256\": " + json_q(self.job_sha256) + ",\n")
  b.write_string("  \"budget\": " + self.budget.to_string() + ",\n")
  b.write_string("  \"consumed\": " + i64_or_null(self.consumed) + ",\n")
  b.write_string("  \"remaining\": " + i64_or_null(self.remaining) + ",\n")
  b.write_string("  \"overrun\": " + i64_or_null(self.overrun) + ",\n")
  b.write_string("  \"ledger\": " + json_q(self.ledger) + ",\n")
  b.write_string("  \"claim\": " + json_q(self.claim) + ",\n")
  b.write_string("  \"artifact\": {\n")
  b.write_string(
    "    \"outer_module_sha256\": " +
    json_q(self.artifact.outer_module_sha256) +
    ",\n",
  )
  b.write_string(
    "    \"outer_original_sha256\": " +
    string_or_null(self.artifact.outer_original_sha256) +
    ",\n",
  )
  b.write_string(
    "    \"outer_verification\": " +
    json_q(self.artifact.outer_verification) +
    ",\n",
  )
  b.write_string(
    "    \"outer_export\": " + json_q(self.artifact.outer_export) + ",\n",
  )
  b.write_string(
    "    \"inner_module_sha256\": " +
    string_or_null(self.artifact.inner_module_sha256) +
    ",\n",
  )
  b.write_string(
    "    \"inner_original_sha256\": " +
    string_or_null(self.artifact.inner_original_sha256) +
    ",\n",
  )
  b.write_string(
    "    \"inner_verification\": " +
    string_or_null(self.artifact.inner_verification) +
    ",\n",
  )
  b.write_string(
    "    \"inner_export\": " +
    string_or_null(self.artifact.inner_export) +
    ",\n",
  )
  b.write_string(
    "    \"import_module\": " +
    string_or_null(self.artifact.import_module) +
    ",\n",
  )
  b.write_string(
    "    \"import_field\": " +
    string_or_null(self.artifact.import_field) +
    ",\n",
  )
  b.write_string(
    "    \"job_sha256\": " + json_q(self.artifact.job_sha256) + "\n",
  )
  b.write_string("  },\n")
  b.write_string("  \"frames\": [")
  let mut i = 0
  for frame in self.frames {
    if i > 0 {
      b.write_string(",")
    }
    write_frame(b, frame)
    i = i + 1
  }
  if i > 0 {
    b.write_string("\n  ")
  }
  b.write_string("],\n")
  b.write_string("  \"checks\": [")
  i = 0
  for check in self.checks {
    if i > 0 {
      b.write_string(",")
    }
    b.write_string("\n    { \"id\": " + json_q(check.id))
    b.write_string(", \"status\": " + json_q(check.status))
    b.write_string(", \"detail\": " + json_q(check.detail) + " }")
    i = i + 1
  }
  if i > 0 {
    b.write_string("\n  ")
  }
  b.write_string("]\n")
  b.write_string("}")
  b.to_string()
}

///|
fn write_frame(b : StringBuilder, frame : InvocationFrame) -> Unit {
  b.write_string("\n    { \"frame\": " + frame.index.to_string())
  b.write_string(", \"role\": " + json_q(frame.role))
  b.write_string(", \"invocation\": " + frame.invocation.to_string())
  b.write_string(", \"module_sha256\": " + json_q(frame.module_sha256))
  b.write_string(", \"export\": " + json_q(frame.export_name))
  b.write_string(", \"entry_balance\": " + frame.entry_balance.to_string())
  b.write_string(", \"exit_balance\": " + frame.exit_balance.to_string())
  b.write_string(", \"settled_balance\": " + frame.settled_balance.to_string())
  b.write_string(", \"fuel_used\": " + frame.fuel_used.to_string())
  b.write_string(", \"overrun\": " + frame.overrun.to_string())
  b.write_string(", \"status\": " + int_or_null(frame.status))
  b.write_string(
    ", \"trapped\": " + (if frame.trapped { "true" } else { "false" }),
  )
  b.write_string(", \"class\": " + json_q(frame.class))
  b.write_string(
    ", \"boundary_balance\": " + i64_or_null(frame.boundary_balance),
  )
  b.write_string(", \"error\": " + string_or_null(frame.error))
  b.write_string(", \"self_fuel\": " + frame.self_fuel.to_string() + " }")
}

///|
/// 错误报告（畸形、未知格式、资源上限或拒绝执行）。
pub fn invocation_error_json(
  result : String,
  code : String,
  message : String,
) -> String {
  "{\n" +
  "  \"schema_version\": " +
  json_q(INVOCATION_ERROR_SCHEMA_VERSION) +
  ",\n" +
  "  \"result\": " +
  json_q(result) +
  ",\n" +
  "  \"code\": " +
  json_q(code) +
  ",\n" +
  "  \"message\": " +
  json_q(message) +
  "\n}"
}
