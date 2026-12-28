///|
/// 第二轮基线 P0：bounded-lazy 的 `max_overrun_fuel` 必须是**路径级**上界。
///
/// 线性分段表遇到检查点就重置；如果该检查点只位于 `if/else` 的一支，
/// 另一支的真实路径会带着入口以来累计的成本继续执行，线性表却把它丢掉，
/// 给出偏小的上界。这里用两条构造固定该性质，并附一个独立的指令级路径
/// 枚举 Oracle 做差分：Oracle 不读实现里的 CFG/DP，只按控制流逐条走。

///|
/// 构造两个 `() -> ()` 函数的模块（导出 func 0，无内存）。
fn oc_module(f0 : Bytes, f1 : Bytes) -> Bytes {
  let res : Array[Byte] = []
  for b in b"\x00\x61\x73\x6d\x01\x00\x00\x00".to_array() {
    res.push(b)
  }
  // type: () -> ()
  for b in b"\x01\x04\x01\x60\x00\x00".to_array() {
    res.push(b)
  }
  // func: 2 个，均为 type 0
  for b in b"\x03\x03\x02\x00\x00".to_array() {
    res.push(b)
  }
  // export run -> func 0
  for b in b"\x07\x07\x01\x03\x72\x75\x6e\x00\x00".to_array() {
    res.push(b)
  }
  let payload : Array[Byte] = [b'\x02']
  for body in [f0, f1] {
    let fb : Array[Byte] = [b'\x00']
    for x in body.to_array() {
      fb.push(x)
    }
    for x in @wasm.encode_uleb32(fb.length().reinterpret_as_uint()).to_array() {
      payload.push(x)
    }
    for x in fb {
      payload.push(x)
    }
  }
  res.push(b'\x0a')
  for
    b in @wasm.encode_uleb32(payload.length().reinterpret_as_uint()).to_array() {
    res.push(b)
  }
  for b in payload {
    res.push(b)
  }
  Bytes::from_array(res)
}

///|
/// 50 对 `i32.const 0 ; drop`，成本 100。
fn oc_prefix_50() -> Bytes {
  let out : Array[Byte] = []
  let mut i = 0
  while i < 50 {
    out.push(b'\x41')
    out.push(b'\x00')
    out.push(b'\x1a')
    i = i + 1
  }
  Bytes::from_array(out)
}

///|
/// 100 对 `i32.const 0 ; drop`，成本 200。
fn oc_prefix_100() -> Bytes {
  let out : Array[Byte] = []
  let mut i = 0
  while i < 100 {
    out.push(b'\x41')
    out.push(b'\x00')
    out.push(b'\x1a')
    i = i + 1
  }
  Bytes::from_array(out)
}

///|
/// 低成本被调函数：一对 const/drop，成本 2。
fn oc_callee() -> Bytes {
  Bytes::from_array([b'\x41', b'\x00', b'\x1a', b'\x0b'])
}

///|
/// if/else：入口 103，then 只有 call（检查点），else 200。
/// 真实 else 路径 = 103 + 200 = 303；线性表在 then 的 call 处重置，
/// 只得到 5 + 200 = 205（再与入口自身的 103 取大，仍是 205）。
fn oc_if_body() -> Bytes {
  let out : Array[Byte] = []
  for b in oc_prefix_50().to_array() {
    out.push(b)
  }
  for b in [b'\x41', b'\x01', b'\x04', b'\x40', b'\x10', b'\x01', b'\x05'] {
    out.push(b)
  }
  for b in oc_prefix_100().to_array() {
    out.push(b)
  }
  out.push(b'\x0b')
  out.push(b'\x0b')
  Bytes::from_array(out)
}

///|
/// br_if 跳过 call：入口 100，br_if 段 3，跳过时落到 200 的尾部。
/// 真实上界 = 100 + 1 + 2 + 200 = 303；线性表在 call 处重置得 205。
fn oc_br_if_body() -> Bytes {
  let out : Array[Byte] = []
  for b in oc_prefix_50().to_array() {
    out.push(b)
  }
  for
    b in [
      b'\x02', b'\x40', b'\x41', b'\x01', b'\x0d', b'\x00', b'\x10', b'\x01', b'\x0b',
    ] {
    out.push(b)
  }
  for b in oc_prefix_100().to_array() {
    out.push(b)
  }
  out.push(b'\x0b')
  Bytes::from_array(out)
}

