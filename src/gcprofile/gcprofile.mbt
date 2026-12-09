///|
/// Phase A：受限 Wasm-GC 子集的关闭 Profile（远期规划 §3.1）。
///
/// 本包把 GC 的指令、类型形式和模块形状发布成版本化目录，并提供一个
/// 准入命令可调用的判定。当前 Profile 的 `supported_instructions` 与
/// `supported_types` 都是空集：任何 GC 构造都 fail-closed，不产生部分
/// 计量的模块。判定只报告 Core 解码器实际观察到的首个拒绝点，不把
/// “未观察到”写成“不存在”。
///
/// 目录本身来自 `src/wasm` 的二进制形状表，避免 CLI、文档和测试各自
/// 维护一份不同的 GC 清单。

///|
pub const GC_PROFILE_SCHEMA_VERSION : String = "gc-profile-v1"

///|
pub const GC_ADMISSION_SCHEMA_VERSION : String = "gc-admission-v1"

///|
pub const GC_PROFILE_VERSION : String = "gc-restricted-0"

///|
pub const GC_PROFILE_STATUS : String = "defined-unsupported"

///|
/// Phase C 分析准入 Profile：只放行四条 Core 堆类型的转换指令。
pub const GC_PROFILE_V1_VERSION : String = "gc-restricted-1"

///|
pub const GC_PROFILE_V1_STATUS : String = "defined-analysis"

///|
/// Phase C 分析 Profile 绑定自己的 GC 成本身份，不改写 `cost-v1` /
/// `gc-cost-v0` 的历史含义。
pub const GC_PROFILE_V1_COST_MODEL : String = "gc-cost-v1"

///|
pub const GC_PROFILE_V1_COST_STATUS : String = "defined-analysis"

///|
/// Phase B 解码 Profile：GC 类型形式、类型化引用、堆类型与
/// `0xFB 0x00`–`0x13` 的 array/struct 指令。它只证明二进制解码，
/// 不进入插桩、计量或运行期收据。
pub const GC_PROFILE_V2_VERSION : String = "gc-restricted-2"

///|
pub const GC_PROFILE_V2_STATUS : String = "defined-decode"

///|
pub const GC_PROFILE_V2_COST_MODEL : String = "gc-cost-v2"

///|
pub const GC_PROFILE_V2_COST_STATUS : String = "defined-decode"

///|
pub const GC_PROFILE_COST_MODEL : String = "cost-v1"

///|
pub const GC_PROFILE_COST_STATUS : String = "undefined-for-gc"

///|
/// 关闭的 GC Profile 目录。
pub(all) struct GcProfile {
  /// 报告的 schema 版本
  schema_version : String
  /// Profile 版本，也是身份输入
  profile_version : String
  /// `defined-unsupported`：已定义范围，尚无支持项
  status : String
  /// 现有 Core 成本模型身份；GC 未增加规则
  cost_model : String
  /// GC 成本状态
  cost_status : String
  /// 已支持指令，当前为空
  supported_instructions : Array[String]
  /// 已支持类型，当前为空
  supported_types : Array[String]
  /// 全部标准 GC 指令
  instructions : Array[@wasm.GcOpcodeInfo]
  /// 全部 GC 类型形式
  type_forms : Array[@wasm.GcTypeForm]
  /// 模块形状约束
  module_shape : Array[String]
  /// 目录规范化摘要
  profile_sha256 : String
}

///|
/// 模块形状约束。
pub fn gc_module_shape() -> Array[String] {
  [
    "core-module-version-1",
    "no-0xfb-instructions",
    "no-gc-type-forms",
    "no-gc-reference-types",
    "no-gc-heap-types",
  ]
}

///|
/// Phase C 分析准入 Profile 的模块形状约束。
pub fn gc_module_shape_v1() -> Array[String] {
  [
    "core-module-version-1",
    "gc-casts-func-extern-only",
    "no-other-0xfb-instructions",
    "no-gc-type-forms",
    "no-gc-reference-types",
    "no-gc-heap-types",
  ]
}

