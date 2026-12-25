///|
/// C5：Stream 续体预算传播（远期规划 §3.3 C5、DOC-16 异步扩展）。
///
/// 一次 `stream-context-v1` 作业从一个初始预算开始：外层 `start` 调用和
/// 若干内层 `poll` 轮询共享同一余额。轮询返回 0（待定）、1（交付一项）
/// 或 2（关闭）。待定轮询之间的宿主等待只记录事件，不计燃料；每次轮询
/// 按 `cost-v1` 计费。报告按帧记录入口、出口、状态、类别、轮询结果和
/// 归属，并用 SV-601–SV-605 复核预算链、帧关闭、流顺序与唯一关闭、
/// 总量守恒和等待计费。作业可选声明宿主在观察到第 K 个待定轮询后取消
/// 续体，并在终止后释放一次；此类执行进入 `cancelled` 终态，由
/// SV-606–SV-607 复核取消因果、终止位置与释放的唯一归属。
///
/// 本包只处理作业、执行读数和结算；模块读取、验证、V8 执行和文件输出
/// 留在 `cmd`。它是单流原型，不覆盖多流、取消信号在 guest 内部产生、
/// 释放后的跨实例迁移。

///|
pub const STREAM_JOB_SCHEMA_VERSION : String = "stream-context-v1"

///|
pub const STREAM_REPORT_SCHEMA_VERSION : String = "stream-context-report-v1"

///|
pub const STREAM_ERROR_SCHEMA_VERSION : String = "stream-context-error-v1"

///|
pub const STREAM_CONTINUATION_SCHEMA_VERSION : String = "stream-continuation-v1"

///|
pub const STREAM_MAX_JOB_BYTES : Int32 = 65536

///|
pub const STREAM_MAX_EXEC_OUTPUT_BYTES : Int32 = 1048576

///|
pub const STREAM_MAX_FIELD_BYTES : Int32 = 4096

///|
pub const STREAM_MAX_FRAMES : Int32 = 256

///|
pub const STREAM_DEFAULT_MAX_POLLS : Int32 = 32

///|
pub const STREAM_MAX_POLLS_LIMIT : Int32 = 128

///|
pub const STREAM_MAX_BUDGET : Int64 = 4611686018427387903L

///|
pub const STREAM_MAX_JSON_INTEGER : Double = 9007199254740991.0

///|
/// 作业或执行读数解析错误。
pub(all) suberror StreamError {
  /// 作业或执行读数不是合法 JSON、字段缺失或语义非法
  StreamMalformed(String)
  /// schema、类别或角色不被支持
  StreamUnsupported(String)
  /// 超过输入、字段或帧数上限
  StreamResourceLimit(String)
}

///|
/// 作业中的外层模块及其启动导出。
pub(all) struct StreamOuter {
  /// 插桩模块路径；由宿主相对作业文件解析
  module_path : String
  /// 可选的原模块路径，用于 `original-bound` 验证
  original_path : String?
  /// 启动流的导出名
  start_export : String
}

///|
/// 作业中的内层 Stream 模块及其轮询导出。
pub(all) struct StreamInner {
  /// 插桩模块路径
  module_path : String
  /// 可选的原模块路径
  original_path : String?
  /// 轮询流的导出名
  poll_export : String
}

