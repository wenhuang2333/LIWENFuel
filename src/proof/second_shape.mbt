///|
/// 独立的第二形态分析器（Bound Proof 检查用）。
///
/// 它不调用 `src/symbolic` 的形态分析、循环识别、实参代换或表达式求值；
/// 只共享 Wasm 解码器与 `cost-v1` 成本表。目的是降低检查器与生成器的
/// 共模风险，而不是替换第一实现。
///
/// 当输入超出这个小型分析器的能力时，检查器返回 `unknown-format`，
/// 不把“无法重算”伪装成通过或反例。

///|
priv enum SecondExpr {
  Const(Int64)
  Param(Int32)
  Add(SecondExpr, SecondExpr)
  Sub(SecondExpr, SecondExpr)
  MulConst(SecondExpr, Int64)
  CeilDiv(SecondExpr, Int64)
}

///|
priv struct SecondLoop {
  func : Int32
  offset : Int32
  counter : Int32
  iterations : SecondExpr
  zero_check_cost : Int64
  iteration_cost : Int64
}

///|
priv struct SecondShape {
  static_cost : Int64
  dynamic : SecondExpr?
  loops : Array[SecondLoop]
}

///|
priv suberror SecondShapeError {
  SecondUnsupported(String)
}

///|
fn second_canonical(expr : SecondExpr) -> String {
  match expr {
    SecondExpr::Const(v) => v.to_string()
    SecondExpr::Param(i) => "n" + i.to_string()
    SecondExpr::Add(a, b) =>
      "(" + second_canonical(a) + " + " + second_canonical(b) + ")"
    SecondExpr::Sub(a, b) =>
      "(" + second_canonical(a) + " - " + second_canonical(b) + ")"
    SecondExpr::MulConst(a, c) =>
      "(" + second_canonical(a) + " * " + c.to_string() + ")"
    SecondExpr::CeilDiv(a, c) =>
      "ceil_div(" + second_canonical(a) + ", " + c.to_string() + ")"
  }
}

///|
fn second_eval(
  expr : SecondExpr,
  args : Array[Int64],
) -> Int64 raise SecondShapeError {
  match expr {
    SecondExpr::Const(v) => v
    SecondExpr::Param(i) =>
      if i < 0 || i >= args.length() {
        raise SecondShapeError::SecondUnsupported(
          "expression reads an absent parameter",
        )
      } else {
        args[i]
      }
    SecondExpr::Add(a, b) =>
      second_add_checked(second_eval(a, args), second_eval(b, args))
    SecondExpr::Sub(a, b) => {
      let x = second_eval(a, args)
      let y = second_eval(b, args)
      if x < y {
        raise SecondShapeError::SecondUnsupported("negative subtraction result")
      }
      x - y
    }
    SecondExpr::MulConst(a, c) => {
      if c < 0L {
        raise SecondShapeError::SecondUnsupported("negative multiplier")
      }
      let x = second_eval(a, args)
      if x < 0L {
        raise SecondShapeError::SecondUnsupported(
          "negative value in multiplication",
        )
      }
      if x != 0L && x > 9223372036854775807L / c {
        raise SecondShapeError::SecondUnsupported("expression overflows i64")
      }
      x * c
    }
    SecondExpr::CeilDiv(a, c) => {
      if c < 1L {
        raise SecondShapeError::SecondUnsupported("non-positive divisor")
      }
      let x = second_eval(a, args)
      if x < 0L {
        raise SecondShapeError::SecondUnsupported("negative dividend")
      }
      second_add_checked(x, c - 1L) / c
    }
  }
}

///|
fn second_add_checked(a : Int64, b : Int64) -> Int64 raise SecondShapeError {
  if a > 0L && b > 0L && a > 9223372036854775807L - b {
    raise SecondShapeError::SecondUnsupported("expression overflows i64")
  }
  a + b
}

///|
fn second_add_cost(
  st : Int64,
  c : Int64,
  offset : Int32,
) -> Int64 raise SecondShapeError {
  if st < 0L || c < 0L || st > 9223372036854775807L - c {
    raise SecondShapeError::SecondUnsupported(
      "cost accumulation overflows at offset " + offset.to_string(),
    )
  }
  st + c
}