///|
/// 构造 Profile 并计算摘要。
pub fn gc_profile() -> GcProfile {
  let supported_instructions : Array[String] = []
  let supported_types : Array[String] = []
  let shape = gc_module_shape()
  {
    schema_version: GC_PROFILE_SCHEMA_VERSION,
    profile_version: GC_PROFILE_VERSION,
    status: GC_PROFILE_STATUS,
    cost_model: GC_PROFILE_COST_MODEL,
    cost_status: GC_PROFILE_COST_STATUS,
    supported_instructions,
    supported_types,
    instructions: @wasm.gc_opcode_table(),
    type_forms: @wasm.gc_type_form_table(),
    module_shape: shape,
    profile_sha256: gc_profile_sha256(),
  }
}

///|
/// 构造 Phase C 分析准入 Profile。
pub fn gc_profile_v1() -> GcProfile {
  {
    schema_version: GC_PROFILE_SCHEMA_VERSION,
    profile_version: GC_PROFILE_V1_VERSION,
    status: GC_PROFILE_V1_STATUS,
    cost_model: GC_PROFILE_V1_COST_MODEL,
    cost_status: GC_PROFILE_V1_COST_STATUS,
    supported_instructions: [
      "ref.test",
      "ref.test null",
      "ref.cast",
      "ref.cast null",
    ],
    supported_types: ["func", "extern"],
    instructions: @wasm.gc_opcode_table(),
    type_forms: @wasm.gc_type_form_table(),
    module_shape: gc_module_shape_v1(),
    profile_sha256: gc_profile_v1_sha256(),
  }
}

///|
/// Profile 的规范化文本。字段顺序固定，排序只依赖目录的固定顺序。
fn gc_profile_canonical() -> String {
  let b = StringBuilder()
  b.write_string(GC_PROFILE_SCHEMA_VERSION + "\n")
  b.write_string("profile_version=" + GC_PROFILE_VERSION + "\n")
  b.write_string("status=" + GC_PROFILE_STATUS + "\n")
  b.write_string("cost_model=" + GC_PROFILE_COST_MODEL + "\n")
  b.write_string("cost_status=" + GC_PROFILE_COST_STATUS + "\n")
  for info in @wasm.gc_opcode_table() {
    b.write_string(
      "op|0x" +
      hex2(info.subopcode) +
      "|" +
      info.name +
      "|" +
      info.immediate +
      "\n",
    )
  }
  for form in @wasm.gc_type_form_table() {
    b.write_string("type|0x" + hex2(form.tag) + "|" + form.name + "\n")
  }
  for line in gc_module_shape() {
    b.write_string("shape|" + line + "\n")
  }
  b.write_string("supported_instructions=none\n")
  b.write_string("supported_types=none\n")
  b.to_string()
}

///|
/// Profile 目录摘要。
pub fn gc_profile_sha256() -> String {
  @cert.sha256_hex(@utf8.encode(gc_profile_canonical()))
}

///|
/// Phase C 分析准入 Profile 的规范化文本。
fn gc_profile_v1_canonical() -> String {
  let b = StringBuilder()
  b.write_string(GC_PROFILE_SCHEMA_VERSION + "\n")
  b.write_string("profile_version=" + GC_PROFILE_V1_VERSION + "\n")
  b.write_string("status=" + GC_PROFILE_V1_STATUS + "\n")
  b.write_string("cost_model=" + GC_PROFILE_V1_COST_MODEL + "\n")
  b.write_string("cost_status=" + GC_PROFILE_V1_COST_STATUS + "\n")
  for info in @wasm.gc_opcode_table() {
    b.write_string(
      "op|0x" +
      hex2(info.subopcode) +
      "|" +
      info.name +
      "|" +
      info.immediate +
      "\n",
    )
  }
  for form in @wasm.gc_type_form_table() {
    b.write_string("type|0x" + hex2(form.tag) + "|" + form.name + "\n")
  }
  for line in gc_module_shape_v1() {
    b.write_string("shape|" + line + "\n")
  }
  b.write_string("supported_instructions=ref.test,ref.test null,ref.cast,ref.cast null\n")
  b.write_string("supported_types=func,extern\n")
  b.to_string()
}

///|
/// Phase C 分析准入 Profile 的目录摘要。
pub fn gc_profile_v1_sha256() -> String {
  @cert.sha256_hex(@utf8.encode(gc_profile_v1_canonical()))
}

