///|
/// C5：Future/Stream 预算随续体传播（远期规划 §3.3 C5、DOC-16 异步扩展）。
///
/// 一次 `future-context-v1` 作业从一个初始预算开始：外层 `start` 调用、
/// 若干内层 `poll` 轮询和一次外层 `resume` 调用共享同一余额。每次轮询把
/// 当前结算余额写入内层实例，轮询结束后把结算余额写回外层；宿主等待只
/// 记录事件，不计燃料。报告按帧记录入口、出口、状态、类别、就绪值和
/// 归属，并用 CV-501–CV-505 复核预算链、帧关闭、续体顺序与唯一归属、
/// 总量守恒和等待计费。作业可选声明宿主在观察到第 K 个待定轮询后取消
/// 续体，并在终止后释放一次；取消的续体不再恢复，由 CV-506–CV-507 复核
/// 取消因果、终止位置与释放的唯一归属。
///
/// 本包只处理作业、执行读数和结算；模块读取、验证、V8 执行和文件输出
/// 留在 `cmd`。它是单续体原型，不覆盖多层 future、stream、guest 内部
/// 取消或释放后的续体迁移。

///|
pub const FUTURE_JOB_SCHEMA_VERSION : String = "future-context-v1"

///|
pub const FUTURE_REPORT_SCHEMA_VERSION : String = "future-context-report-v1"

///|
pub const FUTURE_ERROR_SCHEMA_VERSION : String = "future-context-error-v1"

///|
pub const FUTURE_CONTINUATION_SCHEMA_VERSION : String = "future-continuation-v1"

///|
pub const FUTURE_MAX_JOB_BYTES : Int32 = 65536

///|
pub const FUTURE_MAX_EXEC_OUTPUT_BYTES : Int32 = 1048576

///|
pub const FUTURE_MAX_FIELD_BYTES : Int32 = 4096

///|
pub const FUTURE_MAX_FRAMES : Int32 = 256

///|
pub const FUTURE_DEFAULT_MAX_POLLS : Int32 = 16

///|
pub const FUTURE_MAX_POLLS_LIMIT : Int32 = 64

///|
pub const FUTURE_MAX_BUDGET : Int64 = 4611686018427387903L

///|
pub const FUTURE_MAX_JSON_INTEGER : Double = 9007199254740991.0

///|
/// 作业或执行读数解析错误。
pub(all) suberror FutureError {
  /// 作业或执行读数不是合法 JSON、字段缺失或语义非法
  FutureMalformed(String)
  /// schema、类别或角色不被支持
  FutureUnsupported(String)
  /// 超过输入、字段或帧数上限
  FutureResourceLimit(String)
}

///|
/// 作业中的外层模块及其两个导出。
pub(all) struct FutureOuter {
  /// 插桩模块路径；由宿主相对作业文件解析
  module_path : String
  /// 可选的原模块路径，用于 `original-bound` 验证
  original_path : String?
  /// 启动续体的导出名
  start_export : String
  /// 恢复续体的导出名
  resume_export : String
}

///|
/// 作业中的内层 Future 模块及其轮询导出。
pub(all) struct FutureInner {
  /// 插桩模块路径
  module_path : String
  /// 可选的原模块路径
  original_path : String?
  /// 轮询续体的导出名
  poll_export : String
}

///|
/// `future-context-v1`：一次 Future 续体上下文的作业描述。
pub(all) struct FutureJob {
  /// 本次 invocation 的初始预算
  budget : Int64
  /// 外层模块与 start/resume 导出
  outer : FutureOuter
  /// 内层模块与 poll 导出
  inner : FutureInner
  /// 轮询次数上限
  max_polls : Int32
  /// 第几个待定轮询触发宿主取消；`None` 表示不取消
  cancel_after_pending : Int32?
  /// 终止后是否释放一次续体
  release : Bool
  /// 作业原始字节的 SHA-256
  job_sha256 : String
}

///|
/// 报告绑定的模块身份。
pub(all) struct FutureArtifact {
  /// 外层插桩模块摘要
  outer_module_sha256 : String
  /// 外层原模块摘要；未提供原模块时为 `None`
  outer_original_sha256 : String?
  /// `structural` 或 `original-bound`
  outer_verification : String
  /// 外层 start 导出名
  start_export : String
  /// 外层 resume 导出名
  resume_export : String
  /// 内层插桩模块摘要
  inner_module_sha256 : String
  /// 内层原模块摘要
  inner_original_sha256 : String?
  /// 内层验证级别
  inner_verification : String
  /// 内层 poll 导出名
  poll_export : String
  /// 作业摘要
  job_sha256 : String
}

///|
/// 一帧的结算读数。
pub(all) struct FutureFrame {
  /// 帧序号，从 0 开始
  index : Int32
  /// `start` / `poll` / `resume`
  role : String
  /// 轮询序号；start 与 resume 为 -1
  poll_index : Int32
  /// 本帧所属模块摘要
  module_sha256 : String
  /// 导出名
  export_name : String
  /// `outer` 或 `future`
  owner : String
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
  /// 轮询返回的就绪值：0 待定、1 就绪；非轮询帧为 `None`
  ready : Int32?
  /// 执行器错误文本
  error : String?
  /// 归属给本帧自身的燃料
  self_fuel : Int64
}

///|
/// 一次宿主等待。等待本身不计燃料。
pub(all) struct FutureWait {
  /// 等待发生在哪一帧之后
  after_frame : Int32
  /// 等待种类，当前只接受 `host-wait`
  kind : String
  /// 等待计入的燃料，必须为 0
  charged_fuel : Int64
}

///|
/// 一次宿主生命周期事件。取消与释放本身不计燃料。
pub(all) struct FutureEvent {
  /// 事件发生在哪一帧之后
  after_frame : Int32
  /// `cancel` 或 `release`
  kind : String
  /// 事件计入的燃料，必须为 0
  charged_fuel : Int64
}

///|
/// 一条 C5 检查项。
pub(all) struct FutureCheck {
  /// 稳定检查码
  id : String
  /// `pass` 或 `fail`
  status : String
  /// 说明
  detail : String
}

///|
/// `future-context-report-v1`：一次 Future 续体上下文的结算报告。
pub(all) struct FutureReport {
  /// `completed` / `exhausted` / `trapped` / `incomplete`
  result : String
  /// 执行类别
  class : String
  /// 绑定作业、模块、预算和导出的标识
  context_id : String
  /// 绑定本次续体唯一归属的标识
  continuation_id : String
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
  /// 等待计入的燃料；账本不完整时为 `None`
  wait_fuel : Int64?
  /// 是否由宿主取消终止；账本不完整时为 `None`
  cancelled : Bool?
  /// 是否在终止后释放；账本不完整时为 `None`
  released : Bool?
  /// `complete` 或 `incomplete`
  ledger : String
  /// `total-consumption` 或 `none`
  claim : String
  /// 模块身份
  artifact : FutureArtifact
  /// 帧读数
  frames : Array[FutureFrame]
  /// 宿主等待事件
  waits : Array[FutureWait]
  /// 宿主取消与释放事件
  events : Array[FutureEvent]
  /// 检查项
  checks : Array[FutureCheck]
}

