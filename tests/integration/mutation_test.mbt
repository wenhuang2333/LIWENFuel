///|
/// 变异测试（T4，DOC-08 §8.3）。
///
/// 对插桩输出的可变量位置生成变异体，验证器必须拒绝所有“不健全”变异体。
/// 这里覆盖 M01–M04、M09、M12–M14、M16 与 M21–M27；除 M04 在默认模式下
/// 是等价变异体外，均要求被拒。
///
/// 每个变异体都从同一插桩产物派生，避免夹具漂移。

///|
/// 用给定指令序列替换第 0 个函数的体，其余不动，返回新模块字节。
fn replace_func0(m : @wasm.Module, instrs : Array[@wasm.Instr]) -> Bytes {
  let codes : Array[@wasm.FuncBody] = []
  codes.push({ locals: m.codes[0].locals, instrs, })
  let mut k = 1
  while k < m.codes.length() {
    codes.push(m.codes[k])
    k = k + 1
  }
  @wasm.encode_module({
    types: m.types,
    imports: m.imports,
    funcs: m.funcs,
    globals: m.globals,
    exports: m.exports,
    start: m.start,
    codes,
    passthrough: m.passthrough,
    customs: m.customs,
  })
}

///|
/// 验证并断言被拒。
fn assert_rejected(
  instrumented : Bytes,
  original : Bytes,
  want : String,
) -> Unit raise {
  let r = @verify.verify(
    instrumented,
    Some(original),
    @verify.VerifyConfig::default(),
  )
  assert_false(r.ok)
  let mut hit = false
  for v in r.violations {
    if v.code == want {
      hit = true
    }
  }
  assert_true(hit)
}

///|
/// 找出第 0 个函数里匹配 eager 片段起点的指令下标列表。
fn find_eager_starts(instrs : Array[@wasm.Instr]) -> Array[Int32] {
  let out : Array[Int32] = []
  let mut i = 0
  while i + 9 < instrs.length() {
    if instrs[i].opcode == 0x23 &&
      instrs[i + 2].opcode == 0x7D &&
      instrs[i + 6].opcode == 0x53 &&
      instrs[i + 7].opcode == 0x04 &&
      instrs[i + 8].opcode == 0x10 &&
      instrs[i + 9].opcode == 0x0B {
      out.push(i)
    }
    i = i + 1
  }
  out
}

///|
test "T4 M01: deleting any charge point is rejected (VF-201 or VF-203)" {
  // 一个含两个分段的模块：入口段 + br_if 之后的新分段
  let input = build_module(b"\x41\x01\x0d\x00\x41\x02\x0b", false, false, "run")
  let out = @instrument.instrument(input, @instrument.Config::default())
  let m = @wasm.decode_module(out.bytes)
  let starts = find_eager_starts(m.codes[0].instrs)
  assert_true(starts.length() >= 2)
  for start in starts {
    // 删除从 start 起的 10 条片段
    let kept : Array[@wasm.Instr] = []
    let mut i = 0
    while i < m.codes[0].instrs.length() {
      if i >= start && i < start + 10 {
        i = i + 1
        continue
      }
      kept.push(m.codes[0].instrs[i])
      i = i + 1
    }
    let mutated = replace_func0(m, kept)
    let r = @verify.verify(
      mutated,
      Some(input),
      @verify.VerifyConfig::default(),
    )
    assert_false(r.ok)
  }
}

///|
test "T4 M03: reducing a charge by 1 is rejected (VF-202)" {
  let input = build_module(b"\x41\x01\x41\x02\x6a\x0b", false, false, "run")
  let out = @instrument.instrument(input, @instrument.Config::default())
  let m = @wasm.decode_module(out.bytes)
  let instrs = m.codes[0].instrs
  let new_instrs : Array[@wasm.Instr] = []
  let mut i = 0
  while i < instrs.length() {
    if i == 1 {
      // i64.const COST（原为 3）→ 2
      new_instrs.push({
        opcode: instrs[i].opcode,
        name: instrs[i].name,
        imm: @wasm.Imm::I64(2L),
        offset: instrs[i].offset,
      })
    } else {
      new_instrs.push(instrs[i])
    }
    i = i + 1
  }
  assert_rejected(replace_func0(m, new_instrs), input, "VF-202")
}

