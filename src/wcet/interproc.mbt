///|
/// 调用图 Tarjan SCC 分解与跨函数三维摘要传播（Doc 05 §4）。
///
/// 非递归 DAG 自底向上计算 `(FuelPoly_f, D_max(f), M_max(f))`。递归 SCC、
/// 间接调用与数据相关实参一律 fail-closed，并产出可解释诊断。

///|
/// 单函数摘要（`bound-v2` 的三维符号摘要）。
pub(all) struct FuncSummaryV2 {
  func_index : Int32
  bounded : Bool
  fuel_poly : PolyExpr?
  max_depth : Int32
  max_mem_pages : Int64
  loop_proofs : Array[AffineLoopProof]
  unbounded : UnboundedExplanation?
}

///|
/// 内部无界信号。
pub(all) suberror WcetUnbounded {
  WcetUnbounded(UnboundedExplanation)
  WcetPoly(PolyError)
}

///|
/// 内部错误的可读描述。
pub fn WcetUnbounded::describe(self : WcetUnbounded) -> String {
  match self {
    WcetUnbounded::WcetUnbounded(e) => e.detail
    WcetUnbounded::WcetPoly(e) => e.describe()
  }
}

///|
/// 分析状态。
priv struct WcetState {
  m : @wasm.Module
  cm : @cost.CostModel
  imported : Int32
  cg : @cfg.CallGraph
  mode : @cost.StackLimitMode
  proofs : Array[AffineLoopProof]
  depth_memo : Array[Int32?]
  depth_visiting : Array[Bool]
}

///|
/// 单次调用分析上下文。
priv struct FuncCtx {
  abs_idx : Int32
  tree : @cfg.RegionTree
  instrs : Array[@wasm.Instr]
  param_types : Array[Byte]
  writes : Array[Int32]
  domain : Array[ParamRange?]
  chain : Array[String]
}

///|
/// 燃料与内存页的联合贡献。
priv struct Contrib {
  fuel : PolyExpr
  mem : PolyExpr
}

///|
/// 实参表达式：参数或常数。
priv enum ArgExpr {
  ArgConst(Int64)
  ArgParam(Int32)
}

// ---------------------------------------------------------------------------
// 错误转换
// ---------------------------------------------------------------------------

///|
fn poly_to_wcet(e : PolyError) -> WcetUnbounded {
  WcetUnbounded::WcetPoly(e)
}

///|
fn wpconst(c : Int64) -> PolyExpr raise WcetUnbounded {
  try poly_const(c) catch {
    e => raise poly_to_wcet(e)
  } noraise {
    x => x
  }
}

///|
fn wpadd(a : PolyExpr, b : PolyExpr) -> PolyExpr raise WcetUnbounded {
  try poly_add(a, b) catch {
    e => raise poly_to_wcet(e)
  } noraise {
    x => x
  }
}

///|
fn wpmul(a : PolyExpr, b : PolyExpr) -> PolyExpr raise WcetUnbounded {
  try poly_mul(a, b) catch {
    e => raise poly_to_wcet(e)
  } noraise {
    x => x
  }
}

///|
fn wpceil(atom : SymAtom, d : Int64) -> PolyExpr raise WcetUnbounded {
  try poly_ceil_div(atom, d) catch {
    e => raise poly_to_wcet(e)
  } noraise {
    x => x
  }
}

///|
fn wpsubst(e : PolyExpr, env : Array[PolyExpr]) -> PolyExpr raise WcetUnbounded {
  try poly_subst(e, env) catch {
    PolyError::MissingParam(i) =>
      raise WcetUnbounded::WcetPoly(PolyError::MissingParam(i))
    err => raise poly_to_wcet(err)
  } noraise {
    x => x
  }
}

///|
fn zero_contrib() -> Contrib {
  { fuel: poly_zero(), mem: poly_zero(), }
}

///|
fn add_contrib(a : Contrib, b : Contrib) -> Contrib raise WcetUnbounded {
  { fuel: wpadd(a.fuel, b.fuel), mem: wpadd(a.mem, b.mem), }
}

// ---------------------------------------------------------------------------
// 通用辅助
// ---------------------------------------------------------------------------

///|
fn func_name(abs_idx : Int32) -> String {
  "func#" + abs_idx.to_string()
}

///|
fn chain_with(chain : Array[String], abs_idx : Int32) -> Array[String] {
  let out : Array[String] = []
  for c in chain {
    out.push(c)
  }
  out.push(func_name(abs_idx))
  out
}

///|
fn make_explanation(
  reason : String,
  abs_idx : Int32,
  offset : Int32,
  opcode : String,
  chain : Array[String],
  detail : String,
  suggestion : String,
) -> UnboundedExplanation {
  {
    reason_code: reason,
    location: {
      func_index: abs_idx,
      func_name: func_name(abs_idx),
      instr_offset: offset,
      opcode,
    },
    call_chain: chain_with(chain, abs_idx),
    detail,
    suggestion,
  }
}