///|
/// br_table 的两个目标：一个落到 call（检查点），另一个跳过 call 直达 200 的尾部。
/// 跳过路径 = 104 + 200 = 304；线性表在 call 处重置得 205。
fn oc_br_table_body() -> Bytes {
  let out : Array[Byte] = []
  for b in oc_prefix_50().to_array() {
    out.push(b)
  }
  // block ; block ; i32.const 0 ; br_table [0] default 1
  for
    b in [
      b'\x02', b'\x40', b'\x02', b'\x40', b'\x41', b'\x00', b'\x0e', b'\x01', b'\x00',
      b'\x01',
    ] {
    out.push(b)
  }
  // end(inner) ; call 1 ; end(outer)
  for b in [b'\x0b', b'\x10', b'\x01', b'\x0b'] {
    out.push(b)
  }
  for b in oc_prefix_100().to_array() {
    out.push(b)
  }
  out.push(b'\x0b')
  Bytes::from_array(out)
}

///|
/// 嵌套 block/if：then 含 call，else 用 br 跳出外层块；then 路径在 call 之后
/// 还要走过 if 后的 200 与外层块后的 200。
fn oc_nested_body() -> Bytes {
  let out : Array[Byte] = []
  for b in oc_prefix_50().to_array() {
    out.push(b)
  }
  // block ; i32.const 1 ; if
  for b in [b'\x02', b'\x40', b'\x41', b'\x01', b'\x04', b'\x40'] {
    out.push(b)
  }
  // then: call 1 ; else ; br 1
  for b in [b'\x10', b'\x01', b'\x05', b'\x0c', b'\x01'] {
    out.push(b)
  }
  out.push(b'\x0b') // end if
  for b in oc_prefix_100().to_array() {
    out.push(b)
  }
  out.push(b'\x0b') // end block
  for b in oc_prefix_100().to_array() {
    out.push(b)
  }
  out.push(b'\x0b')
  Bytes::from_array(out)
}

///|
/// 插桩 + 取 bounded-lazy 的超额上界。
fn oc_instrument(body : Bytes) -> @instrument.InstrumentResult raise {
  let input = oc_module(body, oc_callee())
  let cfg = @instrument.Config::{
    policy: @instrument.Policy::BoundedLazy,
    emit: @instrument.Emit::Inline,
    start_fuel: 100000000L,
    prefix: "__lf_",
    dynamic: @instrument.DynamicMode::Helper,
    keep_debug: false,
    cert: true,
  }
  @instrument.instrument(input, cfg)
}

///|
/// P0：if/else 中只有 then 含调用时，else 路径不能被虚假重置。
test "R-04 skipped call check point does not reset the else path" {
  let laz = oc_instrument(oc_if_body())
  assert_eq(laz.max_overrun_fuel, 303)
  let input = oc_module(oc_if_body(), oc_callee())
  let r = @verify.verify(
    laz.bytes,
    Some(input),
    @verify.VerifyConfig::default(),
  )
  assert_true(r.ok)
}

///|
/// P0：br_if 跳过 call 时，超额上界必须覆盖跳转后的真实路径。
test "R-04 br_if skipping a call check point is covered by the bound" {
  let laz = oc_instrument(oc_br_if_body())
  assert_eq(laz.max_overrun_fuel, 303)
  let input = oc_module(oc_br_if_body(), oc_callee())
  let r = @verify.verify(
    laz.bytes,
    Some(input),
    @verify.VerifyConfig::default(),
  )
  assert_true(r.ok)
}

///|
/// P0：br_table 的每条目标路径都要覆盖；跳过 call 的那条不能被重置。
test "R-04 br_table targets are all covered by the path bound" {
  let laz = oc_instrument(oc_br_table_body())
  assert_eq(laz.max_overrun_fuel, 304)
  let input = oc_module(oc_br_table_body(), oc_callee())
  let r = @verify.verify(
    laz.bytes,
    Some(input),
    @verify.VerifyConfig::default(),
  )
  assert_true(r.ok)
}

///|
/// P0：嵌套 block/if 的不同分支不能被错误合并。
test "R-04 nested block and if keep branch costs separate" {
  let laz = oc_instrument(oc_nested_body())
  assert_eq(laz.max_overrun_fuel, 405)
  let input = oc_module(oc_nested_body(), oc_callee())
  let r = @verify.verify(
    laz.bytes,
    Some(input),
    @verify.VerifyConfig::default(),
  )
  assert_true(r.ok)
}

///|
/// loop 回边：每次真正经过环头才重置。环头之后 200 + 回边 2 = 202；
/// 入口段 20 之后最多到环头检查，不能被回边重复累计。
test "R-04 loop back edge resets at the loop head on every iteration" {
  let out : Array[Byte] = []
  let mut i = 0
  while i < 10 {
    out.push(b'\x41')
    out.push(b'\x00')
    out.push(b'\x1a')
    i = i + 1
  }
  for b in [b'\x03', b'\x40'] {
    out.push(b)
  }
  for b in oc_prefix_100().to_array() {
    out.push(b)
  }
  for b in [b'\x0c', b'\x00', b'\x0b', b'\x0b'] {
    out.push(b)
  }
  let body = Bytes::from_array(out)
  let laz = oc_instrument(body)
  assert_eq(laz.max_overrun_fuel, 202)
  let input = oc_module(body, oc_callee())
  let r = @verify.verify(
    laz.bytes,
    Some(input),
    @verify.VerifyConfig::default(),
  )
  assert_true(r.ok)
}