///|
test "T4 M04: in default mode, +1 charge is accepted (equivalent mutant)" {
  let input = build_module(b"\x41\x01\x41\x02\x6a\x0b", false, false, "run")
  let out = @instrument.instrument(input, @instrument.Config::default())
  let m = @wasm.decode_module(out.bytes)
  let instrs = m.codes[0].instrs
  let new_instrs : Array[@wasm.Instr] = []
  let mut i = 0
  while i < instrs.length() {
    if i == 1 {
      new_instrs.push({
        opcode: instrs[i].opcode,
        name: instrs[i].name,
        imm: @wasm.Imm::I64(4L),
        offset: instrs[i].offset,
      })
    } else {
      new_instrs.push(instrs[i])
    }
    i = i + 1
  }
  let mutated = replace_func0(m, new_instrs)
  // 默认模式：多扣 1 可接受
  let r = @verify.verify(mutated, Some(input), @verify.VerifyConfig::default())
  assert_true(r.ok)
  // exact 模式：多扣 1 不健全
  let cfg = @verify.VerifyConfig::{
    exact: true,
    cost: @cost.default_cost_model(),
    prefix: "__lf_",
    check_lazy: false,
    check_points: false,
  }
  let r2 = @verify.verify(mutated, Some(input), cfg)
  assert_false(r2.ok)
}

///|
/// T4 M10：删除动态指令前的辅助调用必须被 VF-205 拒绝。
///
/// 这是本轮评审的反例：擦除视图看不见辅助调用，删除后 `erased_sha256`
/// 不变，旧验证器直接放行。现在 V2 从动态指令本身独立推导应有的调用。
test "T4 M10: deleting a dynamic helper call is rejected (VF-205)" {
  let input = build_module(
    b"\x41\x00\x41\x01\x41\x10\xfc\x0b\x00\x0b", true, false, "run",
  )
  let out = @instrument.instrument(input, @instrument.Config::default())
  assert_true(
    @verify.verify(out.bytes, Some(input), @verify.VerifyConfig::default()).ok,
  )
  let m = @wasm.decode_module(out.bytes)
  // 追加的 7 个函数里，F_DYN_BULK8 是倒数第 2 个。
  let dyn_bulk8 = m.funcs.length() - 2
  let instrs = m.codes[0].instrs
  let new_instrs : Array[@wasm.Instr] = []
  let mut removed = false
  for x in instrs {
    match x.imm {
      @wasm.Imm::Idx(t) =>
        if !removed && x.opcode == 0x10 && t == dyn_bulk8 {
          removed = true
        } else {
          new_instrs.push(x)
        }
      _ => new_instrs.push(x)
    }
  }
  assert_true(removed)
  assert_rejected(replace_func0(m, new_instrs), input, "VF-205")
}

///|
/// T4 M10（替换变体）：把 bulk8 辅助调用换成 bulk1，同样是 VF-205。
test "T4 M10b: substituting a dynamic helper call is rejected (VF-205)" {
  let input = build_module(
    b"\x41\x00\x41\x01\x41\x10\xfc\x0b\x00\x0b", true, false, "run",
  )
  let out = @instrument.instrument(input, @instrument.Config::default())
  let m = @wasm.decode_module(out.bytes)
  let dyn_bulk8 = m.funcs.length() - 2
  let dyn_bulk1 = m.funcs.length() - 1
  let new_instrs : Array[@wasm.Instr] = []
  for x in m.codes[0].instrs {
    match x.imm {
      @wasm.Imm::Idx(t) =>
        if x.opcode == 0x10 && t == dyn_bulk8 {
          new_instrs.push({
            opcode: 0x10,
            name: "call",
            imm: @wasm.Imm::Idx(dyn_bulk1),
            offset: x.offset,
          })
        } else {
          new_instrs.push(x)
        }
      _ => new_instrs.push(x)
    }
  }
  assert_rejected(replace_func0(m, new_instrs), input, "VF-205")
}

///|
test "T4 M09: F_EXHAUST without unreachable is rejected (VF-102)" {
  let input = build_module(b"\x41\x01\x0b", false, false, "run")
  let out = @instrument.instrument(input, @instrument.Config::default())
  let m = @wasm.decode_module(out.bytes)
  let base = m.funcs.length() - 7
  let body = m.codes[base]
  let new_instrs : Array[@wasm.Instr] = []
  for x in body.instrs {
    if x.opcode != 0x00 {
      new_instrs.push(x)
    }
  }
  let codes = m.codes.copy()
  codes[base] = { locals: body.locals, instrs: new_instrs, }
  let mutated = @wasm.encode_module({
    types: m.types,
    imports: m.imports,
    funcs: m.funcs,
    globals: m.globals,
    exports: m.exports,
    start: m.start,
    codes,
    passthrough: m.passthrough,
    customs: m.customs,
  })
  assert_rejected(mutated, input, "VF-102")
}

