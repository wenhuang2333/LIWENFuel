///|
/// 用函数体字节构造模块（`() -> ()`，无导出）。
fn module_of(body : Bytes) -> Bytes {
  let res : Array[Byte] = []
  for b in b"\x00\x61\x73\x6d\x01\x00\x00\x00".to_array() {
    res.push(b)
  }
  for b in b"\x01\x04\x01\x60\x00\x00".to_array() {
    res.push(b)
  }
  for b in b"\x03\x02\x01\x00".to_array() {
    res.push(b)
  }
  let fb : Array[Byte] = [b'\x00']
  for b in body.to_array() {
    fb.push(b)
  }
  let payload : Array[Byte] = [b'\x01']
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
/// 分析第 0 个函数的上界。
fn bound_of(body : Bytes) -> @plan.Bound raise {
  let m = @wasm.decode_module(module_of(body))
  let r = @plan.bound_module(m, @cost.default_cost_model(), None)
  r.funcs[0].bound
}

///|
test "FR-17 straight-line bound is exact" {
  // i32.const 1 ; i32.const 2 ; i32.add ; end → 1+1+1 = 3
  assert_true(bound_is(bound_of(b"\x41\x01\x41\x02\x6a\x0b"), 3L))
}

///|
test "FR-17 if takes maximum of branches" {
  // const(1) ; if(2) ; then const(1) ; else const(1)+const(1) ; end ; end
  // 1 + 2 + max(1, 2) = 4
  assert_true(
    bound_is(
      bound_of(b"\x41\x01\x04\x40\x41\x02\x05\x41\x03\x41\x04\x0b\x0b"),
      5L,
    ),
  )
}

///|
test "FR-17 loop gives Unbounded(Loop)" {
  let b = bound_of(b"\x03\x40\x41\x01\x0c\x00\x0b\x0b")
  match b {
    @plan.Bound::Unbounded(@plan.UnboundReason::Loop) => ()
    _ => abort("expected Loop")
  }
}

///|
test "FR-17 loop without a back edge executes at most once" {
  // (loop (block (br 0)) i32.const 1 drop)
  let m = @wasm.decode_module(
    module_of(b"\x03\x40\x02\x40\x0c\x00\x0b\x41\x01\x1a\x0b\x0b"),
  )
  let cm = @cost.default_cost_model()
  match
    (
      @plan.bound_module(m, cm, None).funcs[0].bound,
      @plan.analyse_module(m, cm)[0],
    ) {
    (@plan.Bound::Bounded(cost), @plan.BoundResult::Bounded(independent)) => {
      assert_eq(cost, 4L)
      assert_eq(cost, independent)
    }
    _ => abort("expected a bound for a single-pass loop")
  }
}

///|
test "FR-17 a nested table branch to the loop stays unbounded" {
  // The default br_table target (depth 1) re-enters the loop from the block.
  let result = bound_of(b"\x03\x40\x02\x40\x41\x00\x0e\x01\x00\x01\x0b\x0b\x0b")
  match result {
    @plan.Bound::Unbounded(@plan.UnboundReason::Loop) => ()
    _ => abort("expected a possible back edge")
  }
}

///|
test "FR-17 call_indirect gives Unbounded(IndirectCall)" {
  // i32.const 0 ; call_indirect (type 0) (table 0) ; end
  let b = bound_of(b"\x41\x00\x11\x00\x00\x0b")
  match b {
    @plan.Bound::Unbounded(@plan.UnboundReason::IndirectCall) => ()
    _ => abort("expected IndirectCall")
  }
}

///|
test "FR-17 dynamic instruction gives Unbounded(DataDependent)" {
  // 需要内存节；这里用 memory.grow，模块先补内存节
  let res : Array[Byte] = []
  for x in b"\x00\x61\x73\x6d\x01\x00\x00\x00".to_array() {
    res.push(x)
  }
  for x in b"\x01\x04\x01\x60\x00\x00".to_array() {
    res.push(x)
  }
  for x in b"\x03\x02\x01\x00".to_array() {
    res.push(x)
  }
  for x in b"\x05\x03\x01\x00\x01".to_array() {
    res.push(x)
  }
  let fb : Array[Byte] = [b'\x00']
  for x in b"\x41\x01\x40\x00\x1a\x0b".to_array() {
    fb.push(x)
  }
  let payload : Array[Byte] = [b'\x01']
  for x in @wasm.encode_uleb32(fb.length().reinterpret_as_uint()).to_array() {
    payload.push(x)
  }
  for x in fb {
    payload.push(x)
  }
  res.push(b'\x0a')
  for
    x in @wasm.encode_uleb32(payload.length().reinterpret_as_uint()).to_array() {
    res.push(x)
  }
  for x in payload {
    res.push(x)
  }
  let m = @wasm.decode_module(Bytes::from_array(res))
  let r = @plan.bound_module(m, @cost.default_cost_model(), None)
  match r.funcs[0].bound {
    @plan.Bound::Unbounded(@plan.UnboundReason::DataDependent) => ()
    _ => abort("expected DataDependent")
  }
}

///|
test "FR-17 nested if accumulates maximum" {
  // const(1) ; if(2) ; const(1) ; if(2) ; const(1) ; else const(1) ; end ; else const(1) ; end ; end
  // 1 + 2 + (1 + 2 + 1) = 7
  assert_true(
    bound_is(
      bound_of(
        b"\x41\x01\x04\x40\x41\x01\x04\x40\x41\x01\x05\x41\x01\x0b\x05\x41\x01\x0b\x0b",
      ),
      7L,
    ),
  )
}

///|
test "FR-17 return stops path" {
  // const(1) ; return ; const(1) ; end → 1 + 2 = 3
  assert_true(bound_is(bound_of(b"\x41\x01\x0f\x41\x01\x0b"), 3L))
}

///|
/// 上界是否等于给定值。
fn bound_is(b : @plan.Bound, want : Int64) -> Bool {
  match b {
    @plan.Bound::Bounded(v) => v == want
    _ => false
  }
}

///|
/// D04：递归落在 `if` 的 then 侧时，整体必须判为无界（无界性在分支合并中优先）。
test "D04 recursion inside if-then is Unbounded" {
  // local.get 0 ; if ; call 0 ; end ; end
  let b = bound_of(b"\x20\x00\x04\x40\x10\x00\x0b\x0b")
  match b {
    @plan.Bound::Unbounded(@plan.UnboundReason::Recursion) => ()
    _ => abort("expected Unbounded(Recursion) for then-side recursion")
  }
}

///|
/// D04 对照：递归落在 `if` 的 else 侧时同样判无界。
test "D04 recursion inside if-else is Unbounded" {
  // local.get 0 ; if ; else call 0 ; end ; end
  let b = bound_of(b"\x20\x00\x04\x40\x05\x10\x00\x0b\x0b")
  match b {
    @plan.Bound::Unbounded(@plan.UnboundReason::Recursion) => ()
    _ => abort("expected Unbounded(Recursion) for else-side recursion")
  }
}

///|
/// 两个 `() -> ()` 函数的模块（无导出），用于跨函数成本测试。
fn two_func_module(f0 : Bytes, f1 : Bytes) -> Bytes {
  let res : Array[Byte] = []
  for b in b"\x00\x61\x73\x6d\x01\x00\x00\x00".to_array() {
    res.push(b)
  }
  // type: () -> ()
  for b in b"\x01\x04\x01\x60\x00\x00".to_array() {
    res.push(b)
  }
  // func: 两个，均为 type 0
  for b in b"\x03\x03\x02\x00\x00".to_array() {
    res.push(b)
  }
  // code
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
/// 回归：`return_call` 必须把被调函数的成本计入上界。
///
/// 修复前 `0x12` 落到“普通指令”分支，只算尾调用指令本身的 5，
/// 被调函数体的 200 完全漏掉——上界偏小，而偏小是危险方向
/// （证书声称的成本会低于实际执行成本）。
test "R-07 return_call charges the callee's cost" {
  // func 0: return_call 1
  // func 1: 100 × (i32.const 0 ; drop) ; end
  let many : Array[Byte] = []
  let mut i = 0
  while i < 100 {
    many.push(b'\x41')
    many.push(b'\x00')
    many.push(b'\x1a')
    i = i + 1
  }
  many.push(b'\x0b')
  let m = @wasm.decode_module(
    two_func_module(b"\x12\x01\x0b", Bytes::from_array(many)),
  )
  let analysed = @plan.analyse_module(m, @cost.default_cost_model())
  // return_call 5 + 100 条 (const 1 + drop 1) = 205
  match analysed[0] {
    @plan.BoundResult::Bounded(v) =>
      if v != 205L {
        abort("expected 205, got " + v.to_string())
      }
    @plan.BoundResult::Failed(_) => abort("expected bounded, got a failure")
  }
}

///|
/// 回归：经 `return_call` 的自递归同样必须判无界，不能被当成普通指令跳过。
test "R-07 return_call self-recursion is Unbounded(Recursion)" {
  let m = @wasm.decode_module(two_func_module(b"\x12\x00\x0b", b"\x0b"))
  let analysed = @plan.analyse_module(m, @cost.default_cost_model())
  match analysed[0] {
    @plan.BoundResult::Failed(@plan.BoundFail::Recursion) => ()
    _ => abort("expected Unbounded(Recursion) for return_call self-recursion")
  }
}

///|
/// 回归：`call_ref`（通过函数引用调用）目标不可静态确定，bound 必须给无界，
/// 不能误报 Bounded（路线图 I-03 / 安全前提）。
test "bound: call_ref decodes as not-gc and reports Unbounded(IndirectCall)" {
  let decoded = @wasm.decode_module(module_of(b"\x14\x00\x0b"))
  match
    @plan.bound_module(decoded, @cost.default_cost_model(), None).funcs[0].bound {
    @plan.Bound::Unbounded(@plan.UnboundReason::IndirectCall) => ()
    _ => abort("expected Unbounded(IndirectCall) for decoded call_ref")
  }
  let m = @wasm.Module::{
    types: [b"\x60\x00\x00"],
    imports: [],
    funcs: [0],
    globals: [],
    exports: [],
    start: None,
    codes: [
      {
        locals: [],
        instrs: [
          { opcode: 0x14, name: "call_ref", imm: @wasm.Imm::Idx(0), offset: 0, },
          { opcode: 0x0B, name: "end", imm: @wasm.Imm::None, offset: 2, },
        ],
      },
    ],
    passthrough: [],
    customs: [],
  }
  match @plan.bound_module(m, @cost.default_cost_model(), None).funcs[0].bound {
    @plan.Bound::Unbounded(@plan.UnboundReason::IndirectCall) => ()
    _ => abort("expected Unbounded(IndirectCall) for call_ref")
  }
}

///|
/// 单函数模块，函数类型为 `(param funcref) (result i32)`。
fn module_with_funcref_param(body : Bytes) -> Bytes {
  let res : Array[Byte] = []
  for b in b"\x00\x61\x73\x6d\x01\x00\x00\x00".to_array() {
    res.push(b)
  }
  // type: (funcref) -> i32
  for b in b"\x01\x06\x01\x60\x01\x70\x01\x7f".to_array() {
    res.push(b)
  }
  for b in b"\x03\x02\x01\x00".to_array() {
    res.push(b)
  }
  let fb : Array[Byte] = [b'\x00']
  for b in body.to_array() {
    fb.push(b)
  }
  let payload : Array[Byte] = [b'\x01']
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
/// 回归：`br_on_null` 与 `br_if` 同为条件分支，落空路径覆盖分支路径，
/// 必须给出有界结果而不是误报 `Unbounded(IndirectCall)`。
test "bound: br_on_null inside a block is bounded" {
  // (block (result i32) i32.const 0; local.get 0; br_on_null 0; drop; i32.const 1)
  let m = @wasm.decode_module(
    module_with_funcref_param(
      b"\x02\x7f\x41\x00\x20\x00\xd5\x00\x1a\x41\x01\x0b\x0b",
    ),
  )
  let cm = @cost.default_cost_model()
  match
    (
      @plan.bound_module(m, cm, None).funcs[0].bound,
      @plan.analyse_module(m, cm)[0],
    ) {
    (@plan.Bound::Bounded(v), @plan.BoundResult::Bounded(o)) => {
      assert_eq(v, 6L)
      assert_eq(o, 6L)
    }
    _ => abort("expected a bound for br_on_null")
  }
  match @plan.enumerate_bound(m, cm, 0) {
    Some(v) => assert_eq(v, 6L)
    None => abort("expected the path enumerator to cover br_on_null")
  }
}

///|
/// `br_on_non_null` 同为条件分支：落空路径继续，分支路径提前离开。
test "bound: br_on_non_null inside a block is bounded" {
  // (block (result funcref) local.get 0; br_on_non_null 0) ; drop ; i32.const 0
  let m = @wasm.decode_module(
    module_with_funcref_param(b"\x02\x70\x20\x00\xd6\x00\x0b\x1a\x41\x00\x0b"),
  )
  let cm = @cost.default_cost_model()
  match
    (
      @plan.bound_module(m, cm, None).funcs[0].bound,
      @plan.analyse_module(m, cm)[0],
    ) {
    (@plan.Bound::Bounded(v), @plan.BoundResult::Bounded(o)) => {
      assert_eq(v, 5L)
      assert_eq(o, 5L)
    }
    _ => abort("expected a bound for br_on_non_null")
  }
  match @plan.enumerate_bound(m, cm, 0) {
    Some(v) => assert_eq(v, 5L)
    None => abort("expected the path enumerator to cover br_on_non_null")
  }
}

///|
/// 回边仍然是回边：`br_on_null` 指向 loop 标签时执行次数无法静态限定，
/// 必须报 `Loop` 而不是 `IndirectCall`。
test "bound: br_on_null targeting a loop label is Unbounded(Loop)" {
  // (loop (ref.null func; br_on_null 0; drop))
  let b = bound_of(b"\x03\x40\xd0\x70\xd5\x00\x1a\x0b\x0b")
  match b {
    @plan.Bound::Unbounded(@plan.UnboundReason::Loop) => ()
    _ => abort("expected Loop for a br_on_null back edge")
  }
}

///|
/// TR-04 回归：无限循环 start 函数必须使导出上界为 Unbounded(Loop)。
test "bound: infinite start function makes export Unbounded(Loop)" {
  let m = @wasm.Module::{
    types: [b"\x60\x00\x00"],
    imports: [],
    funcs: [0, 0],
    globals: [],
    exports: [{ name: "run", kind: 0x00, index: 1, }],
    start: Some(0),
    codes: [
      {
        locals: [],
        instrs: [
          {
            opcode: 0x03,
            name: "loop",
            imm: @wasm.Imm::BlockType(b'\x40'),
            offset: 0,
          },
          { opcode: 0x0C, name: "br", imm: @wasm.Imm::Idx(0), offset: 2, },
          { opcode: 0x0B, name: "end", imm: @wasm.Imm::None, offset: 4, },
          { opcode: 0x0B, name: "end", imm: @wasm.Imm::None, offset: 5, },
        ],
      },
      {
        locals: [],
        instrs: [
          { opcode: 0x0B, name: "end", imm: @wasm.Imm::None, offset: 0, },
        ],
      },
    ],
    passthrough: [],
    customs: [],
  }
  let report = @plan.bound_module(m, @cost.default_cost_model(), None)
  match report.exports[0].1 {
    @plan.Bound::Unbounded(@plan.UnboundReason::Loop) => ()
    _ => abort("expected Unbounded(Loop) from start function")
  }
}

///|
/// TR-04 回归：有界 start 函数的成本计入导出上界。
test "bound: bounded start function cost added to export" {
  let m = @wasm.Module::{
    types: [b"\x60\x00\x00"],
    imports: [],
    funcs: [0, 0],
    globals: [],
    exports: [{ name: "run", kind: 0x00, index: 1, }],
    start: Some(0),
    codes: [
      {
        locals: [],
        instrs: [
          {
            opcode: 0x41,
            name: "i32.const",
            imm: @wasm.Imm::I32(1),
            offset: 0,
          },
          { opcode: 0x1A, name: "drop", imm: @wasm.Imm::None, offset: 2, },
          { opcode: 0x0B, name: "end", imm: @wasm.Imm::None, offset: 3, },
        ],
      },
      {
        locals: [],
        instrs: [
          {
            opcode: 0x41,
            name: "i32.const",
            imm: @wasm.Imm::I32(2),
            offset: 0,
          },
          { opcode: 0x1A, name: "drop", imm: @wasm.Imm::None, offset: 2, },
          { opcode: 0x0B, name: "end", imm: @wasm.Imm::None, offset: 3, },
        ],
      },
    ],
    passthrough: [],
    customs: [],
  }
  let report = @plan.bound_module(m, @cost.default_cost_model(), None)
  match report.exports[0].1 {
    @plan.Bound::Bounded(v) => assert_eq(v, 4L)
    _ => abort("expected Bounded(4) combining start + export")
  }
}
