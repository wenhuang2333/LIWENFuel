///|
/// 构造一个模块：函数 `f` 的函数体由给定的指令字节序列定义。
///
/// 节内容用 `@wasm.encode_uleb32` 生成长度前缀，避免手写长度出错。
fn build_module_with_body(body : Bytes) -> Bytes {
  let res = []
  for b in b"\x00\x61\x73\x6d\x01\x00\x00\x00".to_array() {
    res.push(b)
  }
  // 类型节：1 个类型 () -> ()
  for b in b"\x01\x04\x01\x60\x00\x00".to_array() {
    res.push(b)
  }
  // 函数节
  for b in b"\x03\x02\x01\x00".to_array() {
    res.push(b)
  }
  // 代码节：count=1，body_size，locals=0，body
  let fb = [] // 函数体字节
  fb.push(b'\x00') // 局部变量声明组数量为 0
  for b in body.to_array() {
    fb.push(b)
  }
  let payload = [] // 代码节载荷
  payload.push(b'\x01')
  for b in @wasm.encode_uleb32(fb.length().reinterpret_as_uint()).to_array() {
    payload.push(b)
  }
  for b in fb {
    payload.push(b)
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
/// 规划一个模块中的第 0 个函数。
fn plan_first(body : Bytes) -> @plan.FuncPlan raise {
  let m = @wasm.decode_module(build_module_with_body(body))
  let planner = @plan.Planner::new(@cost.default_cost_model(), 0)
  planner.plan_func(0, m.codes[0])
}

///|
test "FR-04 straight-line segment: one segment, summed cost" {
  // i32.const 1 ; i32.const 2 ; i32.add ; end
  let p = plan_first(b"\x41\x01\x41\x02\x6a\x0b")
  assert_eq(p.segments.length(), 1)
  assert_eq(p.segments[0].cost, 3)
  assert_eq(p.segments[0].start_index, 0)
  assert_eq(p.max_segment_cost, 3)
}

///|
test "FR-04 br_if terminates segment and opens a new one" {
  // i32.const 1 ; br_if 0 ; i32.const 2 ; end
  let p = plan_first(b"\x41\x01\x0d\x00\x41\x02\x0b")
  // 段1: const(1) + br_if(2) = 3；段2: const(1) + end(0) = 1
  assert_eq(p.segments.length(), 2)
  assert_eq(p.segments[0].cost, 3)
  assert_eq(p.segments[1].cost, 1)
  assert_eq(p.max_segment_cost, 3)
}

///|
test "FR-04 block closes segment and opens a new one" {
  // block ; i32.const 1 ; end ; i32.const 2 ; end
  let p = plan_first(b"\x02\x40\x41\x01\x0b\x41\x02\x0b")
  // 段1: block(0) 成本 0 → 不放置计量点（R6）
  // 段2: const(1) = 1
  // 段3: const(1) = 1
  assert_eq(p.segments.length(), 2)
  assert_eq(p.segments[0].cost, 1)
  assert_eq(p.segments[1].cost, 1)
}

///|
test "FR-04 zero-cost segment yields no charge point" {
  // nop ; nop ; end
  let p = plan_first(b"\x01\x01\x0b")
  assert_eq(p.segments.length(), 0)
  assert_eq(p.max_segment_cost, 0)
}

///|
test "FR-04 unconditional branch creates dead zone" {
  // i32.const 1 ; br 0 ; i32.const 2 ; i32.const 3 ; end
  let p = plan_first(b"\x41\x01\x0c\x00\x41\x02\x41\x03\x0b")
  // 段1: const(1) + br(2) = 3；其后为死区，不放置计量点
  assert_eq(p.segments.length(), 1)
  assert_eq(p.segments[0].cost, 3)
}

///|
test "FR-04 call uses fixed cost" {
  // call 0 ; end（call 指向本模块的函数 0）
  let p = plan_first(b"\x10\x00\x0b")
  assert_eq(p.segments.length(), 1)
  assert_eq(p.segments[0].cost, 5)
}

///|
test "FR-04 memory.grow is a dynamic site with zero static cost" {
  // i32.const 1 ; memory.grow 0 ; end
  let p = plan_first(b"\x41\x01\x40\x00\x0b")
  assert_eq(p.dynamic_sites.length(), 1)
  assert_eq(p.dynamic_sites[0].1, 0x40)
  // memory.grow 静态成本为 0，由辅助函数计费
  assert_eq(p.segments[0].cost, 1)
}

///|
test "FR-04 loop body opens a new segment" {
  // loop ; i32.const 1 ; end ; end
  let p = plan_first(b"\x03\x40\x41\x01\x0b\x0b")
  assert_eq(p.segments.length(), 1)
  assert_eq(p.segments[0].cost, 1)
}

///|
test "FR-04 if splits into then and else branches" {
  // i32.const 1 ; if ; i32.const 2 ; else ; i32.const 3 ; end ; end
  let p = plan_first(b"\x41\x01\x04\x40\x41\x02\x05\x41\x03\x0b\x0b")
  // 段1: const(1) + if(2) = 3
  // 段2: const(1) = 1
  // 段3: const(1) = 1
  assert_eq(p.segments.length(), 3)
  assert_eq(p.segments[0].cost, 3)
  assert_eq(p.segments[1].cost, 1)
  assert_eq(p.segments[2].cost, 1)
}

///|
test "FR-04 function entry segment is marked as entry" {
  let p = plan_first(b"\x41\x01\x0b")
  assert_true(p.segments[0].is_entry)
}

///|
/// br_on_null 与 br_if 同为条件分支：必须终结当前分段，否则取分支的路径会
/// 被预扣后续（未执行）指令的成本，违反 T-Exact。
test "FR-04 br_on_null terminates segment and opens a new one" {
  // block ; ref.null func ; br_on_null 0 ; i32.const 1 ; drop ; end ; end
  let p = plan_first(b"\x02\x40\xd0\x70\xd5\x00\x41\x01\x1a\x0b\x0b")
  // 段1: ref.null(1) + br_on_null(2) = 3；段2: const(1) + drop(1) = 2
  assert_eq(p.segments.length(), 2)
  assert_eq(p.segments[0].cost, 3)
  assert_eq(p.segments[1].cost, 2)
  assert_eq(p.max_segment_cost, 3)
}

///|
/// br_on_non_null 同样是条件分支，按同一规则分段。
test "FR-04 br_on_non_null terminates segment and opens a new one" {
  // block ; ref.null func ; br_on_non_null 0 ; i32.const 1 ; drop ; end ; end
  let p = plan_first(b"\x02\x40\xd0\x70\xd6\x00\x41\x01\x1a\x0b\x0b")
  assert_eq(p.segments.length(), 2)
  assert_eq(p.segments[0].cost, 3)
  assert_eq(p.segments[1].cost, 2)
  assert_eq(p.max_segment_cost, 3)
}

///|
test "CM-05 max_overrun_paths does not share branch jump lists" {
  // block { block { i32.const 1; br 0 }; i32.const 2; br 0 }; i32.const 3; end
  // If jumps arrays were aliased, inner br 0 and outer br 0 would share targets
  // and create a false backward edge / cycle returning -1.
  let m = @wasm.decode_module(
    build_module_with_body(
      b"\x02\x40\x02\x40\x41\x01\x0c\x00\x0b\x41\x02\x0c\x00\x0b\x41\x03\x0b",
    ),
  )
  let planner = @plan.Planner::new(@cost.default_cost_model(), 0)
  let p = planner.plan_func(0, m.codes[0])
  let overrun = @plan.max_overrun_paths(m.codes[0].instrs, p.segments)
  assert_true(overrun >= 0)
}