///|
fn[T] stop(e : UnboundedExplanation) -> T raise WcetUnbounded {
  raise WcetUnbounded::WcetUnbounded(e)
}

///|
fn param_types_of(m : @wasm.Module, local_idx : Int32) -> Array[Byte] {
  @symbolic.func_param_types(m, local_idx)
}

///|
fn param_count_of(m : @wasm.Module, local_idx : Int32) -> Int32 {
  param_types_of(m, local_idx).length()
}

///|
fn local_of_abs(st : WcetState, abs_idx : Int32) -> Int32 {
  abs_idx - st.imported
}

///|
fn is_defined(st : WcetState, abs_idx : Int32) -> Bool {
  abs_idx >= st.imported && abs_idx < st.imported + st.m.codes.length()
}

///|
/// 模块全部内存的初始页数之和。
fn initial_memory_pages(m : @wasm.Module) -> Int64 {
  let limits = try @wasm.decode_memory_limits(m) catch {
    _ => []
  } noraise {
    x => x
  }
  let mut total = 0L
  for l in limits {
    total = total + l.min.to_int64()
  }
  total
}

///|
/// 从导出函数出发的可达函数集合（绝对索引）。
fn reachable_set(st : WcetState, start : Int32) -> Array[Int32] {
  let total = st.imported + st.m.codes.length()
  let seen = Array::make(total, false)
  let order : Array[Int32] = []
  let stack : Array[Int32] = [start]
  while stack.length() > 0 {
    let cur = match stack.pop() {
      Some(x) => x
      None => break
    }
    if cur >= 0 && cur < total && !seen[cur] {
      seen[cur] = true
      order.push(cur)
      for e in st.cg.edges {
        if e.caller == cur {
          stack.push(e.callee)
        }
      }
    }
  }
  order
}

///|
/// 从 `start` 到 `target` 的一条调用路径。
fn call_path(st : WcetState, start : Int32, target : Int32) -> Array[String] {
  let total = st.imported + st.m.codes.length()
  let parent = Array::make(total, -1)
  let seen = Array::make(total, false)
  let queue : Array[Int32] = [start]
  seen[start] = true
  let mut head = 0
  while head < queue.length() {
    let cur = queue[head]
    head = head + 1
    if cur == target {
      let rev : Array[Int32] = []
      let mut c = cur
      while c >= 0 {
        rev.push(c)
        c = parent[c]
      }
      let out : Array[String] = []
      let mut i = rev.length() - 1
      while i >= 0 {
        out.push(func_name(rev[i]))
        i = i - 1
      }
      return out
    }
    for e in st.cg.edges {
      if e.caller == cur && e.callee >= 0 && e.callee < total && !seen[e.callee] {
        seen[e.callee] = true
        parent[e.callee] = cur
        queue.push(e.callee)
      }
    }
  }
  [func_name(target)]
}

///|
/// 在函数体中找到第一条间接调用指令。
fn find_indirect(instrs : Array[@wasm.Instr]) -> (@wasm.Instr, Int32)? {
  let mut i = 0
  while i < instrs.length() {
    let op = instrs[i].opcode
    if op == 0x11 || op == 0x13 || op == 0x14 || op == 0x15 {
      return Some((instrs[i], i))
    }
    i = i + 1
  }
  None
}

///|
/// 在函数体中找到一条指向同一 SCC 的调用指令。
fn find_recursive_call(
  st : WcetState,
  local_idx : Int32,
) -> (@wasm.Instr, Int32)? {
  let abs = st.imported + local_idx
  let mine = st.cg.scc_of[abs]
  let instrs = st.m.codes[local_idx].instrs
  let mut i = 0
  while i < instrs.length() {
    let op = instrs[i].opcode
    if op == 0x10 || op == 0x12 {
      match instrs[i].imm {
        @wasm.Imm::Idx(t) =>
          if t >= 0 && t < st.cg.scc_of.length() && st.cg.scc_of[t] == mine {
            return Some((instrs[i], i))
          }
        _ => ()
      }
    }
    i = i + 1
  }
  None
}

// ---------------------------------------------------------------------------
// 深度
// ---------------------------------------------------------------------------