///|
fn second_combine(a : SecondExpr?, b : SecondExpr?) -> SecondExpr? {
  match (a, b) {
    (None, x) => x
    (x, None) => x
    (Some(x), Some(y)) => Some(SecondExpr::Add(x, y))
  }
}

///|
fn second_shape(
  m : @wasm.Module,
  fi : Int32,
  memo : Array[SecondShape?],
  visiting : Array[Bool],
) -> SecondShape raise SecondShapeError {
  if fi < 0 || fi >= m.codes.length() {
    raise SecondShapeError::SecondUnsupported(
      "function index is outside the module",
    )
  }
  match memo[fi] {
    Some(s) => s
    None => {
      if visiting[fi] {
        raise SecondShapeError::SecondUnsupported(
          "call graph cycle through function " + fi.to_string(),
        )
      }
      visiting[fi] = true
      let instrs = m.codes[fi].instrs
      let types = second_param_types(m, fi)
      let writes = second_writes(instrs, types.length())
      let stable = writes.map(n => n == 0)
      let imported = m.imported_func_count()
      let mut st : Int64 = 0L
      let mut dynpart : SecondExpr? = None
      let loops : Array[SecondLoop] = []
      let mut i = 0
      while i < instrs.length() {
        let instr = instrs[i]
        let code = instr.opcode
        if code == 0x03 {
          let proof = match second_countdown(instrs, i, types, writes) {
            Some(p) => p
            None =>
              raise SecondShapeError::SecondUnsupported(
                "cannot prove a loop iteration limit at offset " +
                instr.offset.to_string(),
              )
          }
          let iterations = SecondExpr::Param(proof.counter_param)
          st = second_add_cost(st, proof.zero_check_cost, instr.offset)
          dynpart = second_combine(
            dynpart,
            Some(SecondExpr::MulConst(iterations, proof.iteration_cost)),
          )
          loops.push({
            func: fi,
            offset: instr.offset,
            counter: proof.counter_param,
            iterations,
            zero_check_cost: proof.zero_check_cost,
            iteration_cost: proof.iteration_cost,
          })
          i = proof.end_index + 1
          continue
        }
        if code == 0x11 || code == 0x13 || code == 0x14 || code == 0x15 {
          raise SecondShapeError::SecondUnsupported(
            "indirect call at offset " + instr.offset.to_string(),
          )
        }
        if code == 0xD5 || code == 0xD6 {
          raise SecondShapeError::SecondUnsupported(
            "conditional branch on a reference value at offset " +
            instr.offset.to_string(),
          )
        }
        if code == 0x10 || code == 0x12 {
          match instr.imm {
            @wasm.Imm::Idx(t) => {
              let lf = t - imported
              if lf >= 0 && lf < m.codes.length() {
                st = second_add_cost(
                  st,
                  second_static_cost(code).to_int64(),
                  instr.offset,
                )
                let callee = second_shape(m, lf, memo, visiting)
                st = second_add_cost(st, callee.static_cost, instr.offset)
                match callee.dynamic {
                  None => ()
                  Some(d) => {
                    let pcount = second_param_count(m, lf)
                    let args = match
                      second_call_args(instrs, i, pcount, stable) {
                      Some(a) => a
                      None =>
                        raise SecondShapeError::SecondUnsupported(
                          "call at offset " +
                          instr.offset.to_string() +
                          " has an argument outside the caller's parameter domain",
                        )
                    }
                    match second_substitute(d, args) {
                      Some(x) => dynpart = second_combine(dynpart, Some(x))
                      None =>
                        raise SecondShapeError::SecondUnsupported(
                          "cannot substitute call arguments at offset " +
                          instr.offset.to_string(),
                        )
                    }
                    for lp in callee.loops {
                      match second_substitute(lp.iterations, args) {
                        Some(iterations) =>
                          loops.push({
                            func: lp.func,
                            offset: lp.offset,
                            counter: lp.counter,
                            iterations,
                            zero_check_cost: lp.zero_check_cost,
                            iteration_cost: lp.iteration_cost,
                          })
                        None =>
                          raise SecondShapeError::SecondUnsupported(
                            "cannot substitute a loop bound at offset " +
                            instr.offset.to_string(),
                          )
                      }
                    }
                  }
                }
              } else {
                st = second_add_cost(
                  st,
                  (if code == 0x10 {
                    second_import_call_cost()
                  } else {
                    second_static_cost(code)
                  }).to_int64(),
                  instr.offset,
                )
              }
            }
            _ =>
              st = second_add_cost(
                st,
                second_static_cost(code).to_int64(),
                instr.offset,
              )
          }
        } else if second_dynamic_opcode(code) {
          match second_dynamic_term(instrs, i, stable) {
            Some((c, e)) => {
              st = second_add_cost(st, c, instr.offset)
              dynpart = second_combine(dynpart, e)
            }
            None =>
              raise SecondShapeError::SecondUnsupported(
                "dynamic cost at offset " +
                instr.offset.to_string() +
                " has no parameter or constant size",
              )
          }
        } else {
          st = second_add_cost(
            st,
            second_segment_cost(code).to_int64(),
            instr.offset,
          )
        }
        i = i + 1
      }
      visiting[fi] = false
      let shape = { static_cost: st, dynamic: dynpart, loops, }
      memo[fi] = Some(shape)
      shape
    }
  }
}