///|
/// `stream-context-v1`：一次 Stream 续体上下文的作业描述。
pub(all) struct StreamJob {
  /// 本次 invocation 的初始预算
  budget : Int64
  /// 外层模块与 start 导出
  outer : StreamOuter
  /// 内层模块与 poll 导出
  inner : StreamInner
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
pub(all) struct StreamArtifact {
  /// 外层插桩模块摘要
  outer_module_sha256 : String
  /// 外层原模块摘要；未提供原模块时为 `None`
  outer_original_sha256 : String?
  /// `structural` 或 `original-bound`
  outer_verification : String
  /// 外层 start 导出名
  start_export : String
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
pub(all) struct StreamFrame {
  /// 帧序号，从 0 开始
  index : Int32
  /// `start` / `poll`
  role : String
  /// 轮询序号；start 为 -1
  poll_index : Int32
  /// 本帧所属模块摘要
  module_sha256 : String
  /// 导出名
  export_name : String
  /// `outer` 或 `stream`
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
  /// 轮询结果：0 待定、1 交付一项、2 关闭；非轮询帧或提前终止为 `None`
  poll_result : Int32?
  /// 执行器错误文本
  error : String?
  /// 归属给本帧自身的燃料
  self_fuel : Int64
}

///|
/// 一次宿主等待。等待本身不计燃料。
pub(all) struct StreamWait {
  /// 等待发生在哪一帧之后
  after_frame : Int32
  /// 等待种类，当前只接受 `host-wait`
  kind : String
  /// 等待计入的燃料，必须为 0
  charged_fuel : Int64
}

///|
/// 一次宿主生命周期事件。取消与释放本身不计燃料。
pub(all) struct StreamEvent {
  /// 事件发生在哪一帧之后
  after_frame : Int32
  /// `cancel` 或 `release`
  kind : String
  /// 事件计入的燃料，必须为 0
  charged_fuel : Int64
}

///|
/// 一条 C5 Stream 检查项。
pub(all) struct StreamCheck {
  /// 稳定检查码
  id : String
  /// `pass` 或 `fail`
  status : String
  /// 说明
  detail : String
}

///|
/// `stream-context-report-v1`：一次 Stream 续体上下文的结算报告。
pub(all) struct StreamReport {
  /// `completed` / `exhausted` / `trapped` / `incomplete`
  result : String
  /// 执行类别
  class : String
  /// 绑定作业、模块、预算和导出的标识
  context_id : String
  /// 绑定本次流唯一归属的标识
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
  /// 已交付项数；账本不完整时为 `None`
  items : Int32?
  /// 流是否正常关闭；账本不完整时为 `None`
  closed : Bool?
  /// 是否由宿主取消终止；账本不完整时为 `None`
  cancelled : Bool?
  /// 是否在终止后释放；账本不完整时为 `None`
  released : Bool?
  /// `complete` 或 `incomplete`
  ledger : String
  /// `total-consumption` 或 `none`
  claim : String
  /// 模块身份
  artifact : StreamArtifact
  /// 帧读数
  frames : Array[StreamFrame]
  /// 宿主等待事件
  waits : Array[StreamWait]
  /// 宿主取消与释放事件
  events : Array[StreamEvent]
  /// 检查项
  checks : Array[StreamCheck]
}

///|
/// 执行器返回的一帧读数。
pub(all) struct StreamReading {
  /// `start` / `poll`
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
  /// 轮询结果；非轮询帧或提前终止时为 `None`
  poll_result : Int32?
  /// 执行器错误文本
  error : String?
}

///|
/// 执行器返回的一次 Stream 上下文执行。
pub(all) struct StreamExecution {
  /// 执行器是否完成上下文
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
  frames : Array[StreamReading]
  /// 宿主等待事件
  waits : Array[StreamWait]
  /// 宿主取消与释放事件
  events : Array[StreamEvent]
  /// 引擎版本
  engine_version : String
}

///|
/// 解析并严格校验作业文件。`job_sha256` 由原始文本字节计算。
pub fn parse_stream_job(text : String) -> StreamJob raise StreamError {
  let raw = @utf8.encode(text)
  if raw.length() > STREAM_MAX_JOB_BYTES {
    raise StreamError::StreamResourceLimit(
      "job exceeds " + STREAM_MAX_JOB_BYTES.to_string() + " bytes",
    )
  }
  let value = try @json.parse(text, reject_duplicate_keys=true) catch {
    _ => raise StreamError::StreamMalformed("job is not valid JSON")
  } noraise {
    v => v
  }
  let top = match value {
    Object(fields) => fields
    _ => raise StreamError::StreamMalformed("job must be a JSON object")
  }
  require_keys(
    top,
    ["schema_version", "budget", "outer", "inner"],
    ["max_polls", "cancel_after_pending", "release"],
    "job",
  )
  let schema_version = require_string(top, "schema_version", "job")
  if schema_version != STREAM_JOB_SCHEMA_VERSION {
    raise StreamError::StreamUnsupported(
      "unsupported job schema '" + schema_version + "'",
    )
  }
  let budget = require_budget(top, "budget", "job")
  let outer_fields = require_object(top, "outer", "job")
  require_keys(outer_fields, ["module", "start"], ["original"], "job.outer")
  let outer : StreamOuter = {
    module_path: require_path(outer_fields, "module", "job.outer"),
    original_path: optional_original(outer_fields, "job.outer"),
    start_export: require_name(outer_fields, "start", "job.outer"),
  }
  let inner_fields = require_object(top, "inner", "job")
  require_keys(inner_fields, ["module", "poll"], ["original"], "job.inner")
  let inner : StreamInner = {
    module_path: require_path(inner_fields, "module", "job.inner"),
    original_path: optional_original(inner_fields, "job.inner"),
    poll_export: require_name(inner_fields, "poll", "job.inner"),
  }
  let max_polls = match top.get("max_polls") {
    None => STREAM_DEFAULT_MAX_POLLS
    Some(Number(d, ..)) =>
      if d < 1.0 ||
        d > STREAM_MAX_POLLS_LIMIT.to_double() ||
        d.to_int().to_double() != d {
        raise StreamError::StreamMalformed(
          "job.max_polls must be an integer between 1 and " +
          STREAM_MAX_POLLS_LIMIT.to_string(),
        )
      } else {
        d.to_int().to_int()
      }
    _ =>
      raise StreamError::StreamMalformed(
        "job.max_polls must be an integer between 1 and " +
        STREAM_MAX_POLLS_LIMIT.to_string(),
      )
  }
  let cancel_after_pending = match top.get("cancel_after_pending") {
    None | Some(Null) => None
    Some(Number(d, ..)) =>
      if d < 1.0 ||
        d > max_polls.to_double() ||
        d.to_int().to_double() != d {
        raise StreamError::StreamMalformed(
          "job.cancel_after_pending must be an integer between 1 and max_polls",
        )
      } else {
        Some(d.to_int().to_int())
      }
    _ =>
      raise StreamError::StreamMalformed(
        "job.cancel_after_pending must be an integer between 1 and max_polls",
      )
  }
  let release = match top.get("release") {
    None => false
    Some(True) => true
    Some(False) => false
    _ => raise StreamError::StreamMalformed("job.release must be a boolean")
  }
  if cancel_after_pending is Some(_) && !release {
    raise StreamError::StreamMalformed(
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
) -> String? raise StreamError {
  match fields.get("original") {
    Some(String(value)) => Some(require_path_value(value, what + ".original"))
    Some(Null) => None
    Some(_) =>
      raise StreamError::StreamMalformed(what + ".original must be a string")
    None => None
  }
}

///|
fn require_budget(
  fields : Map[String, Json],
  key : String,
  what : String,
) -> Int64 raise StreamError {
  match fields.get(key) {
    Some(String(value)) => parse_budget_decimal(value)
    Some(Number(d, ..)) =>
      if d < 0.0 ||
        d > STREAM_MAX_JSON_INTEGER ||
        d.to_int64().to_double() != d {
        raise StreamError::StreamMalformed(
          what + "." + key + " must be a non-negative exact JSON integer or decimal string",
        )
      } else {
        d.to_int64()
      }
    _ =>
      raise StreamError::StreamMalformed(
        what + "." + key + " must be a non-negative integer or decimal string",
      )
  }
}

///|
fn parse_budget_decimal(s : String) -> Int64 raise StreamError {
  if s.length() == 0 || s.length() > 19 {
    raise StreamError::StreamMalformed("budget must be a decimal integer")
  }
  if s.length() > 1 && s[0].to_int() == 0x30 {
    raise StreamError::StreamMalformed("budget must not have leading zeros")
  }
  let mut value = 0L
  for i in 0..<s.length() {
    let c = s[i].to_int()
    if c < 0x30 || c > 0x39 {
      raise StreamError::StreamMalformed("budget must be a decimal integer")
    }
    let digit = (c - 0x30).to_int64()
    if value > (STREAM_MAX_BUDGET - digit) / 10L {
      raise StreamError::StreamMalformed("budget exceeds 2^62-1")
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
) -> Map[String, Json] raise StreamError {
  match fields.get(key) {
    Some(Object(value)) => value
    _ =>
      raise StreamError::StreamMalformed(
        what + "." + key + " must be an object",
      )
  }
}

///|
fn require_string(
  fields : Map[String, Json],
  key : String,
  what : String,
) -> String raise StreamError {
  match fields.get(key) {
    Some(String(value)) =>
      if value.length() == 0 {
        raise StreamError::StreamMalformed(
          what + "." + key + " must not be empty",
        )
      } else if @utf8.encode(value).length() > STREAM_MAX_FIELD_BYTES {
        raise StreamError::StreamResourceLimit(
          what +
          "." +
          key +
          " exceeds " +
          STREAM_MAX_FIELD_BYTES.to_string() +
          " bytes",
        )
      } else {
        reject_control(value, what + "." + key)
        value
      }
    _ =>
      raise StreamError::StreamMalformed(
        what + "." + key + " must be a string",
      )
  }
}

///|
fn require_path(
  fields : Map[String, Json],
  key : String,
  what : String,
) -> String raise StreamError {
  require_path_value(require_string(fields, key, what), what + "." + key)
}

///|
fn require_path_value(value : String, what : String) -> String raise StreamError {
  if @utf8.encode(value).length() > STREAM_MAX_FIELD_BYTES {
    raise StreamError::StreamResourceLimit(
      what + " exceeds " + STREAM_MAX_FIELD_BYTES.to_string() + " bytes",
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
) -> String raise StreamError {
  let value = require_string(fields, key, what)
  if value.length() > 256 {
    raise StreamError::StreamResourceLimit(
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
) -> Unit raise StreamError {
  for key in required {
    if !fields.contains(key) {
      raise StreamError::StreamMalformed(
        what + " is missing field '" + key + "'",
      )
    }
  }
  for key in fields.keys() {
    if !required.contains(key) && !optional.contains(key) {
      raise StreamError::StreamMalformed(
        what + " has unknown field '" + key + "'",
      )
    }
  }
}

///|
fn reject_control(value : String, what : String) -> Unit raise StreamError {
  for i in 0..<value.length() {
    let c = value[i].to_int()
    if c < 0x20 || c == 0x7F {
      raise StreamError::StreamMalformed(
        what + " contains a control character",
      )
    }
  }
}

///|
/// 解析执行器输出。执行器由 CLI 内置脚本产生，字段闭合并逐项校验。
pub fn parse_stream_execution(text : String) -> StreamExecution raise StreamError {
  let raw = @utf8.encode(text)
  if raw.length() > STREAM_MAX_EXEC_OUTPUT_BYTES {
    raise StreamError::StreamResourceLimit(
      "executor output exceeds " +
      STREAM_MAX_EXEC_OUTPUT_BYTES.to_string() +
      " bytes",
    )
  }
  let value = try @json.parse(text, reject_duplicate_keys=true) catch {
    _ =>
      raise StreamError::StreamMalformed("executor output is not valid JSON")
  } noraise {
    v => v
  }
  let top = match value {
    Object(fields) => fields
    _ =>
      raise StreamError::StreamMalformed(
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
    raise StreamError::StreamUnsupported(
      "unsupported execution class '" + class + "'",
    )
  }
  if ok && class == "incomplete" {
    raise StreamError::StreamMalformed(
      "execution class 'incomplete' is not allowed when execution.ok is true",
    )
  }
  if !ok && class != "incomplete" {
    raise StreamError::StreamMalformed(
      "execution class must be 'incomplete' when execution.ok is false",
    )
  }
  let frames : Array[StreamReading] = []
  match top.get("frames") {
    Some(Array(items)) => {
      if items.length() > STREAM_MAX_FRAMES {
        raise StreamError::StreamResourceLimit(
          "execution.frames exceeds " +
          STREAM_MAX_FRAMES.to_string() +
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
            raise StreamError::StreamMalformed(
              "execution.frames entries must be objects",
            )
        }
        i = i + 1
      }
    }
    _ =>
      raise StreamError::StreamMalformed("execution.frames must be an array")
  }
  if ok && frames.length() == 0 {
    raise StreamError::StreamMalformed(
      "execution.frames must not be empty when execution.ok is true",
    )
  }
  let waits : Array[StreamWait] = []
  match top.get("waits") {
    Some(Array(items)) => {
      if items.length() > STREAM_MAX_FRAMES {
        raise StreamError::StreamResourceLimit(
          "execution.waits exceeds " +
          STREAM_MAX_FRAMES.to_string() +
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
            raise StreamError::StreamMalformed(
              "execution.waits entries must be objects",
            )
        }
        i = i + 1
      }
    }
    _ =>
      raise StreamError::StreamMalformed("execution.waits must be an array")
  }
  let events : Array[StreamEvent] = []
  match top.get("events") {
    Some(Array(items)) => {
      if items.length() > 2 {
        raise StreamError::StreamResourceLimit(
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
            raise StreamError::StreamMalformed(
              "execution.events entries must be objects",
            )
        }
        i = i + 1
      }
    }
    _ =>
      raise StreamError::StreamMalformed("execution.events must be an array")
  }
  { ok, stage, error, budget, class, frames, waits, events, engine_version, }
}

///|
fn parse_event(
  fields : Map[String, Json],
  what : String,
) -> StreamEvent raise StreamError {
  require_keys(
    fields,
    ["after_frame", "kind", "charged_fuel"],
    [],
    what,
  )
  let after_frame = require_nonnegative_int(fields, "after_frame", what)
  if after_frame > 255 {
    raise StreamError::StreamMalformed(
      what + ".after_frame exceeds 255",
    )
  }
  let kind = require_string(fields, "kind", what)
  if kind != "cancel" && kind != "release" {
    raise StreamError::StreamUnsupported(
      what + ".kind '" + kind + "' is not a stream lifecycle event",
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
) -> StreamReading raise StreamError {
  require_keys(
    fields,
    [
      "frame", "role", "poll", "entry_balance", "exit_balance", "status", "trapped",
      "class", "poll_result", "error",
    ],
    [],
    what,
  )
  let frame = require_nonnegative_int(fields, "frame", what)
  if frame.to_int() != position {
    raise StreamError::StreamMalformed(
      what + ".frame must equal its array position " + position.to_string(),
    )
  }
  let role = require_string(fields, "role", what)
  if role != "start" && role != "poll" {
    raise StreamError::StreamUnsupported(
      what + ".role '" + role + "' is not a Stream frame role",
    )
  }
  let poll_index = match fields.get("poll") {
    Some(Number(d, ..)) =>
      if d.to_int().to_double() != d {
        raise StreamError::StreamMalformed(what + ".poll must be an integer")
      } else {
        let value = d.to_int().to_int()
        if role == "poll" {
          if value < 0 {
            raise StreamError::StreamMalformed(
              what + ".poll must be non-negative for a poll frame",
            )
          } else {
            value
          }
        } else if value != -1 {
          raise StreamError::StreamMalformed(
            what + ".poll must be -1 for a start frame",
          )
        } else {
          -1
        }
      }
    _ =>
      raise StreamError::StreamMalformed(what + ".poll must be an integer")
  }
  let entry_balance = require_balance(fields, "entry_balance", what)
  let exit_balance = require_balance(fields, "exit_balance", what)
  let status = optional_status(fields, "status", what)
  let trapped = require_bool(fields, "trapped", what)
  let class = require_string(fields, "class", what)
  if !valid_frame_class(class) {
    raise StreamError::StreamUnsupported(
      what + ".class '" + class + "' is not a Stream frame class",
    )
  }
  let poll_result = match fields.get("poll_result") {
    Some(Null) => None
    Some(Number(d, ..)) =>
      if role != "poll" {
        raise StreamError::StreamMalformed(
          what + ".poll_result must be null for a start frame",
        )
      } else if d.to_int().to_double() != d {
        raise StreamError::StreamMalformed(
          what + ".poll_result must be an integer or null",
        )
      } else {
        let value = d.to_int().to_int()
        if value != 0 && value != 1 && value != 2 {
          raise StreamError::StreamUnsupported(
            what + ".poll_result must be 0 (pending), 1 (item), 2 (closed) or null",
          )
        } else {
          Some(value)
        }
      }
    _ =>
      raise StreamError::StreamMalformed(
        what + ".poll_result must be an integer or null",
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
    poll_result,
    error,
  }
}

///|
fn parse_wait(
  fields : Map[String, Json],
  what : String,
) -> StreamWait raise StreamError {
  require_keys(fields, ["after_frame", "kind", "charged_fuel"], [], what)
  let after_frame = require_nonnegative_int(fields, "after_frame", what)
  let kind = require_string(fields, "kind", what)
  if kind != "host-wait" {
    raise StreamError::StreamUnsupported(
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
) -> Bool raise StreamError {
  match fields.get(key) {
    Some(True) => true
    Some(False) => false
    _ =>
      raise StreamError::StreamMalformed(
        what + "." + key + " must be a boolean",
      )
  }
}

///|
fn optional_string(
  fields : Map[String, Json],
  key : String,
  what : String,
) -> String? raise StreamError {
  match fields.get(key) {
    Some(Null) => None
    Some(String(value)) => Some(value)
    _ =>
      raise StreamError::StreamMalformed(
        what + "." + key + " must be a string or null",
      )
  }
}

///|
fn require_nonnegative_int(
  fields : Map[String, Json],
  key : String,
  what : String,
) -> Int32 raise StreamError {
  match fields.get(key) {
    Some(Number(d, ..)) =>
      if d < 0.0 || d > 2147483647.0 || d.to_int().to_double() != d {
        raise StreamError::StreamMalformed(
          what + "." + key + " must be a non-negative integer",
        )
      } else {
        d.to_int().to_int()
      }
    _ =>
      raise StreamError::StreamMalformed(what + "." + key + " must be an integer")
  }
}

///|
fn require_uint64(
  fields : Map[String, Json],
  key : String,
  what : String,
) -> Int64 raise StreamError {
  match fields.get(key) {
    Some(Number(d, ..)) =>
      if d < 0.0 ||
        d > STREAM_MAX_JSON_INTEGER ||
        d.to_int64().to_double() != d {
        raise StreamError::StreamMalformed(
          what + "." + key + " must be a non-negative exact integer",
        )
      } else {
        d.to_int64()
      }
    Some(String(value)) => parse_budget_decimal(value)
    _ =>
      raise StreamError::StreamMalformed(
        what + "." + key + " must be a non-negative integer",
      )
  }
}

///|
fn optional_status(
  fields : Map[String, Json],
  key : String,
  what : String,
) -> Int32? raise StreamError {
  match fields.get(key) {
    Some(Null) => None
    Some(Number(d, ..)) =>
      if d < 0.0 || d > 2147483647.0 || d.to_int().to_double() != d {
        raise StreamError::StreamMalformed(
          what + "." + key + " must be a non-negative integer or null",
        )
      } else {
        Some(d.to_int().to_int())
      }
    _ =>
      raise StreamError::StreamMalformed(
        what + "." + key + " must be an integer or null",
      )
  }
}

///|
fn require_balance(
  fields : Map[String, Json],
  key : String,
  what : String,
) -> Int64 raise StreamError {
  match fields.get(key) {
    Some(String(value)) => parse_signed_decimal(value, what + "." + key)
    _ =>
      raise StreamError::StreamMalformed(
        what + "." + key + " must be a decimal string",
      )
  }
}

///|
fn parse_signed_decimal(
  s : String,
  what : String,
) -> Int64 raise StreamError {
  let mut i = 0
  let mut negative = false
  if s.length() > 0 && s[0].to_int() == 0x2D {
    negative = true
    i = 1
  }
  if i >= s.length() || s.length() - i > 19 {
    raise StreamError::StreamMalformed(what + " must be a decimal integer")
  }
  let mut value = 0L
  while i < s.length() {
    let c = s[i].to_int()
    if c < 0x30 || c > 0x39 {
      raise StreamError::StreamMalformed(what + " must be a decimal integer")
    }
    let digit = (c - 0x30).to_int64()
    if value > (STREAM_MAX_BUDGET - digit) / 10L {
      raise StreamError::StreamMalformed(what + " is out of range")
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
/// 结算一次执行读数：构造帧、复核预算链与流顺序，并给出总消耗声明。
pub fn settle_stream(
  job : StreamJob,
  artifact : StreamArtifact,
  execution : StreamExecution,
) -> StreamReport {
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
      items: None,
      closed: None,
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
  let chain = budget_chain_check(job, artifact, execution, frames)
  let closure = frame_closure_check(execution, frames)
  let order = stream_order_check(job, artifact, execution, frames)
  let conservation = conservation_check(job, frames, waits)
  let wait_accounting = wait_check(frames, waits, events)
  let cancel_accounting = cancel_check(job, execution, frames, events)
  let release_accounting = release_check(job, frames, events)
  let ledger_complete = chain.status == "pass" && closure.status == "pass"
  let checks : Array[StreamCheck] = [
    chain,
    closure,
    order,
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
  let items = count_items(frames)
  let last_frame_index = frames[frames.length() - 1].index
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
    items: if ledger_complete { Some(items) } else { None },
    closed: if ledger_complete && order.status == "pass" {
      Some(execution.class == "completed")
    } else {
      None
    },
    cancelled: if ledger_complete && cancel_accounting.status == "pass" {
      Some(execution.class == "cancelled")
    } else {
      None
    },
    released: if ledger_complete && release_accounting.status == "pass" {
      Some(has_release_event(events, last_frame_index))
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
  artifact : StreamArtifact,
  readings : Array[StreamReading],
) -> Array[StreamFrame] {
  let frames : Array[StreamFrame] = []
  let mut index : Int32 = 0
  for reading in readings {
    let settled = settled_of(reading.exit_balance)
    let used = reading.entry_balance - settled
    let (module_sha256, export_name, owner) = if reading.role == "poll" {
      (artifact.inner_module_sha256, artifact.poll_export, "stream")
    } else {
      (artifact.outer_module_sha256, artifact.start_export, "outer")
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
      poll_result: reading.poll_result,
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
fn str_checked_add(a : Int64, b : Int64) -> Int64? {
  if b > 0L && a > 9223372036854775807L - b {
    return None
  }
  if b < 0L && a < -9223372036854775808L - b {
    return None
  }
  Some(a + b)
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
fn total_overrun(frames : Array[StreamFrame]) -> Int64 {
  let mut total = 0L
  for frame in frames {
    match str_checked_add(total, frame.overrun) {
      Some(next) => total = next
      None => return 9223372036854775807L
    }
  }
  total
}

///|
fn total_wait_fuel(waits : Array[StreamWait]) -> Int64 {
  let mut total = 0L
  for wait in waits {
    match str_checked_add(total, wait.charged_fuel) {
      Some(next) => total = next
      None => return 9223372036854775807L
    }
  }
  total
}

///|
fn count_items(frames : Array[StreamFrame]) -> Int32 {
  let mut count = 0
  for frame in frames {
    if frame.role == "poll" && frame.poll_result == Some(1) {
      count = count + 1
    }
  }
  count
}

///|
fn budget_chain_check(
  job : StreamJob,
  artifact : StreamArtifact,
  execution : StreamExecution,
  frames : Array[StreamFrame],
) -> StreamCheck {
  let mut ok = true
  let mut detail = "the start frame entered with the job budget; every poll entered with the previous settled balance"
  if artifact.job_sha256 != job.job_sha256 {
    ok = false
    detail = "artifact job_sha256 does not match the job"
  }
  if frames.length() == 0 {
    return {
      id: "SV-601",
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
    }
    previous = frame.settled_balance
    i = i + 1
  }
  if ok {
    detail = "every poll carried the previous settled balance; no wait or item delivery reset the budget"
  }
  { id: "SV-601", status: if ok { "pass" } else { "fail" }, detail, }
}

///|
fn status_is_unclassified(status : Int32?) -> Bool {
  match status {
    Some(value) => value != 0 && value != 1
    None => false
  }
}

///|
fn frame_closes(frame : StreamFrame) -> Bool {
  if frame.entry_balance < 0L || frame.exit_balance > frame.entry_balance {
    return false
  }
  if frame.exit_balance == -9223372036854775808L {
    return false
  }
  match frame.class {
    "completed" =>
      !frame.trapped && frame.status == Some(0) && frame.exit_balance >= 0L
    "fuel_exhausted" =>
      frame.trapped && frame.status == Some(1) && frame.exit_balance <= 0L
    "guest_trap" => frame.trapped && frame.status == Some(0)
    "unclassified_trap" => frame.trapped && status_is_unclassified(frame.status)
    _ => false
  }
}

///|
fn frame_closure_check(
  execution : StreamExecution,
  frames : Array[StreamFrame],
) -> StreamCheck {
  let mut ok = true
  let mut detail = "every executed frame has a terminal balance, status and class; only the final frame may be terminal"
  for frame in frames {
    if !frame_closes(frame) {
      return {
        id: "SV-602",
        status: "fail",
        detail: "frame " +
          frame.index.to_string() +
          " does not close consistently with class " +
          frame.class,
      }
    }
    if frame.role == "poll" {
      if frame.class == "completed" {
        match frame.poll_result {
          Some(0) | Some(1) | Some(2) => ()
          _ => {
            ok = false
            detail = "poll frame " +
              frame.index.to_string() +
              " completed without a poll result"
          }
        }
      } else if frame.poll_result is Some(_) {
        ok = false
        detail = "poll frame " +
          frame.index.to_string() +
          " terminated but still reports a poll result"
      }
    } else if frame.poll_result is Some(_) {
      ok = false
      detail = "start frame " + frame.index.to_string() + " must not report a poll result"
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
    None => ()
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
  { id: "SV-602", status: if ok { "pass" } else { "fail" }, detail, }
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
  } else {
    None
  }
}

///|
fn stream_order_check(
  job : StreamJob,
  artifact : StreamArtifact,
  execution : StreamExecution,
  frames : Array[StreamFrame],
) -> StreamCheck {
  let mut start_count = 0
  let mut poll_count = 0
  let mut close_count = 0
  let mut ok = true
  let mut detail = "one start, ordered polls, exactly one closing poll; every frame is owned by its declared module"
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
      if frame.poll_result == Some(2) {
        close_count = close_count + 1
        if i != frames.length() - 1 {
          ok = false
          detail = "a closed poll appears before the final frame"
        }
      }
      poll_count = poll_count + 1
    } else {
      ok = false
      detail = "unknown frame role '" + frame.role + "'"
    }
    if frame.role == "poll" {
      if frame.owner != "stream" || frame.module_sha256 != artifact.inner_module_sha256 {
        ok = false
        detail = "poll frame " +
          frame.index.to_string() +
          " is not owned by the declared stream module"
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
        detail = "start frame " +
          frame.index.to_string() +
          " is not owned by the declared outer module"
      }
      if frame.export_name != artifact.start_export {
        ok = false
        detail = "start frame " +
          frame.index.to_string() +
          " does not use the declared start export"
      }
    }
    i = i + 1
  }
  if start_count != 1 {
    ok = false
    detail = "the execution must contain exactly one start frame"
  }
  if poll_count > job.max_polls {
    ok = false
    detail = "poll count " +
      poll_count.to_string() +
      " exceeds job.max_polls " +
      job.max_polls.to_string()
  }
  if execution.class == "completed" {
    if close_count != 1 {
      ok = false
      detail = "a completed stream must contain exactly one poll that returned 2"
    }
  } else if execution.class == "start_fuel_exhausted" ||
    execution.class == "start_guest_trap" ||
    execution.class == "start_unclassified_trap" {
    if poll_count != 0 {
      ok = false
      detail = "a terminal start frame must not be followed by a poll frame"
    }
    if close_count != 0 {
      ok = false
      detail = "a terminal start frame must not report a closed stream"
    }
  } else if close_count != 0 {
    ok = false
    detail = "a terminal poll must not be preceded by a closed poll"
  }
  if ok {
    detail = "one start, ordered polls, exactly one closing poll; every frame is owned by its declared module"
  }
  { id: "SV-603", status: if ok { "pass" } else { "fail" }, detail, }
}

///|
fn conservation_check(
  job : StreamJob,
  frames : Array[StreamFrame],
  waits : Array[StreamWait],
) -> StreamCheck {
  let mut self_sum = 0L
  let mut used_sum = 0L
  let mut outer_used = 0L
  let mut stream_used = 0L
  let mut wait_sum = 0L
  for wait in waits {
    match str_checked_add(wait_sum, wait.charged_fuel) {
      Some(next) => wait_sum = next
      None =>
        return {
          id: "SV-604",
          status: "fail",
          detail: "wait fuel sum overflows Int64",
        }
    }
  }
  for frame in frames {
    if frame.exit_balance > frame.entry_balance || frame.fuel_used < 0L {
      return {
        id: "SV-604",
        status: "fail",
        detail: "frame " + frame.index.to_string() + " reports negative fuel usage",
      }
    }
    match str_checked_add(self_sum, frame.self_fuel) {
      Some(next) => self_sum = next
      None =>
        return {
          id: "SV-604",
          status: "fail",
          detail: "attributed fuel usage overflows Int64",
        }
    }
    match str_checked_add(used_sum, frame.fuel_used) {
      Some(next) => used_sum = next
      None =>
        return {
          id: "SV-604",
          status: "fail",
          detail: "measured fuel usage overflows Int64",
        }
    }
    if frame.role == "poll" {
      match str_checked_add(stream_used, frame.fuel_used) {
        Some(next) => stream_used = next
        None =>
          return {
            id: "SV-604",
            status: "fail",
            detail: "stream poll usage overflows Int64",
          }
      }
    } else {
      match str_checked_add(outer_used, frame.fuel_used) {
        Some(next) => outer_used = next
        None =>
          return {
            id: "SV-604",
            status: "fail",
            detail: "outer start usage overflows Int64",
          }
      }
    }
  }
  let final_settled = frames[frames.length() - 1].settled_balance
  let consumption = job.budget - final_settled
  if self_sum != used_sum {
    return {
      id: "SV-604",
      status: "fail",
      detail: "attributed usage " +
        self_sum.to_string() +
        " does not equal measured usage " +
        used_sum.to_string(),
    }
  }
  let combined = match str_checked_add(outer_used, stream_used) {
    Some(v) => v
    None =>
      return {
        id: "SV-604",
        status: "fail",
        detail: "combined outer and stream usage overflows Int64",
      }
  }
  if combined != consumption {
    return {
      id: "SV-604",
      status: "fail",
      detail: "outer start " +
        outer_used.to_string() +
        " + stream polls " +
        stream_used.to_string() +
        " does not equal the context consumption " +
        consumption.to_string(),
    }
  }
  {
    id: "SV-604",
    status: "pass",
    detail: "outer start " +
      outer_used.to_string() +
      " + stream polls " +
      stream_used.to_string() +
      " = context consumption " +
      consumption.to_string() +
      "; no frame is counted twice",
  }
}

///|
fn wait_check(
  frames : Array[StreamFrame],
  waits : Array[StreamWait],
  events : Array[StreamEvent],
) -> StreamCheck {
  let cancelled : Array[Int32] = []
  for event in events {
    if event.kind == "cancel" {
      cancelled.push(event.after_frame)
    }
  }
  let expected : Array[Int32] = []
  for frame in frames {
    if frame.role == "poll" &&
      frame.poll_result == Some(0) &&
      !cancelled.contains(frame.index) {
      expected.push(frame.index)
    }
  }
  if waits.length() != expected.length() {
    return {
      id: "SV-605",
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
        id: "SV-605",
        status: "fail",
        detail: "host wait " +
          i.to_string() +
          " is not attached to the next pending poll",
      }
    }
    if wait.kind != "host-wait" {
      return {
        id: "SV-605",
        status: "fail",
        detail: "host wait " + i.to_string() + " has kind '" + wait.kind + "'",
      }
    }
    if wait.charged_fuel != 0L {
      return {
        id: "SV-605",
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
      id: "SV-605",
      status: "pass",
      detail: "no pending poll; no host wait was charged",
    }
  } else {
    {
      id: "SV-605",
      status: "pass",
      detail: expected.length().to_string() +
        " pending polls produced " +
        waits.length().to_string() +
        " host waits, each charged 0 fuel",
    }
  }
}

///|
fn has_duplicate_events(events : Array[StreamEvent]) -> Bool {
  let seen : Map[String, Bool] = Map([])
  for event in events {
    let key = event.after_frame.to_string() +
      "|" +
      event.kind +
      "|" +
      event.charged_fuel.to_string()
    if seen.contains(key) {
      return true
    }
    seen[key] = true
  }
  false
}

///|
fn has_release_event(
  events : Array[StreamEvent],
  last_frame_index : Int32,
) -> Bool {
  if has_duplicate_events(events) {
    return false
  }
  let mut count = 0
  let mut ok = true
  for event in events {
    if event.kind == "release" {
      count = count + 1
      if event.after_frame != last_frame_index || event.charged_fuel != 0L {
        ok = false
      }
    }
  }
  ok && count == 1
}

///|
fn cancel_check(
  job : StreamJob,
  execution : StreamExecution,
  frames : Array[StreamFrame],
  events : Array[StreamEvent],
) -> StreamCheck {
  let cancel_events : Array[StreamEvent] = []
  for event in events {
    if event.kind == "cancel" {
      cancel_events.push(event)
    }
  }
  if cancel_events.length() > 1 {
    return {
      id: "SV-606",
      status: "fail",
      detail: "the execution reports " +
        cancel_events.length().to_string() +
        " cancellation events; a continuation can be cancelled at most once",
    }
  }
  let pending : Array[StreamFrame] = []
  for frame in frames {
    if frame.role == "poll" && frame.poll_result == Some(0) {
      pending.push(frame)
    }
  }
  match job.cancel_after_pending {
    None => {
      if execution.class == "cancelled" || cancel_events.length() != 0 {
        {
          id: "SV-606",
          status: "fail",
          detail: "the execution reports cancellation but the job did not request it",
        }
      } else {
        {
          id: "SV-606",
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
            id: "SV-606",
            status: "fail",
            detail: "the execution reports cancellation before the requested " +
              k.to_string() +
              "th pending poll",
          }
        } else {
          {
            id: "SV-606",
            status: "pass",
            detail: "the stream terminated before the requested " +
              k.to_string() +
              "th pending poll; no cancellation was recorded",
          }
        }
      } else {
        let trigger = pending[position - 1]
        if execution.class != "cancelled" {
          {
            id: "SV-606",
            status: "fail",
            detail: "the requested " +
              k.to_string() +
              "th pending poll did not terminate the stream with cancellation",
          }
        } else if cancel_events.length() != 1 {
          {
            id: "SV-606",
            status: "fail",
            detail: "a cancelled stream must report exactly one cancellation event",
          }
        } else if cancel_events[0].after_frame != trigger.index {
          {
            id: "SV-606",
            status: "fail",
            detail: "the cancellation event is not attached to the requested " +
              k.to_string() +
              "th pending poll",
          }
        } else if trigger.index != frames[frames.length() - 1].index {
          {
            id: "SV-606",
            status: "fail",
            detail: "a poll executed after cancellation",
          }
        } else if cancel_events[0].charged_fuel != 0L {
          {
            id: "SV-606",
            status: "fail",
            detail: "cancellation charged " +
              cancel_events[0].charged_fuel.to_string() +
              " fuel; cancellation must not consume budget",
          }
        } else {
          {
            id: "SV-606",
            status: "pass",
            detail: "the requested " +
              k.to_string() +
              "th pending poll terminated the stream; cancellation is attached to the final frame and charged 0 fuel",
          }
        }
      }
    }
  }
}

///|
fn release_check(
  job : StreamJob,
  frames : Array[StreamFrame],
  events : Array[StreamEvent],
) -> StreamCheck {
  let releases : Array[StreamEvent] = []
  for event in events {
    if event.kind == "release" {
      releases.push(event)
    }
  }
  if has_duplicate_events(events) {
    return {
      id: "SV-607",
      status: "fail",
      detail: "the execution reports duplicate lifecycle events",
    }
  }
  let last = frames[frames.length() - 1]
  if job.release {
    if releases.length() != 1 {
      return {
        id: "SV-607",
        status: "fail",
        detail: "the job requested one release but the execution reports " +
          releases.length().to_string(),
      }
    }
    if releases[0].after_frame != last.index {
      return {
        id: "SV-607",
        status: "fail",
        detail: "the release event is not attached to the final frame",
      }
    }
    if releases[0].charged_fuel != 0L {
      return {
        id: "SV-607",
        status: "fail",
        detail: "release charged " +
          releases[0].charged_fuel.to_string() +
          " fuel; release must not consume budget",
      }
    }
    {
      id: "SV-607",
      status: "pass",
      detail: "one release follows the final frame and is charged 0 fuel",
    }
  } else {
    if releases.length() != 0 {
      {
        id: "SV-607",
        status: "fail",
        detail: "the execution reports a release but the job did not request it",
      }
    } else {
      {
        id: "SV-607",
        status: "pass",
        detail: "no release was requested and none was recorded",
      }
    }
  }
}

///|
fn incomplete_checks(execution : StreamExecution) -> Array[StreamCheck] {
  let reason = match (execution.stage, execution.error) {
    (Some(stage), Some(error)) => stage + ": " + error
    (Some(stage), None) => stage
    (None, Some(error)) => error
    (None, None) => "the executor did not return a terminal frame"
  }
  let checks : Array[StreamCheck] = []
  for id in ["SV-601", "SV-602", "SV-603", "SV-604"] {
    checks.push({
      id,
      status: "fail",
      detail: "not evaluated: the execution is incomplete (" + reason + ")",
    })
  }
  for id in ["SV-605", "SV-606", "SV-607"] {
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
    "start_fuel_exhausted" | "poll_fuel_exhausted" => "exhausted"
    "start_guest_trap" | "poll_guest_trap" => "trapped"
    "start_unclassified_trap" | "poll_unclassified_trap" => "trapped"
    _ => "incomplete"
  }
}

///|
fn all_checks_pass(checks : Array[StreamCheck]) -> Bool {
  for check in checks {
    if check.status != "pass" {
      return false
    }
  }
  true
}

///|
fn make_context_id(job : StreamJob, artifact : StreamArtifact) -> String {
  @cert.sha256_hex(
    @utf8.encode(
      STREAM_JOB_SCHEMA_VERSION +
      "\n" +
      job.job_sha256 +
      "\n" +
      artifact.outer_module_sha256 +
      "\n" +
      job.budget.to_string() +
      "\n" +
      artifact.start_export +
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
fn make_continuation_id(context_id : String, artifact : StreamArtifact) -> String {
  @cert.sha256_hex(
    @utf8.encode(
      STREAM_CONTINUATION_SCHEMA_VERSION +
      "\n" +
      context_id +
      "\n" +
      artifact.inner_module_sha256 +
      "\n" +
      artifact.poll_export +
      "\n" +
      artifact.start_export,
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
fn int_or_null(value : Int32?) -> String {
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
pub fn StreamReport::to_json(self : StreamReport) -> String {
  let b = StringBuilder()
  b.write_string("{\n")
  b.write_string(
    "  \"schema_version\": " + json_q(STREAM_REPORT_SCHEMA_VERSION) + ",\n",
  )
  b.write_string("  \"proposition\": \"stream-continuation-budget\",\n")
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
  b.write_string("  \"items\": " + int_or_null(self.items) + ",\n")
  b.write_string("  \"closed\": " + bool_or_null(self.closed) + ",\n")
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
fn write_frame(b : StringBuilder, frame : StreamFrame) -> Unit {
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
  b.write_string(", \"poll_result\": " + int_or_null(frame.poll_result))
  b.write_string(", \"error\": " + string_or_null(frame.error))
  b.write_string(", \"self_fuel\": " + frame.self_fuel.to_string() + " }")
}

///|
/// 错误报告（畸形、未知格式、资源上限或拒绝执行）。
pub fn stream_error_json(
  result : String,
  code : String,
  message : String,
) -> String {
  "{\n" +
  "  \"schema_version\": " +
  json_q(STREAM_ERROR_SCHEMA_VERSION) +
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