///|
fn compute_depth(st : WcetState, local_idx : Int32) -> Int32 {
  let abs = st.imported + local_idx
  if abs < 0 || abs >= st.depth_memo.length() {
    return 1
  }
  match st.depth_memo[abs] {
    Some(d) => d
    None => {
      if st.depth_visiting[abs] {
        return 1
      }
      st.depth_visiting[abs] = true
      let body = st.m.codes[local_idx]
      let w = @policy.compute_frame_weight(body, st.mode)
      let mut non_tail = 0
      let mut tail = 0
      for ins in body.instrs {
        if ins.opcode == 0x10 || ins.opcode == 0x12 {
          match ins.imm {
            @wasm.Imm::Idx(t) =>
              if is_defined(st, t) {
                let d = compute_depth(st, local_of_abs(st, t))
                if ins.opcode == 0x12 {
                  if d > tail {
                    tail = d
                  }
                } else if d > non_tail {
                  non_tail = d
                }
              }
            _ => ()
          }
        }
      }
      let base = w + non_tail
      let d = if tail > base { tail } else { base }
      let d = if d < 1 { 1 } else { d }
      st.depth_visiting[abs] = false
      st.depth_memo[abs] = Some(d)
      d
    }
  }
}

// ---------------------------------------------------------------------------
// 实参与动态操作数
// ---------------------------------------------------------------------------

///|
fn arg_poly(a : ArgExpr) -> PolyExpr raise WcetUnbounded {
  match a {
    ArgConst(c) => wpconst(c)
    ArgParam(k) => poly_param(k)
  }
}

///|
fn arg_domain(a : ArgExpr, domain : Array[ParamRange?]) -> ParamRange? {
  match a {
    ArgConst(c) => Some({ min: c, max: c, })
    ArgParam(k) => if k >= 0 && k < domain.length() { domain[k] } else { None }
  }
}

///|
/// 收集一次直接调用的实参表达式。
///
/// 只接受 `local.get <稳定参数>` 或 `i32/i64.const <非负常数>`。
fn call_arg_exprs(
  instrs : Array[@wasm.Instr],
  call_pos : Int32,
  pcount : Int32,
  stable : Array[Bool],
  param_types : Array[Byte],
) -> Array[ArgExpr?] {
  let out : Array[ArgExpr?] = Array::make(pcount, None)
  if pcount < 0 || call_pos < pcount {
    return out
  }
  let mut k = 0
  while k < pcount {
    let x = instrs[call_pos - pcount + k]
    if x.opcode == 0x20 {
      match x.imm {
        @wasm.Imm::Idx(idx) =>
          if idx >= 0 &&
            idx < stable.length() &&
            stable[idx] &&
            idx < param_types.length() {
            out[k] = Some(ArgExpr::ArgParam(idx))
          }
        _ => ()
      }
    } else if x.opcode == 0x41 {
      match x.imm {
        @wasm.Imm::I32(c) =>
          if c >= 0 {
            out[k] = Some(ArgExpr::ArgConst(c.to_int64()))
          }
        _ => ()
      }
    } else if x.opcode == 0x42 {
      match x.imm {
        @wasm.Imm::I64(c) => if c >= 0L { out[k] = Some(ArgExpr::ArgConst(c)) }
        _ => ()
      }
    }
    k = k + 1
  }
  out
}

///|
/// 动态指令的操作数表达式：紧邻的常数或稳定 i32 参数。
priv enum Operand {
  OpConst(Int64)
  OpParam(Int32)
}

///|
fn dynamic_operand(
  instrs : Array[@wasm.Instr],
  pos : Int32,
  stable : Array[Bool],
  param_types : Array[Byte],
) -> Operand? {
  if pos <= 0 || pos >= instrs.length() {
    return None
  }
  let prev = instrs[pos - 1]
  match (prev.opcode, prev.imm) {
    (0x41, @wasm.Imm::I32(c)) =>
      if c >= 0 {
        Some(Operand::OpConst(c.to_int64()))
      } else {
        None
      }
    (0x42, @wasm.Imm::I64(c)) =>
      if c >= 0L {
        Some(Operand::OpConst(c))
      } else {
        None
      }
    (0x20, @wasm.Imm::Idx(k)) =>
      if k >= 0 &&
        k < stable.length() &&
        stable[k] &&
        k < param_types.length() &&
        param_types[k].to_int() == 0x7F {
        Some(Operand::OpParam(k))
      } else {
        None
      }
    _ => None
  }
}

///|
fn operand_poly(op : Operand) -> PolyExpr raise WcetUnbounded {
  match op {
    Operand::OpConst(c) => wpconst(c)
    Operand::OpParam(k) => poly_param(k)
  }
}

///|
/// 动态批量指令的成本多项式（与 `cost-v1` 的 K6 公式一致）。
fn bulk_cost(code : Int32, op : Operand) -> PolyExpr raise WcetUnbounded {
  match code {
    0xFC0A | 0xFC0B =>
      // 10 + ceil(n / 8)
      match op {
        Operand::OpConst(c) =>
          wpconst(@cost.DYN_BASE.to_int64() + ((c + 7L) >> 3))
        Operand::OpParam(k) =>
          wpadd(
            wpconst(@cost.DYN_BASE.to_int64()),
            wpceil(SymAtom::Param(k), 8L),
          )
      }
    0xFC08 | 0xFC0C | 0xFC0E =>
      // 10 + n
      match op {
        Operand::OpConst(c) => wpconst(@cost.DYN_BASE.to_int64() + c)
        Operand::OpParam(k) =>
          wpadd(wpconst(@cost.DYN_BASE.to_int64()), poly_param(k))
      }
    _ => wpconst(0L)
  }
}

