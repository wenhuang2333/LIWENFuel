///|
/// 静态 Bound 的独立分析器与差分 oracle（第二轮基线 R-07）。
///
/// 原实现把 `br` / `br_if` / `br_table` 一律当作“当前序列结束”，这在结构化
/// Wasm 里是错的：`br 0` 跳出的是最近的封闭结构，外层序列仍会继续执行。
///
/// 这里改用**分支目标传播**：每段序列返回一个 `Flow`，其中 `brs` 的 `depth`
/// 以“本序列”为基准——`0` 表示离开本序列（即跳出封闭它的那个结构），
/// `k` 表示再往外交出 `k` 层。消费者按自己的身份处理：
/// - `block` / `if`：`depth 0` 的分支等价于“正常离开该结构，外层继续”；
/// - `loop`：`depth 0` 的分支是**回边**，直接判为 `Loop` 不可证；
/// - 其余深度统一减 1 继续外移。
///
/// 同时导出 [`enumerate_bound`]：对无调用、无循环的小模块穷举所有可达路径，
/// 给出真实最大成本。它与上面的分析器**实现不同**（枚举 vs 传播），
/// 差分对比才有意义。

///|
/// 一次分支转移。
pub(all) struct Branch {
  /// 相对本序列的深度（0 = 离开本序列）
  depth : Int
  /// 到该转移为止的累计成本
  cost : Int64
}

///|
/// 一段序列的成本流。
pub(all) struct Flow {
  /// 顺序落到本序列末尾的成本；`None` 表示不可能落到末尾
  fall : (Int64, Int64)?
  /// 离开本序列的分支（`depth` 相对本序列）
  brs : Array[Branch]
  /// `return` 的成本
  ret : (Int64, Int64)?
  /// 是否存在 `unreachable`
  unreach : Bool
  /// `unreachable` 处的成本（取最大），作为一条终止路径
  unreach_cost : Int64?
}

///|
/// 空序列。
fn flow_empty() -> Flow {
  { fall: Some((0L, 0L)), brs: [], ret: None, unreach: false, unreach_cost: None }
}

///|
/// 可选值转 0（缺失时）。
fn unreach_or_zero(v : Int64?) -> Int64 {
  match v {
    Some(x) => x
    None => 0L
  }
}

///|
/// 两个可选 i64 取大（都缺失则缺失）。
fn opt_max64(a : Int64?, b : Int64?) -> Int64? {
  match (a, b) {
    (Some(x), Some(y)) => Some(max64(x, y))
    (Some(x), None) => Some(x)
    (None, Some(y)) => Some(y)
    (None, None) => None
  }
}

///|
/// 取 i64 较大者。
fn max64(a : Int64, b : Int64) -> Int64 {
  if a > b {
    a
  } else {
    b
  }
}

///|
/// 取二元组的较大成本（导入成本随较大者）。
fn max_pair(a : (Int64, Int64), b : (Int64, Int64)) -> (Int64, Int64) {
  if a.0 >= b.0 {
    a
  } else {
    b
  }
}

///|
/// 合并两个“可选成本”，任一为 `None` 即不可达。
fn opt_max(a : (Int64, Int64)?, b : (Int64, Int64)?) -> (Int64, Int64)? {
  match (a, b) {
    (Some(x), Some(y)) => Some(max_pair(x, y))
    (Some(x), None) => Some(x)
    (None, Some(y)) => Some(y)
    (None, None) => None
  }
}

///|
/// 不可证的原因。
pub(all) enum BoundFail {
  /// 含循环（环头回边）
  Loop
  /// 含间接调用
  IndirectCall
  /// 调用图成环
  Recursion
  /// 数据相关动态成本
  DataDependent
  /// 成本累加超过 i64 可表示范围
  Overflow
  /// 无法解码
  Undecodable
}

///|
/// 上界结论。
pub(all) enum BoundResult {
  /// 可证上界
  Bounded(Int64)
  /// 不可证
  Failed(BoundFail)
}

