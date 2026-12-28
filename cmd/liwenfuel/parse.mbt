///|
/// 与 `fragments.mbt` / `spec` 一致的燃料上限（2^62 - 1）。
pub const FUEL_MAX : Int64 = 4611686018427387903L

///|
/// `opt-v1` 有界合并松弛上限（直接复用 `src/policy` 规范常量）。
pub const MAX_COALESCE_SLACK : Int64 = @policy.MAX_COALESCE_SLACK

///|
/// 严格解析带符号十进制 `Int64`，拒绝空串、非数字与溢出。
/// 用负数累加，确保 `INT64_MIN`（-9223372036854775808）不会在中间溢出。
pub fn parse_i64_checked(s : String) -> Int64? {
  if s.length() == 0 {
    return None
  }
  let mut i = 0
  let mut neg = false
  if s[0].to_int() == 0x2D { // '-'
    neg = true
    i = 1
  }
  if i >= s.length() {
    return None
  }
  let mut v : Int64 = 0L
  while i < s.length() {
    let c = s[i].to_int()
    if c < 0x30 || c > 0x39 {
      return None
    }
    let d = (c - 0x30).to_int64()
    if v < -922337203685477580L || (v == -922337203685477580L && d > 8L) {
      return None
    }
    v = v * 10L - d
    i = i + 1
  }
  if neg {
    Some(v)
  } else if v == -9223372036854775808L {
    None
  } else {
    Some(-v)
  }
}

///|
/// 解析十进制 i64。失败或溢出抛用法错误。
pub fn parse_i64(s : String) -> Int64 raise UsageError {
  match parse_i64_checked(s) {
    Some(v) => v
    None =>
      raise UsageError(
        "invalid i64 (not a decimal integer or out of range): " + s,
      )
  }
}

///|
/// 解析十进制 i32。失败或越界抛用法错误。
pub fn parse_i32(s : String) -> Int32 raise UsageError {
  let v = parse_i64(s)
  if v < -2147483648L || v > 2147483647L {
    raise UsageError("i32 out of range: " + s)
  }
  v.to_int()
}

///|
/// 解析带范围约束的十进制 i64。
pub fn parse_bounded_i64(
  s : String,
  flag : String,
  min : Int64,
  max : Int64,
) -> Int64 raise UsageError {
  let v = parse_i64(s)
  if v < min {
    if min == 0L {
      raise UsageError(flag + " must be non-negative")
    }
    raise UsageError(flag + " must be >= " + min.to_string())
  }
  if v > max {
    raise UsageError(flag + " exceeds maximum " + max.to_string())
  }
  v
}

///|
/// 解析非负十进制 i32。
pub fn parse_nonneg_i32(s : String, flag : String) -> Int32 raise UsageError {
  parse_bounded_i64(s, flag, 0L, 2147483647L).to_int()
}