///|
/// `memory.grow` 的燃料成本多项式：200 + 8192 * Δ。
fn grow_cost(delta : PolyExpr) -> PolyExpr raise WcetUnbounded {
  wpadd(
    wpconst(@cost.GROW_BASE.to_int64()),
    wpmul(wpconst(@cost.GROW_PER_PAGE.to_int64()), delta),
  )
}

// ---------------------------------------------------------------------------
// 区域成本
// ---------------------------------------------------------------------------

///|
fn is_dynamic_code(code : Int32) -> Bool {
  match code {
    0x40 | 0xFC08 | 0xFC0A | 0xFC0B | 0xFC0C | 0xFC0E => true
    _ => false
  }
}

///|
fn is_indirect_call(code : Int32) -> Bool {
  code == 0x11 || code == 0x13 || code == 0x14 || code == 0x15
}

///|
/// 一条直接指令的贡献。
fn instr_contrib(
  st : WcetState,
  ctx : FuncCtx,
  i : Int32,
) -> Contrib raise WcetUnbounded {
  let ins = ctx.instrs[i]
  let code = ins.opcode
  let stable = stable_params(ctx)
  if code == 0x10 || code == 0x12 {
    return call_contrib(st, ctx, i, stable)
  }
  if is_indirect_call(code) {
    stop(
      make_explanation(
        "INDIRECT_CALL",
        ctx.abs_idx,
        ins.offset,
        ins.name,
        ctx.chain,
        "indirect call target cannot be resolved statically",
        "Replace the indirect call with a direct call, or provide a call-refinement policy.",
      ),
    )
  }
  if code == 0x40 {
    // memory.grow：请求页数来自紧邻操作数。
    let op = match dynamic_operand(ctx.instrs, i, stable, ctx.param_types) {
      Some(o) => o
      None =>
        stop(
          make_explanation(
            "MEMORY_GROW_UNBOUNDED",
            ctx.abs_idx,
            ins.offset,
            ins.name,
            ctx.chain,
            "memory.grow request is not a constant or stable i32 parameter",
            "Pass a constant or an unmodified i32 parameter as the grow request.",
          ),
        )
    }
    let delta = operand_poly(op) catch {
      e =>
        raise WcetUnbounded::WcetUnbounded(
          make_explanation(
            "BOUND_OVERFLOW",
            ctx.abs_idx,
            ins.offset,
            ins.name,
            ctx.chain,
            e.describe(),
            "Reduce the size of the memory.grow request.",
          ),
        )
    }
    let fuel = grow_cost(delta) catch {
      e =>
        raise WcetUnbounded::WcetUnbounded(
          make_explanation(
            "BOUND_OVERFLOW",
            ctx.abs_idx,
            ins.offset,
            ins.name,
            ctx.chain,
            e.describe(),
            "Reduce the size of the memory.grow request.",
          ),
        )
    }
    return { fuel, mem: delta, }
  }
  if is_dynamic_code(code) {
    let op = match dynamic_operand(ctx.instrs, i, stable, ctx.param_types) {
      Some(o) => o
      None =>
        stop(
          make_explanation(
            "DYNAMIC_OPERAND_UNBOUNDED",
            ctx.abs_idx,
            ins.offset,
            ins.name,
            ctx.chain,
            "dynamic instruction length is not a constant or stable i32 parameter",
            "Derive the length from an unmodified i32 parameter or a constant.",
          ),
        )
    }
    let fuel = bulk_cost(code, op) catch {
      e =>
        raise WcetUnbounded::WcetUnbounded(
          make_explanation(
            "BOUND_OVERFLOW",
            ctx.abs_idx,
            ins.offset,
            ins.name,
            ctx.chain,
            e.describe(),
            "Reduce the dynamic length.",
          ),
        )
    }
    return { fuel, mem: poly_zero(), }
  }
  { fuel: wpconst(st.cm.segment_cost(code).to_int64()), mem: poly_zero(), }
}

///|
fn stable_params(ctx : FuncCtx) -> Array[Bool] {
  let out : Array[Bool] = []
  for k in 0..<ctx.param_types.length() {
    out.push(k < ctx.writes.length() && ctx.writes[k] == 0)
  }
  out
}

