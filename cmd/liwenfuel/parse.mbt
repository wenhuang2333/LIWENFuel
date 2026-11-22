///|
/// 解析十进制 i64。失败抛用法错误。
pub fn parse_i64(s : String) -> Int64 raise UsageError {
  let mut v : Int64 = 0L
  let mut i = 0
  let mut neg = false
  if s.length() > 0 && s[0] == 0x2D { // '-'
    neg = true
    i = 1
  }
  if i >= s.length() {
    raise UsageError("not a number: " + s)
  }
  while i < s.length() {
    let c = s[i].to_int()
    if c < 0x30 || c > 0x39 {
      raise UsageError("not a number: " + s)
    }
    v = v * 10L + Int64::from_int(c - 0x30)
    i = i + 1
  }
  if neg {
    -v
  } else {
    v
  }
}

///|
/// 解析十进制 i32。失败抛用法错误。
pub fn parse_i32(s : String) -> Int raise UsageError {
  let v = parse_i64(s)
  v.to_int()
}
