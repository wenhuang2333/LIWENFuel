///|
/// 结构化仿射循环上界分析（Doc 05 §3）。
///
/// 识别四条件全部成立的归纳变量循环：单一修改点、常量非零仿射步长、
/// 严格无回绕保证、循环不变界与已知初值。任一条件失败都 fail-closed，
/// 并给出可操作的诊断原因。

///|
/// 参数域约束（闭区间）。字段名按 `bound-v2` 报告使用 `min`/`max`。
pub(all) struct ParamConstraint {
  param_idx : Int32
  min : Int64
  max : Int64
}

///|
/// 参数域（用于跨函数传播）。
pub(all) struct ParamRange {
  min : Int64
  max : Int64
}

///|
/// 一个已证明的仿射循环。
pub(all) struct AffineLoopProof {
  func_index : Int32
  loop_idx : Int32
  loop_offset : Int32
  iv_local : Int32
  init_expr : String
  bound_expr : String
  step : Int64
  is_increment : Bool
  cmp_op : String
  wrap_free_proved : Bool
  iter_poly : PolyExpr
}

///|
/// 仿射循环分析失败原因（Doc 05 §5.1 的 reason code）。
pub(all) suberror AffineFailReason {
  LoopWrapAroundUnproven(String)
  LoopNonAffine(String)
  LoopMultiDef(String)
  LoopFreeBackedge(String)
  LoopVariantBound(String)
}

///|
/// 稳定 reason code。
pub fn AffineFailReason::code(self : AffineFailReason) -> String {
  match self {
    AffineFailReason::LoopWrapAroundUnproven(_) => "LOOP_WRAPAROUND_UNPROVEN"
    AffineFailReason::LoopNonAffine(_) => "LOOP_NON_AFFINE"
    AffineFailReason::LoopMultiDef(_) => "LOOP_MULTI_DEF"
    AffineFailReason::LoopFreeBackedge(_) => "LOOP_FREE_BACKEDGE"
    AffineFailReason::LoopVariantBound(_) => "LOOP_VARIANT_BOUND"
  }
}

///|
/// 可读细节。
pub fn AffineFailReason::detail(self : AffineFailReason) -> String {
  match self {
    AffineFailReason::LoopWrapAroundUnproven(m) => m
    AffineFailReason::LoopNonAffine(m) => m
    AffineFailReason::LoopMultiDef(m) => m
    AffineFailReason::LoopFreeBackedge(m) => m
    AffineFailReason::LoopVariantBound(m) => m
  }
}

///|
/// 可操作建议。
pub fn AffineFailReason::suggestion(self : AffineFailReason) -> String {
  match self {
    AffineFailReason::LoopWrapAroundUnproven(_) =>
      "Constrain the loop bound parameter with --param <idx>:0:<max> so that bound + step - 1 cannot wrap, or clamp the bound before entering the loop."
    AffineFailReason::LoopNonAffine(_) =>
      "Rewrite the loop so the induction variable has the canonical form i = i +/- const with a constant, non-zero step."
    AffineFailReason::LoopMultiDef(_) =>
      "Ensure the induction variable is written exactly once per iteration (one local.set/local.tee inside the loop)."
    AffineFailReason::LoopFreeBackedge(_) =>
      "Remove the branch back to the loop header that bypasses the induction-variable update, or fold it into the guarded back edge."
    AffineFailReason::LoopVariantBound(_) =>
      "Use a constant or an unmodified function parameter as the loop bound (and a constant or parameter as the initial value)."
  }
}

///|
/// 分析结果。
pub(all) struct LoopAnalysis {
  proof : AffineLoopProof
  top_tested : Bool
}

// ---------------------------------------------------------------------------
// 指令识别辅助
// ---------------------------------------------------------------------------

///|
#derive(Eq)
priv enum CmpOp {
  Lt
  Le
  Gt
  Ge
  Eq
  Ne
}

///|
priv struct CmpInfo {
  width : Int32
  signed : Bool
  op : CmpOp
}

