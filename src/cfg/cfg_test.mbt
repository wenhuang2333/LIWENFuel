///|
/// `src/cfg` 测试：区域树、min/max 成本、Tarjan SCC 与叶函数识别。
///
/// 这些测试把 Doc 04 §1 的递推与 §2 Pass 3 的调用图前提变成会失败的断言。

///|
/// 构造一条测试指令。
fn ins(opcode : Int32, imm : @wasm.Imm, offset : Int32) -> @wasm.Instr {
  { opcode, name: "test", imm, offset, }
}

///|
/// 控制头 / 结构指令的构造器。
fn block() -> @wasm.Instr {
  ins(0x02, @wasm.Imm::BlockType(b'\x40'), 0)
}

///|
fn loop_() -> @wasm.Instr {
  ins(0x03, @wasm.Imm::BlockType(b'\x40'), 0)
}

///|
fn if_() -> @wasm.Instr {
  ins(0x04, @wasm.Imm::BlockType(b'\x40'), 0)
}

///|
fn else_() -> @wasm.Instr {
  ins(0x05, @wasm.Imm::None, 0)
}

///|
fn end_() -> @wasm.Instr {
  ins(0x0B, @wasm.Imm::None, 0)
}

///|
fn const_(v : Int32) -> @wasm.Instr {
  ins(0x41, @wasm.Imm::I32(v), 0)
}

///|
fn br_(label : Int32) -> @wasm.Instr {
  ins(0x0C, @wasm.Imm::Idx(label), 0)
}

///|
fn br_if_(label : Int32) -> @wasm.Instr {
  ins(0x0D, @wasm.Imm::Idx(label), 0)
}

///|
fn call_(callee : Int32) -> @wasm.Instr {
  ins(0x10, @wasm.Imm::Idx(callee), 0)
}

///|
fn return_call_(callee : Int32) -> @wasm.Instr {
  ins(0x12, @wasm.Imm::Idx(callee), 0)
}

///|
fn call_indirect_() -> @wasm.Instr {
  ins(0x11, @wasm.Imm::CallIndirect(0, 0), 0)
}

///|
/// 测试成本：`i32.const` 的立即数即成本，其余为 0。
fn const_cost(i : @wasm.Instr) -> Int64 {
  match i.imm {
    @wasm.Imm::I32(v) => v.to_int64()
    _ => 0L
  }
}

///|
test "cfg region tree: nested block/if and dominator helpers" {
  let instrs = [
    block(),
    if_(),
    const_(1),
    else_(),
    const_(2),
    end_(),
    end_(),
    end_(),
  ]
  let tree = @cfg.build_region_tree(instrs)
  assert_eq(tree.nodes.length(), 3)
  assert_eq(tree.nodes[0].kind.name(), "func_root")
  assert_eq(tree.nodes[1].kind.name(), "block")
  assert_eq(tree.nodes[2].kind.name(), "if_then_else")
  assert_eq(tree.nodes[1].parent, 0)
  assert_eq(tree.nodes[2].parent, 1)
  assert_eq(tree.nodes[2].start_idx, 1)
  assert_eq(tree.nodes[2].else_idx, 3)
  assert_eq(tree.nodes[2].end_idx, 5)
  assert_eq(tree.nodes[1].end_idx, 6)
  assert_true(tree.dominates(0, 2))
  assert_true(tree.dominates(1, 2))
  assert_false(tree.dominates(2, 1))
  assert_eq(tree.lca(2, 2), 2)
  assert_eq(tree.depth(2), 2)
}

///|
test "cfg region tree: loop depth and enclosing loop" {
  let instrs = [block(), loop_(), br_(0), end_(), end_(), end_()]
  let tree = @cfg.build_region_tree(instrs)
  assert_eq(tree.nodes.length(), 3)
  assert_eq(tree.nodes[2].kind.name(), "loop")
  assert_eq(tree.loop_depth(2), 1)
  match tree.enclosing_loop(2) {
    Some(id) => assert_eq(id, 2)
    None => abort("expected a loop")
  }
  assert_true(tree.enclosing_loop(0) is None)
}

///|
test "cfg min/max: if-else branch extremes and slack" {
  // then = 1 + 3，else = 2；if 头成本 0。
  let instrs = [if_(), const_(1), const_(3), else_(), const_(2), end_(), end_()]
  let tree = @cfg.build_region_tree(instrs)
  @cfg.compute_region_costs(tree, instrs, const_cost)
  let region = tree.nodes[1]
  assert_eq(region.static_min_cost, 2L)
  assert_eq(region.static_max_cost, 4L)
  assert_eq(@cfg.region_slack(region), 2L)
}

///|
test "cfg min/max: if without else treats missing branch as zero" {
  let instrs = [if_(), const_(5), end_(), end_()]
  let tree = @cfg.build_region_tree(instrs)
  @cfg.compute_region_costs(tree, instrs, const_cost)
  let region = tree.nodes[1]
  assert_eq(region.static_min_cost, 0L)
  assert_eq(region.static_max_cost, 5L)
  assert_eq(@cfg.region_slack(region), 5L)
}

