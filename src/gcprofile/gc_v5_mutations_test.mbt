///|
/// `gc-restricted-2` 独立验证器（V5）的安全变异杀伤矩阵。
///
/// 每个用例先 `gc_instrument_v2` 生成合规模块，再做一处定向篡改，
/// 断言 `verify_v2(..., check_gc=true)` 报出对应 VF 码。

///|
fn gm_input() -> Bytes {
  Bytes::from_array([
    0x00, 0x61, 0x73, 0x6d, 0x01, 0x00, 0x00, 0x00, 0x01, 0x04, 0x01, 0x60, 0x00,
    0x00, 0x03, 0x02, 0x01, 0x00, 0x0a, 0x0a, 0x01, 0x08, 0x00, 0xd0, 0x70, 0xfb,
    0x14, 0x70, 0x1a, 0x0b,
  ])
}

///|
fn gm_runtime_input() -> Bytes {
  Bytes::from_array([
    0x00, 0x61, 0x73, 0x6d, 0x01, 0x00, 0x00, 0x00, 0x01, 0x04, 0x01, 0x60, 0x00,
    0x00, 0x03, 0x02, 0x01, 0x00, 0x0a, 0x0c, 0x01, 0x0a, 0x01, 0x01, 0x7f, 0x20,
    0x00, 0xfb, 0x06, 0x00, 0x1a, 0x0b,
  ])
}

///|
fn gm_policy() -> @cost.PolicyIdentity {
  @cost.PolicyIdentity::{
    schema_version: @cost.POLICY_V1_SCHEMA_VERSION,
    fuel: None,
    memory_quota: None,
    table_quota: None,
    stack_depth: None,
    determinism: None,
    capability: None,
    opt: None,
    trace: None,
  }
}

///|
fn gm_i64(v : Int64) -> @wasm.Instr {
  {
    opcode: 0x42,
    name: @wasm.opcode_name(0x42),
    imm: @wasm.Imm::I64(v),
    offset: -1,
  }
}

///|
fn gm_insert_many(
  instrs : Array[@wasm.Instr],
  pos : Int32,
  extra : Array[@wasm.Instr],
) -> Array[@wasm.Instr] {
  let out : Array[@wasm.Instr] = []
  let mut i = 0
  while i < instrs.length() {
    if i == pos {
      for e in extra {
        out.push(e)
      }
    }
    out.push(instrs[i])
    i = i + 1
  }
  out
}

///|
fn gm_remove(
  instrs : Array[@wasm.Instr],
  pos : Int32,
  count : Int32,
) -> Array[@wasm.Instr] {
  let out : Array[@wasm.Instr] = []
  let mut i = 0
  while i < instrs.length() {
    if i < pos || i >= pos + count {
      out.push(instrs[i])
    }
    i = i + 1
  }
  out
}

///|
fn gm_mutate(
  input : Bytes,
  edit : (@wasm.Module) -> Unit,
) -> @verify_v2.VerifyV2Report raise {
  let (metered, _) = @gcprofile.gc_instrument_v2(input)
  let m = @wasm.decode_module_gc_v2(metered)
  edit(m)
  let out = @wasm.encode_module(m)
  @verify_v2.verify_v2(out, Some(input), gm_policy(), None, true)
}

///|
fn gm_expect(
  label : String,
  report : @verify_v2.VerifyV2Report,
  code : String,
) -> Unit raise {
  if report.ok {
    fail(label + ": 变异未被杀死")
  }
  for v in report.violations {
    if v.code == code {
      return
    }
  }
  let b = StringBuilder()
  b.write_string(label + ": 期望 " + code + "，实际 ")
  for v in report.violations {
    b.write_string(v.code + "(" + v.detail + ") ")
  }
  fail(b.to_string())
}

///|
test "M-GC5-1 追加类型条目被篡改" {
  let report = gm_mutate(gm_input(), m => m.types[1] = b"\x60\x00\x01\x7f")
  gm_expect("M-GC5-1", report, @verify_v2.VF_804)
}

///|
test "M-GC5-2 燃料全局初始值被篡改" {
  let report = gm_mutate(gm_input(), m => {
    let out : Array[Byte] = [0x7e, 0x01, 0x42]
    for b in @wasm.encode_sleb64(5L).to_array() {
      out.push(b)
    }
    out.push(0x0b)
    m.globals[0] = Bytes::from_array(out)
  })
  gm_expect("M-GC5-2", report, @verify_v2.VF_804)
}