///|
test "T4 M12: modifying an original instruction is rejected (VF-301)" {
  let input = build_module(b"\x41\x01\x41\x02\x6a\x0b", false, false, "run")
  let out = @instrument.instrument(input, @instrument.Config::default())
  let m = @wasm.decode_module(out.bytes)
  let new_instrs : Array[@wasm.Instr] = []
  for x in m.codes[0].instrs {
    if x.opcode == 0x6A {
      new_instrs.push({
        opcode: 0x6B,
        name: "i32.sub",
        imm: @wasm.Imm::None,
        offset: x.offset,
      })
    } else {
      new_instrs.push(x)
    }
  }
  assert_rejected(replace_func0(m, new_instrs), input, "VF-301")
}

///|
test "T4 M13: original code reading G_FUEL is rejected (VF-302)" {
  let input = build_module(b"\x41\x01\x0b", false, false, "run")
  let out = @instrument.instrument(input, @instrument.Config::default())
  let m = @wasm.decode_module(out.bytes)
  // 在擦除后本应有的原指令前插一条 global.get G_FUEL（索引 = 全局数 - 2）
  let fuel_global = m.globals.length() - 2 + m.imported_global_count()
  let new_instrs : Array[@wasm.Instr] = []
  // 先放一个伪片段以保持“擦除后”长度一致，再插越界 global.get
  new_instrs.push({
    opcode: 0x23,
    name: "global.get",
    imm: @wasm.Imm::Idx(fuel_global),
    offset: 0,
  })
  for x in m.codes[0].instrs {
    new_instrs.push(x)
  }
  let mutated = replace_func0(m, new_instrs)
  assert_rejected(mutated, input, "VF-302")
}

///|
test "T4 M14: removing an ABI export is rejected (VF-101)" {
  let input = build_module(b"\x41\x01\x0b", false, false, "run")
  let out = @instrument.instrument(input, @instrument.Config::default())
  let m = @wasm.decode_module(out.bytes)
  let exports : Array[@wasm.Export] = []
  for e in m.exports {
    if e.name != "__lf_status" {
      exports.push(e)
    }
  }
  let mutated = @wasm.encode_module({
    types: m.types,
    imports: m.imports,
    funcs: m.funcs,
    globals: m.globals,
    exports,
    start: m.start,
    codes: m.codes,
    passthrough: m.passthrough,
    customs: m.customs,
  })
  assert_rejected(mutated, input, "VF-101")
}

///|
test "T4 M16: stray fragment in a dead zone is rejected (VF-203)" {
  let input = build_module(b"\x41\x01\x0c\x00\x41\x02\x0b", false, false, "run")
  // 死区：br 0 之后到 end 之间。插桩器不会在那里放片段。
  let out = @instrument.instrument(input, @instrument.Config::default())
  let m = @wasm.decode_module(out.bytes)
  // 在死区的 i32.const 2 之前插入一个伪扣费片段
  let new_instrs : Array[@wasm.Instr] = []
  for x in m.codes[0].instrs {
    if x.opcode == 0x41 {
      // 插一个 global.get G_FUEL / i64.const 1 / i64.sub / global.set 片段
      let fg = m.globals.length() - 2 + m.imported_global_count()
      new_instrs.push({
        opcode: 0x23,
        name: "global.get",
        imm: @wasm.Imm::Idx(fg),
        offset: 0,
      })
      new_instrs.push({
        opcode: 0x42,
        name: "i64.const",
        imm: @wasm.Imm::I64(1L),
        offset: 0,
      })
      new_instrs.push({
        opcode: 0x7D,
        name: "i64.sub",
        imm: @wasm.Imm::None,
        offset: 0,
      })
      new_instrs.push({
        opcode: 0x24,
        name: "global.set",
        imm: @wasm.Imm::Idx(fg),
        offset: 0,
      })
    }
    new_instrs.push(x)
  }
  let mutated = replace_func0(m, new_instrs)
  let r = @verify.verify(mutated, Some(input), @verify.VerifyConfig::default())
  assert_false(r.ok)
  let mut stray = false
  for v in r.violations {
    if v.code == "VF-203" {
      stray = true
    }
  }
  assert_true(stray)
}