///|
test "cfg min/max: unconditional br makes following code dead" {
  let instrs = [block(), const_(4), br_(0), const_(100), end_(), end_()]
  let tree = @cfg.build_region_tree(instrs)
  @cfg.compute_region_costs(tree, instrs, const_cost)
  let region = tree.nodes[1]
  assert_eq(region.static_min_cost, 4L)
  assert_eq(region.static_max_cost, 4L)
  assert_eq(@cfg.region_slack(region), 0L)
}

///|
test "cfg min/max: br_if keeps both exit and fallthrough paths" {
  let instrs = [block(), const_(2), br_if_(0), const_(5), end_(), end_()]
  let tree = @cfg.build_region_tree(instrs)
  @cfg.compute_region_costs(tree, instrs, const_cost)
  let region = tree.nodes[1]
  assert_eq(region.static_min_cost, 2L)
  assert_eq(region.static_max_cost, 7L)
  assert_eq(@cfg.region_slack(region), 5L)
}

///|
test "cfg min/max: nested br to outer label skips outer remainder" {
  let instrs = [block(), block(), br_(1), end_(), const_(100), end_(), end_()]
  let tree = @cfg.build_region_tree(instrs)
  @cfg.compute_region_costs(tree, instrs, const_cost)
  let outer = tree.nodes[1]
  // br 1 跳出内层并直达外层末尾：外层的 100 是死代码。
  assert_eq(outer.static_max_cost, 0L)
  assert_eq(outer.static_min_cost, 0L)
}

///|
test "cfg min/max: loop region is unbounded (max = -1)" {
  let instrs = [loop_(), const_(1), br_if_(0), end_(), end_()]
  let tree = @cfg.build_region_tree(instrs)
  @cfg.compute_region_costs(tree, instrs, const_cost)
  let region = tree.nodes[1]
  assert_true(region.has_inner_loop)
  assert_eq(region.static_max_cost, -1L)
  assert_eq(@cfg.region_slack(region), -1L)
}

///|
test "cfg min/max: dynamic op makes region unbounded" {
  let instrs = [
    block(),
    const_(1),
    ins(0x40, @wasm.Imm::Idx(0), 3),
    end_(),
    end_(),
  ]
  let tree = @cfg.build_region_tree(instrs)
  @cfg.compute_region_costs(tree, instrs, const_cost)
  let region = tree.nodes[1]
  assert_true(region.has_dynamic_op)
  assert_eq(region.static_max_cost, -1L)
}

///|
/// 构造只含给定指令的函数体。
fn body_of(instrs : Array[@wasm.Instr]) -> @wasm.FuncBody {
  { locals: [], instrs, }
}

///|
test "cfg callgraph: direct recursion is a recursive self-loop" {
  let bodies = [body_of([call_(0), end_()])]
  let g = @cfg.build_call_graph(0, bodies)
  assert_eq(g.edges.length(), 1)
  assert_false(g.edges[0].is_tail)
  assert_eq(g.sccs.length(), 1)
  assert_true(g.is_recursive_scc[0])
  assert_true(g.func_is_recursive(0))
  assert_false(g.is_pure_leaf(0))
}

///|
test "cfg callgraph: mutual recursion forms one SCC" {
  let bodies = [body_of([call_(1), end_()]), body_of([call_(0), end_()])]
  let g = @cfg.build_call_graph(0, bodies)
  assert_eq(g.sccs.length(), 1)
  assert_eq(g.sccs[0].length(), 2)
  assert_true(g.is_recursive_scc[0])
  assert_true(g.func_is_recursive(0))
  assert_true(g.func_is_recursive(1))
}

///|
test "cfg callgraph: DAG emits callees before callers" {
  let bodies = [body_of([call_(1), end_()]), body_of([end_()])]
  let g = @cfg.build_call_graph(0, bodies)
  assert_eq(g.sccs.length(), 2)
  // f1 是叶子，先出栈。
  assert_eq(g.sccs[0].length(), 1)
  assert_eq(g.sccs[0][0], 1)
  assert_eq(g.sccs[1][0], 0)
  assert_eq(g.topo_bottom_up.length(), 2)
  assert_eq(g.topo_bottom_up[0], 0)
  assert_eq(g.topo_bottom_up[1], 1)
  assert_true(g.is_pure_leaf(1))
  assert_false(g.is_pure_leaf(0))
  assert_false(g.is_recursive_scc[0])
  assert_false(g.is_recursive_scc[1])
}

///|
test "cfg callgraph: tail calls are marked and imported functions are not pure leaves" {
  let bodies = [body_of([return_call_(0), end_()])]
  let g = @cfg.build_call_graph(1, bodies)
  assert_eq(g.edges.length(), 1)
  assert_true(g.edges[0].is_tail)
  // 导入函数 0 没有函数体：不是可消除的纯叶函数。
  assert_false(g.is_pure_leaf(0))
  assert_false(g.is_pure_leaf(1))
  assert_true(g.has_any_call[1])
}

///|
test "cfg callgraph: indirect calls block leaf elimination" {
  let bodies = [body_of([call_indirect_(), end_()])]
  let g = @cfg.build_call_graph(0, bodies)
  assert_true(g.has_indirect_call[0])
  assert_true(g.has_any_call[0])
  assert_false(g.is_pure_leaf(0))
  assert_eq(g.edges.length(), 0)
}