///|
 /// Phase B 解码 Profile 的模块形状约束。
 pub fn gc_module_shape_v2() -> Array[String] {
   [
     "core-module-version-1",
     "gc-type-forms-rec-sub-final-struct-array",
     "gc-typed-references-and-heap-types",
     "gc-array-struct-instructions-0x0-0x13",
     "gc-casts-any-heaptype",
     "no-0x18-0x1e-gc-instructions",
     "no-gc-table-element-expressions",
     "no-runtime-receipts",
   ]
 }

 ///|
 /// 构造 Phase B 解码 Profile。
 pub fn gc_profile_v2() -> GcProfile {
   {
     schema_version: GC_PROFILE_SCHEMA_VERSION,
     profile_version: GC_PROFILE_V2_VERSION,
     status: GC_PROFILE_V2_STATUS,
     cost_model: GC_PROFILE_V2_COST_MODEL,
     cost_status: GC_PROFILE_V2_COST_STATUS,
     supported_instructions: gc_v2_supported_instructions(),
     supported_types: gc_v2_supported_types(),
     instructions: @wasm.gc_opcode_table(),
     type_forms: @wasm.gc_type_form_table(),
     module_shape: gc_module_shape_v2(),
     profile_sha256: gc_profile_v2_sha256(),
   }
 }

 ///|
 /// Phase B 解码 Profile 支持的指令名（0x00–0x13 与四条转换指令）。
 pub fn gc_v2_supported_instructions() -> Array[String] {
   let out : Array[String] = []
   for info in @wasm.gc_opcode_table() {
     if info.subopcode <= 0x17 {
       out.push(info.name)
     }
   }
   out
 }

 ///|
 /// Phase B 解码 Profile 支持的堆类型集合。
 pub fn gc_v2_supported_types() -> Array[String] {
   [
     "func", "extern", "struct", "array", "i31", "eq", "any", "none",
     "nofunc", "noextern", "exn", "noexn", "type-index",
   ]
 }

 ///|
 /// Phase B 解码 Profile 的规范化文本。
 fn gc_profile_v2_canonical() -> String {
   let b = StringBuilder()
   b.write_string(GC_PROFILE_SCHEMA_VERSION + "\n")
   b.write_string("profile_version=" + GC_PROFILE_V2_VERSION + "\n")
   b.write_string("status=" + GC_PROFILE_V2_STATUS + "\n")
   b.write_string("cost_model=" + GC_PROFILE_V2_COST_MODEL + "\n")
   b.write_string("cost_status=" + GC_PROFILE_V2_COST_STATUS + "\n")
   for info in @wasm.gc_opcode_table() {
     b.write_string(
       "op|0x" +
       hex2(info.subopcode) +
       "|" +
       info.name +
       "|" +
       info.immediate +
       "\n",
     )
   }
   for form in @wasm.gc_type_form_table() {
     b.write_string("type|0x" + hex2(form.tag) + "|" + form.name + "\n")
   }
   for line in gc_module_shape_v2() {
     b.write_string("shape|" + line + "\n")
   }
   b.write_string("supported_instructions=" + join_names(gc_v2_supported_instructions()) + "\n")
   b.write_string("supported_types=" + join_names(gc_v2_supported_types()) + "\n")
   b.to_string()
 }

 ///|
 /// Phase B 解码 Profile 的目录摘要。
 pub fn gc_profile_v2_sha256() -> String {
   @cert.sha256_hex(@utf8.encode(gc_profile_v2_canonical()))
 }

 ///|
 /// 逗号连接名字列表；没有逗号转义（名字由目录固定）。
 fn join_names(values : Array[String]) -> String {
   let b = StringBuilder()
   let mut i = 0
   for value in values {
     if i > 0 {
       b.write_string(",")
     }
     b.write_string(value)
     i = i + 1
   }
   b.to_string()
 }

///|
fn hex2(value : Int) -> String {
  let chars = "0123456789abcdef"
  let hi = (value >> 4) & 0x0F
  let lo = value & 0x0F
  let b = StringBuilder()
  b.write_char(chars[hi].to_int().unsafe_to_char())
  b.write_char(chars[lo].to_int().unsafe_to_char())
  b.to_string()
}

///|
/// 准入判定。
pub(all) enum GcVerdict {
  /// Core 解码器接受了模块，未观察到 GC 构造
  NotGc
  /// 模块在 GC Profile 之外被拒绝
  Rejected
  /// 模块字节畸形或超过解析资源限制
  Malformed
}