///|
fn cmp_info(opcode : Int32) -> CmpInfo? {
  match opcode {
    0x45 => Some({ width: 32, signed: false, op: CmpOp::Eq, })
    0x46 => Some({ width: 32, signed: false, op: CmpOp::Eq, })
    0x47 => Some({ width: 32, signed: false, op: CmpOp::Ne, })
    0x48 => Some({ width: 32, signed: true, op: CmpOp::Lt, })
    0x49 => Some({ width: 32, signed: false, op: CmpOp::Lt, })
    0x4A => Some({ width: 32, signed: true, op: CmpOp::Gt, })
    0x4B => Some({ width: 32, signed: false, op: CmpOp::Gt, })
    0x4C => Some({ width: 32, signed: true, op: CmpOp::Le, })
    0x4D => Some({ width: 32, signed: false, op: CmpOp::Le, })
    0x4E => Some({ width: 32, signed: true, op: CmpOp::Ge, })
    0x4F => Some({ width: 32, signed: false, op: CmpOp::Ge, })
    0x50 => Some({ width: 64, signed: false, op: CmpOp::Eq, })
    0x51 => Some({ width: 64, signed: false, op: CmpOp::Eq, })
    0x52 => Some({ width: 64, signed: false, op: CmpOp::Ne, })
    0x53 => Some({ width: 64, signed: true, op: CmpOp::Lt, })
    0x54 => Some({ width: 64, signed: false, op: CmpOp::Lt, })
    0x55 => Some({ width: 64, signed: true, op: CmpOp::Gt, })
    0x56 => Some({ width: 64, signed: false, op: CmpOp::Gt, })
    0x57 => Some({ width: 64, signed: true, op: CmpOp::Le, })
    0x58 => Some({ width: 64, signed: false, op: CmpOp::Le, })
    0x59 => Some({ width: 64, signed: true, op: CmpOp::Ge, })
    0x5A => Some({ width: 64, signed: false, op: CmpOp::Ge, })
    _ => None
  }
}

///|
fn cmp_op_string(info : CmpInfo) -> String {
  let base = match info.op {
    CmpOp::Lt => "lt"
    CmpOp::Le => "le"
    CmpOp::Gt => "gt"
    CmpOp::Ge => "ge"
    CmpOp::Eq => "eq"
    CmpOp::Ne => "ne"
  }
  if info.op == CmpOp::Eq || info.op == CmpOp::Ne {
    base + "_i" + info.width.to_string()
  } else if info.signed {
    base + "_s" + info.width.to_string()
  } else {
    base + "_u" + info.width.to_string()
  }
}

///|
priv enum BoundVal {
  BoundConst(Int64, Int32)
  BoundParam(Int32, Int32)
}

///|
fn bound_width(b : BoundVal) -> Int32 {
  match b {
    BoundConst(_, w) => w
    BoundParam(_, w) => w
  }
}

///|
priv struct GuardMatch {
  iv : Int32
  bound : BoundVal?
  cmp : CmpInfo
  next : Int32
}

///|
priv struct UpdateMatch {
  iv : Int32
  step : Int64
  increment : Bool
  width : Int32
  next : Int32
}

///|
fn local_index(instr : @wasm.Instr) -> Int32? {
  match instr.imm {
    @wasm.Imm::Idx(i) => Some(i)
    _ => None
  }
}

///|
fn read_const(instr : @wasm.Instr) -> (Int64, Int32)? {
  match (instr.opcode, instr.imm) {
    (0x41, @wasm.Imm::I32(v)) => Some((v.to_int64(), 32))
    (0x42, @wasm.Imm::I64(v)) => Some((v, 64))
    _ => None
  }
}

///|
fn branch_label(instr : @wasm.Instr) -> Int32? {
  if instr.opcode == 0x0C || instr.opcode == 0x0D {
    match instr.imm {
      @wasm.Imm::Idx(l) => Some(l)
      _ => None
    }
  } else {
    None
  }
}

///|
fn branch_targets(instr : @wasm.Instr) -> Array[Int32] {
  let out : Array[Int32] = []
  match instr.opcode {
    0x0C | 0x0D | 0xD5 | 0xD6 =>
      match instr.imm {
        @wasm.Imm::Idx(l) => out.push(l)
        _ => ()
      }
    0xFB18 | 0xFB19 =>
      match instr.imm {
        @wasm.Imm::BrOnCast(_, l, _, _) => out.push(l)
        _ => ()
      }
    0x0E =>
      match instr.imm {
        @wasm.Imm::BrTable(targets, default) => {
          for t in targets {
            out.push(t)
          }
          out.push(default)
        }
        _ => ()
      }
    _ => ()
  }
  out
}

///|
/// 识别更新序列：`local.get iv; const s; add/sub; local.set/tee iv`。
fn match_update(instrs : Array[@wasm.Instr], pos : Int32) -> UpdateMatch? {
  if pos < 0 || pos + 3 >= instrs.length() {
    return None
  }
  let iv = match local_index(instrs[pos]) {
    Some(i) if instrs[pos].opcode == 0x20 => i
    _ => return None
  }
  let c = match read_const(instrs[pos + 1]) {
    Some(x) => x
    None => return None
  }
  let s = c.0
  let width = c.1
  if s <= 0L {
    return None
  }
  let op = instrs[pos + 2].opcode
  let increment = match (op, width) {
    (0x6A, 32) => true
    (0x6B, 32) => false
    (0x7C, 64) => true
    (0x7D, 64) => false
    _ => return None
  }
  let write = instrs[pos + 3]
  if !(write.opcode == 0x21 || write.opcode == 0x22) {
    return None
  }
  match local_index(write) {
    Some(k) if k == iv => {
      let mut next = pos + 4
      if write.opcode == 0x22 &&
        next < instrs.length() &&
        instrs[next].opcode == 0x1A {
        // local.tee 后紧跟 drop：把剩余值丢弃，序列仍等价。
        next = next + 1
      }
      Some({ iv, step: s, increment, width, next, })
    }
    _ => None
  }
}

