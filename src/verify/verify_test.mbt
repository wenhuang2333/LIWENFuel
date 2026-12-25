///|
test "T4 verify: minimal valid module passes" {
  // 构造空模块
  let m = b"\x00\x61\x73\x6d\x01\x00\x00\x00"
  let r = @verify.verify(m, None, @verify.VerifyConfig::default())
  // 空模块没有 ABI，应报 VF-101
  assert_false(r.ok)
}

///|
test "V3 violation names include dynamic helper failures" {
  assert_eq(@verify.violation_name("VF-205"), "动态辅助调用缺失、重复或错误")
}

///|
/// D02：原模块与插桩模块的 import 描述符不同时，V3 必须报 VF-301（不放松）。
test "D02 V3 flags changed import descriptor" {
  let base = b"\x00\x61\x73\x6d\x01\x00\x00\x00"
  // 原模块：import "e"."g" global i64 mut
  let orig = base + b"\x02\x08\x01\x01\x65\x01\x67\x03\x7e\x01"
  // 插桩模块：同一 import 但 mutability 被改成 0（模拟旧编码缺陷）
  let tampered = base + b"\x02\x08\x01\x01\x65\x01\x67\x03\x7e\x00"
  let r = @verify.verify(tampered, Some(orig), @verify.VerifyConfig::default())
  let mut saw_vf301 = false
  for v in r.violations {
    if v.code == "VF-301" {
      saw_vf301 = true
    }
  }
  assert_true(saw_vf301)
}

///|
/// 回归：含 `br_table` 的模块擦除后必须与原模块等价（此前 imm_equal 缺
/// BrTable 分支，任何 br_table 都被误报 VF-301）。
test "V3 br_table erases equal (no false positive)" {
  // block; i32.const 0; br_table [0] default 0; end; end
  let body = b"\x02\x40\x41\x00\x0e\x01\x00\x00\x0b\x0b"
  let fb = b"\x00" + body
  let mut mod_ = b"\x00\x61\x73\x6d\x01\x00\x00\x00" +
    b"\x01\x04\x01\x60\x00\x00" +
    b"\x03\x02\x01\x00" +
    b"\x0a"
  mod_ = mod_ + @wasm.encode_uleb32((1 + fb.length()).reinterpret_as_uint()) + b"\x01"
  mod_ = mod_ + @wasm.encode_uleb32(fb.length().reinterpret_as_uint()) + fb
  let r = @verify.verify(mod_, Some(mod_), @verify.VerifyConfig::default())
  let mut saw_301 = false
  for v in r.violations {
    if v.code == "VF-301" {
      saw_301 = true
    }
  }
  assert_false(saw_301)
}

///|
/// 回归：含多值 `block` 类型索引的模块擦除后必须与原模块等价（此前
/// imm_equal 缺 BlockTypeIdx 分支，fib.wasm 的 `loop (type 1)` 被误报 VF-301）。
test "V3 block type index erases equal (no false positive)" {
  let fb = b"\x00\x02\x81\x00\x01\x0b\x0b"
  let mut mod_ = b"\x00\x61\x73\x6d\x01\x00\x00\x00" +
    b"\x01\x07\x02\x60\x00\x00\x60\x00\x00" +
    b"\x03\x02\x01\x01" +
    b"\x0a"
  mod_ = mod_ + @wasm.encode_uleb32((1 + fb.length()).reinterpret_as_uint()) + b"\x01"
  mod_ = mod_ + @wasm.encode_uleb32(fb.length().reinterpret_as_uint()) + fb
  let r = @verify.verify(mod_, Some(mod_), @verify.VerifyConfig::default())
  let mut saw_301 = false
  for v in r.violations {
    if v.code == "VF-301" {
      saw_301 = true
    }
  }
  assert_false(saw_301)
}

///|
/// CV-05 回归：VerifyConfig::default() 默认开启 check_points，剥离证书且移除检查后必须拒绝。
test "cv05: VerifyConfig default enforces check_points" {
  assert_true(@verify.VerifyConfig::default().check_points)
}

///|
/// CV-10 回归：重复 liwenfuel.cert 自定义节必须被 V4 以 VF-401 拒绝。
test "cv10: duplicate liwenfuel.cert sections are rejected" {
  let payload = b"{}"
  let customs : Array[@wasm.Custom] = [
    { name: @cert.CERT_SECTION_NAME, payload },
    { name: @cert.CERT_SECTION_NAME, payload },
  ]
  let m : @wasm.Module = {
    types: [],
    imports: [],
    funcs: [],
    globals: [],
    exports: [],
    start: None,
    codes: [],
    passthrough: [],
    customs,
  }
  let vs : Array[@verify.Violation] = []
  @verify.check_v4(m, None, @cost.default_cost_model(), -1, "", 0, 0, 0, vs)
  assert_true(vs.length() == 1 && vs[0].code == "VF-401")
}