///|
/// 序列分析结果。
priv enum FlowResult {
  Ok(Flow)
  Fail(BoundFail)
}

///|
/// 分析上下文。
priv struct BCtx {
  cm : @cost.CostModel
  imported : Int
  codes : Array[@wasm.FuncBody]
  memo : Array[BoundResult?]
  visiting : Array[Bool]
}

///|
/// 对一个模块做独立的上界分析，返回每个函数的结果。
pub fn analyse_module(
  m : @wasm.Module,
  cm : @cost.CostModel,
) -> Array[BoundResult] {
  let ctx : BCtx = {
    cm,
    imported: m.imported_func_count(),
    codes: m.codes,
    memo: Array::make(m.codes.length(), None),
    visiting: Array::make(m.codes.length(), false),
  }
  let out : Array[BoundResult] = []
  let mut i = 0
  while i < m.codes.length() {
    out.push(analyse_func(ctx, i))
    i = i + 1
  }
  out
}

///|
/// 分析一个函数。
fn analyse_func(ctx : BCtx, fi : Int) -> BoundResult {
  if fi < 0 || fi >= ctx.codes.length() {
    return BoundResult::Failed(BoundFail::Undecodable)
  }
  match ctx.memo[fi] {
    Some(r) => r
    None => {
      if ctx.visiting[fi] {
        return BoundResult::Failed(BoundFail::Recursion)
      }
      ctx.visiting[fi] = true
      let tree = try build_tree(ctx.codes[fi].instrs) catch {
        _ => {
          ctx.visiting[fi] = false
          return BoundResult::Failed(BoundFail::Undecodable)
        }
      } noraise {
        t => t
      }
      let r = match seq_flow(ctx, tree) {
          FlowResult::Ok(flow) => {
            // 函数的离开方式只有三种：落到末尾（隐式 return）、显式 return、
            // 以及顶层残留的分支。结构化的 `br k` 若在函数体顶层，
            // k 就指向函数隐含的 label，等价于 return，因此也计入。
            let mut best : Int64 = 0L
            let mut any = false
            match flow.fall {
              Some((c, _)) => {
                best = c
                any = true
              }
              None => ()
            }
            match flow.ret {
              Some((c, _)) => {
                best = max64(best, c)
                any = true
              }
              None => ()
            }
            for b in flow.brs {
              best = max64(best, b.cost)
              any = true
            }
            match flow.unreach_cost {
              Some(c) => {
                best = max64(best, c)
                any = true
              }
              None => ()
            }
            if any {
              BoundResult::Bounded(best)
            } else {
              // 既不能落、也不能退、也无分支：只能是 unreachable 结尾。
              BoundResult::Bounded(0L)
            }
          }
          FlowResult::Fail(f) => BoundResult::Failed(f)
      }
      ctx.visiting[fi] = false
      ctx.memo[fi] = Some(r)
      r
    }
  }
}