///|
/// 一次直接调用的贡献：调用指令成本 + 被调函数摘要的符号替换。
fn call_contrib(
  st : WcetState,
  ctx : FuncCtx,
  i : Int32,
  stable : Array[Bool],
) -> Contrib raise WcetUnbounded {
  let ins = ctx.instrs[i]
  let code = ins.opcode
  let target = match ins.imm {
    @wasm.Imm::Idx(t) => t
    _ =>
      stop(
        make_explanation(
          "INDIRECT_CALL",
          ctx.abs_idx,
          ins.offset,
          ins.name,
          ctx.chain,
          "call target is not an index",
          "Use a direct call.",
        ),
      )
  }
  if !is_defined(st, target) {
    // 导入函数：固定权重。
    let c = if code == 0x10 {
      st.cm.import_call_cost.to_int64()
    } else {
      st.cm.cost_of(code).to_int64()
    }
    return { fuel: wpconst(c), mem: poly_zero(), }
  }
  let callee_local = local_of_abs(st, target)
  let pcount = param_count_of(st.m, callee_local)
  let args = call_arg_exprs(ctx.instrs, i, pcount, stable, ctx.param_types)
  // 被调函数的参数域。
  let callee_domain : Array[ParamRange?] = Array::make(pcount, None)
  let mut j = 0
  while j < pcount {
    match args[j] {
      Some(a) => callee_domain[j] = arg_domain(a, ctx.domain)
      None => ()
    }
    j = j + 1
  }
  let callee = analyze_func(st, callee_local, callee_domain, ctx.chain)
  // 若被调函数的摘要依赖某个无法追踪的实参，fail-closed。
  check_args_resolved(ctx, ins, args, callee.fuel)
  check_args_resolved(ctx, ins, args, callee.mem)
  let env : Array[PolyExpr] = Array::make(pcount, poly_zero())
  let mut k = 0
  while k < pcount {
    match args[k] {
      Some(a) =>
        env[k] = arg_poly(a) catch {
          e =>
            raise WcetUnbounded::WcetUnbounded(
              make_explanation(
                "CALL_SUBSTITUTION_FAILED",
                ctx.abs_idx,
                ins.offset,
                ins.name,
                ctx.chain,
                e.describe(),
                "Use a constant or stable parameter as the argument.",
              ),
            )
        }
      None => ()
    }
    k = k + 1
  }
  let fuel_sub = wpsubst(callee.fuel, env) catch {
    e =>
      raise WcetUnbounded::WcetUnbounded(
        make_explanation(
          "CALL_SUBSTITUTION_FAILED",
          ctx.abs_idx,
          ins.offset,
          ins.name,
          ctx.chain,
          e.describe(),
          "Use a constant or stable parameter as the argument.",
        ),
      )
  }
  let mem_sub = wpsubst(callee.mem, env) catch {
    e =>
      raise WcetUnbounded::WcetUnbounded(
        make_explanation(
          "CALL_SUBSTITUTION_FAILED",
          ctx.abs_idx,
          ins.offset,
          ins.name,
          ctx.chain,
          e.describe(),
          "Use a constant or stable parameter as the argument.",
        ),
      )
  }
  {
    fuel: wpadd(wpconst(st.cm.cost_of(code).to_int64()), fuel_sub),
    mem: mem_sub,
  }
}

///|
fn check_args_resolved(
  ctx : FuncCtx,
  ins : @wasm.Instr,
  args : Array[ArgExpr?],
  callee_poly : PolyExpr,
) -> Unit raise WcetUnbounded {
  for j in poly_params(callee_poly) {
    if j < 0 || j >= args.length() || args[j] is None {
      stop(
        make_explanation(
          "DATA_DEPENDENT_CALL_ARG",
          ctx.abs_idx,
          ins.offset,
          ins.name,
          ctx.chain,
          "callee bound depends on parameter p" +
          j.to_string() +
          ", but the call passes a data-dependent value",
          "Pass a constant or an unmodified parameter at the call site.",
        ),
      )
    }
  }
}

///|
fn seq_contrib(
  st : WcetState,
  ctx : FuncCtx,
  node_id : Int32,
  lo : Int32,
  hi : Int32,
) -> Contrib raise WcetUnbounded {
  let mut acc = zero_contrib()
  let direct = direct_indices_range(ctx.tree, node_id, lo, hi)
  for i in direct {
    acc = add_contrib(acc, instr_contrib(st, ctx, i)) catch {
      WcetUnbounded::WcetUnbounded(orig) =>
        raise WcetUnbounded::WcetUnbounded(orig)
      WcetUnbounded::WcetPoly(p) =>
        raise WcetUnbounded::WcetUnbounded(
          make_explanation(
            match p {
              PolyError::Overflow => "BOUND_OVERFLOW"
              PolyError::DegreeExceeded => "DEGREE_EXCEEDED"
              _ => "POLY_FAILURE"
            },
            ctx.abs_idx,
            ctx.instrs[i].offset,
            ctx.instrs[i].name,
            ctx.chain,
            p.describe(),
            "Reduce the size of the expression.",
          ),
        )
    }
  }
  for child in ctx.tree.nodes[node_id].children {
    let start = ctx.tree.nodes[child].start_idx
    if start >= lo && start <= hi {
      acc = add_contrib(acc, region_contrib(st, ctx, child)) catch {
        WcetUnbounded::WcetUnbounded(orig) =>
          raise WcetUnbounded::WcetUnbounded(orig)
        WcetUnbounded::WcetPoly(p) =>
          raise WcetUnbounded::WcetUnbounded(
            make_explanation(
              match p {
                PolyError::Overflow => "BOUND_OVERFLOW"
                PolyError::DegreeExceeded => "DEGREE_EXCEEDED"
                _ => "POLY_FAILURE"
              },
              ctx.abs_idx,
              ctx.instrs[start].offset,
              ctx.instrs[start].name,
              ctx.chain,
              p.describe(),
              "Reduce the size of the expression.",
            ),
          )
      }
    }
  }
  acc
}

