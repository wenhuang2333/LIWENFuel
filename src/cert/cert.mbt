///|
/// `liwenfuel.cert` 证书（LFS-1 §4.9、FR-14）。
///
/// 证书记录插桩口径与规则身份，供验证器重算并比对（V4）。
/// 证书**不是数字签名**，不提供来源真实性（ADR-007）。
///
/// 键按字典序排列，值只含整数与小写十六进制串，保证确定性。
///
/// **Schema 是严格的**（第二轮基线 R-01）：每个字段都必填，缺失、空串、
/// 类型不符、枚举越界、摘要长度不对一律拒绝。不再有“缺字段默认空值”的
/// 隐式兼容——那是把“字段缺失”当成“旧格式”，与固定 schema 的承诺矛盾。
pub(all) struct Certificate {
  /// 收据 schema 版本（`cert-v1`）。旧格式必须带自己的版本号，
  /// 而不是靠字段缺失被隐式接受。
  schema_version : String
  /// 规格版本
  spec : String
  /// 规格版本的显式数值字段（`spec` 的稳定别名）
  spec_version : String
  /// 成本模型 ID（`cost-v1`）
  cost_model_id : String
  /// 支持特性 profile（当前 `core-mvp`）
  support_profile : String
  /// 支持特性 profile 的内容摘要
  support_profile_sha256 : String
  /// ABI 版本
  abi_version : String
  /// ABI 语义摘要（导出名、全局类型、clamp 区间、状态码）
  abi_sha256 : String
  /// 成本表指纹（短，仅展示）
  rule_id : String
  /// 成本表完整摘要（SHA-256，64 位十六进制）；绑定与比对用它
  rule_sha256 : String
  /// 动态成本规则的摘要（公式常量与操作数口径）
  dynamic_cost_sha256 : String
  /// 强制策略语义的摘要（检查点集合、超额定义）
  policy_sha256 : String
  /// 整个计量规则集的摘要（上述子摘要按固定顺序编码后整体 hash）
  ruleset_sha256 : String
  /// 强制级别：`strict` / `bounded_lazy`
  enforcement : String
  /// 检查策略短标签（`eager` / `lazy`，兼容旧字段）
  policy : String
  /// 发射模式：`inline` / `call`
  emit : String
  /// 初始燃料
  start_fuel : Int64
  /// 最大分段成本
  max_segment_cost : Int64
  /// 该策略下的最大超额执行成本（strict 为 0；bounded-lazy 为检查点间隔上界）
  max_overrun_fuel : Int64
  /// 覆盖的操作码数量（指令覆盖摘要）
  opcode_coverage : Int64
  /// 计量点/检查点数量（检查点完整性摘要）
  charge_points : Int64
  /// 原模块摘要
  orig_sha256 : String
  /// 擦除后模块摘要
  erased_sha256 : String
  /// 工具版本
  tool : String
}

///|
/// 证书自定义节的节名。
pub const CERT_SECTION_NAME : String = "liwenfuel.cert"

///|
/// 收据 schema 版本（严格 schema 的第一个版本）。
pub const CERT_SCHEMA_VERSION : String = "cert-v1"

///|
/// 证书载荷的最大字节数。
///
/// 收据是固定字段集的 JSON，远小于 1 KiB。设上限可挡住“用超大 custom
/// section 拖垮解析”的输入；超限一律视为畸形。
pub const CERT_MAX_BYTES : Int32 = 8192

///|
/// 证书的全部字段键（字典序），供未知键与重复键检测使用。
fn cert_keys() -> Array[String] {
  [
    "abi_sha256", "abi_version", "charge_points", "cost_model_id", "dynamic_cost_sha256",
    "emit", "enforcement", "erased_sha256", "max_overrun_fuel", "max_segment_cost",
    "opcode_coverage", "orig_sha256", "policy", "policy_sha256", "rule_id", "rule_sha256",
    "ruleset_sha256", "schema_version", "spec", "spec_version", "start_fuel", "support_profile",
    "support_profile_sha256", "tool",
  ]
}

