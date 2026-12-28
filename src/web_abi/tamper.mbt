///|
/// 教学级字节篡改生成器（Doc 08 §3.2）。
///
/// 六个攻击都在**结构化指令层**完成，再重新编码为合法 Wasm 字节：
/// 因此篡改结果是可执行的，验证器看到的是真实的字节差异，而不是
/// 预置的“假错误”。每个攻击都返回期望的 `VF-*` 码，供 Studio v2 在
/// 浏览器里现场演示“改一个字节 -> 毫秒级报警”。

///|
/// 攻击描述。
pub(all) struct TamperAttack {
  id : String
  description : String
  expected_code : String
}

///|
/// 全部攻击的元数据。
pub fn tamper_attacks() -> Array[TamperAttack] {
  [
    {
      id: "delete_charge",
      description: "删除客体函数体中的燃料扣费片段（保留检查点）",
      expected_code: "VF-202",
    },
    {
      id: "forge_witness",
      description: "伪造 OptWitness：下调合并区域预扣或凭空登记区域",
      expected_code: "VF-402",
    },
    {
      id: "inflate_mem_cap",
      description: "调大 G_MEM_CAP 初始值，绕过内存硬配额",
      expected_code: "VF-101",
    },
    {
      id: "delete_nan_canon",
      description: "删除浮点指令后的 NaN 规范化调用",
      expected_code: "VF-701",
    },
    {
      id: "delete_stack_epilogue",
      description: "删除栈深统一退栈片段 G_DEPTH -= w",
      expected_code: "VF-504",
    },
    {
      id: "tamper_guest_instr",
      description: "把客体 i32.add 改成 i32.sub（或注入 nop）",
      expected_code: "VF-301",
    },
  ]
}

///|
/// 一条指令的索引立即数。
fn imm_index(imm : @wasm.Imm) -> Int32? {
  match imm {
    @wasm.Imm::Idx(i) => Some(i)
    _ => None
  }
}

///|
/// 导出函数的绝对索引。
fn exported_func_index(m : @wasm.Module, name : String) -> Int32? {
  for e in m.exports {
    if e.kind == 0x00 && e.name == name {
      return Some(e.index)
    }
  }
  None
}

///|
/// 绝对函数索引对应的函数体。
fn body_of(m : @wasm.Module, abs_index : Int32) -> @wasm.FuncBody? {
  let local_idx = abs_index - m.imported_func_count()
  if local_idx >= 0 && local_idx < m.codes.length() {
    Some(m.codes[local_idx])
  } else {
    None
  }
}

///|
/// 读取 `__lf_*` getter 函数体第一条 `global.get` 的全局索引。
fn getter_global(m : @wasm.Module, export_name : String) -> Int32? {
  match exported_func_index(m, export_name) {
    Some(abs) =>
      match body_of(m, abs) {
        Some(body) =>
          if body.instrs.length() > 0 && body.instrs[0].opcode == 0x23 {
            imm_index(body.instrs[0].imm)
          } else {
            None
          }
        None => None
      }
    None => None
  }
}

///|
/// 删除 `[start, start+count)`。
fn delete_range(
  instrs : Array[@wasm.Instr],
  start : Int32,
  count : Int32,
) -> Array[@wasm.Instr] {
  let out : Array[@wasm.Instr] = []
  let mut i = 0
  while i < instrs.length() {
    if i < start || i >= start + count {
      out.push(instrs[i])
    }
    i = i + 1
  }
  out
}

///|
/// 找一段燃料扣费：`global.get G; i64.const C; i64.sub; global.set G`。
fn find_charge(instrs : Array[@wasm.Instr], g_fuel : Int32) -> Int32? {
  let mut i = 0
  while i + 3 < instrs.length() {
    if instrs[i].opcode == 0x23 &&
      imm_index(instrs[i].imm) == Some(g_fuel) &&
      instrs[i + 1].opcode == 0x42 &&
      instrs[i + 2].opcode == 0x7D &&
      instrs[i + 3].opcode == 0x24 &&
      imm_index(instrs[i + 3].imm) == Some(g_fuel) {
      return Some(i)
    }
    i = i + 1
  }
  None
}

