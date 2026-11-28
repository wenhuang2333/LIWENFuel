///|
/// 解析十进制 i64（可带一个前导 `-`）。
///
/// 这个函数不属于子进程适配器，放在跨目标可编译的文件里：集成测试在
/// wasm / js 后端也会用它在环境变量里读模糊测试的迭代次数。此前它位于
/// `adapter.mbt`（仅 native），导致 `moon test --target wasm tests/integration`
/// 编译失败——旧门禁的 `|| true` 把这次失败吞掉了（G-01）。
pub fn parse_decimal_i64(s : String) -> Int64? {
  let mut v : Int64 = 0L
  let mut i = 0
  let mut neg = false
  if s.length() > 0 && s[0].to_int() == 0x2D {
    neg = true
    i = 1
  }
  if i >= s.length() {
    return None
  }
  while i < s.length() {
    let c = s[i].to_int()
    if c < 0x30 || c > 0x39 {
      return None
    }
    v = v * 10L + (c - 0x30).to_int64()
    i = i + 1
  }
  Some(if neg { -v } else { v })
}