///|
/// 一次 GC 准入报告。
pub(all) struct GcAdmission {
  /// 报告的 schema 版本
  schema_version : String
  /// Profile 版本
  profile_version : String
  /// Profile 目录摘要
  profile_sha256 : String
  /// 输入模块原始字节摘要
  module_sha256 : String
  /// `not-gc` / `rejected` / `malformed`
  status : String
  /// 拒绝时的错误码
  code : String?
  /// 观察到的特性名
  feature : String?
  /// 首个拒绝点的绝对字节偏移
  offset : Int?
  /// 可读说明
  reason : String
}

///|
/// 判定一个模块是否落在当前 GC Profile 内。
///
/// 判定顺序与 Core 解码器一致：遇到首个不支持构造即停止。因此 `not-gc`
/// 只表示解码器走完了模块且没有观察到 GC 构造；表、元素、数据等透传节
/// 的载荷没有逐字节扫描。
pub fn admit_gc(module_bytes : Bytes) -> GcAdmission {
  let module_sha256 = @cert.sha256_hex(module_bytes)
  try @wasm.decode_module(module_bytes) catch {
    @wasm.LfError::Unsupported(reason, offset) =>
      make_admission(
        module_sha256,
        "rejected",
        Some("LF-E002"),
        Some(reason),
        Some(offset),
        if reason.has_prefix("GC") {
          "the GC Profile supports no instruction or type; the module uses " +
          reason
        } else {
          "the module was rejected before a GC verdict, using the non-GC feature " +
          reason
        },
      )
    @wasm.LfError::Malformed(reason, offset) =>
      make_admission(
        module_sha256, "malformed", Some("LF-E001"), None, Some(offset), reason,
      )
    error =>
      make_admission(
        module_sha256,
        "malformed",
        Some(error.code()),
        None,
        if error.offset() >= 0 {
          Some(error.offset())
        } else {
          None
        },
        error.reason(),
      )
  } noraise {
    _ =>
      make_admission(
        module_sha256,
        "not-gc",
        None,
        None,
        None,
        "the Core decoder accepted the module and observed no GC construct at any decoded site",
      )
  }
}

///|
/// 统计解码后模块代码节中的 Phase C 转换指令。
fn count_gc_cast_instructions(decoded : @wasm.Module) -> Int {
  let mut n = 0
  for body in decoded.codes {
    for instr in body.instrs {
      if instr.opcode >= 0xFB14 && instr.opcode <= 0xFB17 {
        n = n + 1
      }
    }
  }
  n
}

///|
/// 判定一个模块是否落在 Phase C 分析准入 Profile 内。
///
/// 这是特性层准入，不是模块合法性结论：操作数栈与局部变量的运行期类型
/// 仍不在检查范围内。只接受 `func` / `extern` 堆类型操作数；其余 GC
/// 指令、GC 类型形式与 GC 堆类型继续 fail-closed。
pub fn admit_gc_v1(module_bytes : Bytes) -> GcAdmission {
  let module_sha256 = @cert.sha256_hex(module_bytes)
  let profile_sha = gc_profile_v1_sha256()
  try @wasm.decode_module_gc_casts(module_bytes) catch {
    @wasm.LfError::Unsupported(reason, offset) =>
      make_admission_for(
        GC_PROFILE_V1_VERSION,
        profile_sha,
        module_sha256,
        "rejected",
        Some("LF-E002"),
        Some(reason),
        Some(offset),
        if reason.has_prefix("GC") {
          "the gc-restricted-1 profile accepts only ref.test, ref.test null, ref.cast and ref.cast null with func or extern heap types; the module uses " +
          reason
        } else {
          "the module was rejected before a GC verdict, using the non-GC feature " +
          reason
        },
      )
    @wasm.LfError::Malformed(reason, offset) =>
      make_admission_for(
        GC_PROFILE_V1_VERSION,
        profile_sha,
        module_sha256,
        "malformed",
        Some("LF-E001"),
        None,
        Some(offset),
        reason,
      )
    error =>
      make_admission_for(
        GC_PROFILE_V1_VERSION,
        profile_sha,
        module_sha256,
        "malformed",
        Some(error.code()),
        None,
        if error.offset() >= 0 {
          Some(error.offset())
        } else {
          None
        },
        error.reason(),
      )
  } noraise {
    decoded => {
      let observed = count_gc_cast_instructions(decoded)
      if observed == 0 {
        make_admission_for(
          GC_PROFILE_V1_VERSION,
          profile_sha,
          module_sha256,
          "not-gc",
          None,
          None,
          None,
          "the Core decoder accepted the module and observed no supported GC cast instruction",
        )
      } else {
        make_admission_for(
          GC_PROFILE_V1_VERSION,
          profile_sha,
          module_sha256,
          "accepted-analysis",
          None,
          None,
          None,
          "feature-level admission only: the module uses " +
          observed.to_string() +
          " supported ref.test/ref.cast instruction(s) with func or extern heap types; stack-type validity is not checked",
        )
      }
    }
  }
}