///|
/// 证书序列化/解析失败的原因。
///
/// 分开报告是为了让验证器给出可动作的错误，而不是笼统的 “malformed”。
pub(all) suberror CertError {
  /// 载荷超过 [`CERT_MAX_BYTES`]
  CertTooLarge
  /// 字节不是合法 UTF-8
  CertNotUtf8
  /// 键重复、未知键，或键序/取值不符合规范编码
  CertNotCanonical(String)
  /// 必填字段缺失
  CertMissingField(String)
  /// 字段存在但取值非法（枚举越界、摘要长度不对、数值越界等）
  CertBadField(String, String)
}

///|
/// 把证书序列化为 UTF-8 JSON 字节（键按字典序）。
pub fn Certificate::to_bytes(self : Certificate) -> Bytes {
  let buf = StringBuilder()
  buf.write_string("{\"abi_sha256\":\"")
  buf.write_string(json_escape(self.abi_sha256))
  buf.write_string("\",\"abi_version\":\"")
  buf.write_string(json_escape(self.abi_version))
  buf.write_string("\",\"charge_points\":")
  buf.write_string(self.charge_points.to_string())
  buf.write_string(",\"cost_model_id\":\"")
  buf.write_string(json_escape(self.cost_model_id))
  buf.write_string("\",\"dynamic_cost_sha256\":\"")
  buf.write_string(json_escape(self.dynamic_cost_sha256))
  buf.write_string("\",\"emit\":\"")
  buf.write_string(json_escape(self.emit))
  buf.write_string("\",\"enforcement\":\"")
  buf.write_string(json_escape(self.enforcement))
  buf.write_string("\",\"erased_sha256\":\"")
  buf.write_string(json_escape(self.erased_sha256))
  buf.write_string("\",\"max_overrun_fuel\":")
  buf.write_string(self.max_overrun_fuel.to_string())
  buf.write_string(",\"max_segment_cost\":")
  buf.write_string(self.max_segment_cost.to_string())
  buf.write_string(",\"opcode_coverage\":")
  buf.write_string(self.opcode_coverage.to_string())
  buf.write_string(",\"orig_sha256\":\"")
  buf.write_string(json_escape(self.orig_sha256))
  buf.write_string("\",\"policy\":\"")
  buf.write_string(json_escape(self.policy))
  buf.write_string("\",\"policy_sha256\":\"")
  buf.write_string(json_escape(self.policy_sha256))
  buf.write_string("\",\"rule_id\":\"")
  buf.write_string(json_escape(self.rule_id))
  buf.write_string("\",\"rule_sha256\":\"")
  buf.write_string(json_escape(self.rule_sha256))
  buf.write_string("\",\"ruleset_sha256\":\"")
  buf.write_string(json_escape(self.ruleset_sha256))
  buf.write_string("\",\"schema_version\":\"")
  buf.write_string(json_escape(self.schema_version))
  buf.write_string("\",\"spec\":\"")
  buf.write_string(json_escape(self.spec))
  buf.write_string("\",\"spec_version\":\"")
  buf.write_string(json_escape(self.spec_version))
  buf.write_string("\",\"start_fuel\":")
  buf.write_string(self.start_fuel.to_string())
  buf.write_string(",\"support_profile\":\"")
  buf.write_string(json_escape(self.support_profile))
  buf.write_string("\",\"support_profile_sha256\":\"")
  buf.write_string(json_escape(self.support_profile_sha256))
  buf.write_string("\",\"tool\":\"")
  buf.write_string(json_escape(self.tool))
  buf.write_string("\"}")
  @utf8.encode(buf.to_string())
}