///|
/// 识别守卫：`local.get iv; [bound]; cmp`。
fn match_guard(instrs : Array[@wasm.Instr], pos : Int32) -> GuardMatch? {
  if pos < 0 || pos + 1 >= instrs.length() {
    return None
  }
  let iv = match local_index(instrs[pos]) {
    Some(i) if instrs[pos].opcode == 0x20 => i
    _ => return None
  }
  // 单操作数 eqz。
  if instrs[pos + 1].opcode == 0x45 || instrs[pos + 1].opcode == 0x50 {
    let info = match cmp_info(instrs[pos + 1].opcode) {
      Some(c) => c
      None => return None
    }
    return Some({ iv, bound: None, cmp: info, next: pos + 2, })
  }
  // 双操作数：bound producer + cmp。
  if pos + 2 >= instrs.length() {
    return None
  }
  let bound = match read_const(instrs[pos + 1]) {
    Some(c) => Some(BoundVal::BoundConst(c.0, c.1))
    None =>
      if instrs[pos + 1].opcode == 0x20 {
        match local_index(instrs[pos + 1]) {
          Some(k) => Some(BoundVal::BoundParam(k, 0))
          None => None
        }
      } else {
        None
      }
  }
  let b = match bound {
    Some(x) => x
    None => return None
  }
  let info = match cmp_info(instrs[pos + 2].opcode) {
    Some(c) => c
    None => return None
  }
  let bw = match b {
    BoundVal::BoundConst(_, w) => w
    BoundVal::BoundParam(_, _) => info.width
  }
  if bw != info.width {
    return None
  }
  Some({ iv, bound: Some(b), cmp: info, next: pos + 3, })
}

// ---------------------------------------------------------------------------
// 区域树辅助
// ---------------------------------------------------------------------------

///|
/// 包含某指令的最深区域。
fn innermost_region(tree : @cfg.RegionTree, idx : Int32) -> Int32 {
  let mut best = -1
  let mut best_depth = -1
  let mut i = 0
  while i < tree.nodes.length() {
    let n = tree.nodes[i]
    if n.start_idx <= idx && idx <= n.end_idx {
      let d = tree.depth(i)
      if d > best_depth {
        best = i
        best_depth = d
      }
    }
    i = i + 1
  }
  best
}

///|
/// 把 `br` 的相对标签解析为区域节点；`-1` 表示函数标签。
pub fn resolve_label(
  tree : @cfg.RegionTree,
  instr_idx : Int32,
  label : Int32,
) -> Int32 {
  let mut cur = innermost_region(tree, instr_idx)
  let mut k = 0
  while k < label && cur >= 0 {
    cur = tree.nodes[cur].parent
    k = k + 1
  }
  cur
}

///|
/// 区域内、跳过完整子区域的直接指令下标。
fn direct_indices_range(
  tree : @cfg.RegionTree,
  node_id : Int32,
  lo : Int32,
  hi : Int32,
) -> Array[Int32] {
  let kids : Array[Int32] = []
  for c in tree.nodes[node_id].children {
    let n = tree.nodes[c]
    if n.start_idx >= lo && n.start_idx <= hi {
      kids.push(c)
    }
  }
  let out : Array[Int32] = []
  let mut i = lo
  let mut ci = 0
  while i <= hi {
    if ci < kids.length() && tree.nodes[kids[ci]].start_idx == i {
      i = tree.nodes[kids[ci]].end_idx + 1
      ci = ci + 1
    } else {
      out.push(i)
      i = i + 1
    }
  }
  out
}

///|
/// 收集所有跳回该循环头的分支指令下标（含嵌套区域内的自由回边）。
fn collect_back_edges(
  tree : @cfg.RegionTree,
  instrs : Array[@wasm.Instr],
  loop_node : Int32,
) -> Array[Int32] {
  let out : Array[Int32] = []
  let lo = tree.nodes[loop_node].start_idx + 1
  let hi = tree.nodes[loop_node].end_idx - 1
  let mut i = lo
  while i <= hi {
    for label in branch_targets(instrs[i]) {
      if resolve_label(tree, i, label) == loop_node {
        out.push(i)
        break
      }
    }
    i = i + 1
  }
  out
}

///|
/// 统计循环体内对每个 local 的写次数。
fn write_counts(
  instrs : Array[@wasm.Instr],
  lo : Int32,
  hi : Int32,
) -> Array[Int32] {
  let mut max_local = -1
  let mut j = 0
  while j < instrs.length() {
    let op = instrs[j].opcode
    if op == 0x20 || op == 0x21 || op == 0x22 {
      match local_index(instrs[j]) {
        Some(k) => if k > max_local { max_local = k }
        None => ()
      }
    }
    j = j + 1
  }
  let nlocals = if max_local < 0 { 1 } else { max_local + 1 }
  let counts = Array::make(nlocals, 0)
  let mut i = lo
  while i <= hi {
    let op = instrs[i].opcode
    if op == 0x21 || op == 0x22 {
      match local_index(instrs[i]) {
        Some(k) => if k >= 0 && k < nlocals { counts[k] = counts[k] + 1 }
        None => ()
      }
    }
    i = i + 1
  }
  counts
}

