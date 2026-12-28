///|
/// R-02 回归：零成本入口前缀不得吞掉入口检查（2026-11-26 评审）。
///
/// 函数体 `block; i32.const 0; drop; end; i32.const 7; end`：`block` 的静态
/// 成本为 0，入口分段因此被丢弃。旧实现让这个函数在零预算下整段执行且没有
/// 任何检查；现在入口检查独立存在，且 `max_overrun_fuel` 覆盖从入口到函数
/// 末尾的完整路径（2 + 1 = 3），而不是 0。

///|
fn lazy_cfg() -> @instrument.Config {
  {
    policy: @instrument.Policy::BoundedLazy,
    emit: @instrument.Emit::Inline,
    start_fuel: 100000000L,
    prefix: "__lf_",
    dynamic: @instrument.DynamicMode::Helper,
    keep_debug: false,
    cert: true,
  }
}

///|
test "R-02: zero-cost entry prefix keeps the entry check" {
  let input = build_module(
    b"\x02\x40\x41\x00\x1a\x0b\x41\x07\x0b", false, false, "run",
  )
  let out = @instrument.instrument(input, lazy_cfg())
  // 证书声明的超额上界必须从入口检查点算起，覆盖整个零成本前缀之后的路径。
  let m = @wasm.decode_module(out.bytes)
  let mut overrun : Int64 = -1L
  let mut points : Int64 = 0L
  for c in m.customs {
    if c.name == "liwenfuel.cert" {
      match @cert.parse_certificate(c.payload) {
        Some(p) => {
          overrun = p.max_overrun_fuel
          points = p.charge_points
        }
        None => abort("certificate must parse")
      }
    }
  }
  assert_eq(overrun, 3L)
  assert_eq(points, 3L)
  let r = @verify.verify(
    out.bytes,
    Some(input),
    @verify.VerifyConfig::default(),
  )
  for v in r.violations {
    println("VIOL " + v.code + " " + v.message)
  }
  assert_true(r.ok)
}

///|
test "R-02: deleting the entry check is rejected (VF-204)" {
  let input = build_module(
    b"\x02\x40\x41\x00\x1a\x0b\x41\x07\x0b", false, false, "run",
  )
  let out = @instrument.instrument(input, lazy_cfg())
  let m = @wasm.decode_module(out.bytes)
  let instrs = m.codes[0].instrs
  // 入口检查是位置 0 上的 6 条 S-LAZY 检查点：23 / 42 0 / 53 / 04 / 10 / 0B。
  assert_true(instrs.length() > 6)
  assert_eq(instrs[0].opcode, 0x23)
  assert_eq(instrs[2].opcode, 0x53)
  let kept : Array[@wasm.Instr] = []
  let mut i = 6
  while i < instrs.length() {
    kept.push(instrs[i])
    i = i + 1
  }
  let mutated = replace_func0(m, kept)
  let r = @verify.verify(mutated, Some(input), @verify.VerifyConfig::default())
  let mut hit = false
  for v in r.violations {
    if v.code == "VF-204" {
      hit = true
    }
  }
  assert_true(hit)
}

///|
/// 零成本的 `loop` 前缀同样不能吞掉环头检查。
test "R-02: zero-cost loop prefix keeps the loop-head check" {
  // loop; block; end; br 0; end; end
  let input = build_module(
    b"\x03\x40\x02\x40\x0b\x0c\x00\x0b\x0b", false, false, "run",
  )
  let out = @instrument.instrument(input, lazy_cfg())
  let r = @verify.verify(
    out.bytes,
    Some(input),
    @verify.VerifyConfig::default(),
  )
  for v in r.violations {
    println("VIOL " + v.code + " " + v.message)
  }
  assert_true(r.ok)
}