///|
/// 计算一段序列的成本流。
fn seq_flow(ctx : BCtx, items : Array[Tree]) -> FlowResult {
  let mut acc : Int64 = 0L
  let mut acc_imp : Int64 = 0L
  let mut live : Bool = true
  let brs : Array[Branch] = []
  let mut ret : (Int64, Int64)? = None
  let mut unreach = false
  let mut unreach_cost : Int64? = None
  for it in items {
    if !live {
      // 不可达：结构仍在，但任何成本都不会在运行期发生。
      continue
    }
    match it {
      Tree::End(_) => ()
      Tree::Plain(instr) => {
        let code = instr.opcode
        if is_dynamic(code) {
          return FlowResult::Fail(BoundFail::DataDependent)
        }
        if code == 0x11 || code == 0x13 || code == 0x14 || code == 0x15 {
          return FlowResult::Fail(BoundFail::IndirectCall)
        }
        let c = oracle_instr_cost(ctx, instr)
        match code {
          0x10 | 0x12 => {
            match instr.imm {
              @wasm.Imm::Idx(t) => {
                let lf = t - ctx.imported
                if lf >= 0 {
                  match analyse_func(ctx, lf) {
                    BoundResult::Bounded(b) => {
                      match add3(acc, c, b) {
                        Some(x) => acc = x
                        None => return FlowResult::Fail(BoundFail::Overflow)
                      }
                    }
                    BoundResult::Failed(f) => return FlowResult::Fail(f)
                  }
                } else {
                  match add_cost(acc, c) {
                    Some(x) => acc = x
                    None => return FlowResult::Fail(BoundFail::Overflow)
                  }
                  match add_cost(acc_imp, c) {
                    Some(x) => acc_imp = x
                    None => return FlowResult::Fail(BoundFail::Overflow)
                  }
                }
              }
              _ =>
                match add_cost(acc, c) {
                  Some(x) => acc = x
                  None => return FlowResult::Fail(BoundFail::Overflow)
                }
            }
            if code == 0x12 {
              // return_call：被调函数的结果直接成为本函数的结果，本序列到此结束。
              let here = (acc, acc_imp)
              ret = match ret {
                Some(x) => Some(max_pair(x, here))
                None => Some(here)
              }
              live = false
            }
          }
          0x0C => {
            // br：无条件离开本序列
            let t = match add_cost(acc, c) {
              Some(x) => x
              None => return FlowResult::Fail(BoundFail::Overflow)
            }
            brs.push({ depth: br_depth(instr), cost: t })
            live = false
          }
          0x0D | 0xD5 | 0xD6 => {
            // br_if / br_on_null / br_on_non_null：分支离开 + 落空继续
            let t = match add_cost(acc, c) {
              Some(x) => x
              None => return FlowResult::Fail(BoundFail::Overflow)
            }
            brs.push({ depth: br_depth(instr), cost: t })
            acc = t
          }
          0x0E => {
            // br_table：所有目标都可能，顺序落空不可能
            let here = match add_cost(acc, c) {
              Some(x) => x
              None => return FlowResult::Fail(BoundFail::Overflow)
            }
            let (targets, dflt) = match instr.imm {
              @wasm.Imm::BrTable(ts, d) => (ts, d)
              _ => ([], 0)
            }
            for t in targets {
              brs.push({ depth: t, cost: here })
            }
            brs.push({ depth: dflt, cost: here })
            live = false
          }
          0x0F => {
            // return
            let t = match add_cost(acc, c) {
              Some(x) => x
              None => return FlowResult::Fail(BoundFail::Overflow)
            }
            let here = (t, acc_imp)
            ret = match ret {
              Some(x) => Some(max_pair(x, here))
              None => Some(here)
            }
            live = false
          }
          0x00 => {
            // unreachable：运行期到此 trap。它不是“离开函数”的分支（没有目标），
            // 单独记为一条终止路径，取到此为止的成本。
            let t = match add_cost(acc, c) {
              Some(x) => x
              None => return FlowResult::Fail(BoundFail::Overflow)
            }
            unreach = true
            unreach_cost = Some(max64(unreach_or_zero(unreach_cost), t))
            live = false
          }
          _ =>
            match add_cost(acc, c) {
              Some(x) => acc = x
              None => return FlowResult::Fail(BoundFail::Overflow)
            }
        }
      }
      Tree::Block(instr_bi, body) => {
        let loop_head = instr_bi.opcode == 0x03
        let head_c = (@cost.CostModel::cost_of(ctx.cm, instr_bi.opcode)).to_int64()
        let base_in = match add_cost(acc, head_c) {
          Some(v) => v
          None => return FlowResult::Fail(BoundFail::Overflow)
        }
        let inner = match seq_flow(ctx, body) {
          FlowResult::Ok(f) => f
          FlowResult::Fail(x) => return FlowResult::Fail(x)
        }
        let mut exit_here : Int64 = 0L
        let mut exit_here_set = false
        let outward : Array[Branch] = []
        for b in inner.brs {
          if b.depth == 0 {
            // 跳出 loop 体本身就是回边
            if loop_head {
              return FlowResult::Fail(BoundFail::Loop)
            }
            exit_here = max64(exit_here, b.cost)
            exit_here_set = true
          } else {
            let total = match add_cost(base_in, b.cost) {
              Some(v) => v
              None => return FlowResult::Fail(BoundFail::Overflow)
            }
            outward.push({ depth: b.depth - 1, cost: total })
          }
        }
        for b in outward {
          brs.push(b)
        }
        match inner.ret {
          Some((rc, ri)) => {
            let total_c = match add_cost(base_in, rc) {
              Some(v) => v
              None => return FlowResult::Fail(BoundFail::Overflow)
            }
            let total_i = match add_cost(acc_imp, ri) {
              Some(v) => v
              None => return FlowResult::Fail(BoundFail::Overflow)
            }
            let x = (total_c, total_i)
            ret = match ret {
              Some(y) => Some(max_pair(y, x))
              None => Some(x)
            }
          }
          None => ()
        }
        if inner.unreach {
          unreach = true
        }
        match inner.unreach_cost {
          Some(x) => {
            let t = match add_cost(base_in, x) {
              Some(v) => v
              None => return FlowResult::Fail(BoundFail::Overflow)
            }
            unreach_cost = Some(max64(unreach_or_zero(unreach_cost), t))
          }
          None => ()
        }
        match inner.fall {
          Some((fc, fi)) => {
            let t = match add_cost(base_in, max64(fc, exit_here)) {
              Some(v) => v
              None => return FlowResult::Fail(BoundFail::Overflow)
            }
            acc = t
            match add_cost(acc_imp, fi) {
              Some(v) => acc_imp = v
              None => return FlowResult::Fail(BoundFail::Overflow)
            }
            let _ = exit_here_set
          }
          None =>
            if exit_here_set {
              let t = match add_cost(base_in, exit_here) {
                Some(v) => v
                None => return FlowResult::Fail(BoundFail::Overflow)
              }
              acc = t
            } else {
              live = false
            }
        }
      }
      Tree::If(_instr_if, then_body, else_body) => {
        let c = (@cost.CostModel::cost_of(ctx.cm, 0x04)).to_int64()
        let base_in = match add_cost(acc, c) {
          Some(v) => v
          None => return FlowResult::Fail(BoundFail::Overflow)
        }
        let t = match seq_flow(ctx, then_body) {
          FlowResult::Ok(f) => f
          FlowResult::Fail(x) => return FlowResult::Fail(x)
        }
        let e = if else_body.length() > 0 {
          match seq_flow(ctx, else_body) {
            FlowResult::Ok(f) => f
            FlowResult::Fail(x) => return FlowResult::Fail(x)
          }
        } else {
          flow_empty()
        }
        let fall = opt_max(t.fall, e.fall)
        let r = opt_max(t.ret, e.ret)
        let un = t.unreach || e.unreach
        let mut exit_here : Int64 = 0L
        let mut exit_here_set = false
        let outward : Array[Branch] = []
        for b in t.brs {
          if b.depth == 0 {
            exit_here = max64(exit_here, b.cost)
            exit_here_set = true
          } else {
            let total = match add_cost(base_in, b.cost) {
              Some(v) => v
              None => return FlowResult::Fail(BoundFail::Overflow)
            }
            outward.push({ depth: b.depth - 1, cost: total })
          }
        }
        for b in e.brs {
          if b.depth == 0 {
            exit_here = max64(exit_here, b.cost)
            exit_here_set = true
          } else {
            let total = match add_cost(base_in, b.cost) {
              Some(v) => v
              None => return FlowResult::Fail(BoundFail::Overflow)
            }
            outward.push({ depth: b.depth - 1, cost: total })
          }
        }
        for b in outward {
          brs.push(b)
        }
        match r {
          Some((rc, ri)) => {
            let total_c = match add_cost(base_in, rc) {
              Some(v) => v
              None => return FlowResult::Fail(BoundFail::Overflow)
            }
            let total_i = match add_cost(acc_imp, ri) {
              Some(v) => v
              None => return FlowResult::Fail(BoundFail::Overflow)
            }
            let x = (total_c, total_i)
            ret = match ret {
              Some(y) => Some(max_pair(y, x))
              None => Some(x)
            }
          }
          None => ()
        }
        if un {
          unreach = true
        }
        match opt_max64(t.unreach_cost, e.unreach_cost) {
          Some(x) => {
            let t = match add_cost(base_in, x) {
              Some(v) => v
              None => return FlowResult::Fail(BoundFail::Overflow)
            }
            unreach_cost = Some(max64(unreach_or_zero(unreach_cost), t))
          }
          None => ()
        }
        match fall {
          Some((fc, fi)) => {
            let t = match add_cost(base_in, max64(fc, exit_here)) {
              Some(v) => v
              None => return FlowResult::Fail(BoundFail::Overflow)
            }
            acc = t
            match add_cost(acc_imp, fi) {
              Some(v) => acc_imp = v
              None => return FlowResult::Fail(BoundFail::Overflow)
            }
            let _ = exit_here_set
          }
          None =>
            if exit_here_set {
              let t = match add_cost(base_in, exit_here) {
                Some(v) => v
                None => return FlowResult::Fail(BoundFail::Overflow)
              }
              acc = t
            } else {
              live = false
            }
        }
      }
    }
  }
  FlowResult::Ok({
    fall: if live { Some((acc, acc_imp)) } else { None },
    brs,
    ret,
    unreach,
    unreach_cost,
  })
}