///|
/// 从证书字节解析出字段；任一处不合规即抛 [`CertError`] 并说明原因。
///
/// 校验顺序（第二轮基线 R-01 第 3 条）：
/// 1. 最大尺寸；
/// 2. 严格 UTF-8；
/// 3. 键集：未知键、重复键拒绝；
/// 4. 必填性：每个字段必须出现且非空；
/// 5. 取值：枚举、摘要长度、数值范围；
/// 6. 规范性：重新序列化后与载荷逐字节相同。
///
/// 第 6 步保证了“错误字段顺序、额外空白、多余转义”都无从通过。
pub fn parse_certificate_strict(bytes : Bytes) -> Certificate raise CertError {
  if bytes.length() > CERT_MAX_BYTES {
    raise CertError::CertTooLarge
  }
  let s = @utf8.decode(bytes.exact_view()) catch {
    _ => raise CertError::CertNotUtf8
  }
  match check_keys(s) {
    Some(reason) => raise CertError::CertNotCanonical(reason)
    None => ()
  }
  let cert = Certificate::{
    schema_version: require_str(s, "schema_version"),
    spec: require_str(s, "spec"),
    spec_version: require_str(s, "spec_version"),
    cost_model_id: require_str(s, "cost_model_id"),
    support_profile: require_str(s, "support_profile"),
    support_profile_sha256: require_hex64(s, "support_profile_sha256"),
    abi_version: require_str(s, "abi_version"),
    abi_sha256: require_hex64(s, "abi_sha256"),
    rule_id: require_hex(s, "rule_id", 16),
    rule_sha256: require_hex64(s, "rule_sha256"),
    dynamic_cost_sha256: require_hex64(s, "dynamic_cost_sha256"),
    policy_sha256: require_hex64(s, "policy_sha256"),
    ruleset_sha256: require_hex64(s, "ruleset_sha256"),
    enforcement: require_enum(s, "enforcement", ["strict", "bounded_lazy"]),
    policy: require_enum(s, "policy", ["eager", "lazy"]),
    emit: require_enum(s, "emit", ["inline", "call"]),
    start_fuel: require_nonneg_int(s, "start_fuel"),
    max_segment_cost: require_nonneg_int(s, "max_segment_cost"),
    max_overrun_fuel: require_nonneg_int(s, "max_overrun_fuel"),
    opcode_coverage: require_nonneg_int(s, "opcode_coverage"),
    charge_points: require_nonneg_int(s, "charge_points"),
    orig_sha256: require_hex64(s, "orig_sha256"),
    erased_sha256: require_hex64(s, "erased_sha256"),
    tool: require_str(s, "tool"),
  }
  // 第 6 步：规范性。能被解析成字段还不够，必须是唯一的规范写法。
  if cert.to_bytes() != bytes {
    raise CertError::CertNotCanonical(
      "payload is not the canonical form of its own fields",
    )
  }
  cert
}

///|
/// 宽松入口：解析失败返回 `None`。调用方需要原因时用
/// [`parse_certificate_strict`]。
pub fn parse_certificate(bytes : Bytes) -> Certificate? {
  let r = try parse_certificate_strict(bytes) catch {
    _ => return None
  } noraise {
    c => Some(c)
  }
  r
}

///|
/// 键是否以 `"key":` 的形式出现（与取值类型无关）。
fn key_present(s : String, key : String) -> Bool {
  match find_sub(s, "\"" + key + "\":") {
    Some(_) => true
    None => false
  }
}

///|
/// 取必填非空字符串字段。
///
/// “字段不存在”与“字段存在但类型不对”分开报：前者是缺字段，
/// 后者是取值非法（R-01 要求原因可区分，便于定位是哪一层挡住的）。
fn require_str(s : String, key : String) -> String raise CertError {
  match extract_string_field(s, key) {
    Some(v) => if v == "" { raise CertError::CertMissingField(key) } else { v }
    None =>
      if key_present(s, key) {
        raise CertError::CertBadField(key, "expected a string")
      } else {
        raise CertError::CertMissingField(key)
      }
  }
}

///|
/// 取必填整数（只允许十进制，可选负号）。
fn require_int(s : String, key : String) -> Int64 raise CertError {
  match extract_int_field(s, key) {
    Some(v) => v
    None =>
      if key_present(s, key) {
        raise CertError::CertBadField(key, "expected an integer")
      } else {
        raise CertError::CertMissingField(key)
      }
  }
}

///|
/// 取必填非负整数。
fn require_nonneg_int(s : String, key : String) -> Int64 raise CertError {
  let v = require_int(s, key)
  if v < 0L {
    raise CertError::CertBadField(key, "must be non-negative")
  }
  v
}