///|
/// 找最后一段栈深退栈：`global.get G_DEPTH; i32.const w; i32.sub; global.set G_DEPTH`。
fn find_stack_epilogue(instrs : Array[@wasm.Instr], g_depth : Int32) -> Int32? {
  let mut found : Int32? = None
  let mut i = 0
  while i + 3 < instrs.length() {
    if instrs[i].opcode == 0x23 &&
      imm_index(instrs[i].imm) == Some(g_depth) &&
      instrs[i + 1].opcode == 0x41 &&
      instrs[i + 2].opcode == 0x6B &&
      instrs[i + 3].opcode == 0x24 &&
      imm_index(instrs[i + 3].imm) == Some(g_depth) {
      found = Some(i)
    }
    i = i + 1
  }
  found
}

///|
/// 找 NaN 规范化辅助函数：`local.get 0; i32/i64.const ...; f32/f64.reinterpret; ...`。
fn find_canon_funcs(m : @wasm.Module) -> (Int32?, Int32?) {
  let mut f32_fn : Int32? = None
  let mut f64_fn : Int32? = None
  let imp = m.imported_func_count()
  let mut i = 0
  while i < m.codes.length() {
    let ins = m.codes[i].instrs
    if ins.length() >= 3 && ins[0].opcode == 0x20 && ins[2].opcode == 0xBE {
      f32_fn = Some(imp + i)
    } else if ins.length() >= 3 &&
      ins[0].opcode == 0x20 &&
      ins[2].opcode == 0xBF {
      f64_fn = Some(imp + i)
    }
    i = i + 1
  }
  (f32_fn, f64_fn)
}

///|
/// 删除一次对辅助函数的 `call`。
fn remove_call(
  instrs : Array[@wasm.Instr],
  target : Int32,
) -> Array[@wasm.Instr]? {
  let mut i = 0
  while i < instrs.length() {
    if instrs[i].opcode == 0x10 && imm_index(instrs[i].imm) == Some(target) {
      return Some(delete_range(instrs, i, 1))
    }
    i = i + 1
  }
  None
}

///|
/// i32 可变全局条目。
fn i32_mutable_global(value : Int32) -> Bytes {
  let out : Array[Byte] = [0x7F, 0x01, 0x41]
  for b in @wasm.encode_sleb32(value).to_array() {
    out.push(b)
  }
  out.push(0x0B)
  Bytes::from_array(out)
}

///|
/// 攻击 1：删除第一个可找到的燃料扣费片段。
fn attack_delete_charge(m : @wasm.Module) -> Bool {
  match getter_global(m, "__lf_fuel_get") {
    Some(g_fuel) => {
      let mut i = 0
      while i < m.codes.length() {
        match find_charge(m.codes[i].instrs, g_fuel) {
          Some(pos) => {
            let old = m.codes[i]
            m.codes[i] = {
              locals: old.locals,
              instrs: delete_range(old.instrs, pos, 4),
            }
            return true
          }
          None => ()
        }
        i = i + 1
      }
      false
    }
    None => false
  }
}