// ---------------------------------------------------------------------------
// 独立路径枚举 Oracle
// ---------------------------------------------------------------------------

///|
/// Oracle 的结构解析结果：开括号的 end / else 位置，以及每个分支的目标。
struct OcMaps {
  end_of : Array[Int32]
  else_of : Array[Int32]
  jumps : Array[Array[Int32]]
}

///|
/// 只按指令流解析结构化标签，不调用 plan/verify 的任何 CFG 代码。
fn oc_maps(instrs : Array[@wasm.Instr]) -> OcMaps raise {
  let n = instrs.length()
  let end_of : Array[Int32] = Array::make(n, -1)
  let else_of : Array[Int32] = Array::make(n, -1)
  let stack : Array[Int32] = []
  let mut sp = 0
  let mut i = 0
  while i < n {
    let code = instrs[i].opcode
    if code == 0x02 || code == 0x03 || code == 0x04 {
      if sp < stack.length() {
        stack[sp] = i
      } else {
        stack.push(i)
      }
      sp = sp + 1
    } else if code == 0x05 {
      if sp > 0 {
        else_of[stack[sp - 1]] = i
      }
    } else if code == 0x0B {
      if sp > 0 {
        sp = sp - 1
        end_of[stack[sp]] = i
      }
    }
    i = i + 1
  }
  let jumps : Array[Array[Int32]] = Array::make(n, [])
  sp = 0
  i = 0
  while i < n {
    let code = instrs[i].opcode
    if code == 0x02 || code == 0x03 || code == 0x04 {
      if sp < stack.length() {
        stack[sp] = i
      } else {
        stack.push(i)
      }
      sp = sp + 1
    } else if code == 0x0B {
      if sp > 0 {
        sp = sp - 1
      }
    } else if code == 0x0C || code == 0x0D {
      match instrs[i].imm {
        @wasm.Imm::Idx(l) => {
          let t = oc_label(instrs, end_of, stack, sp, l)
          if t >= 0 {
            jumps[i].push(t)
          }
        }
        _ => raise @wasm.LfError::Malformed("br without label", 0)
      }
    } else if code == 0x0E {
      match instrs[i].imm {
        @wasm.Imm::BrTable(ls, d) => {
          for l in ls {
            let t = oc_label(instrs, end_of, stack, sp, l)
            if t >= 0 {
              jumps[i].push(t)
            }
          }
          let t = oc_label(instrs, end_of, stack, sp, d)
          if t >= 0 {
            jumps[i].push(t)
          }
        }
        _ => raise @wasm.LfError::Malformed("br_table without table", 0)
      }
    }
    i = i + 1
  }
  { end_of, else_of, jumps, }
}

///|
/// 标签深度 -> 指令位置。
fn oc_label(
  instrs : Array[@wasm.Instr],
  end_of : Array[Int32],
  stack : Array[Int32],
  sp : Int32,
  depth : Int32,
) -> Int32 {
  if depth < 0 || depth > sp {
    return -1
  }
  if depth == sp {
    return instrs.length()
  }
  let op = stack[sp - 1 - depth]
  if instrs[op].opcode == 0x03 {
    op + 1
  } else if end_of[op] < 0 {
    -1
  } else {
    end_of[op] + 1
  }
}

