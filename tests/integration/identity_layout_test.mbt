///|
/// `metering-layout-v1` 的结构身份必须与真实插桩追加的 ABI 一致。
///
/// 描述文本在 `src/identity` 中固定；这里对空模块执行一次插桩，核对
/// 类型、函数、全局和导出的追加块。任何布局改动都会让测试失败，
/// 迫使发布者同时更新布局身份。
test "instrumented ABI matches the published metering layout" {
  let seed = build_module(b"\x0b", false, false, "run")
  let res = @instrument.instrument(seed, @instrument.Config::default()) catch {
    e => abort("instrument failed: " + e.describe())
  }
  let before = @wasm.decode_module(seed) catch {
    e => abort("decode seed failed: " + e.describe())
  }
  let after = @wasm.decode_module(res.bytes) catch {
    e => abort("decode output failed: " + e.describe())
  }
  assert_eq(after.types.length(), before.types.length() + 6)
  assert_eq(after.funcs.length(), before.funcs.length() + 7)
  assert_eq(after.globals.length(), before.globals.length() + 2)
  assert_eq(after.exports.length(), before.exports.length() + 3)
  let t_base = before.types.length()
  let expected_types : Array[Bytes] = [
    b"\x60\x00\x00",
    b"\x60\x00\x01\x7e",
    b"\x60\x01\x7e\x00",
    b"\x60\x00\x01\x7f",
    b"\x60\x01\x7f\x01\x7f",
    b"\x60\x03\x7f\x7f\x7f\x03\x7f\x7f\x7f",
  ]
  for i in 0..<6 {
    let got = after.types[t_base + i]
    let want = expected_types[i]
    assert_eq(got.length(), want.length())
    for j in 0..<want.length() {
      assert_eq(got[j], want[j])
    }
  }
  let f_base = before.funcs.length()
  for i in 0..<7 {
    let want = if i < 6 { t_base + i } else { t_base + 5 }
    assert_eq(after.funcs[f_base + i], want)
  }
  let g_base = before.globals.length()
  assert_eq(after.globals[g_base][0], b'\x7e')
  assert_eq(after.globals[g_base][1], b'\x01')
  assert_eq(after.globals[g_base][2], b'\x42')
  assert_eq(after.globals[g_base + 1][0], b'\x7f')
  assert_eq(after.globals[g_base + 1][1], b'\x01')
  assert_eq(after.globals[g_base + 1][2], b'\x41')
  let e_base = before.exports.length()
  let suffixes = ["fuel_get", "fuel_set", "status"]
  for i in 0..<3 {
    assert_eq(after.exports[e_base + i].name, "__lf_" + suffixes[i])
    assert_eq(after.exports[e_base + i].kind, 0x00)
  }
  assert_true(@identity.metering_layout_canonical().contains("function|fuel_set|2"))
}