///|
/// 判定一个模块是否落在 Phase B 解码 Profile 内。
///
/// 只证明二进制解码：GC 类型形式、类型化引用、堆类型、`0xFB 0x00`–`0x13`
/// 的 array/struct 指令与四条转换指令。插桩、计量与运行期收据仍关闭，
/// `gc-instrument` 不接受该 Profile。
pub fn admit_gc_v2(module_bytes : Bytes) -> GcAdmission {
  let module_sha256 = @cert.sha256_hex(module_bytes)
  let profile_sha = gc_profile_v2_sha256()
  try @wasm.decode_module_gc_v2(module_bytes) catch {
    @wasm.LfError::Unsupported(reason, offset) =>
      make_admission_for(
        GC_PROFILE_V2_VERSION,
        profile_sha,
        module_sha256,
        "rejected",
        Some("LF-E002"),
        Some(reason),
        Some(offset),
        if reason.has_prefix("GC") {
          "the gc-restricted-2 profile decodes GC type forms, typed references, heap types, array/struct instructions 0x0-0x13 and ref.test/ref.cast; the module uses " +
          reason
        } else {
          "the module was rejected before a GC verdict, using the non-GC feature " +
          reason
        },
      )
    @wasm.LfError::Malformed(reason, offset) =>
      make_admission_for(
        GC_PROFILE_V2_VERSION,
        profile_sha,
        module_sha256,
        "malformed",
        Some("LF-E001"),
        None,
        Some(offset),
        reason,
      )
    error =>
      make_admission_for(
        GC_PROFILE_V2_VERSION,
        profile_sha,
        module_sha256,
        "malformed",
        Some(error.code()),
        None,
        if error.offset() >= 0 {
          Some(error.offset())
        } else {
          None
        },
        error.reason(),
      )
  } noraise {
    decoded => {
      let observed = count_gc_instructions(decoded)
      let gc_types = count_gc_type_entries(decoded)
      if observed == 0 && gc_types == 0 {
        make_admission_for(
          GC_PROFILE_V2_VERSION,
          profile_sha,
          module_sha256,
          "not-gc",
          None,
          None,
          None,
          "the Phase B decoder accepted the module and observed no GC type form or GC instruction",
        )
      } else {
        make_admission_for(
          GC_PROFILE_V2_VERSION,
          profile_sha,
          module_sha256,
          "accepted-decode",
          None,
          None,
          None,
          "decoded " +
          observed.to_string() +
          " GC instruction(s) and " +
          gc_types.to_string() +
          " GC type entr(y/ies); this is a decoding verdict only, metering and runtime receipts are not enabled",
        )
      }
    }
  }
}

///|
fn count_gc_instructions(decoded : @wasm.Module) -> Int {
  let mut n = 0
  for body in decoded.codes {
    for instr in body.instrs {
      if instr.opcode >= 0xFB00 && instr.opcode <= 0xFB1E {
        n = n + 1
      }
    }
  }
  n
}

///|
fn count_gc_type_entries(decoded : @wasm.Module) -> Int {
  let mut n = 0
  for entry in decoded.types {
    if entry.length() > 0 && entry[0] != b'\x60' {
      n = n + 1
    }
  }
  n
}

///|
fn make_admission(
  module_sha256 : String,
  status : String,
  code : String?,
  feature : String?,
  offset : Int?,
  reason : String,
) -> GcAdmission {
  make_admission_for(
    GC_PROFILE_VERSION,
    gc_profile_sha256(),
    module_sha256,
    status,
    code,
    feature,
    offset,
    reason,
  )
}

