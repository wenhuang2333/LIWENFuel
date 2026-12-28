///|
/// LIWENFuel 统一错误类型。
///
/// 错误码对照 DOC-06 §6.6：
/// - LF-E001 Malformed：二进制格式错误
/// - LF-E002 Unsupported：不支持的特性或操作码
/// - LF-E003 ExportCollision：导出名冲突
/// - LF-E004 CostModel：成本表非法或不完备
/// - LF-E005 LimitExceeded：超过输入上限
/// - LF-E900 Internal：内部不变量被破坏
pub(all) suberror LfError {
  /// LF-E001 二进制格式错误，附带原因与字节偏移
  Malformed(String, Int32)
  /// LF-E002 不支持的特性，附带特性名与字节偏移
  Unsupported(String, Int32)
  /// LF-E003 导出名冲突，附带冲突名称
  ExportCollision(String)
  /// LF-E004 成本表非法，附带原因
  CostModel(String)
  /// LF-E005 超过输入上限，附带限制名
  LimitExceeded(String)
  /// LF-E900 内部不变量被破坏，附带函数索引与说明
  Internal(Int32, String)
}

///|
/// 错误码（LF-E001 等），供 CLI 退出码映射与 JSON 报告使用。
pub fn LfError::code(self : LfError) -> String {
  match self {
    LfError::Malformed(_, _) => "LF-E001"
    LfError::Unsupported(_, _) => "LF-E002"
    LfError::ExportCollision(_) => "LF-E003"
    LfError::CostModel(_) => "LF-E004"
    LfError::LimitExceeded(_) => "LF-E005"
    LfError::Internal(_, _) => "LF-E900"
  }
}

///|
/// 人类可读的原因描述，不含错误码。
pub fn LfError::reason(self : LfError) -> String {
  match self {
    LfError::Malformed(r, _) => r
    LfError::Unsupported(r, _) => r
    LfError::ExportCollision(r) => r
    LfError::CostModel(r) => r
    LfError::LimitExceeded(r) => r
    LfError::Internal(_, r) => r
  }
}

///|
/// 字节偏移；无偏移概念的错误返回 -1。
pub fn LfError::offset(self : LfError) -> Int32 {
  match self {
    LfError::Malformed(_, off) => off
    LfError::Unsupported(_, off) => off
    LfError::ExportCollision(_) => -1
    LfError::CostModel(_) => -1
    LfError::LimitExceeded(_) => -1
    LfError::Internal(_, _) => -1
  }
}

///|
/// 诊断行：`LF-E001 Malformed: <reason> (at byte 0x1234)`。
pub fn LfError::describe(self : LfError) -> String {
  let off = self.offset()
  if off < 0 {
    self.code() + " " + self.reason()
  } else {
    self.code() + " " + self.reason() + " (at byte 0x" + hex_of(off) + ")"
  }
}

///|
/// 把非负整数写成小写十六进制，不带 `0x` 前缀。
pub fn hex_of(v : Int32) -> String {
  let chars : Array[Char] = [
    '0', '1', '2', '3', '4', '5', '6', '7', '8', '9', 'a', 'b', 'c', 'd', 'e', 'f',
  ]
  if v == 0 {
    return "0"
  }
  let tmp = []
  let mut n = v
  while n > 0 {
    tmp.push(chars[n % 16])
    n = n / 16
  }
  let rev = []
  let mut i = tmp.length() - 1
  while i >= 0 {
    rev.push(tmp[i])
    i = i - 1
  }
  String::from_array(rev)
}

///|
/// 空字节串的 SHA-256 摘要（占位用；真正的擦除摘要由 cmd 侧计算）。
pub fn empty_sha256() -> String {
  ""
}