///|
test "M-GC5-3 耗尽辅助函数体被篡改" {
  let report = gm_mutate(gm_input(), m => {
    let c = m.codes[1]
    let xs : Array[@wasm.Instr] = []
    for i, ins in c.instrs {
      xs.push(if i == 0 { gm_i64(0L) } else { ins })
    }
    m.codes[1] = { locals: c.locals, instrs: xs, }
  })
  gm_expect("M-GC5-3", report, @verify_v2.VF_804)
}

///|
test "M-GC5-4 Core 预扣金额被调高" {
  let report = gm_mutate(gm_input(), m => m.codes[0].instrs[1] = gm_i64(2L))
  gm_expect("M-GC5-4", report, @verify_v2.VF_802)
}

///|
test "M-GC5-5 同一位置重复 Core 预扣" {
  let report = gm_mutate(gm_input(), m => {
    let xs = m.codes[0].instrs
    let extra : Array[@wasm.Instr] = []
    let mut i = 0
    while i < 10 {
      extra.push(xs[i])
      i = i + 1
    }
    m.codes[0] = {
      locals: m.codes[0].locals,
      instrs: gm_insert_many(xs, 0, extra),
    }
  })
  gm_expect("M-GC5-5", report, @verify_v2.VF_802)
}

///|
test "M-GC5-6 GC 站点预扣金额被调低" {
  let report = gm_mutate(gm_input(), m => m.codes[0].instrs[12] = gm_i64(1L))
  gm_expect("M-GC5-6", report, @verify_v2.VF_803)
}

///|
test "M-GC5-7 GC 站点预扣片段被删除" {
  let report = gm_mutate(gm_input(), m => {
    let xs = m.codes[0].instrs
    m.codes[0] = { locals: m.codes[0].locals, instrs: gm_remove(xs, 11, 10), }
  })
  gm_expect("M-GC5-7", report, @verify_v2.VF_803)
}

///|
test "M-GC5-8 追加导出名被篡改" {
  let report = gm_mutate(gm_input(), m => {
    let e = m.exports[0]
    m.exports[0] = { name: "__lf_fuel_get_x", kind: e.kind, index: e.index, }
  })
  gm_expect("M-GC5-8", report, @verify_v2.VF_804)
}

///|
test "M-GC5-9 Core 预扣片段被删除" {
  let report = gm_mutate(gm_input(), m => {
    let xs = m.codes[0].instrs
    m.codes[0] = { locals: m.codes[0].locals, instrs: gm_remove(xs, 0, 10), }
  })
  gm_expect("M-GC5-9", report, @verify_v2.VF_802)
}

///|
test "M-GC5-10 运行期片段阈值被篡改" {
  let report = gm_mutate(gm_runtime_input(), m => {
    m.codes[0].instrs[14] = gm_i64(0L)
  })
  gm_expect("M-GC5-10", report, @verify_v2.VF_803)
}

///|
test "M-GC5-12 业务区残留未计量 memory.grow" {
  let report = gm_mutate(gm_input(), m => {
    let xs = m.codes[0].instrs
    let grow : @wasm.Instr = {
      opcode: 0x40,
      name: @wasm.opcode_name(0x40),
      imm: @wasm.Imm::U32(0),
      offset: -1,
    }
    m.codes[0] = {
      locals: m.codes[0].locals,
      instrs: gm_insert_many(xs, 10, [grow]),
    }
  })
  gm_expect("M-GC5-12", report, @verify_v2.VF_801)
}

///|
test "M-GC5-11 运行期片段被重复插入" {
  let report = gm_mutate(gm_runtime_input(), m => {
    let xs = m.codes[0].instrs
    let extra : Array[@wasm.Instr] = []
    let mut i = 11
    while i < 35 {
      extra.push(xs[i])
      i = i + 1
    }
    m.codes[0] = {
      locals: m.codes[0].locals,
      instrs: gm_insert_many(xs, 11, extra),
    }
  })
  gm_expect("M-GC5-11", report, @verify_v2.VF_803)
}