///|
/// 取分支目标深度。
fn br_depth(instr : @wasm.Instr) -> Int {
  match instr.imm {
    @wasm.Imm::Idx(k) => k
    _ => 0
  }
}

///|
/// 指令成本。
fn oracle_instr_cost(ctx : BCtx, instr : @wasm.Instr) -> Int64 {
  if instr.opcode == 0x10 {
    match instr.imm {
      @wasm.Imm::Idx(idx) => {
        if idx < ctx.imported {
          (ctx.cm.import_call_cost).to_int64()
        } else {
          (@cost.CostModel::cost_of(ctx.cm, 0x10)).to_int64()
        }
      }
      _ => (@cost.CostModel::cost_of(ctx.cm, 0x10)).to_int64()
    }
  } else {
    // 含动态指令的常数部分（table.grow / table.fill 的固定 100）。
    (@cost.CostModel::segment_cost(ctx.cm, instr.opcode)).to_int64()
  }
}

///|
/// 指令是否动态成本（成本依赖运行期操作数）。
///
/// `table.grow` / `table.fill` 不在此列：cost-v1 给它们是常数 100，
/// 已由 `segment_cost` 并入静态累计。
fn is_dynamic(code : Int) -> Bool {
  match code {
    0x40 | 0xFC08 | 0xFC0A | 0xFC0B | 0xFC0C | 0xFC0E => true
    _ => false
  }
}