///|
/// 把模块的自定义节 `liwenfuel.cert` 换成给定载荷，其余不动。
fn with_cert_payload(m : @wasm.Module, payload : Bytes) -> Bytes {
  let customs : Array[@wasm.Custom] = []
  for c in m.customs {
    if c.name == "liwenfuel.cert" {
      customs.push({ name: c.name, payload, })
    } else {
      customs.push(c)
    }
  }
  @wasm.encode_module({
    types: m.types,
    imports: m.imports,
    funcs: m.funcs,
    globals: m.globals,
    exports: m.exports,
    start: m.start,
    codes: m.codes,
    passthrough: m.passthrough,
    customs,
  })
}

///|
/// 文本替换（用于篡改证书 JSON 里的字段值）。
fn replace_sub(s : String, from : String, to : String) -> String {
  match find_substring(s, from) {
    Some(i) => s[0:i].to_owned() + to + s[i + from.length():].to_owned()
    None => s
  }
}

///|
/// 简单子串查找。
fn find_substring(s : String, needle : String) -> Int32? {
  if needle.length() == 0 {
    return Some(0)
  }
  let mut i = 0
  while i + needle.length() <= s.length() {
    let mut k = 0
    let mut ok = true
    while k < needle.length() {
      if s[i + k] != needle[k] {
        ok = false
        break
      }
      k = k + 1
    }
    if ok {
      return Some(i)
    }
    i = i + 1
  }
  None
}

///|
/// T4 M21：篡改证书里的 rule_sha256 必须被 VF-401 拒绝。
test "T4 M21: tampered rule_sha256 is rejected (VF-401)" {
  let input = build_module(b"\x41\x01\x41\x02\x6a\x0b", false, false, "run")
  let out = @instrument.instrument(input, @instrument.Config::default())
  let m = @wasm.decode_module(out.bytes)
  let mut cert = ""
  for c in m.customs {
    if c.name == "liwenfuel.cert" {
      cert = @utf8.decode_lossy(c.payload)
    }
  }
  // 把 rule_sha256 的完整摘要改一个字符
  let mut changed = ""
  let mut i = 0
  let mut flipped = false
  // 找到 "rule_sha256":" 之后第一个字符并翻转
  match find_substring(cert, "rule_sha256\":\"") {
    Some(anchor) => {
      let at = anchor + "rule_sha256\":\"".length()
      while i < cert.length() {
        let ch = cert[i]
        if !flipped && i == at {
          changed = changed + (if ch == '0' { "1" } else { "0" })
          flipped = true
        } else {
          changed = changed + ch.to_int().unsafe_to_char().to_string()
        }
        i = i + 1
      }
    }
    None => abort("no rule_sha256 in cert")
  }
  let mutated = with_cert_payload(m, @utf8.encode(changed))
  assert_rejected(mutated, input, "VF-401")
}

///|
/// T4 M22：篡改证书里的 erased_sha256 必须被 VF-401 拒绝。
test "T4 M22: tampered erased_sha256 is rejected (VF-401)" {
  let input = build_module(b"\x41\x2a\x0b", false, false, "run")
  let out = @instrument.instrument(input, @instrument.Config::default())
  let m = @wasm.decode_module(out.bytes)
  let mut cert = ""
  for c in m.customs {
    if c.name == "liwenfuel.cert" {
      cert = @utf8.decode_lossy(c.payload)
    }
  }
  let mutated_cert = replace_sub(
    cert, "erased_sha256\":\"", "erased_sha256\":\"0",
  )
  // 去掉原来第一个字符之外的影响：直接把前缀后的首字符整体替换为 "0"+原值
  let mutated = with_cert_payload(m, @utf8.encode(mutated_cert))
  assert_rejected(mutated, input, "VF-401")
}

///|
/// T4 M23：整段证书替换为畸形 JSON 必须被 VF-401 拒绝（不得当作“无证书”放行）。
test "T4 M23: malformed certificate is rejected (VF-401)" {
  let input = build_module(b"\x41\x2a\x0b", false, false, "run")
  let out = @instrument.instrument(input, @instrument.Config::default())
  let m = @wasm.decode_module(out.bytes)
  let mutated = with_cert_payload(m, b"not-json")
  assert_rejected(mutated, input, "VF-401")
}

