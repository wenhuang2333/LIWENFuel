///|
/// `liwenfuel.cert` 证书（LFS-1 §4.9、FR-14）。
///
/// 证书记录插桩口径与两级摘要，供验证器重算并比对（V4）。
/// 证书**不是数字签名**，不提供来源真实性（ADR-007）。
///
/// 键按字典序排列，值只含整数与小写十六进制串，保证确定性。
pub(all) struct Certificate {
  /// 规格版本
  spec : String
  /// 规格版本的显式数值字段（`spec` 的稳定别名，路线图 §3.3）
  spec_version : String
  /// 成本模型 ID（`cost-v1`，路线图 §3.3）
  cost_model_id : String
  /// 支持特性 profile（当前固定 `core-mvp`，路线图 §3.3）
  support_profile : String
  /// ABI 版本（I-01 收据字段）
  abi_version : String
  /// 成本表指纹（短，仅展示）
  rule_id : String
  /// 成本表完整摘要（SHA-256，64 位十六进制）；绑定与比对用它
  rule_sha256 : String
  /// 强制级别：`strict` / `bounded_lazy`
  enforcement : String
  /// 检查策略短标签（`eager` / `lazy`，兼容旧字段）
  policy : String
  /// 发射模式
  emit : String
  /// 初始燃料
  start_fuel : Int64
  /// 最大分段成本
  max_segment_cost : Int64
  /// 该策略下的最大超额执行成本（strict 段执行前的上界；bounded-lazy 的检查点间隔上界）
  max_overrun_fuel : Int64
  /// 覆盖的操作码数量（I-01 收据字段：指令覆盖摘要）
  opcode_coverage : Int64
  /// 计量点/检查点数量（I-01 收据字段：检查点完整性摘要）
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
/// 证书载荷的最大字节数（路线图 §3.3）。
///
/// 收据是固定字段集的 JSON，远小于 1 KiB。设上限可挡住"用超大 custom
/// section 拖垮解析"的输入；超限一律视为畸形。
pub const CERT_MAX_BYTES : Int = 8192

///|
/// 证书的全部字段键，供重复键检测使用（路线图 §3.3）。
fn cert_keys() -> Array[String] {
  [
    "abi_version", "charge_points", "cost_model_id", "emit", "enforcement",
    "erased_sha256", "max_overrun_fuel", "max_segment_cost", "opcode_coverage",
    "orig_sha256", "policy", "rule_id", "rule_sha256", "spec", "spec_version",
    "start_fuel", "support_profile", "tool",
  ]
}

///|
/// 把证书序列化为 UTF-8 JSON 字节（键按字典序）。
///
/// 键序：abi_version, charge_points, cost_model_id, emit, enforcement,
/// erased_sha256, max_overrun_fuel, max_segment_cost, opcode_coverage,
/// orig_sha256, policy, rule_id, rule_sha256, spec, spec_version, start_fuel,
/// support_profile, tool。
pub fn Certificate::to_bytes(self : Certificate) -> Bytes {
  let buf = StringBuilder()
  buf.write_string("{\"abi_version\":\"")
  buf.write_string(self.abi_version)
  buf.write_string("\",\"charge_points\":")
  buf.write_string(self.charge_points.to_string())
  buf.write_string(",\"cost_model_id\":\"")
  buf.write_string(self.cost_model_id)
  buf.write_string("\",\"emit\":\"")
  buf.write_string(self.emit)
  buf.write_string("\",\"enforcement\":\"")
  buf.write_string(self.enforcement)
  buf.write_string("\",\"erased_sha256\":\"")
  buf.write_string(self.erased_sha256)
  buf.write_string("\",\"max_overrun_fuel\":")
  buf.write_string(self.max_overrun_fuel.to_string())
  buf.write_string(",\"max_segment_cost\":")
  buf.write_string(self.max_segment_cost.to_string())
  buf.write_string(",\"opcode_coverage\":")
  buf.write_string(self.opcode_coverage.to_string())
  buf.write_string(",\"orig_sha256\":\"")
  buf.write_string(self.orig_sha256)
  buf.write_string("\",\"policy\":\"")
  buf.write_string(self.policy)
  buf.write_string("\",\"rule_id\":\"")
  buf.write_string(self.rule_id)
  buf.write_string("\",\"rule_sha256\":\"")
  buf.write_string(self.rule_sha256)
  buf.write_string("\",\"spec\":\"")
  buf.write_string(self.spec)
  buf.write_string("\",\"spec_version\":\"")
  buf.write_string(self.spec_version)
  buf.write_string("\",\"start_fuel\":")
  buf.write_string(self.start_fuel.to_string())
  buf.write_string(",\"support_profile\":\"")
  buf.write_string(self.support_profile)
  buf.write_string("\",\"tool\":\"")
  buf.write_string(self.tool)
  buf.write_string("\"}")
  @utf8.encode(buf.to_string())
}

///|
/// 从证书字节解析出字段（最小解析：不依赖 JSON 库）。
///
/// 路线图 §3.3 的规范编码要求在此落实：
/// - **最大尺寸**：超过 [`CERT_MAX_BYTES`] 直接拒绝；
/// - **UTF-8**：必须是合法 UTF-8，非法字节拒绝（不做有损替换）；
/// - **重复键**：同一键出现多次即拒绝；
/// - **未知键**：出现任何不属于固定字段集的键即拒绝。
///
/// 键序/取值/格式的规范性由 V4 的逐字节重序列化再兜一次底。
/// 返回完整证书；任一必需字段缺失或上述约束不满足返回 `None`。
pub fn parse_certificate(bytes : Bytes) -> Certificate? {
  if bytes.length() > CERT_MAX_BYTES {
    return None
  }
  let s = @utf8.decode(bytes.exact_view()) catch {
    _ => return None
  }
  if !keys_are_canonical(s) {
    return None
  }
  let rule_id = extract_string_field(s, "rule_id")
  let rule_sha256 = extract_string_field(s, "rule_sha256")
  let orig = extract_string_field(s, "orig_sha256")
  let erased = extract_string_field(s, "erased_sha256")
  let policy = extract_string_field(s, "policy")
  let emit = extract_string_field(s, "emit")
  let start_fuel = extract_int_field(s, "start_fuel")
  let max_seg = extract_int_field(s, "max_segment_cost")
  let max_overrun = extract_int_field(s, "max_overrun_fuel")
  match (rule_id, orig, erased, policy, emit, start_fuel, max_seg) {
    (Some(r), Some(o), Some(e), Some(p), Some(m), Some(sf), Some(ms)) =>
      Some({
        spec: extract_string_field(s, "spec").unwrap_or("LFS-1"),
        spec_version: extract_string_field(s, "spec_version").unwrap_or(""),
        cost_model_id: extract_string_field(s, "cost_model_id").unwrap_or(""),
        support_profile: extract_string_field(s, "support_profile").unwrap_or(""),
        abi_version: extract_string_field(s, "abi_version").unwrap_or(""),
        rule_id: r,
        rule_sha256: rule_sha256.unwrap_or(""),
        enforcement: extract_string_field(s, "enforcement").unwrap_or(""),
        policy: p,
        emit: m,
        start_fuel: sf,
        max_segment_cost: ms,
        max_overrun_fuel: max_overrun.unwrap_or(0L),
        opcode_coverage: extract_int_field(s, "opcode_coverage").unwrap_or(0L),
        charge_points: extract_int_field(s, "charge_points").unwrap_or(0L),
        orig_sha256: o,
        erased_sha256: e,
        tool: extract_string_field(s, "tool").unwrap_or(""),
      })
    _ => None
  }
}

///|
/// 扫描 JSON 对象的键：每个键必须唯一且属于固定字段集。
///
/// 只识别 `"key":` 形态（键名后紧跟冒号），足以覆盖收据的扁平结构。
fn keys_are_canonical(s : String) -> Bool {
  let seen : Array[String] = []
  let n = s.length()
  let mut i = 0
  while i < n {
    if s[i].to_int() == 0x22 {
      // 找到匹配的收尾引号
      match find_char(s, i + 1, '"') {
        Some(end) => {
          // 键名后必须是冒号（跳过空白）
          let mut k = end + 1
          while k < n && is_json_ws(s[k]) {
            k = k + 1
          }
          if k < n && s[k].to_int() == 0x3A {
            let key = s[i + 1:end].to_owned()
            if !key_known(key) {
              return false
            }
            if seen.contains(key) {
              return false
            }
            seen.push(key)
            i = end + 1
          } else {
            // 不是键（是普通字符串值），跳过它
            i = end + 1
          }
        }
        None => return false
      }
    } else {
      i = i + 1
    }
  }
  true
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
      while from < s.length() {
        let c = s[from].to_int()
        if c < 0x30 || c > 0x39 {
          break
        }
        v = v * 10L + Int64::from_int(c - 0x30)
        from = from + 1
        any = true
      }
      if any {
        Some(if neg { -v } else { v })
      } else {
        None
      }
    }
    None => None
  }
}

///|
/// 子串查找，返回起始下标。
fn find_sub(s : String, needle : String) -> Int? {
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
/// 从 `from` 起查找字符，返回下标。
fn find_char(s : String, from : Int, ch : Char) -> Int? {
  let want = ch.to_int().to_uint16()
  let mut i = from
  while i < s.length() {
    if s[i] == want {
      return Some(i)
    }
    i = i + 1
  }
  None
}