///|
/// 攻击 2：伪造见证。有合并区域时下调第一个区域的预扣，否则凭空登记
/// 一个区域。两条路径都会让 `cert-v2` 的 `opt_witness_sha256` 失配。
fn attack_forge_witness(
  m : @wasm.Module,
  witness_json : String,
) -> (Bool, String) {
  let w = if is_blank(witness_json) {
    @cert.OptWitness::{
      schema_version: @cert.OPT_WITNESS_SCHEMA_VERSION,
      max_coalesce_slack: 0L,
      functions: [],
    }
  } else {
    try @cert.parse_opt_witness_strict(witness_json) catch {
      _ =>
        @cert.OptWitness::{
          schema_version: @cert.OPT_WITNESS_SCHEMA_VERSION,
          max_coalesce_slack: 0L,
          functions: [],
        }
    } noraise {
      x => x
    }
  }
  let funcs : Array[@cert.FuncOptWitness] = []
  for f in w.functions {
    funcs.push(f)
  }
  if funcs.length() == 0 {
    let fake : Array[@cert.CoalesceRegion] = [
      {
        start_idx: 0,
        end_idx: 1,
        hoisted_cost: 0L,
        min_cost: 0L,
        max_cost: 0L,
      },
    ]
    funcs.push({
      func_index: m.imported_func_count(),
      coalesced_regions: fake,
      elided_leaf_stack: false,
      leaf_callee_margin: 0,
      elided_nan_sites: [],
    })
  } else {
    let f = funcs[0]
    let regions : Array[@cert.CoalesceRegion] = []
    if f.coalesced_regions.length() == 0 {
      regions.push({
        start_idx: 0,
        end_idx: 1,
        hoisted_cost: 0L,
        min_cost: 0L,
        max_cost: 0L,
      })
    } else {
      let mut k = 0
      for r in f.coalesced_regions {
        if k == 0 {
          let lowered = if r.hoisted_cost > 0L {
            r.hoisted_cost - 1L
          } else {
            0L
          }
          regions.push({
            start_idx: r.start_idx,
            end_idx: r.end_idx,
            hoisted_cost: lowered,
            min_cost: r.min_cost,
            max_cost: r.max_cost,
          })
        } else {
          regions.push(r)
        }
        k = k + 1
      }
    }
    funcs[0] = {
      func_index: f.func_index,
      coalesced_regions: regions,
      elided_leaf_stack: f.elided_leaf_stack,
      leaf_callee_margin: f.leaf_callee_margin,
      elided_nan_sites: f.elided_nan_sites,
    }
  }
  let forged : @cert.OptWitness = {
    schema_version: @cert.OPT_WITNESS_SCHEMA_VERSION,
    max_coalesce_slack: w.max_coalesce_slack,
    functions: funcs,
  }
  (true, @cert.encode_opt_witness(forged))
}

///|
/// 攻击 3：调大 `G_MEM_CAP` 初值。
fn attack_inflate_mem_cap(m : @wasm.Module) -> Bool {
  let has_mem = match exported_func_index(m, "__lf_mem_cap_set") {
    Some(_) => true
    None => false
  }
  if !has_mem {
    return false
  }
  let g_status = match getter_global(m, "__lf_status") {
    Some(g) => g
    None => return false
  }
  let has_stack = match exported_func_index(m, "__lf_depth_get") {
    Some(_) => true
    None => false
  }
  let g_mem_cap = if has_stack {
    match getter_global(m, "__lf_depth_get") {
      Some(g_depth) => g_depth + 2
      None => return false
    }
  } else {
    g_status + 1
  }
  let pos = g_mem_cap - m.imported_global_count()
  if pos < 0 || pos >= m.globals.length() {
    return false
  }
  m.globals[pos] = i32_mutable_global(100000)
  true
}

///|
/// 攻击 4：删除一次 NaN 规范化调用。
fn attack_delete_nan_canon(m : @wasm.Module) -> Bool {
  let (f32_fn, f64_fn) = find_canon_funcs(m)
  let targets : Array[Int32] = []
  match f32_fn {
    Some(v) => targets.push(v)
    None => ()
  }
  match f64_fn {
    Some(v) => targets.push(v)
    None => ()
  }
  for target in targets {
    let mut i = 0
    while i < m.codes.length() {
      match remove_call(m.codes[i].instrs, target) {
        Some(instrs) => {
          let old = m.codes[i]
          m.codes[i] = { locals: old.locals, instrs, }
          return true
        }
        None => ()
      }
      i = i + 1
    }
  }
  false
}

///|
/// 攻击 5：删除栈深统一退栈片段。
fn attack_delete_stack_epilogue(m : @wasm.Module) -> Bool {
  match getter_global(m, "__lf_depth_get") {
    Some(g_depth) => {
      let mut i = 0
      while i < m.codes.length() {
        match find_stack_epilogue(m.codes[i].instrs, g_depth) {
          Some(pos) => {
            let old = m.codes[i]
            m.codes[i] = {
              locals: old.locals,
              instrs: delete_range(old.instrs, pos, 4),
            }
            return true
          }
          None => ()
        }
        i = i + 1
      }
      false
    }
    None => false
  }
}