///|
/// 读取一个常量初始化全局的初值；调用方保证形态符合 ABI。
fn global_init_value(entry : Bytes) -> Int64 raise {
  let r = @wasm.Reader::new(entry)
  let _ty = r.read_byte()
  let _mut = r.read_byte()
  let _op = r.read_byte()
  @wasm.read_sleb64(r)
}

///|
/// 构造 `mut i64` 全局条目，初值为 `v`。
fn i64_global_entry(v : Int64) -> Bytes {
  let out : Array[Byte] = [b'\x7e', b'\x01', b'\x42']
  for b in @wasm.encode_sleb64(v).to_array() {
    out.push(b)
  }
  out.push(b'\x0b')
  Bytes::from_array(out)
}

///|
/// 构造 `mut i32` 全局条目，初值为 `v`。
fn i32_global_entry(v : Int32) -> Bytes {
  let out : Array[Byte] = [b'\x7f', b'\x01', b'\x41']
  for b in @wasm.encode_sleb32(v).to_array() {
    out.push(b)
  }
  out.push(b'\x0b')
  Bytes::from_array(out)
}

///|
/// 用替换后的全局表重编码模块。
fn with_globals(m : @wasm.Module, globals : Array[Bytes]) -> Bytes {
  @wasm.encode_module({
    types: m.types,
    imports: m.imports,
    funcs: m.funcs,
    globals,
    exports: m.exports,
    start: m.start,
    codes: m.codes,
    passthrough: m.passthrough,
    customs: m.customs,
  })
}

///|
/// T4 M24：把 G_FUEL 初值改大 1，形态合法但实例化预算与收据不符，必须 VF-105。
test "T4 M24: tampered G_FUEL initializer is rejected (VF-105)" {
  let input = build_module(b"\x41\x01\x0b", false, false, "run")
  let out = @instrument.instrument(input, @instrument.Config::default())
  let m = @wasm.decode_module(out.bytes)
  let fuel_local = m.globals.length() - 2
  let old = global_init_value(m.globals[fuel_local])
  let globals = m.globals.copy()
  globals[fuel_local] = i64_global_entry(old + 1L)
  assert_rejected(with_globals(m, globals), input, "VF-105")
}

///|
/// T4 M25：把 G_STATUS 初值改成 1，必须 VF-105。
test "T4 M25: non-zero G_STATUS initializer is rejected (VF-105)" {
  let input = build_module(b"\x41\x01\x0b", false, false, "run")
  let out = @instrument.instrument(input, @instrument.Config::default())
  let m = @wasm.decode_module(out.bytes)
  let status_local = m.globals.length() - 1
  let globals = m.globals.copy()
  globals[status_local] = i32_global_entry(1)
  assert_rejected(with_globals(m, globals), input, "VF-105")
}

///|
/// T4 M26：只改证书的 `start_fuel`（不动模块初值），绑定检查必须失败。
test "T4 M26: tampered certificate start_fuel is rejected (VF-105)" {
  let input = build_module(b"\x41\x2a\x0b", false, false, "run")
  let out = @instrument.instrument(input, @instrument.Config::default())
  let m = @wasm.decode_module(out.bytes)
  let mut cert = ""
  for c in m.customs {
    if c.name == "liwenfuel.cert" {
      cert = @utf8.decode_lossy(c.payload)
    }
  }
  let tampered = replace_sub(cert, "\"start_fuel\":", "\"start_fuel\":1")
  let mutated = with_cert_payload(m, @utf8.encode(tampered))
  assert_rejected(mutated, input, "VF-105")
}

///|
/// T4 M27：只改证书的 `max_overrun_fuel`，验证器独立重算后必须 VF-401。
test "T4 M27: tampered certificate max_overrun_fuel is rejected (VF-401)" {
  let input = build_module(b"\x41\x2a\x0b", false, false, "run")
  let out = @instrument.instrument(input, @instrument.Config::default())
  let m = @wasm.decode_module(out.bytes)
  let mut cert = ""
  for c in m.customs {
    if c.name == "liwenfuel.cert" {
      cert = @utf8.decode_lossy(c.payload)
    }
  }
  let tampered = replace_sub(
    cert, "\"max_overrun_fuel\":", "\"max_overrun_fuel\":1",
  )
  let mutated = with_cert_payload(m, @utf8.encode(tampered))
  assert_rejected(mutated, input, "VF-401")
}