///|
/// 执行器返回的一帧读数。
pub(all) struct FutureReading {
  /// `start` / `poll` / `resume`
  role : String
  /// 轮询序号；非轮询帧为 -1
  poll_index : Int32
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
  /// 轮询就绪值；非轮询帧或提前终止时为 `None`
  ready : Int32?
  /// 执行器错误文本
  error : String?
}

///|
/// 执行器返回的一次 Future 上下文执行。
pub(all) struct FutureExecution {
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
  /// 帧读数
  frames : Array[FutureReading]
  /// 宿主等待事件
  waits : Array[FutureWait]
  /// 宿主取消与释放事件
  events : Array[FutureEvent]
  /// 引擎版本
  engine_version : String
}

///|
/// 解析并严格校验作业文件。`job_sha256` 由原始文本字节计算。
pub fn parse_future_job(text : String) -> FutureJob raise FutureError {
  let raw = @utf8.encode(text)
  if raw.length() > FUTURE_MAX_JOB_BYTES {
    raise FutureError::FutureResourceLimit(
      "job exceeds " + FUTURE_MAX_JOB_BYTES.to_string() + " bytes",
    )
  }
  let value = try @json.parse(text, reject_duplicate_keys=true) catch {
    _ => raise FutureError::FutureMalformed("job is not valid JSON")
  } noraise {
    v => v
  }
  let top = match value {
    Object(fields) => fields
    _ => raise FutureError::FutureMalformed("job must be a JSON object")
  }
  require_keys(
    top,
    ["schema_version", "budget", "outer", "inner"],
    ["max_polls", "cancel_after_pending", "release"],
    "job",
  )
  let schema_version = require_string(top, "schema_version", "job")
  if schema_version != FUTURE_JOB_SCHEMA_VERSION {
    raise FutureError::FutureUnsupported(
      "unsupported job schema '" + schema_version + "'",
    )
  }
  let budget = require_budget(top, "budget", "job")
  let outer_fields = require_object(top, "outer", "job")
  require_keys(outer_fields, ["module", "start", "resume"], ["original"], "job.outer")
  let outer : FutureOuter = {
    module_path: require_path(outer_fields, "module", "job.outer"),
    original_path: optional_original(outer_fields, "job.outer"),
    start_export: require_name(outer_fields, "start", "job.outer"),
    resume_export: require_name(outer_fields, "resume", "job.outer"),
  }
  let inner_fields = require_object(top, "inner", "job")
  require_keys(inner_fields, ["module", "poll"], ["original"], "job.inner")
  let inner : FutureInner = {
    module_path: require_path(inner_fields, "module", "job.inner"),
    original_path: optional_original(inner_fields, "job.inner"),
    poll_export: require_name(inner_fields, "poll", "job.inner"),
  }
  let max_polls = match top.get("max_polls") {
    None => FUTURE_DEFAULT_MAX_POLLS
    Some(Number(d, ..)) =>
      if d < 1.0 ||
        d > FUTURE_MAX_POLLS_LIMIT.to_double() ||
        d.to_int().to_double() != d {
        raise FutureError::FutureMalformed(
          "job.max_polls must be an integer between 1 and " +
          FUTURE_MAX_POLLS_LIMIT.to_string(),
        )
      } else {
        d.to_int().to_int()
      }
    _ =>
      raise FutureError::FutureMalformed(
        "job.max_polls must be an integer between 1 and " +
        FUTURE_MAX_POLLS_LIMIT.to_string(),
      )
  }
  let cancel_after_pending = match top.get("cancel_after_pending") {
    None | Some(Null) => None
    Some(Number(d, ..)) =>
      if d < 1.0 ||
        d > max_polls.to_double() ||
        d.to_int().to_double() != d {
        raise FutureError::FutureMalformed(
          "job.cancel_after_pending must be an integer between 1 and max_polls",
        )
      } else {
        Some(d.to_int().to_int())
      }
    _ =>
      raise FutureError::FutureMalformed(
        "job.cancel_after_pending must be an integer between 1 and max_polls",
      )
  }
  let release = match top.get("release") {
    None => false
    Some(True) => true
    Some(False) => false
    _ => raise FutureError::FutureMalformed("job.release must be a boolean")
  }
  if cancel_after_pending is Some(_) && !release {
    raise FutureError::FutureMalformed(
      "job.release must be true when cancel_after_pending is set",
    )
  }
  {
    budget,
    outer,
    inner,
    max_polls,
    cancel_after_pending,
    release,
    job_sha256: @cert.sha256_hex(raw),
  }
}

///|
fn optional_original(
  fields : Map[String, Json],
  what : String,
) -> String? raise FutureError {
  match fields.get("original") {
    Some(String(value)) => Some(require_path_value(value, what + ".original"))
    Some(Null) => None
    Some(_) =>
      raise FutureError::FutureMalformed(
        what + ".original must be a string",
      )
    None => None
  }
}

///|
fn require_budget(
  fields : Map[String, Json],
  key : String,
  what : String,
) -> Int64 raise FutureError {
  match fields.get(key) {
    Some(String(value)) => parse_budget_decimal(value)
    Some(Number(d, ..)) =>
      if d < 0.0 ||
        d > FUTURE_MAX_JSON_INTEGER ||
        d.to_int64().to_double() != d {
        raise FutureError::FutureMalformed(
          what + "." + key + " must be a non-negative exact JSON integer or decimal string",
        )
      } else {
        d.to_int64()
      }
    _ =>
      raise FutureError::FutureMalformed(
        what + "." + key + " must be a non-negative integer or decimal string",
      )
  }
}