///|
fn second_expression(shape : SecondShape) -> SecondExpr {
  match shape.dynamic {
    Some(d) => SecondExpr::Add(SecondExpr::Const(shape.static_cost), d)
    None => SecondExpr::Const(shape.static_cost)
  }
}

///|
fn second_substitute(
  expr : SecondExpr,
  args : Array[SecondExpr?],
) -> SecondExpr? {
  match expr {
    SecondExpr::Const(v) => Some(SecondExpr::Const(v))
    SecondExpr::Param(i) =>
      if i < 0 || i >= args.length() {
        None
      } else {
        args[i]
      }
    SecondExpr::Add(a, b) =>
      match (second_substitute(a, args), second_substitute(b, args)) {
        (Some(x), Some(y)) => Some(SecondExpr::Add(x, y))
        _ => None
      }
    SecondExpr::Sub(a, b) =>
      match (second_substitute(a, args), second_substitute(b, args)) {
        (Some(x), Some(y)) => Some(SecondExpr::Sub(x, y))
        _ => None
      }
    SecondExpr::MulConst(a, c) =>
      match second_substitute(a, args) {
        Some(x) => Some(SecondExpr::MulConst(x, c))
        None => None
      }
    SecondExpr::CeilDiv(a, c) =>
      match second_substitute(a, args) {
        Some(x) => Some(SecondExpr::CeilDiv(x, c))
        None => None
      }
  }
}

///|
fn second_dynamic_opcode(code : Int32) -> Bool {
  match code {
    0x40 | 0xFC08 | 0xFC0A | 0xFC0B | 0xFC0C | 0xFC0E => true
    _ => false
  }
}

///|
fn second_dynamic_term(
  instrs : Array[@wasm.Instr],
  i : Int32,
  stable : Array[Bool],
) -> (Int64, SecondExpr?)? {
  let code = instrs[i].opcode
  if code == 0xFC0F || code == 0xFC11 {
    return Some((SECOND_TABLE_FIXED_COST, None))
  }
  if i == 0 {
    return None
  }
  let prev = instrs[i - 1]
  if prev.opcode == 0x41 {
    match prev.imm {
      @wasm.Imm::I32(c) =>
        if c < 0 {
          None
        } else {
          Some((second_dynamic_cost(code, c.to_int64()), None))
        }
      _ => None
    }
  } else if prev.opcode == 0x20 {
    match prev.imm {
      @wasm.Imm::Idx(k) =>
        if k < 0 || k >= stable.length() || !stable[k] {
          None
        } else {
          let base = match code {
            0x40 => SECOND_GROW_BASE
            _ => SECOND_DYN_BASE
          }
          let unit = match code {
            0x40 =>
              SecondExpr::MulConst(SecondExpr::Param(k), SECOND_GROW_PER_PAGE)
            0xFC0A | 0xFC0B => SecondExpr::CeilDiv(SecondExpr::Param(k), 8L)
            _ => SecondExpr::Param(k)
          }
          Some((base, Some(unit)))
        }
      _ => None
    }
  } else {
    None
  }
}

