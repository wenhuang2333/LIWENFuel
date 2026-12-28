///|
/// `src/wcet` 测试共用的最小 wasm 模块构造器。
///
/// 只生成测试需要的节：type / func / memory / export / code。

///|
pub(all) struct WcExport {
  name : String
  kind : Int32
  index : Int32
}

///|
fn wc_cat(parts : Array[Array[Byte]]) -> Array[Byte] {
  let out : Array[Byte] = []
  for p in parts {
    for b in p {
      out.push(b)
    }
  }
  out
}

///|
fn wc_u32(v : Int32) -> Array[Byte] {
  @wasm.encode_uleb32(v.reinterpret_as_uint()).to_array()
}

///|
fn wc_vec(items : Array[Array[Byte]]) -> Array[Byte] {
  let out = wc_u32(items.length())
  for it in items {
    for b in it {
      out.push(b)
    }
  }
  out
}

///|
fn wc_section(id : Int32, payload : Array[Byte]) -> Array[Byte] {
  let out : Array[Byte] = [id.to_byte()]
  for b in wc_u32(payload.length()) {
    out.push(b)
  }
  for b in payload {
    out.push(b)
  }
  out
}

///|
fn wc_func_type(params : Array[Byte], results : Array[Byte]) -> Array[Byte] {
  wc_cat([
    b"\x60".to_array(),
    wc_u32(params.length()),
    params,
    wc_u32(results.length()),
    results,
  ])
}

///|
fn wc_export_entry(e : WcExport) -> Array[Byte] {
  let name = @utf8.encode(e.name)
  wc_cat([
    wc_u32(name.length()),
    name.to_array(),
    [e.kind.to_byte()],
    wc_u32(e.index),
  ])
}

///|
fn wc_module(
  types : Array[Array[Byte]],
  funcs : Array[Int32],
  mem_min : Int32,
  exports : Array[WcExport],
  bodies : Array[Array[Byte]],
) -> Bytes {
  let out : Array[Byte] = []
  for b in b"\x00\x61\x73\x6d\x01\x00\x00\x00" {
    out.push(b)
  }
  let type_section = wc_vec(types)
  for b in wc_section(1, type_section) {
    out.push(b)
  }
  let func_payload = wc_vec(funcs.map(fn(t) { wc_u32(t) }))
  for b in wc_section(3, func_payload) {
    out.push(b)
  }
  if mem_min >= 0 {
    let mem_payload = wc_vec([wc_cat([b"\x00".to_array(), wc_u32(mem_min)])])
    for b in wc_section(5, mem_payload) {
      out.push(b)
    }
  }
  let export_payload = wc_vec(exports.map(wc_export_entry))
  for b in wc_section(7, export_payload) {
    out.push(b)
  }
  let code_entries = bodies.map(fn(body) {
    wc_cat([wc_u32(body.length()), body])
  })
  for b in wc_section(10, wc_vec(code_entries)) {
    out.push(b)
  }
  Bytes::from_array(out)
}

///|
fn i32c(v : Int32) -> Array[Byte] {
  wc_cat([[0x41], @wasm.encode_sleb32(v).to_array()])
}

///|
fn i64c(v : Int64) -> Array[Byte] {
  wc_cat([[0x42], @wasm.encode_sleb64(v).to_array()])
}

///|
fn lget(k : Int32) -> Array[Byte] {
  wc_cat([[0x20], wc_u32(k)])
}

///|
fn lset(k : Int32) -> Array[Byte] {
  wc_cat([[0x21], wc_u32(k)])
}

///|
fn br(label : Int32) -> Array[Byte] {
  wc_cat([[0x0C], wc_u32(label)])
}

///|
fn brif(label : Int32) -> Array[Byte] {
  wc_cat([[0x0D], wc_u32(label)])
}

///|
fn op(code : Int32) -> Array[Byte] {
  [code.to_byte()]
}

///|
fn wc_body_locals(
  groups : Array[(Int32, Byte)],
  instrs : Array[Byte],
) -> Array[Byte] {
  wc_cat([wc_vec(groups.map(fn(g) { wc_cat([wc_u32(g.0), [g.1]]) })), instrs])
}

///|
fn wc_body_one_i32(instrs : Array[Byte]) -> Array[Byte] {
  wc_body_locals([(1, 0x7F)], instrs)
}