///|
/// 参数类型字节转位宽。
fn param_width(b : Byte) -> Int32? {
  match b.to_int() {
    0x7F => Some(32)
    0x7E => Some(64)
    _ => None
  }
}

// ---------------------------------------------------------------------------
// 初值
// ---------------------------------------------------------------------------

///|
priv enum InitVal {
  InitConst(Int64, Int32)
  InitParam(Int32, Int32)
}

///|
fn init_width(v : InitVal) -> Int32 {
  match v {
    InitConst(_, w) => w
    InitParam(_, w) => w
  }
}

///|
fn init_text(v : InitVal) -> String {
  match v {
    InitConst(c, _) => c.to_string()
    InitParam(k, _) => "p" + k.to_string()
  }
}

///|
fn find_init(
  tree : @cfg.RegionTree,
  instrs : Array[@wasm.Instr],
  loop_start : Int32,
  iv : Int32,
  param_types : Array[Byte],
  writes : Array[Int32],
) -> InitVal? raise AffineFailReason {
  let mut write_idx = -1
  let mut count = 0
  let mut i = 0
  while i < loop_start {
    if instrs[i].opcode == 0x21 || instrs[i].opcode == 0x22 {
      match local_index(instrs[i]) {
        Some(k) if k == iv => {
          count = count + 1
          write_idx = i
        }
        _ => ()
      }
    }
    i = i + 1
  }
  if count == 0 {
    if iv < param_types.length() {
      let w = match param_width(param_types[iv]) {
        Some(w) => w
        None =>
          raise AffineFailReason::LoopVariantBound(
            "induction variable local#" +
            iv.to_string() +
            " is not an i32/i64 parameter",
          )
      }
      return Some(InitParam(iv, w))
    }
    raise AffineFailReason::LoopVariantBound(
      "induction variable local#" +
      iv.to_string() +
      " has no known initial value",
    )
  }
  if count > 1 {
    raise AffineFailReason::LoopVariantBound(
      "induction variable local#" +
      iv.to_string() +
      " is written more than once before the loop",
    )
  }
  // 初值写必须是直线代码，且位于函数根或直接包围目标循环的祖先循环中。
  // 这样写入在每次到达循环头之前都恰好执行一次，条件分支里的赋值仍被拒绝。
  let region = innermost_region(tree, write_idx)
  let mut straight = region == tree.root
  if !straight {
    let mut cur = innermost_region(tree, loop_start)
    while cur >= 0 {
      if cur == region {
        straight = tree.nodes[cur].kind == @cfg.RegionKind::Loop
        break
      }
      cur = tree.nodes[cur].parent
    }
  }
  if !straight {
    raise AffineFailReason::LoopVariantBound(
      "initial value of local#" +
      iv.to_string() +
      " is not in straight-line code enclosing the loop",
    )
  }
  if write_idx == 0 {
    raise AffineFailReason::LoopVariantBound(
      "initial value of local#" + iv.to_string() + " has no value producer",
    )
  }
  let prod = instrs[write_idx - 1]
  match read_const(prod) {
    Some(c) => Some(InitConst(c.0, c.1))
    None =>
      if prod.opcode == 0x20 {
        match local_index(prod) {
          Some(k) =>
            if k < param_types.length() &&
              (k >= writes.length() || writes[k] == 0) {
              let w = match param_width(param_types[k]) {
                Some(w) => w
                None =>
                  raise AffineFailReason::LoopVariantBound(
                    "initial value parameter p" +
                    k.to_string() +
                    " is not i32/i64",
                  )
              }
              Some(InitParam(k, w))
            } else {
              raise AffineFailReason::LoopVariantBound(
                "initial value of local#" +
                iv.to_string() +
                " depends on a mutable local",
              )
            }
          None =>
            raise AffineFailReason::LoopVariantBound(
              "initial value of local#" + iv.to_string() + " is not trackable",
            )
        }
      } else {
        raise AffineFailReason::LoopVariantBound(
          "initial value of local#" +
          iv.to_string() +
          " is not a constant or parameter",
        )
      }
  }
}

// ---------------------------------------------------------------------------
// 迭代次数与回绕检查
// ---------------------------------------------------------------------------

///|
fn ceil_div_const(a : Int64, s : Int64) -> Int64 raise AffineFailReason {
  if a <= 0L {
    return 0L
  }
  if s <= 0L {
    raise AffineFailReason::LoopNonAffine("non-positive step")
  }
  if a > 9223372036854775807L - (s - 1L) {
    raise AffineFailReason::LoopVariantBound("iteration count overflows i64")
  }
  (a + s - 1L) / s
}