///|
/// 攻击 6：把客体 `i32.add` 改成 `i32.sub`；找不到时注入 `nop`。
fn attack_tamper_guest_instr(m : @wasm.Module) -> Bool {
  let mut i = 0
  while i < m.codes.length() {
    let instrs = m.codes[i].instrs
    let mut k = 0
    while k < instrs.length() {
      // 跳过栈深检查里的 `G_DEPTH + weight`。
      let is_stack_add = k >= 2 &&
        instrs[k - 1].opcode == 0x41 &&
        instrs[k - 2].opcode == 0x23
      if instrs[k].opcode == 0x6A && !is_stack_add {
        let old = m.codes[i]
        instrs[k] = {
          opcode: 0x6B,
          name: @wasm.opcode_name(0x6B),
          imm: instrs[k].imm,
          offset: instrs[k].offset,
        }
        m.codes[i] = { locals: old.locals, instrs, }
        return true
      }
      k = k + 1
    }
    i = i + 1
  }
  // 兜底：在第一个函数体开头注入 nop。
  if m.codes.length() > 0 {
    let old = m.codes[0]
    let instrs : Array[@wasm.Instr] = [
      { opcode: 0x01, name: "nop", imm: @wasm.Imm::None, offset: -1, },
    ]
    for ins in old.instrs {
      instrs.push(ins)
    }
    m.codes[0] = { locals: old.locals, instrs, }
    return true
  }
  false
}

///|
/// 执行一种字节篡改。
///
/// 返回 `{ ok, attack_id, description, expected_code, expected_codes,
/// tampered_base64, tampered_witness_json }`。未知攻击返回 `ok:false`。
#export_name("web_tamper_mutate")
pub fn web_tamper_mutate(
  metered_base64 : String,
  witness_json : String,
  attack_id : String,
) -> String {
  let bytes = match base64_decode(metered_base64) {
    Some(b) => b
    None => return error_json("invalid base64 metered module")
  }
  let m = try @wasm.decode_module(bytes) catch {
    e => return error_json("decode: " + e.describe())
  } noraise {
    x => x
  }
  let meta = {
    let found : TamperAttack? = {
      let mut hit : TamperAttack? = None
      for a in tamper_attacks() {
        if a.id == attack_id {
          hit = Some(a)
        }
      }
      hit
    }
    match found {
      Some(a) => a
      None => return error_json("unknown attack_id: " + attack_id)
    }
  }
  let mut tampered_witness = witness_json
  let did = match attack_id {
    "delete_charge" => attack_delete_charge(m)
    "forge_witness" => {
      let (ok, w) = attack_forge_witness(m, witness_json)
      tampered_witness = w
      ok
    }
    "inflate_mem_cap" => attack_inflate_mem_cap(m)
    "delete_nan_canon" => attack_delete_nan_canon(m)
    "delete_stack_epilogue" => attack_delete_stack_epilogue(m)
    "tamper_guest_instr" => attack_tamper_guest_instr(m)
    _ => false
  }
  if !did {
    return error_json("attack site not found: " + attack_id)
  }
  let out_bytes = @wasm.encode_module(m)
  let b = StringBuilder()
  b.write_string("{")
  b.write_string("\"ok\":true")
  b.write_string(",\"attack_id\":" + json_quote(meta.id))
  b.write_string(",\"description\":" + json_quote(meta.description))
  b.write_string(",\"expected_code\":" + json_quote(meta.expected_code))
  b.write_string(",\"expected_codes\":[")
  b.write_string(json_quote(meta.expected_code))
  b.write_string("]")
  b.write_string(",\"tampered_base64\":" + json_quote(base64_encode(out_bytes)))
  b.write_string(",\"tampered_witness_json\":" + json_quote(tampered_witness))
  b.write_string("}")
  b.to_string()
}