///|
fn second_writes(instrs : Array[@wasm.Instr], count : Int32) -> Array[Int32] {
  let writes : Array[Int32] = Array::make(count, 0)
  for instr in instrs {
    if instr.opcode == 0x21 || instr.opcode == 0x22 {
      match instr.imm {
        @wasm.Imm::Idx(idx) if idx >= 0 && idx < count => writes[idx] += 1
        _ => ()
      }
    }
  }
  writes
}

///|
fn second_param_types(m : @wasm.Module, fi : Int32) -> Array[Byte] {
  let out : Array[Byte] = []
  if fi < 0 || fi >= m.funcs.length() {
    return out
  }
  let ti = m.funcs[fi]
  if ti < 0 || ti >= m.types.length() {
    return out
  }
  let t = m.types[ti]
  if t.length() < 2 || t[0].to_int() != 0x60 {
    return out
  }
  let mut i = 1
  let mut n = 0
  let mut shift = 0
  while i < t.length() {
    let b = t[i].to_int()
    n = n | ((b & 0x7F) << shift)
    i = i + 1
    if (b & 0x80) == 0 {
      break
    }
    shift = shift + 7
  }
  let mut k = 0
  while k < n && i < t.length() {
    out.push(t[i])
    i = i + 1
    k = k + 1
  }
  out
}

///|
fn second_param_count(m : @wasm.Module, fi : Int32) -> Int32 {
  if fi < 0 || fi >= m.funcs.length() {
    return 0
  }
  let ti = m.funcs[fi]
  if ti < 0 || ti >= m.types.length() {
    return 0
  }
  let t = m.types[ti]
  if t.length() < 2 || t[0].to_int() != 0x60 {
    return 0
  }
  let mut i = 1
  let mut n = 0
  let mut shift = 0
  while i < t.length() {
    let b = t[i].to_int()
    n = n | ((b & 0x7F) << shift)
    i = i + 1
    if (b & 0x80) == 0 {
      break
    }
    shift = shift + 7
  }
  n
}

///|
fn second_call_args(
  instrs : Array[@wasm.Instr],
  call_pos : Int32,
  pcount : Int32,
  stable : Array[Bool],
) -> Array[SecondExpr?]? {
  if pcount < 0 || call_pos < pcount {
    return None
  }
  let out : Array[SecondExpr?] = Array::make(pcount, None)
  let mut k = 0
  while k < pcount {
    let x = instrs[call_pos - pcount + k]
    if x.opcode == 0x20 {
      match x.imm {
        @wasm.Imm::Idx(idx) =>
          if idx < 0 || idx >= stable.length() || !stable[idx] {
            return None
          } else {
            out[k] = Some(SecondExpr::Param(idx))
          }
        _ => return None
      }
    } else if x.opcode == 0x41 {
      match x.imm {
        @wasm.Imm::I32(c) =>
          if c < 0 {
            return None
          } else {
            out[k] = Some(SecondExpr::Const(c.to_int64()))
          }
        _ => return None
      }
    } else {
      return None
    }
    k = k + 1
  }
  Some(out)
}

///|
priv struct SecondCountdown {
  counter_param : Int32
  end_index : Int32
  zero_check_cost : Int64
  iteration_cost : Int64
}