///|
fn plus_one_checked(q : Int64) -> Int64 raise AffineFailReason {
  if q == 9223372036854775807L {
    raise AffineFailReason::LoopVariantBound("iteration count overflows i64")
  }
  q + 1L
}

///|
/// 把多项式错误转换为循环诊断，保持 fail-closed。
fn poly_fail(e : PolyError) -> AffineFailReason {
  match e {
    PolyError::Overflow =>
      AffineFailReason::LoopVariantBound(
        "polynomial cost overflow while computing the iteration bound",
      )
    PolyError::DegreeExceeded =>
      AffineFailReason::LoopNonAffine(
        "nested loop bound exceeds polynomial degree 3",
      )
    PolyError::InvalidDivisor =>
      AffineFailReason::LoopNonAffine("invalid step divisor")
    PolyError::NegativeCoeff =>
      AffineFailReason::LoopNonAffine(
        "negative polynomial coefficient is not a valid upper bound",
      )
    PolyError::MissingParam(i) =>
      AffineFailReason::LoopVariantBound("missing parameter p" + i.to_string())
    PolyError::Syntax(m) => AffineFailReason::LoopNonAffine(m)
  }
}

///|
fn pc(c : Int64) -> PolyExpr raise AffineFailReason {
  try poly_const(c) catch {
    e => raise poly_fail(e)
  } noraise {
    x => x
  }
}

///|
fn pceil(atom : SymAtom, d : Int64) -> PolyExpr raise AffineFailReason {
  try poly_ceil_div(atom, d) catch {
    e => raise poly_fail(e)
  } noraise {
    x => x
  }
}

///|
fn padd(a : PolyExpr, b : PolyExpr) -> PolyExpr raise AffineFailReason {
  try poly_add(a, b) catch {
    e => raise poly_fail(e)
  } noraise {
    x => x
  }
}

///|
fn iter_poly_increment(
  bound : BoundVal,
  v0 : InitVal,
  s : Int64,
  strict : Bool,
) -> PolyExpr raise AffineFailReason {
  let exact = match (bound, v0) {
    (BoundConst(u, _), InitConst(c, _)) =>
      if strict {
        Some(ceil_div_const(if u > c { u - c } else { 0L }, s))
      } else if u < c {
        Some(0L)
      } else {
        Some(plus_one_checked((u - c) / s))
      }
    _ => None
  }
  match exact {
    Some(n) => pc(n)
    None => {
      let base = match bound {
        BoundConst(u, _) => pc(ceil_div_const(u, s))
        BoundParam(k, _) => pceil(SymAtom::Param(k), s)
      }
      if strict {
        base
      } else {
        padd(base, pc(1L))
      }
    }
  }
}

///|
fn iter_poly_decrement(
  bound : BoundVal,
  v0 : InitVal,
  s : Int64,
  strict : Bool,
) -> PolyExpr raise AffineFailReason {
  let exact = match (bound, v0) {
    (BoundConst(l, _), InitConst(c, _)) =>
      if strict {
        Some(ceil_div_const(if c > l { c - l } else { 0L }, s))
      } else if c < l {
        Some(0L)
      } else {
        Some(plus_one_checked((c - l) / s))
      }
    _ => None
  }
  match exact {
    Some(n) => pc(n)
    None => {
      let base = match v0 {
        InitConst(c, _) => pc(ceil_div_const(c, s))
        InitParam(k, _) => pceil(SymAtom::Param(k), s)
      }
      if strict {
        base
      } else {
        padd(base, pc(1L))
      }
    }
  }
}

///|
fn range_of(idx : Int32, domain : Array[ParamRange?]) -> ParamRange? {
  if idx < 0 || idx >= domain.length() {
    None
  } else {
    domain[idx]
  }
}

///|
fn bound_upper(b : BoundVal, domain : Array[ParamRange?]) -> Int64? {
  match b {
    BoundConst(c, _) => Some(c)
    BoundParam(k, _) =>
      match range_of(k, domain) {
        Some(r) => Some(r.max)
        None => None
      }
  }
}

///|
fn bound_lower(b : BoundVal, domain : Array[ParamRange?]) -> Int64? {
  match b {
    BoundConst(c, _) => Some(c)
    BoundParam(k, _) =>
      match range_of(k, domain) {
        Some(r) => Some(r.min)
        None => None
      }
  }
}

///|
fn init_lower(v : InitVal, domain : Array[ParamRange?]) -> Int64? {
  match v {
    InitConst(c, _) => Some(c)
    InitParam(k, _) =>
      match range_of(k, domain) {
        Some(r) => Some(r.min)
        None => None
      }
  }
}

///|
fn bound_suggestion(b : BoundVal, s : Int64) -> String {
  match b {
    BoundConst(_, _) => "Clamp the loop bound before entering the loop."
    BoundParam(k, _) =>
      "Pass --param " +
      k.to_string() +
      ":0:<max> with max + " +
      (s - 1L).to_string() +
      " within the type maximum, or clamp the loop bound."
  }
}