///|
/// 穷举 oracle：枚举所有可达路径的最坏成本。
///
/// 适用子集：不含内部调用、动态指令、循环、br_table 与深层 br。
/// 在这个子集内，结构化控制流可被精确展开成一组“落到末尾”的路径，
/// 因此结果**不是**对分析器的复述，而是独立真值，差分对比才有意义。
/// 不满足子集时返回 `None`，由调用方跳过。
pub fn enumerate_bound(
  m : @wasm.Module,
  cm : @cost.CostModel,
  fi : Int,
) -> Int64? {
  if fi < 0 || fi >= m.codes.length() {
    return None
  }
  let tree = build_tree(m.codes[fi].instrs) catch {
    _ => return None
  } noraise {
    t => t
  }
  let result = walk_paths(tree, [0L], cm, [true]) catch {
    _ => None
  } noraise {
    ps => {
      let mut best : Int64 = 0L
      for p in ps {
        if p > best {
          best = p
        }
      }
      Some(best)
    }
  }
  result
}

///|
/// 展开一组路径。返回“正常落到末尾”的所有路径成本。
///
/// 遇到无法静态展开的指令时抛 `EnumerateUnsupported`。
fn walk_paths(
  items : Array[Tree],
  start : Array[Int64],
  cm : @cost.CostModel,
  ok : Array[Bool],
) -> Array[Int64] raise EnumerateUnsupported {
  let mut cur : Array[Int64] = []
  for p in start {
    cur.push(p)
  }
  let live = true
  for it in items {
    if !live {
      continue
    }
    match it {
      Tree::End(_) => ()
      Tree::Plain(instr) => {
        let code = instr.opcode
        if is_dynamic(code) || (code >= 0x10 && code <= 0x15) {
          raise EnumerateUnsupported
        }
        let c = (@cost.CostModel::segment_cost(cm, code)).to_int64()
        if code == 0x0C || code == 0x0E {
          // br / br_table 与深层转移不在子集内
          raise EnumerateUnsupported
        } else if code == 0x0D || code == 0xD5 || code == 0xD6 {
          // br_if / br_on_null / br_on_non_null：落空路径继续；提前离开的
          // 分支路径是它的前缀，不影响最大值。
          let next : Array[Int64] = []
          for p in cur {
            let np = match add_cost(p, c) {
              Some(v) => v
              None => raise EnumerateUnsupported
            }
            next.push(np)
          }
          cur = next
        } else if code == 0x0F {
          // return：这条路径以“返回到代价 c 处”离开。它同样是函数的一条
          // 真实路径，因此把当前成本 + c 记为终点，与落空路径一并计入最大值。
          let out : Array[Int64] = []
          for p in cur {
            let np = match add_cost(p, c) {
              Some(v) => v
              None => raise EnumerateUnsupported
            }
            out.push(np)
          }
          return out
        } else if code == 0x00 {
          // unreachable 也是一条真实的终止路径（运行期在此 trap），
          // 它到此为止的成本要计入最坏值。
          let out : Array[Int64] = []
          for p in cur {
            let np = match add_cost(p, c) {
              Some(v) => v
              None => raise EnumerateUnsupported
            }
            out.push(np)
          }
          return out
        } else {
          let next : Array[Int64] = []
          for p in cur {
            let np = match add_cost(p, c) {
              Some(v) => v
              None => raise EnumerateUnsupported
            }
            next.push(np)
          }
          cur = next
        }
      }
      Tree::Block(instr_b, body) => {
        if instr_b.opcode == 0x03 {
          raise EnumerateUnsupported
        }
        cur = walk_paths(body, cur, cm, ok)
      }
      Tree::If(_instr_i, then_body, else_body) => {
        let c = (@cost.CostModel::cost_of(cm, 0x04)).to_int64()
        let base : Array[Int64] = []
        for p in cur {
          let np = match add_cost(p, c) {
            Some(v) => v
            None => raise EnumerateUnsupported
          }
          base.push(np)
        }
        let th = walk_paths(then_body, base, cm, ok)
        let el = if else_body.length() > 0 {
          walk_paths(else_body, base, cm, ok)
        } else {
          base
        }
        let merged : Array[Int64] = []
        for p in th {
          merged.push(p)
        }
        for p in el {
          merged.push(p)
        }
        if merged.length() > 4096 {
          raise EnumerateUnsupported
        }
        cur = merged
      }
    }
  }
  cur
}

///|
/// 穷举子集外的结构。
pub(all) suberror EnumerateUnsupported {
  EnumerateUnsupported
}