///|
/// 取枚举字段，值必须属于给定集合。
fn require_enum(
  s : String,
  key : String,
  allowed : Array[String],
) -> String raise CertError {
  let v = require_str(s, key)
  if allowed.contains(v) {
    v
  } else {
    raise CertError::CertBadField(key, v)
  }
}

///|
/// 取固定长度的十六进制串字段（小写、0-9a-f）。
fn require_hex(s : String, key : String, len : Int32) -> String raise CertError {
  let v = require_str(s, key)
  if v.length() != len || !is_lower_hex(v) {
    raise CertError::CertBadField(key, v)
  }
  v
}

///|
/// 取 64 字符的 SHA-256 十六进制摘要。
fn require_hex64(s : String, key : String) -> String raise CertError {
  require_hex(s, key, 64)
}

///|
/// 字符串是否为小写十六进制。
fn is_lower_hex(s : String) -> Bool {
  let mut i = 0
  while i < s.length() {
    let c = s[i].to_int()
    let ok = (c >= 0x30 && c <= 0x39) || (c >= 0x61 && c <= 0x66)
    if !ok {
      return false
    }
    i = i + 1
  }
  true
}

///|
/// 扫描 JSON 对象的键：每个键必须唯一且属于固定字段集。
///
/// 只识别 `"key":` 形态（键名后紧跟冒号），足以覆盖收据的扁平结构。
/// 返回 `None` 表示合规，`Some(原因)` 表示违规。
fn check_keys(s : String) -> String? {
  let seen : Array[String] = []
  let n = s.length()
  let mut i = 0
  while i < n {
    if s[i].to_int() == 0x22 {
      match find_char(s, i + 1, '"') {
        Some(end) => {
          let mut k = end + 1
          while k < n && is_json_ws(s[k]) {
            k = k + 1
          }
          if k < n && s[k].to_int() == 0x3A {
            let key = s[i + 1:end].to_owned()
            if !key_known(key) {
              return Some("unknown key: " + key)
            }
            if seen.contains(key) {
              return Some("duplicate key: " + key)
            }
            seen.push(key)
          }
          i = end + 1
        }
        None => return Some("unterminated string")
      }
    } else {
      i = i + 1
    }
  }
  None
}

///|
/// 键是否属于固定字段集。
fn key_known(key : String) -> Bool {
  for k in cert_keys() {
    if k == key {
      return true
    }
  }
  false
}

///|
/// JSON 中的空白字符。
fn is_json_ws(cu : UInt16) -> Bool {
  match cu.to_int() {
    0x20 | 0x09 | 0x0A | 0x0D => true
    _ => false
  }
}

///|
/// 抽取 `"key":"value"` 中的 value。
fn extract_string_field(s : String, key : String) -> String? {
  let needle = "\"" + key + "\":\""
  match find_sub(s, needle) {
    Some(start) => {
      let from = start + needle.length()
      match find_char(s, from, '"') {
        Some(end) => Some(s[from:end].to_owned())
        None => None
      }
    }
    None => None
  }
}

///|
/// 抽取 `"key":123` 中的整数值。
fn extract_int_field(s : String, key : String) -> Int64? {
  let needle = "\"" + key + "\":"
  match find_sub(s, needle) {
    Some(start) => {
      let mut from = start + needle.length()
      let mut v : Int64 = 0L
      let mut neg = false
      if from < s.length() && s[from].to_int() == 0x2D {
        neg = true
        from = from + 1
      }
      let mut any = false
      let mut overflow = false
      while from < s.length() {
        let c = s[from].to_int()
        if c < 0x30 || c > 0x39 {
          break
        }
        let d = (c - 0x30).to_int64()
        if neg {
          // Allow -9223372036854775808 cleanly without negating overflow.
          if v < (-9223372036854775807L - 1L + d) / 10L {
            overflow = true
          } else {
            v = v * 10L - d
          }
        } else if v > (9223372036854775807L - d) / 10L {
          overflow = true
        } else {
          v = v * 10L + d
        }
        from = from + 1
        any = true
      }
      if any && !overflow {
        Some(v)
      } else {
        None
      }
    }
    None => None
  }
}