///|
/// 严格无回绕检查（Doc 05 §3.1 条件 3）。
fn check_wrap(
  increment : Bool,
  strict : Bool,
  cmp : CmpInfo,
  bound : BoundVal,
  init : InitVal,
  s : Int64,
  domain : Array[ParamRange?],
) -> Unit raise AffineFailReason {
  let width = cmp.width
  let signed = cmp.signed
  let u32max : Int64 = 4294967295L
  let i32max : Int64 = 2147483647L
  let i32min : Int64 = -2147483648L
  let i64max : Int64 = 9223372036854775807L
  let i64min : Int64 = -9223372036854775807L
  if increment {
    let ub = match bound_upper(bound, domain) {
      Some(v) => v
      None =>
        raise AffineFailReason::LoopWrapAroundUnproven(
          "loop bound is an unconstrained parameter; cannot prove u" +
          width.to_string() +
          " wrap-around freedom. " +
          bound_suggestion(bound, s),
        )
    }
    if signed {
      let lo = match init_lower(init, domain) {
        Some(v) => v
        None =>
          raise AffineFailReason::LoopWrapAroundUnproven(
            "signed loop initial value is an unconstrained parameter; cannot prove a non-negative start. " +
            bound_suggestion(bound, s),
          )
      }
      if lo < 0L {
        raise AffineFailReason::LoopWrapAroundUnproven(
          "signed loop starts at a negative value; signed wrap-around cannot be excluded.",
        )
      }
    }
    let slack = if strict { s - 1L } else { s }
    let limit = if width == 32 {
      if signed {
        i32max
      } else {
        u32max
      }
    } else {
      i64max
    }
    if ub > limit - slack {
      raise AffineFailReason::LoopWrapAroundUnproven(
        "bound " +
        ub.to_string() +
        " with step " +
        s.to_string() +
        " can wrap around the " +
        (if signed { "signed " } else { "unsigned " }) +
        width.to_string() +
        "-bit range. " +
        bound_suggestion(bound, s),
      )
    }
  } else {
    let lb = match bound_lower(bound, domain) {
      Some(v) => v
      None =>
        raise AffineFailReason::LoopWrapAroundUnproven(
          "loop lower bound is an unconstrained parameter; cannot prove underflow freedom. " +
          bound_suggestion(bound, s),
        )
    }
    let slack = if strict { s - 1L } else { s }
    let limit = if width == 32 {
      if signed {
        i32min
      } else {
        0L
      }
    } else {
      i64min
    }
    // 有已知初值时按实际递减序列判断最后一次更新后的值；否则退回
    // 只用下界的保守条件。
    let wrap_free = match init {
      InitConst(c, _) =>
        if c <= lb {
          c >= limit
        } else if lb < 0L && c > 9223372036854775807L + lb {
          false
        } else {
          let diff = c - lb
          let steps = if strict {
            ceil_div_const(diff, s) catch {
              _ => 9223372036854775807L
            }
          } else {
            diff / s + 1L
          }
          if steps > 9223372036854775807L / s {
            false
          } else {
            let travelled = steps * s
            if c < 0L && travelled > 9223372036854775807L + c {
              false
            } else {
              c - travelled >= limit
            }
          }
        }
      InitParam(_, _) => lb >= limit + slack
    }
    if !wrap_free {
      raise AffineFailReason::LoopWrapAroundUnproven(
        "the countdown from its initial value with step " +
        s.to_string() +
        " can underflow the " +
        (if signed { "signed " } else { "unsigned" }) +
        width.to_string() +
        "-bit range below lower bound " +
        lb.to_string() +
        ". " +
        bound_suggestion(bound, s),
      )
    }
  }
}

// ---------------------------------------------------------------------------
// 主分析
// ---------------------------------------------------------------------------

