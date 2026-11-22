///|
/// NFR-02：同一输入在四后端得到逐字节相同的插桩输出。
///
/// 该测试本身在每个后端跑一次；证据由 `script/check.sh` 汇总各后端的
/// 摘要是否相同（见 docs/evidence/check-summary.md）。
test "NFR-02 golden digest is stable across backends" {
  let input = build_module(
    b"\x02\x40\x03\x40\x41\x01\x41\x02\x6a\x1a\x0c\x00\x0b\x0b\x41\x07\x0b",
    false,
    false,
    "run",
  )
  let out = @instrument.instrument(input, @instrument.Config::default())
  // 打印摘要，供 check.sh 汇总比对
  println("GOLDEN_SHA256=" + @cert.sha256_hex(out.bytes))
  println("GOLDEN_BYTES=" + out.bytes.length().to_string())
  assert_true(out.bytes.length() > 0)
}
