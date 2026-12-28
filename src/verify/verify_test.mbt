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
  assert_eq(
    @verify.violation_name("VF-205"),
    "动态辅助调用缺失、重复或错误",
  )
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
  mod_ = mod_ +
    @wasm.encode_uleb32((1 + fb.length()).reinterpret_as_uint()) +
    b"\x01"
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
  mod_ = mod_ +
    @wasm.encode_uleb32((1 + fb.length()).reinterpret_as_uint()) +
    b"\x01"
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
    { name: @cert.CERT_SECTION_NAME, payload, },
    { name: @cert.CERT_SECTION_NAME, payload, },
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

///|
/// 构造带完整 ABI 导出的最小 LFS-1 测试模块，便于黑盒测试 V1/V3 检查。
fn make_minimal_lfs1_module(
  fuel_init : Int64,
  mem_payload : Bytes?,
) -> @wasm.Module {
  let passthrough : Array[(Int32, Bytes)] = match mem_payload {
    Some(p) => [(@wasm.SEC_MEMORY, p)]
    None => []
  }
  let empty_body : @wasm.FuncBody = { locals: [], instrs: [], }
  let g_fuel = b"\x7e\x01\x42" + @wasm.encode_sleb64(fuel_init) + b"\x0b"
  let g_status = b"\x7f\x01\x41\x00\x0b"
  {
    types: [
      b"\x60\x00\x01\x7e", // 0: () -> i64
       b"\x60\x01\x7e\x00", // 1: (i64) -> ()
       b"\x60\x00\x01\x7f", // 2: () -> i32
       b"\x60\x00\x00", // 3: () -> ()
    ],
    imports: [],
    funcs: [3, 3, 3, 3, 0, 1, 2],
    globals: [g_fuel, g_status],
    exports: [
      { name: "__lf_fuel_get", kind: 0x00, index: 4, },
      { name: "__lf_fuel_set", kind: 0x00, index: 5, },
      { name: "__lf_status", kind: 0x00, index: 6, },
    ],
    start: None,
    codes: [
      empty_body, empty_body, empty_body, empty_body, empty_body, empty_body, empty_body,
    ],
    passthrough,
    customs: [],
  }
}

///|
/// P0-2 回归：check_v3 必须拒绝客体函数体直接 call 或 ref.func 任何 ABI 辅助函数（VF-302）。
test "p0-2: check_v3 rejects guest call and ref.func to ABI helpers" {
  let m = make_minimal_lfs1_module(100L, None)
  let abi = @verify.identify_abi(m, "__lf_")
  let orig : @wasm.Module = {
    types: [b"\x60\x00\x00"],
    imports: [],
    funcs: [0],
    globals: [],
    exports: [],
    start: None,
    codes: [{ locals: [], instrs: [], }],
    passthrough: [],
    customs: [],
  }
  let bad_body : Array[@wasm.Instr] = [
    {
      opcode: 0x10,
      name: "call",
      imm: @wasm.Imm::Idx(abi.fuel_set),
      offset: 0,
    },
    {
      opcode: 0xD2,
      name: "ref.func",
      imm: @wasm.Imm::Idx(abi.exhaust_func),
      offset: 2,
    },
  ]
  let vs : Array[@verify.Violation] = []
  @verify.check_v3(orig, m, [bad_body], abi, vs)
  let mut vf302 = 0
  for v in vs {
    if v.code == "VF-302" {
      vf302 = vf302 + 1
    }
  }
  assert_eq(vf302, 2)
}

///|
/// P0-3 回归：自定义成本模型导致分段成本或超额路径累加超过 i32::MAX 时必须 fail-closed。
test "p0-3: segment cost and overrun addition overflow fail closed" {
  let overflow_cm = @cost.default_cost_model().with_cost(0x01, 2000000000)
  let instrs : Array[@wasm.Instr] = [
    { opcode: 0x01, name: "nop", imm: @wasm.Imm::None, offset: 0, },
    { opcode: 0x01, name: "nop", imm: @wasm.Imm::None, offset: 1, },
    { opcode: 0x0B, name: "end", imm: @wasm.Imm::None, offset: 2, },
  ]
  let scan = @verify.scan_function(instrs, overflow_cm, 0, 0, 1, 2, [3, 4, 5])
  assert_eq(scan.segments.length(), 1)
  assert_eq(scan.segments[0].cost, -1)
  assert_eq(scan.max_segment_cost, -1)
  let vs : Array[@verify.Violation] = []
  @verify.check_v2(scan, 0, @verify.VerifyConfig::default(), vs)
  let mut saw_202 = false
  for v in vs {
    if v.code == "VF-202" {
      saw_202 = true
    }
  }
  assert_true(saw_202)
  assert_eq(@verify.recompute_max_overrun([scan], true), -1)

  // 单段未溢出，但两段之和 1_500_000_000 + 1_500_000_000 超过 i32::MAX。
  let sum_cm = @cost.default_cost_model()
    .with_cost(0x04, 1500000000)
    .with_cost(0x01, 1500000000)
  let sum_instrs : Array[@wasm.Instr] = [
    { opcode: 0x04, name: "if", imm: @wasm.Imm::BlockType(b'\x40'), offset: 0, },
    { opcode: 0x01, name: "nop", imm: @wasm.Imm::None, offset: 2, },
    { opcode: 0x0B, name: "end", imm: @wasm.Imm::None, offset: 3, },
    { opcode: 0x0B, name: "end", imm: @wasm.Imm::None, offset: 4, },
  ]
  let sum_scan = @verify.scan_function(sum_instrs, sum_cm, 0, 0, 1, 2, [3, 4, 5])
  assert_eq(@verify.recompute_max_overrun([sum_scan], true), -1)
}