///|
/// 区域贡献。循环按迭代次数乘；其余区域两分支求和（上界）。
fn region_contrib(
  st : WcetState,
  ctx : FuncCtx,
  node_id : Int32,
) -> Contrib raise WcetUnbounded {
  let node = ctx.tree.nodes[node_id]
  match node.kind {
    @cfg.RegionKind::FuncRoot =>
      seq_contrib(st, ctx, node_id, node.start_idx, node.end_idx)
    @cfg.RegionKind::Loop => {
      let analysis = prove_affine_loop(
        ctx.tree,
        ctx.instrs,
        ctx.abs_idx,
        node_id,
        ctx.param_types,
        ctx.writes,
        ctx.domain,
      ) catch {
        reason => {
          let e = make_explanation(
            reason.code(),
            ctx.abs_idx,
            ctx.instrs[node.start_idx].offset,
            "loop",
            ctx.chain,
            reason.detail(),
            reason.suggestion(),
          )
          raise WcetUnbounded::WcetUnbounded(e)
        }
      }
      // 去重：同一循环只记录一次。
      let mut present = false
      for p in st.proofs {
        if p.func_index == analysis.proof.func_index &&
          p.loop_offset == analysis.proof.loop_offset {
          present = true
        }
      }
      if !present {
        st.proofs.push(analysis.proof)
      }
      let body = seq_contrib(
        st,
        ctx,
        node_id,
        node.start_idx + 1,
        node.end_idx - 1,
      )
      let iter = analysis.proof.iter_poly
      let header = wpconst(
        st.cm.segment_cost(ctx.instrs[node.start_idx].opcode).to_int64(),
      )
      let footer = wpconst(
        st.cm.segment_cost(ctx.instrs[node.end_idx].opcode).to_int64(),
      )
      let fuel = wpadd(header, wpmul(iter, body.fuel)) catch {
        e =>
          raise WcetUnbounded::WcetUnbounded(
            make_explanation(
              "BOUND_OVERFLOW",
              ctx.abs_idx,
              ctx.instrs[node.start_idx].offset,
              "loop",
              ctx.chain,
              e.describe(),
              "Reduce the loop nesting or coefficient size.",
            ),
          )
      }
      let fuel = if analysis.top_tested {
        wpadd(fuel, body.fuel) catch {
          e =>
            raise WcetUnbounded::WcetUnbounded(
              make_explanation(
                "BOUND_OVERFLOW",
                ctx.abs_idx,
                ctx.instrs[node.start_idx].offset,
                "loop",
                ctx.chain,
                e.describe(),
                "Reduce the loop nesting or coefficient size.",
              ),
            )
        }
      } else {
        fuel
      }
      let fuel = wpadd(fuel, footer) catch {
        e =>
          raise WcetUnbounded::WcetUnbounded(
            make_explanation(
              "BOUND_OVERFLOW",
              ctx.abs_idx,
              ctx.instrs[node.start_idx].offset,
              "loop",
              ctx.chain,
              e.describe(),
              "Reduce the loop nesting or coefficient size.",
            ),
          )
      }
      let mut mem = wpmul(iter, body.mem) catch {
        e =>
          raise WcetUnbounded::WcetUnbounded(
            make_explanation(
              "BOUND_OVERFLOW",
              ctx.abs_idx,
              ctx.instrs[node.start_idx].offset,
              "loop",
              ctx.chain,
              e.describe(),
              "Reduce the loop nesting or coefficient size.",
            ),
          )
      }
      if analysis.top_tested {
        mem = wpadd(mem, body.mem) catch {
          e =>
            raise WcetUnbounded::WcetUnbounded(
              make_explanation(
                "BOUND_OVERFLOW",
                ctx.abs_idx,
                ctx.instrs[node.start_idx].offset,
                "loop",
                ctx.chain,
                e.describe(),
                "Reduce the loop nesting or coefficient size.",
              ),
            )
        }
      }
      { fuel, mem, }
    }
    _ =>
      // block / if：头、尾与两个分支全部计入（上界）。
      seq_contrib(st, ctx, node_id, node.start_idx, node.end_idx)
  }
}