///|
fn parse_budget_decimal(s : String) -> Int64 raise FutureError {
  if s.length() == 0 || s.length() > 19 {
    raise FutureError::FutureMalformed("budget must be a decimal integer")
  }
  if s.length() > 1 && s[0].to_int() == 0x30 {
    raise FutureError::FutureMalformed("budget must not have leading zeros")
  }
  let mut value = 0L
  for i in 0..<s.length() {
    let c = s[i].to_int()
    if c < 0x30 || c > 0x39 {
      raise FutureError::FutureMalformed("budget must be a decimal integer")
    }
    let digit = (c - 0x30).to_int64()
    if value > (FUTURE_MAX_BUDGET - digit) / 10L {
      raise FutureError::FutureMalformed("budget exceeds 2^62-1")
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
) -> Map[String, Json] raise FutureError {
  match fields.get(key) {
    Some(Object(value)) => value
    _ =>
      raise FutureError::FutureMalformed(
        what + "." + key + " must be an object",
      )
  }
}

///|
fn require_string(
  fields : Map[String, Json],
  key : String,
  what : String,
) -> String raise FutureError {
  match fields.get(key) {
    Some(String(value)) =>
      if value.length() == 0 {
        raise FutureError::FutureMalformed(
          what + "." + key + " must not be empty",
        )
      } else if @utf8.encode(value).length() > FUTURE_MAX_FIELD_BYTES {
        raise FutureError::FutureResourceLimit(
          what +
          "." +
          key +
          " exceeds " +
          FUTURE_MAX_FIELD_BYTES.to_string() +
          " bytes",
        )
      } else {
        reject_control(value, what + "." + key)
        value
      }
    _ =>
      raise FutureError::FutureMalformed(
        what + "." + key + " must be a string",
      )
  }
}

///|
fn require_path(
  fields : Map[String, Json],
  key : String,
  what : String,
) -> String raise FutureError {
  require_path_value(require_string(fields, key, what), what + "." + key)
}

///|
fn require_path_value(value : String, what : String) -> String raise FutureError {
  if @utf8.encode(value).length() > FUTURE_MAX_FIELD_BYTES {
    raise FutureError::FutureResourceLimit(
      what + " exceeds " + FUTURE_MAX_FIELD_BYTES.to_string() + " bytes",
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
) -> String raise FutureError {
  let value = require_string(fields, key, what)
  if value.length() > 256 {
    raise FutureError::FutureResourceLimit(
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
) -> Unit raise FutureError {
  for key in required {
    if !fields.contains(key) {
      raise FutureError::FutureMalformed(
        what + " is missing field '" + key + "'",
      )
    }
  }
  for key in fields.keys() {
    if !required.contains(key) && !optional.contains(key) {
      raise FutureError::FutureMalformed(
        what + " has unknown field '" + key + "'",
      )
    }
  }
}

///|
fn reject_control(value : String, what : String) -> Unit raise FutureError {
  for i in 0..<value.length() {
    let c = value[i].to_int()
    if c < 0x20 || c == 0x7F {
      raise FutureError::FutureMalformed(
        what + " contains a control character",
      )
    }
  }
}

///|
/// 解析执行器输出。执行器由 CLI 内置脚本产生，字段闭合并逐项校验。
pub fn parse_future_execution(text : String) -> FutureExecution raise FutureError {
  let raw = @utf8.encode(text)
  if raw.length() > FUTURE_MAX_EXEC_OUTPUT_BYTES {
    raise FutureError::FutureResourceLimit(
      "executor output exceeds " +
      FUTURE_MAX_EXEC_OUTPUT_BYTES.to_string() +
      " bytes",
    )
  }
  let value = try @json.parse(text, reject_duplicate_keys=true) catch {
    _ =>
      raise FutureError::FutureMalformed("executor output is not valid JSON")
  } noraise {
    v => v
  }
  let top = match value {
    Object(fields) => fields
    _ =>
      raise FutureError::FutureMalformed(
        "executor output must be a JSON object",
      )
  }
  require_keys(
    top,
    [
      "engine", "engine_version", "ok", "stage", "error", "budget", "class", "frames",
      "waits", "events",
    ],
    [],
    "execution",
  )
  let _engine = require_string(top, "engine", "execution")
  let engine_version = require_string(top, "engine_version", "execution")
  let ok = require_bool(top, "ok", "execution")
  let stage = optional_string(top, "stage", "execution")
  let error = optional_string(top, "error", "execution")
  let budget = require_budget(top, "budget", "execution")
  let class = require_string(top, "class", "execution")
  if !valid_overall_class(class) {
    raise FutureError::FutureUnsupported(
      "unsupported execution class '" + class + "'",
    )
  }
  if ok && class == "incomplete" {
    raise FutureError::FutureMalformed(
      "execution class 'incomplete' is not allowed when execution.ok is true",
    )
  }
  if !ok && class != "incomplete" {
    raise FutureError::FutureMalformed(
      "execution class must be 'incomplete' when execution.ok is false",
    )
  }
  let frames : Array[FutureReading] = []
  match top.get("frames") {
    Some(Array(items)) => {
      if items.length() > FUTURE_MAX_FRAMES {
        raise FutureError::FutureResourceLimit(
          "execution.frames exceeds " +
          FUTURE_MAX_FRAMES.to_string() +
          " entries",
        )
      }
      let mut i = 0
      for item in items {
        match item {
          Object(fields) => {
            let reading = parse_reading(
              fields,
              "execution.frames[" + i.to_string() + "]",
              i,
            )
            frames.push(reading)
          }
          _ =>
            raise FutureError::FutureMalformed(
              "execution.frames entries must be objects",
            )
        }
        i = i + 1
      }
    }
    _ =>
      raise FutureError::FutureMalformed("execution.frames must be an array")
  }
  if ok && frames.length() == 0 {
    raise FutureError::FutureMalformed(
      "execution.frames must not be empty when execution.ok is true",
    )
  }
  let waits : Array[FutureWait] = []
  match top.get("waits") {
    Some(Array(items)) => {
      if items.length() > FUTURE_MAX_FRAMES {
        raise FutureError::FutureResourceLimit(
          "execution.waits exceeds " +
          FUTURE_MAX_FRAMES.to_string() +
          " entries",
        )
      }
      let mut i = 0
      for item in items {
        match item {
          Object(fields) => {
            waits.push(parse_wait(fields, "execution.waits[" + i.to_string() + "]"))
          }
          _ =>
            raise FutureError::FutureMalformed(
              "execution.waits entries must be objects",
            )
        }
        i = i + 1
      }
    }
    _ =>
      raise FutureError::FutureMalformed("execution.waits must be an array")
  }
  let events : Array[FutureEvent] = []
  match top.get("events") {
    Some(Array(items)) => {
      if items.length() > 2 {
        raise FutureError::FutureResourceLimit(
          "execution.events exceeds 2 entries",
        )
      }
      let mut i = 0
      for item in items {
        match item {
          Object(fields) => {
            events.push(parse_event(fields, "execution.events[" + i.to_string() + "]"))
          }
          _ =>
            raise FutureError::FutureMalformed(
              "execution.events entries must be objects",
            )
        }
        i = i + 1
      }
    }
    _ =>
      raise FutureError::FutureMalformed("execution.events must be an array")
  }
  { ok, stage, error, budget, class, frames, waits, events, engine_version, }
}

///|
fn parse_event(
  fields : Map[String, Json],
  what : String,
) -> FutureEvent raise FutureError {
  require_keys(fields, ["after_frame", "kind", "charged_fuel"], [], what)
  let after_frame = require_nonnegative_int(fields, "after_frame", what)
  if after_frame > 255 {
    raise FutureError::FutureMalformed(
      what + ".after_frame exceeds 255",
    )
  }
  let kind = require_string(fields, "kind", what)
  if kind != "cancel" && kind != "release" {
    raise FutureError::FutureUnsupported(
      what + ".kind '" + kind + "' is not a continuation lifecycle event",
    )
  }
  let charged_fuel = require_uint64(fields, "charged_fuel", what)
  { after_frame, kind, charged_fuel, }
}

///|
fn parse_reading(
  fields : Map[String, Json],
  what : String,
  position : Int,
) -> FutureReading raise FutureError {
  require_keys(
    fields,
    [
      "frame", "role", "poll", "entry_balance", "exit_balance", "status", "trapped",
      "class", "ready", "error",
    ],
    [],
    what,
  )
  let frame = require_nonnegative_int(fields, "frame", what)
  if frame.to_int() != position {
    raise FutureError::FutureMalformed(
      what + ".frame must equal its array position " + position.to_string(),
    )
  }
  let role = require_string(fields, "role", what)
  if role != "start" && role != "poll" && role != "resume" {
    raise FutureError::FutureUnsupported(
      what + ".role '" + role + "' is not a Future frame role",
    )
  }
  let poll_index = match fields.get("poll") {
    Some(Number(d, ..)) =>
      if d.to_int().to_double() != d {
        raise FutureError::FutureMalformed(
          what + ".poll must be an integer",
        )
      } else {
        let value = d.to_int().to_int()
        if role == "poll" {
          if value < 0 {
            raise FutureError::FutureMalformed(
              what + ".poll must be non-negative for a poll frame",
            )
          } else {
            value
          }
        } else if value != -1 {
          raise FutureError::FutureMalformed(
            what + ".poll must be -1 for a start or resume frame",
          )
        } else {
          -1
        }
      }
    _ =>
      raise FutureError::FutureMalformed(what + ".poll must be an integer")
  }
  let entry_balance = require_balance(fields, "entry_balance", what)
  let exit_balance = require_balance(fields, "exit_balance", what)
  let status = optional_status(fields, "status", what)
  let trapped = require_bool(fields, "trapped", what)
  let class = require_string(fields, "class", what)
  if !valid_frame_class(class) {
    raise FutureError::FutureUnsupported(
      what + ".class '" + class + "' is not a Future frame class",
    )
  }
  let ready = match fields.get("ready") {
    Some(Null) => None
    Some(Number(d, ..)) =>
      if role != "poll" {
        raise FutureError::FutureMalformed(
          what + ".ready must be null for a start or resume frame",
        )
      } else if d.to_int().to_double() != d {
        raise FutureError::FutureMalformed(
          what + ".ready must be an integer or null",
        )
      } else {
        let value = d.to_int().to_int()
        if value != 0 && value != 1 {
          raise FutureError::FutureUnsupported(
            what + ".ready must be 0 (pending), 1 (ready) or null",
          )
        } else {
          Some(value)
        }
      }
    _ =>
      raise FutureError::FutureMalformed(
        what + ".ready must be an integer or null",
      )
  }
  let error = optional_string(fields, "error", what)
  {
    role,
    poll_index,
    entry_balance,
    exit_balance,
    status,
    trapped,
    class,
    ready,
    error,
  }
}

///|
fn parse_wait(
  fields : Map[String, Json],
  what : String,
) -> FutureWait raise FutureError {
  require_keys(fields, ["after_frame", "kind", "charged_fuel"], [], what)
  let after_frame = require_nonnegative_int(fields, "after_frame", what)
  let kind = require_string(fields, "kind", what)
  if kind != "host-wait" {
    raise FutureError::FutureUnsupported(
      what + ".kind '" + kind + "' is not a wait kind",
    )
  }
  let charged_fuel = require_uint64(fields, "charged_fuel", what)
  { after_frame, kind, charged_fuel, }
}

///|
fn require_bool(
  fields : Map[String, Json],
  key : String,
  what : String,
) -> Bool raise FutureError {
  match fields.get(key) {
    Some(True) => true
    Some(False) => false
    _ =>
      raise FutureError::FutureMalformed(
        what + "." + key + " must be a boolean",
      )
  }
}

///|
fn optional_string(
  fields : Map[String, Json],
  key : String,
  what : String,
) -> String? raise FutureError {
  match fields.get(key) {
    Some(Null) => None
    Some(String(value)) => Some(value)
    _ =>
      raise FutureError::FutureMalformed(
        what + "." + key + " must be a string or null",
      )
  }
}

///|
fn require_nonnegative_int(
  fields : Map[String, Json],
  key : String,
  what : String,
) -> Int32 raise FutureError {
  match fields.get(key) {
    Some(Number(d, ..)) =>
      if d < 0.0 || d > 2147483647.0 || d.to_int().to_double() != d {
        raise FutureError::FutureMalformed(
          what + "." + key + " must be a non-negative integer",
        )
      } else {
        d.to_int().to_int()
      }
    _ =>
      raise FutureError::FutureMalformed(what + "." + key + " must be an integer")
  }
}

///|
fn require_uint64(
  fields : Map[String, Json],
  key : String,
  what : String,
) -> Int64 raise FutureError {
  match fields.get(key) {
    Some(Number(d, ..)) =>
      if d < 0.0 ||
        d > FUTURE_MAX_JSON_INTEGER ||
        d.to_int64().to_double() != d {
        raise FutureError::FutureMalformed(
          what + "." + key + " must be a non-negative exact integer",
        )
      } else {
        d.to_int64()
      }
    Some(String(value)) => parse_budget_decimal(value)
    _ =>
      raise FutureError::FutureMalformed(
        what + "." + key + " must be a non-negative integer",
      )
  }
}

///|
fn optional_status(
  fields : Map[String, Json],
  key : String,
  what : String,
) -> Int32? raise FutureError {
  match fields.get(key) {
    Some(Null) => None
    Some(Number(d, ..)) =>
      if d < 0.0 || d > 2147483647.0 || d.to_int().to_double() != d {
        raise FutureError::FutureMalformed(
          what + "." + key + " must be a non-negative integer or null",
        )
      } else {
        Some(d.to_int().to_int())
      }
    _ =>
      raise FutureError::FutureMalformed(
        what + "." + key + " must be an integer or null",
      )
  }
}

///|
fn require_balance(
  fields : Map[String, Json],
  key : String,
  what : String,
) -> Int64 raise FutureError {
  match fields.get(key) {
    Some(String(value)) => parse_signed_decimal(value, what + "." + key)
    _ =>
      raise FutureError::FutureMalformed(
        what + "." + key + " must be a decimal string",
      )
  }
}

///|
fn parse_signed_decimal(
  s : String,
  what : String,
) -> Int64 raise FutureError {
  let mut i = 0
  let mut negative = false
  if s.length() > 0 && s[0].to_int() == 0x2D {
    negative = true
    i = 1
  }
  if i >= s.length() || s.length() - i > 19 {
    raise FutureError::FutureMalformed(what + " must be a decimal integer")
  }
  let mut value = 0L
  while i < s.length() {
    let c = s[i].to_int()
    if c < 0x30 || c > 0x39 {
      raise FutureError::FutureMalformed(what + " must be a decimal integer")
    }
    let digit = (c - 0x30).to_int64()
    if value > (FUTURE_MAX_BUDGET - digit) / 10L {
      raise FutureError::FutureMalformed(what + " is out of range")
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
  class == "cancelled" ||
  class == "start_fuel_exhausted" ||
  class == "start_guest_trap" ||
  class == "start_unclassified_trap" ||
  class == "poll_fuel_exhausted" ||
  class == "poll_guest_trap" ||
  class == "poll_unclassified_trap" ||
  class == "resume_fuel_exhausted" ||
  class == "resume_guest_trap" ||
  class == "resume_unclassified_trap" ||
  class == "incomplete"
}

///|
fn valid_frame_class(class : String) -> Bool {
  class == "completed" ||
  class == "fuel_exhausted" ||
  class == "guest_trap" ||
  class == "unclassified_trap"
}

///|
/// 结算一次执行读数：构造帧、复核预算链与续体顺序，并给出总消耗声明。
pub fn settle_future(
  job : FutureJob,
  artifact : FutureArtifact,
  execution : FutureExecution,
) -> FutureReport {
  let context_id = make_context_id(job, artifact)
  let continuation_id = make_continuation_id(context_id, artifact)
  if !execution.ok || execution.frames.length() == 0 {
    let checks = incomplete_checks(execution)
    return {
      result: "incomplete",
      class: "incomplete",
      context_id,
      continuation_id,
      job_sha256: job.job_sha256,
      budget: job.budget,
      consumed: None,
      remaining: None,
      overrun: None,
      wait_fuel: None,
      cancelled: None,
      released: None,
      ledger: "incomplete",
      claim: "none",
      artifact,
      frames: [],
      waits: [],
      events: [],
      checks,
    }
  }
  let frames = build_frames(artifact, execution.frames)
  let waits = execution.waits
  let events = execution.events
  let chain = budget_chain_check(job, execution, frames)
  let closure = frame_closure_check(execution, frames)
  let continuation = continuation_check(artifact, execution, frames)
  let conservation = conservation_check(job, frames)
  let wait_accounting = wait_check(frames, waits, events)
  let cancel_accounting = cancel_check(job, execution, frames, events)
  let release_accounting = release_check(job, frames, events)
  let ledger_complete = chain.status == "pass" && closure.status == "pass"
  let checks : Array[FutureCheck] = [
    chain,
    closure,
    continuation,
    conservation,
    wait_accounting,
    cancel_accounting,
    release_accounting,
  ]
  let allowed = all_checks_pass(checks)
  let final_settled = frames[frames.length() - 1].settled_balance
  let consumption = job.budget - final_settled
  let overrun = total_overrun(frames)
  let wait_fuel = total_wait_fuel(waits)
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
    continuation_id,
    job_sha256: job.job_sha256,
    budget: job.budget,
    consumed: if ledger_complete { Some(consumption) } else { None },
    remaining: if ledger_complete { Some(final_settled) } else { None },
    overrun: if ledger_complete { Some(overrun) } else { None },
    wait_fuel: if ledger_complete { Some(wait_fuel) } else { None },
    cancelled: if ledger_complete {
      Some(execution.class == "cancelled")
    } else {
      None
    },
    released: if ledger_complete {
      Some(has_release_event(events))
    } else {
      None
    },
    ledger: if ledger_complete { "complete" } else { "incomplete" },
    claim: if allowed { "total-consumption" } else { "none" },
    artifact,
    frames,
    waits,
    events,
    checks,
  }
}

///|
fn build_frames(
  artifact : FutureArtifact,
  readings : Array[FutureReading],
) -> Array[FutureFrame] {
  let frames : Array[FutureFrame] = []
  let mut index : Int32 = 0
  for reading in readings {
    let settled = settled_of(reading.exit_balance)
    let used = reading.entry_balance - settled
    let (module_sha256, export_name, owner) = if reading.role == "poll" {
      (artifact.inner_module_sha256, artifact.poll_export, "future")
    } else if reading.role == "start" {
      (artifact.outer_module_sha256, artifact.start_export, "outer")
    } else {
      (artifact.outer_module_sha256, artifact.resume_export, "outer")
    }
    frames.push({
      index,
      role: reading.role,
      poll_index: reading.poll_index,
      module_sha256,
      export_name,
      owner,
      entry_balance: reading.entry_balance,
      exit_balance: reading.exit_balance,
      settled_balance: settled,
      fuel_used: used,
      overrun: overrun_of(reading.exit_balance),
      status: reading.status,
      trapped: reading.trapped,
      class: reading.class,
      ready: reading.ready,
      error: reading.error,
      self_fuel: used,
    })
    index = index + 1
  }
  frames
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
  if value < 0L {
    -value
  } else {
    0L
  }
}

///|
fn total_overrun(frames : Array[FutureFrame]) -> Int64 {
  let mut total = 0L
  for frame in frames {
    if frame.overrun > 9223372036854775807L - total {
      return 9223372036854775807L
    }
    total = total + frame.overrun
  }
  total
}

///|
fn total_wait_fuel(waits : Array[FutureWait]) -> Int64 {
  let mut total = 0L
  for wait in waits {
    if wait.charged_fuel > 9223372036854775807L - total {
      return 9223372036854775807L
    }
    total = total + wait.charged_fuel
  }
  total
}

///|
fn budget_chain_check(
  job : FutureJob,
  execution : FutureExecution,
  frames : Array[FutureFrame],
) -> FutureCheck {
  let mut ok = true
  let mut detail = "the start frame entered with the job budget; every continuation frame entered with the previous settled balance"
  if frames.length() == 0 {
    return {
      id: "CV-501",
      status: "fail",
      detail: "the execution has no frames, so the budget chain is unproven",
    }
  }
  if execution.budget != job.budget || frames[0].entry_balance != job.budget {
    ok = false
    detail = "the start entry balance does not equal the job budget"
  }
  if frames[0].role != "start" {
    ok = false
    detail = "the first frame is not a start frame"
  }
  let mut previous = frames[0].settled_balance
  if frames[0].exit_balance > frames[0].entry_balance {
    ok = false
    detail = "frame 0 exit_balance exceeds entry_balance (negative fuel usage)"
  }
  let mut i = 1
  while i < frames.length() {
    let frame = frames[i]
    if frame.entry_balance != previous {
      ok = false
      detail = "frame " +
        frame.index.to_string() +
        " entered with " +
        frame.entry_balance.to_string() +
        " but the previous settled balance was " +
        previous.to_string()
    } else if frame.exit_balance > frame.entry_balance {
      ok = false
      detail = "frame " +
        frame.index.to_string() +
        " exit_balance exceeds entry_balance (negative fuel usage)"
    }
    previous = frame.settled_balance
    i = i + 1
  }
  if ok {
    detail = "every continuation frame carried the previous settled balance; no poll or wait reset the budget"
  }
  { id: "CV-501", status: if ok { "pass" } else { "fail" }, detail, }
}

///|
fn status_is_unclassified(status : Int32?) -> Bool {
  match status {
    Some(value) => value != 0 && value != 1
    None => false
  }
}

///|
fn frame_closes(frame : FutureFrame) -> Bool {
  match frame.class {
    "completed" => !frame.trapped && frame.status == Some(0) && frame.exit_balance >= 0L
    "fuel_exhausted" => frame.trapped && frame.status == Some(1) && frame.exit_balance <= 0L
    "guest_trap" => frame.trapped && frame.status == Some(0)
    "unclassified_trap" => frame.trapped && status_is_unclassified(frame.status)
    _ => false
  }
}

///|
fn frame_closure_check(
  execution : FutureExecution,
  frames : Array[FutureFrame],
) -> FutureCheck {
  let mut ok = true
  let mut detail = "every executed frame has a terminal balance, status and class; only the final frame may be terminal"
  for frame in frames {
    if !frame_closes(frame) {
      return {
        id: "CV-502",
        status: "fail",
        detail: "frame " +
          frame.index.to_string() +
          " does not close consistently with class " +
          frame.class,
      }
    }
    if frame.role == "poll" {
      if frame.class == "completed" {
        match frame.ready {
          Some(0) | Some(1) => ()
          _ => {
            ok = false
            detail = "poll frame " +
              frame.index.to_string() +
              " completed without a ready value"
          }
        }
      } else if frame.ready is Some(_) {
        ok = false
        detail = "poll frame " +
          frame.index.to_string() +
          " terminated but still reports a ready value"
      }
    } else if frame.ready is Some(_) {
      ok = false
      detail = frame.role + " frame " + frame.index.to_string() + " must not report a ready value"
    }
  }
  let last = frames[frames.length() - 1]
  let mut i = 0
  while i < frames.length() - 1 {
    if frames[i].class != "completed" {
      ok = false
      detail = "frame " +
        frames[i].index.to_string() +
        " is terminal but a later frame executed"
    }
    i = i + 1
  }
  match expected_terminal(execution.class) {
    None => {
      if last.role != "resume" || last.class != "completed" {
        ok = false
        detail = "a completed future must end with a completed resume frame"
      }
    }
    Some((role, frame_class)) => {
      if last.role != role || last.class != frame_class {
        ok = false
        detail = "the execution class " +
          execution.class +
          " does not match the final frame " +
          last.role +
          "/" +
          last.class
      }
    }
  }
  if ok {
    detail = "every executed frame has a terminal balance, status and class; only the final frame may be terminal"
  }
  { id: "CV-502", status: if ok { "pass" } else { "fail" }, detail, }
}

///|
fn expected_terminal(class : String) -> (String, String)? {
  if class == "start_fuel_exhausted" {
    Some(("start", "fuel_exhausted"))
  } else if class == "start_guest_trap" {
    Some(("start", "guest_trap"))
  } else if class == "start_unclassified_trap" {
    Some(("start", "unclassified_trap"))
  } else if class == "poll_fuel_exhausted" {
    Some(("poll", "fuel_exhausted"))
  } else if class == "poll_guest_trap" {
    Some(("poll", "guest_trap"))
  } else if class == "poll_unclassified_trap" {
    Some(("poll", "unclassified_trap"))
  } else if class == "resume_fuel_exhausted" {
    Some(("resume", "fuel_exhausted"))
  } else if class == "resume_guest_trap" {
    Some(("resume", "guest_trap"))
  } else if class == "resume_unclassified_trap" {
    Some(("resume", "unclassified_trap"))
  } else if class == "cancelled" {
    Some(("poll", "completed"))
  } else {
    None
  }
}

///|
fn class_expects_resume(class : String) -> Bool {
  class == "completed" ||
  class == "resume_fuel_exhausted" ||
  class == "resume_guest_trap" ||
  class == "resume_unclassified_trap"
}

///|
fn continuation_check(
  artifact : FutureArtifact,
  execution : FutureExecution,
  frames : Array[FutureFrame],
) -> FutureCheck {
  let mut start_count = 0
  let mut resume_count = 0
  let mut poll_count = 0
  let mut ready_count = 0
  let mut ready_poll = -1
  let mut last_poll = -1
  let mut ok = true
  let mut detail = "one start, ordered polls, exactly one ready poll and one final resume"
  let mut i = 0
  for frame in frames {
    if frame.role == "start" {
      start_count = start_count + 1
      if i != 0 {
        ok = false
        detail = "a start frame appears after the first frame"
      }
    } else if frame.role == "poll" {
      if start_count != 1 {
        ok = false
        detail = "a poll frame appears before the start frame"
      }
      if frame.poll_index != poll_count {
        ok = false
        detail = "poll frame " +
          frame.index.to_string() +
          " is out of order: expected poll index " +
          poll_count.to_string() +
          ", got " +
          frame.poll_index.to_string()
      }
      last_poll = frame.index
      poll_count = poll_count + 1
      if frame.ready == Some(1) {
        ready_count = ready_count + 1
        ready_poll = frame.index
      }
    } else if frame.role == "resume" {
      resume_count = resume_count + 1
      if i != frames.length() - 1 {
        ok = false
        detail = "a resume frame appears before the final frame"
      }
    } else {
      ok = false
      detail = "unknown frame role '" + frame.role + "'"
    }
    if frame.role == "poll" {
      if frame.owner != "future" || frame.module_sha256 != artifact.inner_module_sha256 {
        ok = false
        detail = "poll frame " +
          frame.index.to_string() +
          " is not owned by the declared future module"
      }
      if frame.export_name != artifact.poll_export {
        ok = false
        detail = "poll frame " +
          frame.index.to_string() +
          " does not use the declared poll export"
      }
    } else {
      if frame.owner != "outer" || frame.module_sha256 != artifact.outer_module_sha256 {
        ok = false
        detail = frame.role +
          " frame " +
          frame.index.to_string() +
          " is not owned by the declared outer module"
      }
      let expected_export = if frame.role == "start" {
        artifact.start_export
      } else {
        artifact.resume_export
      }
      if frame.export_name != expected_export {
        ok = false
        detail = frame.role +
          " frame " +
          frame.index.to_string() +
          " does not use its declared export"
      }
    }
    i = i + 1
  }
  if start_count != 1 {
    ok = false
    detail = "the execution must contain exactly one start frame"
  }
  if resume_count > 1 {
    ok = false
    detail = "the execution contains more than one resume frame; a continuation can be resumed once"
  }
  if class_expects_resume(execution.class) {
    if resume_count != 1 {
      ok = false
      detail = "a completed or resumed future must contain exactly one resume frame"
    }
    if ready_count != 1 {
      ok = false
      detail = "a completed or resumed future must contain exactly one ready poll"
    }
    if ready_count == 1 && ready_poll != last_poll {
      ok = false
      detail = "the ready poll is not the last poll executed"
    }
    if resume_count == 1 && ready_count == 1 {
      let resume_frame = frames[frames.length() - 1]
      if resume_frame.role != "resume" || resume_frame.ready is Some(_) {
        ok = false
        detail = "the resume frame is not the final frame or reports a ready value"
      }
    }
  } else {
    if resume_count != 0 {
      ok = false
      detail = "a terminal start or poll frame must not be followed by a resume frame"
    }
    if ready_count != 0 {
      ok = false
      detail = "a terminal execution must not report a ready poll"
    }
    if execution.class == "start_fuel_exhausted" ||
      execution.class == "start_guest_trap" ||
      execution.class == "start_unclassified_trap" {
      if poll_count != 0 {
        ok = false
        detail = "a terminal start frame must not be followed by a poll frame"
      }
    }
  }
  if ok {
    detail = "one start, ordered polls, exactly one ready poll and one final resume; every frame is owned by its declared module"
  }
  { id: "CV-503", status: if ok { "pass" } else { "fail" }, detail, }
}

///|
fn conservation_check(
  job : FutureJob,
  frames : Array[FutureFrame],
) -> FutureCheck {
  let mut self_sum = 0L
  let mut used_sum = 0L
  let mut outer_used = 0L
  let mut future_used = 0L
  for frame in frames {
    if frame.fuel_used < 0L {
      return {
        id: "CV-504",
        status: "fail",
        detail: "frame " + frame.index.to_string() + " has negative fuel usage",
      }
    }
    if frame.self_fuel > 9223372036854775807L - self_sum ||
      frame.fuel_used > 9223372036854775807L - used_sum {
      return {
        id: "CV-504",
        status: "fail",
        detail: "fuel accounting overflow in conservation check",
      }
    }
    self_sum = self_sum + frame.self_fuel
    used_sum = used_sum + frame.fuel_used
    if frame.role == "poll" {
      future_used = future_used + frame.fuel_used
    } else {
      outer_used = outer_used + frame.fuel_used
    }
  }
  let final_settled = frames[frames.length() - 1].settled_balance
  let consumption = job.budget - final_settled
  if self_sum != used_sum {
    return {
      id: "CV-504",
      status: "fail",
      detail: "attributed usage " +
        self_sum.to_string() +
        " does not equal measured usage " +
        used_sum.to_string(),
    }
  }
  if outer_used + future_used != consumption {
    return {
      id: "CV-504",
      status: "fail",
      detail: "outer " +
        outer_used.to_string() +
        " + future " +
        future_used.to_string() +
        " does not equal the context consumption " +
        consumption.to_string(),
    }
  }
  {
    id: "CV-504",
    status: "pass",
    detail: "outer start+resume " +
      outer_used.to_string() +
      " + future polls " +
      future_used.to_string() +
      " = context consumption " +
      consumption.to_string() +
      "; no frame is counted twice",
  }
}

///|
fn wait_check(
  frames : Array[FutureFrame],
  waits : Array[FutureWait],
  events : Array[FutureEvent],
) -> FutureCheck {
  let cancelled : Array[Int32] = []
  for event in events {
    if event.kind == "cancel" {
      cancelled.push(event.after_frame)
    }
  }
  let expected : Array[Int32] = []
  for frame in frames {
    if frame.role == "poll" &&
      frame.ready == Some(0) &&
      !cancelled.contains(frame.index) {
      expected.push(frame.index)
    }
  }
  if waits.length() != expected.length() {
    return {
      id: "CV-505",
      status: "fail",
      detail: "the execution reports " +
        waits.length().to_string() +
        " host waits for " +
        expected.length().to_string() +
        " pending polls",
    }
  }
  let mut i = 0
  for wait in waits {
    if wait.after_frame != expected[i] {
      return {
        id: "CV-505",
        status: "fail",
        detail: "host wait " +
          i.to_string() +
          " is not attached to the next pending poll",
      }
    }
    if wait.kind != "host-wait" {
      return {
        id: "CV-505",
        status: "fail",
        detail: "host wait " + i.to_string() + " has kind '" + wait.kind + "'",
      }
    }
    if wait.charged_fuel != 0L {
      return {
        id: "CV-505",
        status: "fail",
        detail: "host wait " +
          i.to_string() +
          " charged " +
          wait.charged_fuel.to_string() +
          " fuel; waiting must not consume budget",
      }
    }
    i = i + 1
  }
  if expected.length() == 0 {
    {
      id: "CV-505",
      status: "pass",
      detail: "no pending poll; no host wait was charged",
    }
  } else {
    {
      id: "CV-505",
      status: "pass",
      detail: expected.length().to_string() +
        " pending polls produced " +
        waits.length().to_string() +
        " host waits, each charged 0 fuel",
    }
  }
}

///|
fn has_release_event(events : Array[FutureEvent]) -> Bool {
  let mut count = 0
  for event in events {
    if event.kind == "release" {
      count = count + 1
    }
  }
  count == 1
}

///|
fn cancel_check(
  job : FutureJob,
  execution : FutureExecution,
  frames : Array[FutureFrame],
  events : Array[FutureEvent],
) -> FutureCheck {
  let cancel_events : Array[FutureEvent] = []
  for event in events {
    if event.kind == "cancel" {
      cancel_events.push(event)
    }
  }
  if cancel_events.length() > 1 {
    return {
      id: "CV-506",
      status: "fail",
      detail: "the execution reports " +
        cancel_events.length().to_string() +
        " cancellation events; a continuation can be cancelled at most once",
    }
  }
  let pending : Array[FutureFrame] = []
  for frame in frames {
    if frame.role == "poll" && frame.ready == Some(0) {
      pending.push(frame)
    }
  }
  match job.cancel_after_pending {
    None => {
      if execution.class == "cancelled" || cancel_events.length() != 0 {
        {
          id: "CV-506",
          status: "fail",
          detail: "the execution reports cancellation but the job did not request it",
        }
      } else {
        {
          id: "CV-506",
          status: "pass",
          detail: "no cancellation was requested and none was recorded",
        }
      }
    }
    Some(k) => {
      let position = k.to_int()
      if position < 1 || position > pending.length() {
        if execution.class == "cancelled" || cancel_events.length() != 0 {
          {
            id: "CV-506",
            status: "fail",
            detail: "the execution reports cancellation before the requested " +
              k.to_string() +
              "th pending poll",
          }
        } else {
          {
            id: "CV-506",
            status: "pass",
            detail: "the future terminated before the requested " +
              k.to_string() +
              "th pending poll; no cancellation was recorded",
          }
        }
      } else {
        let trigger = pending[position - 1]
        if execution.class != "cancelled" {
          {
            id: "CV-506",
            status: "fail",
            detail: "the requested " +
              k.to_string() +
              "th pending poll did not terminate the future with cancellation",
          }
        } else if cancel_events.length() != 1 {
          {
            id: "CV-506",
            status: "fail",
            detail: "a cancelled future must report exactly one cancellation event",
          }
        } else if cancel_events[0].after_frame != trigger.index {
          {
            id: "CV-506",
            status: "fail",
            detail: "the cancellation event is not attached to the requested " +
              k.to_string() +
              "th pending poll",
          }
        } else if trigger.index != frames[frames.length() - 1].index {
          {
            id: "CV-506",
            status: "fail",
            detail: "a frame was executed or resumed after cancellation",
          }
        } else if cancel_events[0].charged_fuel != 0L {
          {
            id: "CV-506",
            status: "fail",
            detail: "cancellation charged " +
              cancel_events[0].charged_fuel.to_string() +
              " fuel; cancellation must not consume budget",
          }
        } else {
          {
            id: "CV-506",
            status: "pass",
            detail: "the requested " +
              k.to_string() +
              "th pending poll terminated the future; cancellation is attached to the final frame and charged 0 fuel",
          }
        }
      }
    }
  }
}

///|
fn release_check(
  job : FutureJob,
  frames : Array[FutureFrame],
  events : Array[FutureEvent],
) -> FutureCheck {
  let releases : Array[FutureEvent] = []
  for event in events {
    if event.kind == "release" {
      releases.push(event)
    }
  }
  let last = frames[frames.length() - 1]
  if job.release {
    if releases.length() != 1 {
      return {
        id: "CV-507",
        status: "fail",
        detail: "the job requested one release but the execution reports " +
          releases.length().to_string(),
      }
    }
    if releases[0].after_frame != last.index {
      return {
        id: "CV-507",
        status: "fail",
        detail: "the release event is not attached to the final frame",
      }
    }
    if releases[0].charged_fuel != 0L {
      return {
        id: "CV-507",
        status: "fail",
        detail: "release charged " +
          releases[0].charged_fuel.to_string() +
          " fuel; release must not consume budget",
      }
    }
    {
      id: "CV-507",
      status: "pass",
      detail: "one release follows the final frame and is charged 0 fuel",
    }
  } else {
    if releases.length() != 0 {
      {
        id: "CV-507",
        status: "fail",
        detail: "the execution reports a release but the job did not request it",
      }
    } else {
      {
        id: "CV-507",
        status: "pass",
        detail: "no release was requested and none was recorded",
      }
    }
  }
}

///|
fn incomplete_checks(execution : FutureExecution) -> Array[FutureCheck] {
  let reason = match (execution.stage, execution.error) {
    (Some(stage), Some(error)) => stage + ": " + error
    (Some(stage), None) => stage
    (None, Some(error)) => error
    (None, None) => "the executor did not return a terminal frame"
  }
  let checks : Array[FutureCheck] = []
  for id in ["CV-501", "CV-502", "CV-503", "CV-504"] {
    checks.push({
      id,
      status: "fail",
      detail: "not evaluated: the execution is incomplete (" + reason + ")",
    })
  }
  for id in ["CV-505", "CV-506", "CV-507"] {
    checks.push({
      id,
      status: "fail",
      detail: "the ledger is incomplete: " + reason,
    })
  }
  checks
}

///|
fn result_of_class(class : String) -> String {
  match class {
    "completed" => "completed"
    "cancelled" => "cancelled"
    "start_fuel_exhausted" | "poll_fuel_exhausted" | "resume_fuel_exhausted" =>
      "exhausted"
    "start_guest_trap" | "poll_guest_trap" | "resume_guest_trap" => "trapped"
    "start_unclassified_trap"
    | "poll_unclassified_trap"
    | "resume_unclassified_trap" => "trapped"
    _ => "incomplete"
  }
}

///|
fn all_checks_pass(checks : Array[FutureCheck]) -> Bool {
  for check in checks {
    if check.status != "pass" {
      return false
    }
  }
  true
}

///|
fn make_context_id(job : FutureJob, artifact : FutureArtifact) -> String {
  @cert.sha256_hex(
    @utf8.encode(
      FUTURE_JOB_SCHEMA_VERSION +
      "\n" +
      job.job_sha256 +
      "\n" +
      artifact.outer_module_sha256 +
      "\n" +
      job.budget.to_string() +
      "\n" +
      artifact.start_export +
      "\n" +
      artifact.resume_export +
      "\n" +
      artifact.inner_module_sha256 +
      "\n" +
      artifact.poll_export +
      "\n" +
      job.max_polls.to_string(),
    ),
  )
}

///|
fn make_continuation_id(context_id : String, artifact : FutureArtifact) -> String {
  @cert.sha256_hex(
    @utf8.encode(
      FUTURE_CONTINUATION_SCHEMA_VERSION +
      "\n" +
      context_id +
      "\n" +
      artifact.inner_module_sha256 +
      "\n" +
      artifact.poll_export +
      "\n" +
      artifact.start_export +
      "." +
      artifact.resume_export,
    ),
  )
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
fn bool_or_null(value : Bool?) -> String {
  match value {
    Some(value) => if value { "true" } else { "false" }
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
  let b = StringBuilder()
  let hex = "0123456789abcdef"
  b.write_char('"')
  for i in 0..<s.length() {
    let c = s[i]
    let code = c.to_int()
    match code {
      0x22 => b.write_string("\\\"")
      0x5C => b.write_string("\\\\")
      0x08 => b.write_string("\\b")
      0x0C => b.write_string("\\f")
      0x0A => b.write_string("\\n")
      0x0D => b.write_string("\\r")
      0x09 => b.write_string("\\t")
      _ =>
        if code < 0x20 {
          b.write_string("\\u00")
          b.write_char(hex[code >> 4].to_int().unsafe_to_char())
          b.write_char(hex[code & 0x0F].to_int().unsafe_to_char())
        } else {
          b.write_char(code.unsafe_to_char())
        }
    }
  }
  b.write_char('"')
  b.to_string()
}

///|
/// 规范 JSON 编码。
pub fn FutureReport::to_json(self : FutureReport) -> String {
  let b = StringBuilder()
  b.write_string("{\n")
  b.write_string(
    "  \"schema_version\": " + json_q(FUTURE_REPORT_SCHEMA_VERSION) + ",\n",
  )
  b.write_string("  \"proposition\": \"future-continuation-budget\",\n")
  b.write_string("  \"result\": " + json_q(self.result) + ",\n")
  b.write_string("  \"class\": " + json_q(self.class) + ",\n")
  b.write_string("  \"context_id\": " + json_q(self.context_id) + ",\n")
  b.write_string("  \"continuation_id\": " + json_q(self.continuation_id) + ",\n")
  b.write_string("  \"job_sha256\": " + json_q(self.job_sha256) + ",\n")
  b.write_string("  \"budget\": " + self.budget.to_string() + ",\n")
  b.write_string("  \"consumed\": " + i64_or_null(self.consumed) + ",\n")
  b.write_string("  \"remaining\": " + i64_or_null(self.remaining) + ",\n")
  b.write_string("  \"overrun\": " + i64_or_null(self.overrun) + ",\n")
  b.write_string("  \"wait_fuel\": " + i64_or_null(self.wait_fuel) + ",\n")
  b.write_string("  \"cancelled\": " + bool_or_null(self.cancelled) + ",\n")
  b.write_string("  \"released\": " + bool_or_null(self.released) + ",\n")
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
    "    \"start_export\": " + json_q(self.artifact.start_export) + ",\n",
  )
  b.write_string(
    "    \"resume_export\": " + json_q(self.artifact.resume_export) + ",\n",
  )
  b.write_string(
    "    \"inner_module_sha256\": " +
    json_q(self.artifact.inner_module_sha256) +
    ",\n",
  )
  b.write_string(
    "    \"inner_original_sha256\": " +
    string_or_null(self.artifact.inner_original_sha256) +
    ",\n",
  )
  b.write_string(
    "    \"inner_verification\": " +
    json_q(self.artifact.inner_verification) +
    ",\n",
  )
  b.write_string(
    "    \"poll_export\": " + json_q(self.artifact.poll_export) + ",\n",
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
  b.write_string("  \"waits\": [")
  i = 0
  for wait in self.waits {
    if i > 0 {
      b.write_string(",")
    }
    b.write_string("\n    { \"after_frame\": " + wait.after_frame.to_string())
    b.write_string(", \"kind\": " + json_q(wait.kind))
    b.write_string(", \"charged_fuel\": " + wait.charged_fuel.to_string() + " }")
    i = i + 1
  }
  if i > 0 {
    b.write_string("\n  ")
  }
  b.write_string("],\n")
  b.write_string("  \"events\": [")
  i = 0
  for event in self.events {
    if i > 0 {
      b.write_string(",")
    }
    b.write_string("\n    { \"after_frame\": " + event.after_frame.to_string())
    b.write_string(", \"kind\": " + json_q(event.kind))
    b.write_string(", \"charged_fuel\": " + event.charged_fuel.to_string() + " }")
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
fn write_frame(b : StringBuilder, frame : FutureFrame) -> Unit {
  b.write_string("\n    { \"frame\": " + frame.index.to_string())
  b.write_string(", \"role\": " + json_q(frame.role))
  b.write_string(", \"poll\": " + frame.poll_index.to_string())
  b.write_string(", \"module_sha256\": " + json_q(frame.module_sha256))
  b.write_string(", \"export\": " + json_q(frame.export_name))
  b.write_string(", \"owner\": " + json_q(frame.owner))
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
  b.write_string(", \"ready\": " + int_or_null(frame.ready))
  b.write_string(", \"error\": " + string_or_null(frame.error))
  b.write_string(", \"self_fuel\": " + frame.self_fuel.to_string() + " }")
}

///|
/// 错误报告（畸形、未知格式、资源上限或拒绝执行）。
pub fn future_error_json(
  result : String,
  code : String,
  message : String,
) -> String {
  "{\n" +
  "  \"schema_version\": " +
  json_q(FUTURE_ERROR_SCHEMA_VERSION) +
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