///|
/// P1-3 回归：超长顺序分段链由迭代 DFS 计算 overrun，不得爆栈。
test "p1-3: recompute_max_overrun handles deep sequential chain iteratively" {
  let cm = @cost.default_cost_model().with_cost(0x02, 0).with_cost(0x01, 1)
  let instrs : Array[@wasm.Instr] = []
  let mut k = 0
  while k < 1500 {
    instrs.push({
      opcode: 0x02,
      name: "block",
      imm: @wasm.Imm::BlockType(b'\x40'),
      offset: k * 3,
    })
    instrs.push({
      opcode: 0x01,
      name: "nop",
      imm: @wasm.Imm::None,
      offset: k * 3 + 1,
    })
    instrs.push({
      opcode: 0x0B,
      name: "end",
      imm: @wasm.Imm::None,
      offset: k * 3 + 2,
    })
    k = k + 1
  }
  instrs.push({ opcode: 0x0B, name: "end", imm: @wasm.Imm::None, offset: 4500, })
  let scan = @verify.scan_function(instrs, cm, 0, 0, 1, 2, [3, 4, 5])
  assert_eq(@verify.recompute_max_overrun([scan], true), 1500)
}

///|
/// P2-1 & P3 回归：check_v1 拒绝 shared 内存（VF-101）与超过 2^62-1 的 G_FUEL 初值（VF-105）。
test "p2-1/p3: check_v1 rejects shared memory and G_FUEL above FUEL_MAX" {
  let m = make_minimal_lfs1_module(
    4611686018427387904L,
    Some(b"\x01\x03\x01\x02"),
  )
  let abi = @verify.identify_abi(m, "__lf_")
  let vs : Array[@verify.Violation] = []
  @verify.check_v1(m, abi, vs)
  let mut saw_shared = false
  let mut saw_fuel_max = false
  for v in vs {
    if v.code == "VF-101" && v.message.contains("shared") {
      saw_shared = true
    }
    if v.code == "VF-105" && v.message.contains("2^62 - 1") {
      saw_fuel_max = true
    }
  }
  assert_true(saw_shared)
  assert_true(saw_fuel_max)
}

///|
/// P2-3 回归：loop 后紧跟零成本指令与 block 时不得丢失环头标记；空 loop 结束后的指令不得误标为环头。
test "p2-3: rescan preserves loop_head across zero-cost nop and block" {
  let cm = @cost.default_cost_model()
    .with_cost(0x01, 0)
    .with_cost(0x02, 0)
    .with_cost(0x03, 0)
    .with_cost(0x41, 1)
  let instrs : Array[@wasm.Instr] = [
    {
      opcode: 0x03,
      name: "loop",
      imm: @wasm.Imm::BlockType(b'\x40'),
      offset: 0,
    },
    { opcode: 0x01, name: "nop", imm: @wasm.Imm::None, offset: 2, },
    {
      opcode: 0x02,
      name: "block",
      imm: @wasm.Imm::BlockType(b'\x40'),
      offset: 3,
    },
    { opcode: 0x41, name: "i32.const", imm: @wasm.Imm::I32(1), offset: 5, },
    { opcode: 0x0C, name: "br", imm: @wasm.Imm::Idx(1), offset: 7, },
    { opcode: 0x0B, name: "end", imm: @wasm.Imm::None, offset: 9, },
    { opcode: 0x0B, name: "end", imm: @wasm.Imm::None, offset: 10, },
  ]
  let scan = @verify.scan_function(instrs, cm, 0, 0, 1, 2, [3, 4, 5])
  assert_true(scan.segments.length() >= 1)
  assert_eq(scan.segments[0].start, 3)
  assert_true(scan.segments[0].is_loop_head)

  // 空 loop 结束后的指令不得被标为环头。
  let empty_loop : Array[@wasm.Instr] = [
    {
      opcode: 0x03,
      name: "loop",
      imm: @wasm.Imm::BlockType(b'\x40'),
      offset: 0,
    },
    { opcode: 0x01, name: "nop", imm: @wasm.Imm::None, offset: 2, },
    { opcode: 0x0B, name: "end", imm: @wasm.Imm::None, offset: 3, },
    { opcode: 0x41, name: "i32.const", imm: @wasm.Imm::I32(1), offset: 4, },
    { opcode: 0x0B, name: "end", imm: @wasm.Imm::None, offset: 6, },
  ]
  let scan2 = @verify.scan_function(empty_loop, cm, 0, 0, 1, 2, [3, 4, 5])
  assert_eq(scan2.segments.length(), 1)
  assert_false(scan2.segments[0].is_loop_head)
}