///|
/// 分析一个定义函数，返回其燃料/内存多项式。
fn analyze_func(
  st : WcetState,
  local_idx : Int32,
  domain : Array[ParamRange?],
  chain : Array[String],
) -> Contrib raise WcetUnbounded {
  if local_idx < 0 || local_idx >= st.m.codes.length() {
    raise WcetUnbounded::WcetUnbounded(
      make_explanation(
        "UNDECODABLE",
        st.imported + local_idx,
        0,
        "func",
        chain,
        "function body is not available",
        "Check the module.",
      ),
    )
  }
  let body = st.m.codes[local_idx]
  let instrs = body.instrs
  let tree = @cfg.build_region_tree(instrs)
  let param_types = param_types_of(st.m, local_idx)
  let writes = @symbolic.parameter_writes(instrs, param_types.length())
  let ctx : FuncCtx = {
    abs_idx: st.imported + local_idx,
    tree,
    instrs,
    param_types,
    writes,
    domain,
    chain,
  }
  region_contrib(st, ctx, tree.root)
}

// ---------------------------------------------------------------------------
// 顶层入口
// ---------------------------------------------------------------------------

///|
/// 静态 `bound-v2` 分析。
///
/// 有界时返回符号 `fuel_poly` 与（在参数域内）数值 `fuel_upper`；无界时
/// 返回可解释诊断。递归 SCC、间接调用与不可追踪实参一律 fail-closed。
pub fn analyze_bound_v2(
  orig_bytes : Bytes,
  export_name : String,
  params : Array[ParamConstraint],
  stack_mode~ : @cost.StackLimitMode = @cost.StackLimitMode::UnitDepth,
) -> BoundV2Report raise WcetError {
  let m = try @wasm.decode_module(orig_bytes) catch {
    _ => raise WcetError::WcetDecode("cannot decode the module")
  } noraise {
    x => x
  }
  let sha = @cert.sha256_hex(orig_bytes)
  let imported = m.imported_func_count()
  let mut export_abs = -1
  for e in m.exports {
    if e.kind == 0x00 && e.name == export_name {
      export_abs = e.index
    }
  }
  if export_abs < imported || export_abs >= imported + m.codes.length() {
    raise WcetError::WcetExportNotFound("export not found: " + export_name)
  }
  match m.start {
    Some(start_idx) => {
      let e = make_explanation(
        "START_FUNCTION",
        start_idx,
        0,
        "start",
        [func_name(start_idx)],
        "module defines a start function executed during instantiation before the exported entry",
        "Remove the start function or bound instantiation separately.",
      )
      return unbounded_report(sha, export_name, params, [], e)
    }
    None => ()
  }
  // 参数域必须是 $0 \le min \le max$：负参数在无符号解释下会成为巨大的
  // 循环界或 memory.grow 请求，代入上界 max 会低估真实成本。
  for c in params {
    if c.min < 0L || c.max < c.min {
      let e = make_explanation(
        "INVALID_PARAM_DOMAIN",
        export_abs,
        0,
        "func",
        [func_name(export_abs)],
        "parameter p" +
        c.param_idx.to_string() +
        " has domain [" +
        c.min.to_string() +
        ", " +
        c.max.to_string() +
        "]",
        "Pass --param <idx>:<min>:<max> with 0 <= min <= max.",
      )
      return unbounded_report(sha, export_name, params, [], e)
    }
  }
  let cg = @cfg.build_call_graph(imported, m.codes)
  let st : WcetState = {
    m,
    cm: @cost.default_cost_model(),
    imported,
    cg,
    mode: stack_mode,
    proofs: [],
    depth_memo: Array::make(imported + m.codes.length(), None),
    depth_visiting: Array::make(imported + m.codes.length(), false),
  }
  let reachable = reachable_set(st, export_abs)
  // 预检：间接调用与递归 SCC。
  for f in reachable {
    let flocal = local_of_abs(st, f)
    if !is_defined(st, f) {
      continue
    }
    match find_indirect(m.codes[flocal].instrs) {
      Some(pair) => {
        let ins = pair.0
        let e = make_explanation(
          "INDIRECT_CALL",
          f,
          ins.offset,
          ins.name,
          call_path(st, export_abs, f),
          "reachable function contains an indirect call whose target cannot be resolved statically",
          "Replace call_indirect/call_ref with a direct call, or supply a closed-world call set.",
        )
        return unbounded_report(sha, export_name, params, st.proofs, e)
      }
      None => ()
    }
    if cg.func_is_recursive(f) {
      let scc = cg.sccs[cg.scc_of[f]]
      let mut names = ""
      let mut i = 0
      for mbr in scc {
        if i > 0 {
          names = names + ", "
        }
        names = names + func_name(mbr)
        i = i + 1
      }
      let pair = find_recursive_call(st, flocal)
      let (offset, opcode) = match pair {
        Some(p) => (p.0.offset, p.0.name)
        None => (0, "call")
      }
      let e = make_explanation(
        "RECURSION_DETECTED",
        f,
        offset,
        opcode,
        call_path(st, export_abs, f),
        "recursive strongly-connected component {" + names + "}",
        "Remove the recursion or rewrite it as an affine-bounded loop.",
      )
      return unbounded_report(sha, export_name, params, st.proofs, e)
    }
  }
  // 导出函数参数域。
  let export_local = local_of_abs(st, export_abs)
  let pcount = param_count_of(m, export_local)
  let domain : Array[ParamRange?] = Array::make(pcount, None)
  for c in params {
    if c.param_idx >= 0 && c.param_idx < pcount {
      match domain[c.param_idx] {
        Some(prev) => {
          let lo = if c.min > prev.min { c.min } else { prev.min }
          let hi = if c.max < prev.max { c.max } else { prev.max }
          if hi < lo {
            let e = make_explanation(
              "INVALID_PARAM_DOMAIN",
              export_abs,
              0,
              "func",
              [func_name(export_abs)],
              "conflicting parameter constraints for p" +
              c.param_idx.to_string(),
              "Pass a single non-empty interval [min, max] per parameter.",
            )
            return unbounded_report(sha, export_name, params, st.proofs, e)
          }
          domain[c.param_idx] = Some({ min: lo, max: hi, })
        }
        None => domain[c.param_idx] = Some({ min: c.min, max: c.max, })
      }
    }
  }
  let result = try analyze_func(st, export_local, domain, []) catch {
    WcetUnbounded::WcetUnbounded(e) =>
      return unbounded_report(sha, export_name, params, st.proofs, e)
    WcetUnbounded::WcetPoly(p) =>
      return unbounded_report(
        sha,
        export_name,
        params,
        st.proofs,
        make_explanation(
          match p {
            PolyError::Overflow => "BOUND_OVERFLOW"
            PolyError::DegreeExceeded => "DEGREE_EXCEEDED"
            _ => "POLY_FAILURE"
          },
          export_abs,
          0,
          "func",
          [func_name(export_abs)],
          p.describe(),
          "Reduce the loop nesting or the parameters' domain.",
        ),
      )
  } noraise {
    x => x
  }
  // 数值上界：只在全部使用参数都有域时求值。
  let max_map : Map[Int32, Int64] = Map([])
  for c in params {
    max_map.set(c.param_idx, c.max)
  }
  let fuel_upper = try eval_upper(result.fuel, max_map) catch {
    PolyError::MissingParam(_) => None
    PolyError::Overflow =>
      return unbounded_report(
        sha,
        export_name,
        params,
        st.proofs,
        make_explanation(
          "BOUND_OVERFLOW",
          export_abs,
          0,
          "func",
          [func_name(export_abs)],
          "the fuel bound overflows i64",
          "Reduce the parameters' domain or the loop bounds.",
        ),
      )
    _ => None
  } noraise {
    x => Some(x)
  }
  let init_pages = initial_memory_pages(m)
  let mem_upper = try eval_upper(result.mem, max_map) catch {
    PolyError::MissingParam(_) => None
    PolyError::Overflow =>
      return unbounded_report(
        sha,
        export_name,
        params,
        st.proofs,
        make_explanation(
          "BOUND_OVERFLOW",
          export_abs,
          0,
          "func",
          [func_name(export_abs)],
          "the memory page bound overflows i64",
          "Reduce the parameters' domain.",
        ),
      )
    _ => None
  } noraise {
    x => Some(x)
  }
  let max_mem = match mem_upper {
    Some(v) => Some(init_pages + v)
    None => None
  }
  let depth = compute_depth(st, export_local)
  {
    schema_version: BOUND_V2_SCHEMA,
    export_name,
    orig_sha256: sha,
    status: "bounded",
    fuel_poly: Some(format_poly(result.fuel)),
    fuel_upper,
    max_depth: Some(depth),
    max_mem_pages: max_mem,
    param_constraints: params,
    loop_proofs: st.proofs,
    explanation: None,
  }
}

///|
fn unbounded_report(
  sha : String,
  export_name : String,
  params : Array[ParamConstraint],
  proofs : Array[AffineLoopProof],
  e : UnboundedExplanation,
) -> BoundV2Report {
  {
    schema_version: BOUND_V2_SCHEMA,
    export_name,
    orig_sha256: sha,
    status: "unbounded",
    fuel_poly: None,
    fuel_upper: None,
    max_depth: None,
    max_mem_pages: None,
    param_constraints: params,
    loop_proofs: proofs,
    explanation: Some(e),
  }
}