///|
fn wc_single_function(param_types : Array[Byte], body : Array[Byte]) -> Bytes {
  wc_module(
    [wc_func_type(param_types, [])],
    [0],
    -1,
    [{ name: "run", kind: 0, index: 0, }],
    [body],
  )
}

///|
/// 底测自增循环：`i = 0; loop { i += step; if i < bound continue }`。
fn wc_inc_loop_body(
  step : Array[Byte],
  init : Int32,
  bound : Array[Byte],
  cmp_code : Int32,
) -> Array[Byte] {
  wc_body_one_i32(
    wc_cat([
      i32c(init),
      lset(0),
      [0x03, 0x40],
      lget(0),
      step,
      op(0x6A),
      lset(0),
      lget(0),
      bound,
      op(cmp_code),
      brif(0),
      [0x0B, 0x0B],
    ]),
  )
}

///|
/// 解码单函数测试模块，返回全部指令的静态成本总和与第一个 loop 体的成本。
fn wc_loop_costs(body : Array[Byte]) -> (Int64, Int64) {
  let m = try @wasm.decode_module(wc_single_function([], body)) catch {
    _ => abort("test module failed to decode")
  } noraise {
    x => x
  }
  let instrs = m.codes[0].instrs
  let cm = @cost.default_cost_model()
  let mut total = 0L
  let mut start = -1
  let mut i = 0
  while i < instrs.length() {
    total = total + cm.segment_cost(instrs[i].opcode).to_int64()
    if start < 0 && instrs[i].opcode == 0x03 {
      start = i
    }
    i = i + 1
  }
  if start < 0 {
    abort("test body has no loop")
  }
  let mut depth = 1
  let mut j = start + 1
  let mut body_sum = 0L
  while j < instrs.length() && depth > 0 {
    let code = instrs[j].opcode
    if code == 0x03 || code == 0x02 || code == 0x04 {
      depth = depth + 1
    } else if code == 0x0B {
      depth = depth - 1
      if depth == 0 {
        break
      }
    }
    body_sum = body_sum + cm.segment_cost(code).to_int64()
    j = j + 1
  }
  (total, body_sum)
}

///|
/// 底测/顶测循环的期望燃料：静态总和 + 额外执行的循环体次数。
fn wc_expected_loop_fuel(
  body : Array[Byte],
  iter : Int64,
  top_tested : Bool,
) -> Int64 {
  let (total, body_sum) = wc_loop_costs(body)
  let extra = if top_tested { iter } else { iter - 1L }
  total + extra * body_sum
}

///|
/// 参数界自增循环：`i = init; loop { i += step; if i <cmp> p0 continue }`。
fn wc_param_inc_loop_body(
  init : Int32,
  step : Array[Byte],
  cmp_code : Int32,
) -> Array[Byte] {
  wc_body_one_i32(
    wc_cat([
      i32c(init),
      lset(1),
      [0x03, 0x40],
      lget(1),
      step,
      op(0x6A),
      lset(1),
      lget(1),
      lget(0),
      op(cmp_code),
      brif(0),
      [0x0B, 0x0B],
    ]),
  )
}

///|
fn callf(k : Int32) -> Array[Byte] {
  wc_cat([[0x10], wc_u32(k)])
}

///|
fn rcall(k : Int32) -> Array[Byte] {
  wc_cat([[0x12], wc_u32(k)])
}

///|
fn dropv() -> Array[Byte] {
  [0x1A]
}

///|
fn memgrow() -> Array[Byte] {
  [0x40, 0x00]
}

///|
fn wc_body(instrs : Array[Byte]) -> Array[Byte] {
  wc_cat([b"\x00".to_array(), instrs])
}

///|
/// 单函数体全部指令的静态成本总和（用于跨函数期望值）。
fn wc_body_static_sum(body : Array[Byte]) -> Int64 {
  let m = try @wasm.decode_module(wc_single_function([], body)) catch {
    _ => abort("test module failed to decode")
  } noraise {
    x => x
  }
  let cm = @cost.default_cost_model()
  let mut total = 0L
  for ins in m.codes[0].instrs {
    total = total + cm.segment_cost(ins.opcode).to_int64()
  }
  total
}
