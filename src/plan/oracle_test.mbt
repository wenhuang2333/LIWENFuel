///|
/// R-07：Bound 分析的差分 oracle 与控制流修正。
///
/// 两件事同时被验证：
/// 1. **控制流修正**：`br 0` 在 `block` 内是“跳出该 block”，外层继续；
///    原实现把 `br` 一律当作终止，会**少算**外层成本。这里断言修正后的数字。
/// 2. **差分 oracle**：对无调用、无循环的小模块，穷举枚举所有路径得到的
///    最坏成本，必须与分析器完全相等。两者实现不同（枚举 vs 分支传播），
///    相等才有意义。

///|
/// 构造 `() -> i32` 模块并解码（本包测试自备，不依赖 integration 的 helper）。
fn box_module(body : Bytes) -> @wasm.Module raise {
  let res : Array[Byte] = []
  for b in b"\x00\x61\x73\x6d\x01\x00\x00\x00".to_array() {
    res.push(b)
  }
  for b in b"\x01\x05\x01\x60\x00\x01\x7f".to_array() {
    res.push(b)
  }
  for b in b"\x03\x02\x01\x00".to_array() {
    res.push(b)
  }
  // 导出 run（ASCII 名称直接写字节，避免测试依赖 utf8 包）
  let ep : Array[Byte] = [b'\x01', b'\x03', b'r', b'u', b'n']
  ep.push(b'\x00')
  ep.push(b'\x00')
  push_sec(res, 7, ep)
  // 代码节
  let fb : Array[Byte] = [b'\x00']
  for b in body.to_array() {
    fb.push(b)
  }
  let cp : Array[Byte] = [b'\x01']
  for b in encode_uleb32(fb.length()) {
    cp.push(b)
  }
  for b in fb {
    cp.push(b)
  }
  push_sec(res, 10, cp)
  @wasm.decode_module(Bytes::from_array(res))
}

///|
/// 追加一节。
fn push_sec(res : Array[Byte], id : Byte, payload : Array[Byte]) -> Unit {
  res.push(id)
  for b in encode_uleb32(payload.length()) {
    res.push(b)
  }
  for b in payload {
    res.push(b)
  }
}

///|
/// 最小 ULEB128 编码。
fn encode_uleb32(n : Int32) -> Array[Byte] {
  let out : Array[Byte] = []
  let mut v = n
  let mut more = true
  while more {
    let b = v & 0x7F
    v = v >> 7
    if v == 0 {
      out.push(b.to_byte())
      more = false
    } else {
      out.push((b | 0x80).to_byte())
    }
  }
  out
}

///|
/// 断言分析器与穷举 oracle 在该模块上给出同一结果。
fn assert_oracle_agrees(m : @wasm.Module, label : String) -> Int64 raise {
  let cm = @cost.default_cost_model()
  let analysed = @plan.analyse_module(m, cm)
  assert_eq(analysed.length(), 1)
  match analysed[0] {
    @plan.BoundResult::Bounded(a) => {
      let oracle = @plan.enumerate_bound(m, cm, 0)
      match oracle {
        Some(e) =>
          if a != e {
            abort(
              label + ": analyser=" + a.to_string() + " oracle=" + e.to_string(),
            )
          }
        None => ()
      }
      a
    }
    @plan.BoundResult::Failed(_) => abort(label + ": expected bounded")
  }
}

///|
test "R-07 straight-line matches oracle" {
  // const 1 ; const 2 ; add → 3
  let m = box_module(b"\x41\x01\x41\x02\x6a\x0b")
  assert_eq(assert_oracle_agrees(m, "straight"), 3L)
}

///|
test "R-07 if/else takes the max branch, matches oracle" {
  // const ; if ; const const add ; else const ; end
  let m = box_module(
    b"\x41\x01\x04\x40\x41\x02\x41\x03\x6a\x05\x41\x04\x0b\x0b",
  )
  let v = assert_oracle_agrees(m, "ifelse")
  // const(1) + if(2) + max(then 3, else 1) = 6
  assert_eq(v, 6L)
}

///|
test "R-07 br inside block continues in outer sequence" {
  // block ; const ; br 0 ; const(dead) ; end ; const(1) ; const(2) ; add ; end
  // 正确语义：block 内 const(1)+br(2)，跳出 block 后外层继续 const+const+add(3)。
  // 成本 = 1 + 2 + 1 + 1 + 1 = 6（外层 clobber 仍执行）。
  let m = box_module(
    b"\x02\x40\x41\x01\x0c\x00\x41\x09\x0b\x41\x01\x41\x02\x6a\x0b",
  )
  let v = assert_oracle_agrees(m, "br-in-block")
  assert_eq(v, 6L)
}