///|
fn second_countdown(
  instrs : Array[@wasm.Instr],
  loop_index : Int32,
  param_types : Array[Byte],
  writes : Array[Int32],
) -> SecondCountdown? {
  if loop_index < 1 || loop_index >= instrs.length() - 10 {
    return None
  }
  let block_op = instrs[loop_index - 1]
  let loop_op = instrs[loop_index]
  if block_op.opcode != 0x02 ||
    !(block_op.imm is BlockType(b'\x40')) ||
    loop_op.opcode != 0x03 ||
    !(loop_op.imm is BlockType(b'\x40')) {
    return None
  }
  let head = loop_index + 1
  let counter = match instrs[head] {
    { opcode: 0x20, imm: Idx(idx), .. } if idx >= 0 &&
      idx < param_types.length() &&
      idx < writes.length() &&
      param_types[idx] == b'\x7F' &&
      writes[idx] == 1 => idx
    _ => return None
  }
  if instrs[head + 1].opcode != 0x45 || !second_index(instrs[head + 2], 0x0D, 1) {
    return None
  }
  let mut back_edge = head + 3
  while back_edge < instrs.length() && second_body_op(instrs[back_edge].opcode) {
    back_edge += 1
  }
  if back_edge < head + 7 ||
    back_edge >= instrs.length() - 2 ||
    !second_index(instrs[back_edge], 0x0C, 0) ||
    instrs[back_edge + 1].opcode != 0x0B ||
    instrs[back_edge + 2].opcode != 0x0B {
    return None
  }
  let decrement = back_edge - 4
  let one = instrs[decrement + 1]
  if !second_index(instrs[decrement], 0x20, counter) ||
    one.opcode != 0x41 ||
    !(one.imm is I32(1)) ||
    instrs[decrement + 2].opcode != 0x6B ||
    !second_index(instrs[decrement + 3], 0x21, counter) {
    return None
  }
  let mut guard_cost = 0L
  for i in head..<(head + 3) {
    guard_cost += second_segment_cost(instrs[i].opcode).to_int64()
  }
  let mut iteration_cost = guard_cost
  for i in (head + 3)..<=back_edge {
    iteration_cost += second_segment_cost(instrs[i].opcode).to_int64()
  }
  let exit_cost = second_segment_cost(0x0B).to_int64()
  Some({
    counter_param: counter,
    end_index: back_edge + 2,
    zero_check_cost: second_segment_cost(0x03).to_int64() +
    guard_cost +
    exit_cost * 2L,
    iteration_cost,
  })
}

///|
fn second_index(instr : @wasm.Instr, opcode : Int32, index : Int32) -> Bool {
  instr.opcode == opcode && instr.imm is Idx(target) && target == index
}

///|
fn second_body_op(opcode : Int32) -> Bool {
  match opcode {
    0x02..<=0x15
    | 0xD5
    | 0xD6
    | 0x40
    | 0xFC08
    | 0xFC0A
    | 0xFC0B
    | 0xFC0C
    | 0xFC0E => false
    _ => true
  }
}

///|
/// 第二实现的可达直接调用点扫描。
///
/// 使用队列按层遍历，而不是第一实现的栈式深度优先；只记录 `call` /
/// `return_call` 的静态目标，不把 `call_indirect` 当作可展开调用。
priv struct SecondCall {
  func : Int32
  offset : Int32
  target : Int32
}

///|
fn second_reachable_calls(m : @wasm.Module, root : Int32) -> Array[SecondCall] {
  let imported = m.imported_func_count()
  let visited : Array[Bool] = Array::make(m.codes.length(), false)
  let queue : Array[Int32] = [root]
  let out : Array[SecondCall] = []
  let mut head = 0
  while head < queue.length() {
    let fi = queue[head]
    head = head + 1
    if fi < 0 || fi >= m.codes.length() || visited[fi] {
      continue
    }
    visited[fi] = true
    for instr in m.codes[fi].instrs {
      if instr.opcode == 0x10 || instr.opcode == 0x12 {
        match instr.imm {
          @wasm.Imm::Idx(target) => {
            out.push({
              func: fi.to_int(),
              offset: instr.offset.to_int(),
              target: target.to_int(),
            })
            let callee = target - imported
            if callee >= 0 && callee < m.codes.length() && !visited[callee] {
              queue.push(callee)
            }
          }
          _ => ()
        }
      }
    }
  }
  out.sort_by(fn(a, b) {
    if a.func != b.func {
      a.func - b.func
    } else {
      a.offset - b.offset
    }
  })
  out
}
