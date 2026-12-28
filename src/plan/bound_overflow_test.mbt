///|
/// R-06 回归：成本累加溢出不得回绕成 Bounded(负数)。
///
/// 64 层 DAG，每层调用下一层两次：真实成本至少 2^63，i64 不可表示。
/// 旧实现用普通 `+`，回绕后输出 `Bounded(-15)`；现在必须给出
/// `Unbounded(Overflow)`，让宿主知道“这个上界不可信”。

///|
/// 构造 n 层的二倍调用链；最后一层是 `i32.const 1`。
fn doubling_dag(n : Int32) -> Bytes {
  let codes : Array[@wasm.FuncBody] = []
  let mut i = 0
  while i < n {
    if i == n - 1 {
      codes.push({
        locals: [],
        instrs: [
          {
            opcode: 0x41,
            name: "i32.const",
            imm: @wasm.Imm::I32(1),
            offset: -1,
          },
          { opcode: 0x0B, name: "end", imm: @wasm.Imm::None, offset: -1, },
        ],
      })
    } else {
      codes.push({
        locals: [],
        instrs: [
          {
            opcode: 0x10,
            name: "call",
            imm: @wasm.Imm::Idx(i + 1),
            offset: -1,
          },
          {
            opcode: 0x10,
            name: "call",
            imm: @wasm.Imm::Idx(i + 1),
            offset: -1,
          },
          { opcode: 0x0B, name: "end", imm: @wasm.Imm::None, offset: -1, },
        ],
      })
    }
    i = i + 1
  }
  let funcs : Array[Int32] = []
  let mut k = 0
  while k < n {
    funcs.push(0)
    k = k + 1
  }
  @wasm.encode_module({
    types: [b"\x60\x00\x00"],
    imports: [],
    funcs,
    globals: [],
    exports: [],
    start: None,
    codes,
    passthrough: [],
    customs: [],
  })
}

///|
test "R-06: overflow in a doubling call DAG is Unbounded(Overflow)" {
  let m = @wasm.decode_module(doubling_dag(65))
  let r = @plan.bound_module(m, @cost.default_cost_model(), None)
  match r.funcs[0].bound {
    @plan.Bound::Unbounded(@plan.UnboundReason::Overflow) => ()
    @plan.Bound::Bounded(v) =>
      abort("overflow wrapped into Bounded(" + v.to_string() + ")")
    @plan.Bound::Unbounded(other) =>
      abort("expected Overflow, got " + other.name())
  }
}

///|
/// 未溢出的对照：20 层的成本必须仍是精确的正数。
test "R-06: a small DAG still has an exact positive bound" {
  let m = @wasm.decode_module(doubling_dag(20))
  let r = @plan.bound_module(m, @cost.default_cost_model(), None)
  match r.funcs[0].bound {
    @plan.Bound::Bounded(v) => assert_true(v > 0L)
    @plan.Bound::Unbounded(reason) => abort("unexpected " + reason.name())
  }
}