///|
/// 分析一个 `loop` 区域。失败时抛出 `AffineFailReason`。
pub fn prove_affine_loop(
  tree : @cfg.RegionTree,
  instrs : Array[@wasm.Instr],
  func_index : Int32,
  loop_node : Int32,
  param_types : Array[Byte],
  writes : Array[Int32],
  domain : Array[ParamRange?],
) -> LoopAnalysis raise AffineFailReason {
  let node = tree.nodes[loop_node]
  if node.kind != @cfg.RegionKind::Loop {
    raise AffineFailReason::LoopNonAffine("region is not a loop")
  }
  let lo = node.start_idx + 1
  let hi = node.end_idx - 1
  if lo > hi {
    raise AffineFailReason::LoopNonAffine("empty loop body")
  }
  let direct = direct_indices_range(tree, loop_node, lo, hi)
  if direct.length() == 0 {
    raise AffineFailReason::LoopNonAffine(
      "loop body has no direct instructions",
    )
  }
  let back_edges = collect_back_edges(tree, instrs, loop_node)

  // 归纳变量候选：直接位置上恰好一次、且形如 `i = i +/- const` 的更新。
  let updates : Array[UpdateMatch] = []
  for p in direct {
    match match_update(instrs, p) {
      Some(u) => updates.push(u)
      None => ()
    }
  }
  if updates.length() == 0 {
    let counts = write_counts(instrs, lo, hi)
    let mut multi = false
    let mut k = 0
    while k < counts.length() {
      if counts[k] >= 2 {
        multi = true
      }
      k = k + 1
    }
    if multi {
      raise AffineFailReason::LoopMultiDef(
        "a local in the loop body is written more than once; no single-def induction variable.",
      )
    }
    raise AffineFailReason::LoopNonAffine(
      "no canonical `i = i +/- const` induction-variable update found.",
    )
  }
  // 单一候选：所有直接更新必须指向同一个 iv；该 iv 在循环体内的写次数必须为 1。
  let iv0 = updates[0].iv
  for u in updates {
    if u.iv != iv0 {
      raise AffineFailReason::LoopNonAffine(
        "multiple induction variables with affine updates are not supported.",
      )
    }
  }
  let body_counts = write_counts(instrs, lo, hi)
  let iv_writes = if iv0 >= 0 && iv0 < body_counts.length() {
    body_counts[iv0]
  } else {
    0
  }
  if iv_writes != 1 {
    raise AffineFailReason::LoopMultiDef(
      "induction variable local#" +
      iv0.to_string() +
      " is written " +
      iv_writes.to_string() +
      " times inside the loop body.",
    )
  }
  let update = updates[0]

  // 识别两种规范形状。
  let last = direct[direct.length() - 1]
  let mut bottom : GuardMatch? = None
  let mut top_guard : GuardMatch? = None
  // 底测：update 后紧跟 guard，guard 的 br_if 跳回 loop 且为最后一条直接指令。
  if update.next < instrs.length() && update.next <= last {
    match match_guard(instrs, update.next) {
      Some(g) =>
        if g.iv == iv0 &&
          g.next == last &&
          instrs[last].opcode == 0x0D &&
          branch_label(instrs[last]) ==
          Some(resolve_label_depth(tree, last, loop_node)) {
          bottom = Some(g)
        }
      None => ()
    }
    // 无显式比较的 `local.get iv; br_if loop`（continue while iv != 0）。
    if update.next + 1 == last &&
      instrs[update.next].opcode == 0x20 &&
      local_index(instrs[update.next]) == Some(iv0) &&
      instrs[last].opcode == 0x0D &&
      branch_label(instrs[last]) ==
      Some(resolve_label_depth(tree, last, loop_node)) {
      bottom = Some({
        iv: iv0,
        bound: None,
        cmp: { width: update.width, signed: false, op: CmpOp::Ne, },
        next: last,
      })
    }
  }
  // 顶测：循环头是 guard，末尾 update 后是 `br loop`。
  if direct.length() > 0 {
    match match_guard(instrs, direct[0]) {
      Some(g) =>
        if g.iv == iv0 &&
          g.next < instrs.length() &&
          instrs[g.next].opcode == 0x0D {
          let target = match branch_label(instrs[g.next]) {
            Some(l) => resolve_label(tree, g.next, l)
            None => -1
          }
          if target != loop_node &&
            update.next == last &&
            instrs[last].opcode == 0x0C &&
            branch_label(instrs[last]) ==
            Some(resolve_label_depth(tree, last, loop_node)) {
            top_guard = Some(g)
          }
        }
      None => ()
    }
    // `local.get iv; br_if exit` 形式（exit when iv != 0）。
    if !(top_guard is Some(_)) {
      if direct.length() >= 2 &&
        instrs[direct[0]].opcode == 0x20 &&
        local_index(instrs[direct[0]]) == Some(iv0) &&
        instrs[direct[1]].opcode == 0x0D {
        let target = match branch_label(instrs[direct[1]]) {
          Some(l) => resolve_label(tree, direct[1], l)
          None => -1
        }
        if target != loop_node &&
          update.next == last &&
          instrs[last].opcode == 0x0C &&
          branch_label(instrs[last]) ==
          Some(resolve_label_depth(tree, last, loop_node)) {
          top_guard = Some({
            iv: iv0,
            bound: None,
            cmp: { width: update.width, signed: false, op: CmpOp::Ne, },
            next: direct[1],
          })
        }
      }
    }
  }

  let shape = match (bottom, top_guard) {
    (Some(g), _) => Some((g, true))
    (None, Some(g)) => Some((g, false))
    _ => None
  }
  let (g, is_bottom) = match shape {
    Some(x) => x
    None => {
      if back_edges.length() > 1 {
        raise AffineFailReason::LoopFreeBackedge(
          "loop has " +
          back_edges.length().to_string() +
          " backedges; every backedge must follow the induction-variable update.",
        )
      }
      if back_edges.length() == 1 {
        raise AffineFailReason::LoopFreeBackedge(
          "the loop backedge does not follow the canonical induction-variable update.",
        )
      }
      raise AffineFailReason::LoopNonAffine(
        "loop does not match a supported affine increment/decrement shape.",
      )
    }
  }
  // 回边必须恰好是规范形状中的那一条。
  if back_edges.length() != 1 {
    raise AffineFailReason::LoopFreeBackedge(
      "loop has " +
      back_edges.length().to_string() +
      " backedges; expected exactly one.",
    )
  }

  // 归一化比较方向：得到 `is_increment`、`strict`、界。
  let cmp = g.cmp
  let (is_increment, strict) = if is_bottom {
    // 分支回环表示「继续」。
    match cmp.op {
      CmpOp::Lt => (true, true)
      CmpOp::Le => (true, false)
      CmpOp::Gt => (false, true)
      CmpOp::Ge => (false, false)
      CmpOp::Ne => (false, true)
      CmpOp::Eq =>
        raise AffineFailReason::LoopNonAffine(
          "bottom-tested loop continues while the counter is zero; not an affine countdown.",
        )
    }
  } else {
    // 分支离开表示「退出」，对偶方向。
    match cmp.op {
      CmpOp::Ge => (true, true)
      CmpOp::Gt => (true, false)
      CmpOp::Le => (false, true)
      CmpOp::Lt => (false, false)
      CmpOp::Eq => (false, true)
      CmpOp::Ne =>
        raise AffineFailReason::LoopNonAffine(
          "top-tested loop exits while the counter is non-zero; not a supported affine shape.",
        )
    }
  }
  if is_increment != update.increment {
    raise AffineFailReason::LoopNonAffine(
      "update direction does not match the loop guard direction.",
    )
  }
  if cmp.width != update.width {
    raise AffineFailReason::LoopNonAffine(
      "comparison width does not match update width.",
    )
  }
  if cmp.op == CmpOp::Ne && update.step != 1L {
    raise AffineFailReason::LoopNonAffine(
      "`ne 0` countdown requires a unit step.",
    )
  }
  // 解析界。参数界的位宽来自被调函数的签名。
  let bound = match g.bound {
    Some(BoundVal::BoundParam(k, _)) => {
      if k < 0 || k >= param_types.length() {
        raise AffineFailReason::LoopVariantBound(
          "loop bound local#" + k.to_string() + " is not a function parameter.",
        )
      }
      let w = match param_width(param_types[k]) {
        Some(w) => w
        None =>
          raise AffineFailReason::LoopNonAffine(
            "loop bound parameter p" + k.to_string() + " is not i32/i64.",
          )
      }
      BoundVal::BoundParam(k, w)
    }
    Some(b) => b
    None => BoundVal::BoundConst(0L, update.width)
  }
  if bound_width(bound) != update.width {
    raise AffineFailReason::LoopNonAffine(
      "bound width does not match induction variable width.",
    )
  }
  // 参数界必须是未被写入的函数参数。
  match bound {
    BoundVal::BoundParam(k, _) =>
      if k < 0 ||
        k >= param_types.length() ||
        (k < writes.length() && writes[k] != 0) {
        raise AffineFailReason::LoopVariantBound(
          "loop bound p" +
          k.to_string() +
          " is not a stable function parameter.",
        )
      }
    BoundVal::BoundConst(c, _) =>
      if c < 0L {
        raise AffineFailReason::LoopVariantBound(
          "loop bound must be a non-negative constant.",
        )
      }
  }
  // 已知初值。
  let init = match
    find_init(tree, instrs, node.start_idx, iv0, param_types, writes) {
    Some(v) => v
    None =>
      raise AffineFailReason::LoopVariantBound("unknown loop initial value.")
  }
  if init_width(init) != update.width {
    raise AffineFailReason::LoopNonAffine(
      "initial value width does not match induction variable.",
    )
  }
  // 无回绕保证。
  check_wrap(is_increment, strict, cmp, bound, init, update.step, domain)
  // 迭代次数上界。
  let iter = if is_increment {
    iter_poly_increment(bound, init, update.step, strict)
  } else {
    iter_poly_decrement(bound, init, update.step, strict)
  }
  let proof = {
    func_index,
    loop_idx: loop_node,
    loop_offset: instrs[node.start_idx].offset,
    iv_local: iv0,
    init_expr: init_text(init),
    bound_expr: match bound {
      BoundConst(c, _) => c.to_string()
      BoundParam(k, _) => "p" + k.to_string()
    },
    step: update.step,
    is_increment,
    cmp_op: cmp_op_string(cmp),
    wrap_free_proved: true,
    iter_poly: iter,
  }
  { proof, top_tested: !is_bottom, }
}

///|
/// 计算从某指令到目标循环的准确相对标签深度。
fn resolve_label_depth(
  tree : @cfg.RegionTree,
  instr_idx : Int32,
  target : Int32,
) -> Int32 {
  let mut cur = innermost_region(tree, instr_idx)
  let mut depth = 0
  while cur >= 0 {
    if cur == target {
      return depth
    }
    cur = tree.nodes[cur].parent
    depth = depth + 1
  }
  -1
}