///|
fn make_admission_for(
  profile_version : String,
  profile_sha256 : String,
  module_sha256 : String,
  status : String,
  code : String?,
  feature : String?,
  offset : Int?,
  reason : String,
) -> GcAdmission {
  {
    schema_version: GC_ADMISSION_SCHEMA_VERSION,
    profile_version,
    profile_sha256,
    module_sha256,
    status,
    code,
    feature,
    offset,
    reason,
  }
}

///|
fn string_or_null(value : String?) -> String {
  match value {
    Some(value) => json_q(value)
    None => "null"
  }
}

///|
fn int_or_null(value : Int?) -> String {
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
/// Profile 的规范 JSON。
pub fn GcProfile::to_json(self : GcProfile) -> String {
  let b = StringBuilder()
  b.write_string("{\n")
  b.write_string("  \"schema_version\": " + json_q(self.schema_version) + ",\n")
  b.write_string("  \"profile_version\": " + json_q(self.profile_version) + ",\n")
  b.write_string("  \"status\": " + json_q(self.status) + ",\n")
  b.write_string("  \"cost_model\": " + json_q(self.cost_model) + ",\n")
  b.write_string("  \"cost_status\": " + json_q(self.cost_status) + ",\n")
  b.write_string("  \"supported_instructions\": [")
  write_string_array(b, self.supported_instructions)
  b.write_string("],\n")
  b.write_string("  \"supported_types\": [")
  write_string_array(b, self.supported_types)
  b.write_string("],\n")
  b.write_string("  \"instructions\": [")
  let mut i = 0
  for info in self.instructions {
    if i > 0 {
      b.write_string(",")
    }
    b.write_string("\n    { \"subopcode\": " + info.subopcode.to_string())
    b.write_string(", \"name\": " + json_q(info.name))
    b.write_string(", \"immediate\": " + json_q(info.immediate) + " }")
    i = i + 1
  }
  if i > 0 {
    b.write_string("\n  ")
  }
  b.write_string("],\n")
  b.write_string("  \"type_forms\": [")
  i = 0
  for form in self.type_forms {
    if i > 0 {
      b.write_string(",")
    }
    b.write_string("\n    { \"tag\": " + form.tag.to_string())
    b.write_string(", \"name\": " + json_q(form.name) + " }")
    i = i + 1
  }
  if i > 0 {
    b.write_string("\n  ")
  }
  b.write_string("],\n")
  b.write_string("  \"module_shape\": [")
  write_string_array(b, self.module_shape)
  b.write_string("],\n")
  b.write_string("  \"profile_sha256\": " + json_q(self.profile_sha256) + "\n")
  b.write_string("}")
  b.to_string()
}

///|
fn write_string_array(b : StringBuilder, values : Array[String]) -> Unit {
  let mut i = 0
  for value in values {
    if i > 0 {
      b.write_string(", ")
    }
    b.write_string(json_q(value))
    i = i + 1
  }
}

///|
/// 准入报告的规范 JSON。
pub fn GcAdmission::to_json(self : GcAdmission) -> String {
  "{\n" +
  "  \"schema_version\": " +
  json_q(self.schema_version) +
  ",\n" +
  "  \"profile_version\": " +
  json_q(self.profile_version) +
  ",\n" +
  "  \"profile_sha256\": " +
  json_q(self.profile_sha256) +
  ",\n" +
  "  \"module_sha256\": " +
  json_q(self.module_sha256) +
  ",\n" +
  "  \"status\": " +
  json_q(self.status) +
  ",\n" +
  "  \"code\": " +
  string_or_null(self.code) +
  ",\n" +
  "  \"feature\": " +
  string_or_null(self.feature) +
  ",\n" +
  "  \"offset\": " +
  int_or_null(self.offset) +
  ",\n" +
  "  \"reason\": " +
  json_q(self.reason) +
  "\n}"
}

///|
/// 把准入判定映射成 CLI 退出码。
pub fn gc_admission_exit_code(status : String) -> Int32 {
  match status {
    "not-gc" => 0
    "accepted-analysis" => 0
    "accepted-decode" => 0
    "rejected" => 3
    _ => 2
  }
}