///|
test "R-07 nested block br depth resolves to the right level" {
  // block ; block ; const ; br 1 ; end ; const(dead) ; end ; const ; end
  // br 1 跳出两层 block，外层后续的 const 仍执行。
  let m = box_module(
    b"\x02\x40\x02\x40\x41\x01\x0c\x01\x0b\x41\x09\x0b\x41\x05\x0b",
  )
  let v = assert_oracle_agrees(m, "br-depth-1")
  // block(0) + block(0) + const(1) + br(2) + 外层 const(1) = 4
  assert_eq(v, 4L)
}

///|
test "R-07 br_if keeps both paths and takes the max" {
  // block ; const ; const(cond) ; br_if 0 ; const ; end ; const ; end
  let m = box_module(
    b"\x02\x40\x41\x01\x41\x00\x0d\x00\x41\x02\x0b\x41\x03\x0b",
  )
  let v = assert_oracle_agrees(m, "br_if")
  // 两条互斥路径取最大：落空 1+1+2+1+1(const 3)=6；跳转 1+1+2+1=5。max = 6。
  assert_eq(v, 6L)
}

///|
test "R-07 return stops only the current function path" {
  // const ; return ; const(dead) ; end
  let m = box_module(b"\x41\x01\x0f\x41\x09\x0b")
  let v = assert_oracle_agrees(m, "return")
  assert_eq(v, 3L)
}

///|
test "R-07 unreachable ends reachable cost" {
  let m = box_module(b"\x41\x01\x00\x41\x09\x0b")
  let v = assert_oracle_agrees(m, "unreachable")
  // const(1) + unreachable(1) = 2；其后的 const 是死代码
  assert_eq(v, 2L)
}

///|
test "R-07 loop stays unbounded" {
  let m = box_module(b"\x03\x40\x41\x01\x0c\x00\x0b\x0b")
  let cm = @cost.default_cost_model()
  let r = @plan.analyse_module(m, cm)
  match r[0] {
    @plan.BoundResult::Failed(@plan.BoundFail::Loop) => ()
    _ => abort("loop should be unprovable")
  }
}

///|
test "R-06 analyse_module reports Overflow instead of a wrapped bound" {
  // 与 bound_module 共用同一个 65 层二倍 DAG：每层调用下一层两次，
  // 真实成本超过 i64。旧实现回绕成 Bounded(-10)；现在必须失败为 Overflow。
  let m = @wasm.decode_module(doubling_dag(65))
  let r = @plan.analyse_module(m, @cost.default_cost_model())
  match r[0] {
    @plan.BoundResult::Failed(@plan.BoundFail::Overflow) => ()
    @plan.BoundResult::Bounded(v) =>
      abort("overflow wrapped into Bounded(" + v.to_string() + ")")
    @plan.BoundResult::Failed(_) =>
      abort("expected Overflow, got a different failure")
  }
}

///|
test "R-06 analyse_module keeps exact bounds below the i64 ceiling" {
  // 对照：20 层仍在可表示范围内，必须是精确的正数而不是“报溢出”。
  let m = @wasm.decode_module(doubling_dag(20))
  let r = @plan.analyse_module(m, @cost.default_cost_model())
  match r[0] {
    @plan.BoundResult::Bounded(v) => assert_true(v > 0L)
    @plan.BoundResult::Failed(_) => abort("small DAG must remain bounded")
  }
}

///|
test "R-07 block without back edge is not treated as loop" {
  // loop ; const ; end（无回边）→ 有界
  let m = box_module(b"\x03\x40\x41\x01\x0b\x0b")
  let cm = @cost.default_cost_model()
  let r = @plan.analyse_module(m, cm)
  match r[0] {
    @plan.BoundResult::Bounded(v) => assert_eq(v, 1L)
    _ => abort("no-back-edge loop should be bounded")
  }
  let _ = cm
}

///|
test "R-07 R-10 dynamic cost arithmetic stays inside i64 at max u32" {
  // memory.fill 的 n 取最大 u32：10 + ceil(n/8) 远小于 i64 上界；
  // memory.grow 的 Δ 取最大 u32：200 + 8192*Δ 同样远小于 i64 上界。
  let max_u32 = 4294967295L
  let fill = @cost.dynamic_cost(0xFC0B, max_u32)
  let grow = @cost.dynamic_cost(0x40, max_u32)
  // 10 + ((2^32-1)+7)>>3 = 10 + 536870912 = 536870922
  assert_eq(fill, 536870922L)
  // 200 + 8192*(2^32-1) = 200 + 35184372080640 = 35184372080840
  assert_eq(grow, 35184372080840L)
  // 两者都远小于 2^63-1，且为正
  assert_true(fill > 0L)
  assert_true(grow > 0L)
  assert_true(grow < 9223372036854775807L)
}