///|
/// 在指令级枚举所有执行路径，按“进入分段时扣/重置 run”的口径取最大。
///
/// `cur` 是当前分段下标；`best` 记录到目前为止的最大 run。
fn oc_walk(
  instrs : Array[@wasm.Instr],
  segs : Array[@plan.Segment],
  seg_at : Array[Int32],
  maps : OcMaps,
  pos : Int32,
  cur : Int32,
  run : Int32,
  best : Int32,
  budget : Int32,
) -> Int32 {
  if budget <= 0 {
    abort("path enumeration budget exhausted")
  }
  if pos < 0 || pos >= instrs.length() {
    return best
  }
  let s = seg_at[pos]
  let mut run2 = run
  let mut best2 = best
  let mut cur2 = cur
  if s >= 0 {
    if s != cur {
      let seg = segs[s]
      if seg.is_loop_head || seg.is_entry || seg.call_target >= 0 {
        run2 = seg.cost
      } else {
        run2 = run + seg.cost
      }
      if run2 > best2 {
        best2 = run2
      }
    }
    cur2 = s
  }
  let code = instrs[pos].opcode
  if code == 0x04 {
    let end = maps.end_of[pos]
    let els = maps.else_of[pos]
    let then_p = pos + 1
    let then_b = if then_p >= els && els >= 0 { end + 1 } else { then_p }
    let else_p = if els >= 0 {
      if els + 1 >= end {
        end + 1
      } else {
        els + 1
      }
    } else {
      end + 1
    }
    let a = oc_walk(
      instrs,
      segs,
      seg_at,
      maps,
      then_b,
      cur2,
      run2,
      best2,
      budget - 1,
    )
    let b = oc_walk(
      instrs,
      segs,
      seg_at,
      maps,
      else_p,
      cur2,
      run2,
      best2,
      budget - 1,
    )
    if a > b {
      a
    } else {
      b
    }
  } else if code == 0x05 {
    let end = maps.end_of[find_if_of(maps, pos)]
    oc_walk(instrs, segs, seg_at, maps, end + 1, cur2, run2, best2, budget - 1)
  } else if code == 0x02 {
    oc_walk(instrs, segs, seg_at, maps, pos + 1, cur2, run2, best2, budget - 1)
  } else if code == 0x03 {
    // Oracle 只覆盖无循环模块；遇到 loop 直接判为不适用。
    -1
  } else if code == 0x0B {
    oc_walk(instrs, segs, seg_at, maps, pos + 1, cur2, run2, best2, budget - 1)
  } else if code == 0x0C {
    if maps.jumps[pos].length() == 0 {
      -1
    } else {
      oc_walk(
        instrs,
        segs,
        seg_at,
        maps,
        maps.jumps[pos][0],
        cur2,
        run2,
        best2,
        budget - 1,
      )
    }
  } else if code == 0x0D {
    let a = if maps.jumps[pos].length() == 0 {
      -1
    } else {
      oc_walk(
        instrs,
        segs,
        seg_at,
        maps,
        maps.jumps[pos][0],
        cur2,
        run2,
        best2,
        budget - 1,
      )
    }
    let b = oc_walk(
      instrs,
      segs,
      seg_at,
      maps,
      pos + 1,
      cur2,
      run2,
      best2,
      budget - 1,
    )
    if a > b {
      a
    } else {
      b
    }
  } else if code == 0x0E {
    if maps.jumps[pos].length() == 0 {
      -1
    } else {
      let mut m = 0
      for t in maps.jumps[pos] {
        let v = oc_walk(
          instrs,
          segs,
          seg_at,
          maps,
          t,
          cur2,
          run2,
          best2,
          budget - 1,
        )
        if v > m {
          m = v
        }
      }
      m
    }
  } else if code == 0x0F || code == 0x12 || code == 0x13 || code == 0x00 {
    best2
  } else {
    oc_walk(instrs, segs, seg_at, maps, pos + 1, cur2, run2, best2, budget - 1)
  }
}

///|
/// 找 `else` 所属 `if` 的位置（Oracle 自备，只用于 else 的跳转）。
fn find_if_of(maps : OcMaps, else_pos : Int32) -> Int32 {
  let mut i = 0
  while i < maps.else_of.length() {
    if maps.else_of[i] == else_pos {
      return i
    }
    i = i + 1
  }
  -1
}

///|
/// 对给定函数体跑 Oracle，返回路径级超额上界；含循环返回 -1。
fn oc_oracle(f0 : Bytes, f1 : Bytes) -> Int32 raise {
  let input = oc_module(f0, f1)
  let m = @wasm.decode_module(input)
  let planner = @plan.Planner::new(@cost.default_cost_model(), 0)
  let fp = planner.plan_func(0, m.codes[0])
  let instrs = m.codes[0].instrs
  let n = instrs.length()
  let seg_at : Array[Int32] = Array::make(n, -1)
  let mut si = 0
  for seg in fp.segments {
    let mut p = seg.start_index
    let e = seg.start_index + seg.length
    while p < e && p < n {
      seg_at[p] = si
      p = p + 1
    }
    si = si + 1
  }
  let maps = oc_maps(instrs)
  oc_walk(instrs, fp.segments, seg_at, maps, 0, -1, 0, 0, 100000)
}

///|
/// P0 差分：Oracle 与实现给出的路径级上界必须相等。
test "R-04 independent path enumeration agrees with the planner" {
  let f1 = oc_callee()
  let cases = [
    oc_if_body(),
    oc_br_if_body(),
    oc_br_table_body(),
    oc_nested_body(),
  ]
  for body in cases {
    let oracle = oc_oracle(body, f1)
    if oracle >= 0 {
      let input = oc_module(body, f1)
      let planner = @plan.Planner::new(@cost.default_cost_model(), 0)
      let m = @wasm.decode_module(input)
      let fp = planner.plan_func(0, m.codes[0])
      assert_eq(oracle, fp.max_overrun_fuel())
    }
  }
}