///|
/// 子串查找，返回起始下标。
fn find_sub(s : String, needle : String) -> Int32? {
  if needle.length() == 0 {
    return Some(0)
  }
  let mut i = 0
  let limit = s.length() - needle.length()
  while i <= limit {
    let mut k = 0
    let mut ok = true
    while k < needle.length() {
      if s[i + k] != needle[k] {
        ok = false
        break
      }
      k = k + 1
    }
    if ok {
      return Some(i)
    }
    i = i + 1
  }
  None
}

///|
/// 从 `from` 起查找未转义字符，返回下标。
fn find_char(s : String, from : Int32, ch : Char) -> Int32? {
  let want = ch.to_int().to_uint16()
  let mut i = from
  while i < s.length() {
    if s[i].to_int() == 0x5C {
      i = i + 2
      continue
    }
    if s[i] == want {
      return Some(i)
    }
    i = i + 1
  }
  None
}

///|
/// RFC 8259 字符串转义（不含外层引号）。
///
/// 转义 `"`、`\` 与全部 C0 控制字符（`< 0x20`）；其余字符原样输出。
/// 全仓 JSON 与规范文本编码共用这一个实现。
pub fn json_escape(value : String) -> String {
  let b = StringBuilder()
  let hex = "0123456789abcdef"
  let n = value.length()
  let mut i = 0
  while i < n {
    let code = value[i].to_int()
    match code {
      0x22 => {
        b.write_string("\\\"")
        i = i + 1
      }
      0x5C => {
        b.write_string("\\\\")
        i = i + 1
      }
      0x08 => {
        b.write_string("\\b")
        i = i + 1
      }
      0x0C => {
        b.write_string("\\f")
        i = i + 1
      }
      0x0A => {
        b.write_string("\\n")
        i = i + 1
      }
      0x0D => {
        b.write_string("\\r")
        i = i + 1
      }
      0x09 => {
        b.write_string("\\t")
        i = i + 1
      }
      _ =>
        if code < 0x20 {
          b.write_string("\\u00")
          b.write_char(hex[code >> 4].to_int().unsafe_to_char())
          b.write_char(hex[code & 0x0F].to_int().unsafe_to_char())
          i = i + 1
        } else if code >= 0xD800 && code <= 0xDBFF {
          if i + 1 < n {
            let low = value[i + 1].to_int()
            if low >= 0xDC00 && low <= 0xDFFF {
              let cp = 0x10000 + ((code - 0xD800) << 10) + (low - 0xDC00)
              b.write_char(cp.unsafe_to_char())
              i = i + 2
            } else {
              b.write_string("\\u")
              b.write_char(hex[(code >> 12) & 0x0F].to_int().unsafe_to_char())
              b.write_char(hex[(code >> 8) & 0x0F].to_int().unsafe_to_char())
              b.write_char(hex[(code >> 4) & 0x0F].to_int().unsafe_to_char())
              b.write_char(hex[code & 0x0F].to_int().unsafe_to_char())
              i = i + 1
            }
          } else {
            b.write_string("\\u")
            b.write_char(hex[(code >> 12) & 0x0F].to_int().unsafe_to_char())
            b.write_char(hex[(code >> 8) & 0x0F].to_int().unsafe_to_char())
            b.write_char(hex[(code >> 4) & 0x0F].to_int().unsafe_to_char())
            b.write_char(hex[code & 0x0F].to_int().unsafe_to_char())
            i = i + 1
          }
        } else if code >= 0xDC00 && code <= 0xDFFF {
          b.write_string("\\u")
          b.write_char(hex[(code >> 12) & 0x0F].to_int().unsafe_to_char())
          b.write_char(hex[(code >> 8) & 0x0F].to_int().unsafe_to_char())
          b.write_char(hex[(code >> 4) & 0x0F].to_int().unsafe_to_char())
          b.write_char(hex[code & 0x0F].to_int().unsafe_to_char())
          i = i + 1
        } else {
          b.write_char(code.unsafe_to_char())
          i = i + 1
        }
    }
  }
  b.to_string()
}
