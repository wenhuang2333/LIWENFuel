///|
/// 静态燃料上界（FR-17，DOC-06 §6.5）。
///
/// 对无可重入循环、无递归、无间接调用的导出函数给出可证明的最坏燃料上界；
/// 对其余给出“无上界”的具体原因。
pub(all) enum Bound {
  /// 有上界：最坏情况成本
  Bounded(Int64)
  /// 无上界，附原因
  Unbounded(UnboundReason)
}

///|
/// 无上界的原因。
pub(all) enum UnboundReason {
  /// 含循环
  Loop
  /// 含间接调用
  IndirectCall
  /// 调用图成环（递归）
  Recursion
  /// 含动态成本指令（数据相关）
  DataDependent
  /// 成本累加溢出 i64：上界本身不可表示（R-06）
  Overflow
  /// 函数体无法解码
  Undecodable
}

///|
/// 原因的可读名称。
pub fn UnboundReason::name(self : UnboundReason) -> String {
  match self {
    UnboundReason::Loop => "Loop"
    UnboundReason::IndirectCall => "IndirectCall"
    UnboundReason::Recursion => "Recursion"
    UnboundReason::DataDependent => "DataDependent"
    UnboundReason::Overflow => "Overflow"
    UnboundReason::Undecodable => "Undecodable"
  }
}

///|
/// 一个函数的上界分析结果。
///
/// 除结论外还带构成明细（路线图 §4.3 层级 A）：可分析时给出成本分解，
/// 不可分析时给出拒绝位置与依赖链，避免用户只看到一个 `Unbounded(Loop)`。
pub(all) struct FuncBound {
  /// 函数索引
  func_index : Int32
  /// 上界
  bound : Bound
  /// 上界值；无上界时为 0
  cost : Int64
  /// 最坏路径上导入函数调用的成本合计（`Bounded` 时有效）
  import_call_cost : Int64
  /// 拒绝点：模块绝对字节偏移（与 `inspect` 的口径一致）；有上界时为 -1
  reason_pos : Int32
  /// 依赖链：导致无上界的函数索引序列（含自身）；有上界时为空
  chain : Array[Int32]
}

///|
/// 分析报告。
pub(all) struct BoundReport {
  /// 各函数的上界
  funcs : Array[FuncBound]
  /// 导出函数名 -> 结果
  exports : Array[(String, Bound)]
  /// 导出函数名 -> 详细结果（与 `exports` 同序，供明细输出）
  export_details : Array[(String, FuncBound)]
}

///|
/// 对模块做静态上界分析。
pub fn bound_module(
  m : @wasm.Module,
  cm : @cost.CostModel,
  export_name : String?,
) -> BoundReport {
  let n_imp_f = m.imported_func_count()
  let analyser = Analyser::{
    m,
    cm,
    imported_funcs: n_imp_f,
    memo: Array::make(m.funcs.length(), None),
    visiting: Array::make(m.funcs.length(), false),
  }
  let funcs : Array[FuncBound] = []
  let mut i = 0
  while i < m.codes.length() {
    let a = analyser.analyse(i)
    funcs.push(to_func_bound(i, a))
    i = i + 1
  }
  // TR-04：start 函数在实例化时执行；其上界计入每个导出函数的总上界（无界则传递）。
  let start_analysis : Analysis? = match m.start {
    Some(start_abs) => {
      let local_start = start_abs - n_imp_f
      if local_start < 0 {
        let ic = cm.import_call_cost.to_int64()
        Some(Analysis::Done(ic, ic))
      } else {
        Some(analyser.analyse(local_start))
      }
    }
    None => None
  }
  // 导出函数
  let exports : Array[(String, Bound)] = []
  let export_details : Array[(String, FuncBound)] = []
  for e in m.exports {
    if e.kind == 0x00 {
      let local_idx = e.index - n_imp_f
      if local_idx >= 0 && local_idx < funcs.length() {
        let want = match export_name {
          Some(w) => e.name == w
          None => true
        }
        if want {
          let fb = match start_analysis {
            Some(sa) => merge_start_bound(funcs[local_idx], sa)
            None => funcs[local_idx]
          }
          exports.push((e.name, fb.bound))
          export_details.push((e.name, fb))
        }
      }
    }
  }
  { funcs, exports, export_details, }
}

///|
/// 把 `start` 函数的上界保守合并到导出函数的上界上。
fn merge_start_bound(fb : FuncBound, start_a : Analysis) -> FuncBound {
  match start_a {
    Analysis::Fail(r, pos, chain) =>
      {
        func_index: fb.func_index,
        bound: Bound::Unbounded(r),
        cost: 0L,
        import_call_cost: 0L,
        reason_pos: pos,
        chain,
      }
    Analysis::Done(sc, simp) =>
      match fb.bound {
        Bound::Unbounded(_) => fb
        Bound::Bounded(ec) =>
          match (add_cost(ec, sc), add_cost(fb.import_call_cost, simp)) {
            (Some(total), Some(imp_total)) =>
              {
                func_index: fb.func_index,
                bound: Bound::Bounded(total),
                cost: total,
                import_call_cost: imp_total,
                reason_pos: -1,
                chain: [],
              }
            _ =>
              {
                func_index: fb.func_index,
                bound: Bound::Unbounded(UnboundReason::Overflow),
                cost: 0L,
                import_call_cost: 0L,
                reason_pos: -1,
                chain: [],
              }
          }
      }
  }
}

///|
/// 把内部结论转成对外结果。
fn to_func_bound(func_index : Int32, a : Analysis) -> FuncBound {
  match a {
    Analysis::Done(cost, imp) =>
      {
        func_index,
        bound: Bound::Bounded(cost),
        cost,
        import_call_cost: imp,
        reason_pos: -1,
        chain: [],
      }
    Analysis::Fail(r, pos, chain) =>
      {
        func_index,
        bound: Bound::Unbounded(r),
        cost: 0L,
        import_call_cost: 0L,
        reason_pos: pos,
        chain,
      }
  }
}

///|
/// 分析器状态。
priv struct Analyser {
  m : @wasm.Module
  cm : @cost.CostModel
  imported_funcs : Int32
  memo : Array[Analysis?]
  visiting : Array[Bool]
}

///|
/// 内部结论：有上界（含导入调用成本合计）或失败（原因、模块绝对字节偏移、依赖链）。
priv enum Analysis {
  Done(Int64, Int64)
  Fail(UnboundReason, Int32, Array[Int32])
}

///|
/// 计算某个函数的上界（带记忆化与递归检测）。
fn Analyser::analyse(self : Analyser, func_index : Int32) -> Analysis {
  if func_index < 0 || func_index >= self.m.funcs.length() {
    return Analysis::Fail(UnboundReason::Undecodable, -1, [])
  }
  match self.memo[func_index] {
    Some(a) => a
    None => {
      if self.visiting[func_index] {
        // 调用图成环：依赖链从当前函数起算。
        return Analysis::Fail(UnboundReason::Recursion, -1, [func_index])
      }
      self.visiting[func_index] = true
      let body = self.m.codes[func_index]
      let tree = build_tree(body.instrs) catch {
        _ => {
          self.visiting[func_index] = false
          return Analysis::Fail(UnboundReason::Undecodable, -1, [])
        }
      }
      let acc = self.path_seq(tree, 0L)
      self.visiting[func_index] = false
      let a = match acc {
        PathResult::Ok(cost, imp) => Analysis::Done(cost, imp)
        PathResult::Unbounded(r, pos, chain) => {
          // 依赖链把当前函数放到最前。
          let c : Array[Int32] = [func_index]
          for x in chain {
            c.push(x)
          }
          Analysis::Fail(r, pos, c)
        }
      }
      self.memo[func_index] = Some(a)
      a
    }
  }
}

///|
/// 最长路径结果：累计成本与导入调用成本分开统计。
priv enum PathResult {
  /// 正常落到序列末尾
  Ok(Int64, Int64)
  /// 无法给出上界：原因、模块绝对字节偏移、依赖链
  Unbounded(UnboundReason, Int32, Array[Int32])
}

///|
/// 非负成本加法（checked）。`None` 表示 i64 溢出：上界不可表示。
///
/// 成本模型只产生非负值；任何负成本都视为内部不变量破坏，同样返回 `None`，
/// 避免把回绕后的负数当成一个“小上界”输出。
fn add_cost(a : Int64, b : Int64) -> Int64? {
  if a < 0L || b < 0L {
    return None
  }
  if a > 9223372036854775807L - b {
    return None
  }
  Some(a + b)
}

///|
/// 三个非负成本的 checked 加法。
fn add3(a : Int64, b : Int64, c : Int64) -> Int64? {
  match add_cost(a, b) {
    Some(x) => add_cost(x, c)
    None => None
  }
}

///|
/// 计算一段序列从入口到退出的最大成本（DOC-06 §6.5 的 `path`）。
///
/// 简化实现：无循环代码中所有分支都向前，因此对结构化控制流取各分支 maxima。
/// 遇到可重入 loop / call_indirect / 动态指令 / 递归调用即判无上界，并记录首个
/// 触发位置与依赖链（路线图 §4.3 层级 A）。
fn Analyser::path_seq(
  self : Analyser,
  items : Array[Tree],
  base : Int64,
) -> PathResult {
  let mut acc : Int64 = base
  let mut imp : Int64 = 0L
  for it in items {
    match it {
      Tree::Plain(instr) => {
        if is_dynamic_code(instr.opcode) {
          return PathResult::Unbounded(
            UnboundReason::DataDependent,
            instr.offset,
            [],
          )
        }
        if instr.opcode == 0x11 || instr.opcode == 0x13 {
          return PathResult::Unbounded(
            UnboundReason::IndirectCall,
            instr.offset,
            [],
          )
        }
        // call_ref / return_call_ref 通过函数引用调用，目标无法静态确定，同样无上界。
        if instr.opcode == 0x14 || instr.opcode == 0x15 {
          return PathResult::Unbounded(
            UnboundReason::IndirectCall,
            instr.offset,
            [],
          )
        }
        // br_on_null / br_on_non_null 与 br_if 同为条件分支：取分支时提前离开，
        // 落空时继续。线性累计只走落空路径，它覆盖了分支路径的全部前缀，因此
        // 仍是上界；指向 loop 标签的回边由 has_loop_back_edge 判为 Loop。
        let c = self.instr_cost(instr)
        if instr.opcode == 0x10 || instr.opcode == 0x12 {
          // `call` 与 `return_call` 都必须把被调函数的成本算进来。
          // 尾调用不返回本函数，等价于 `return`：算完即可结束本路径，
          // 否则会漏掉整个被调函数体，给出偏小的上界。
          match instr.imm {
            @wasm.Imm::Idx(t) => {
              let local_idx = t - self.imported_funcs
              if local_idx >= 0 {
                match self.analyse(local_idx) {
                  Analysis::Done(b, nested_imports) => {
                    match add3(acc, c, b) {
                      Some(v) => acc = v
                      None =>
                        return PathResult::Unbounded(
                          UnboundReason::Overflow,
                          instr.offset,
                          [],
                        )
                    }
                    match add_cost(imp, nested_imports) {
                      Some(v) => imp = v
                      None =>
                        return PathResult::Unbounded(
                          UnboundReason::Overflow,
                          instr.offset,
                          [],
                        )
                    }
                  }
                  Analysis::Fail(r, _, chain) =>
                    return PathResult::Unbounded(r, instr.offset, chain)
                }
              } else {
                // 导入函数：固定权重，单列统计。
                match add_cost(acc, c) {
                  Some(v) => acc = v
                  None =>
                    return PathResult::Unbounded(
                      UnboundReason::Overflow,
                      instr.offset,
                      [],
                    )
                }
                match add_cost(imp, c) {
                  Some(v) => imp = v
                  None =>
                    return PathResult::Unbounded(
                      UnboundReason::Overflow,
                      instr.offset,
                      [],
                    )
                }
              }
            }
            _ =>
              match add_cost(acc, c) {
                Some(v) => acc = v
                None =>
                  return PathResult::Unbounded(
                    UnboundReason::Overflow,
                    instr.offset,
                    [],
                  )
              }
          }
          if instr.opcode == 0x12 {
            return PathResult::Ok(acc, imp)
          }
        } else if instr.opcode == 0x0F {
          // return：不落到末尾
          match add_cost(acc, c) {
            Some(v) => return PathResult::Ok(v, imp)
            None =>
              return PathResult::Unbounded(
                UnboundReason::Overflow,
                instr.offset,
                [],
              )
          }
        } else if instr.opcode == 0x0C || instr.opcode == 0x0E {
          // br / br_table：不落到末尾
          match add_cost(acc, c) {
            Some(v) => return PathResult::Ok(v, imp)
            None =>
              return PathResult::Unbounded(
                UnboundReason::Overflow,
                instr.offset,
                [],
              )
          }
        } else if instr.opcode == 0x00 {
          // unreachable
          match add_cost(acc, c) {
            Some(v) => return PathResult::Ok(v, imp)
            None =>
              return PathResult::Unbounded(
                UnboundReason::Overflow,
                instr.offset,
                [],
              )
          }
        } else {
          match add_cost(acc, c) {
            Some(v) => acc = v
            None =>
              return PathResult::Unbounded(
                UnboundReason::Overflow,
                instr.offset,
                [],
              )
          }
        }
      }
      Tree::Block(instr, body) => {
        if instr.opcode == 0x03 && has_loop_back_edge(body, 0) {
          return PathResult::Unbounded(UnboundReason::Loop, instr.offset, [])
        }
        let head_c = @cost.CostModel::cost_of(self.cm, instr.opcode).to_int64()
        // block：取“落到末尾”的最大值（加上头成本，兼容非零自定义成本模型）。
        match self.path_seq(body, 0L) {
          PathResult::Ok(c, i2) => {
            match add3(acc, head_c, c) {
              Some(v) => acc = v
              None =>
                return PathResult::Unbounded(
                  UnboundReason::Overflow,
                  instr.offset,
                  [],
                )
            }
            match add_cost(imp, i2) {
              Some(v) => imp = v
              None =>
                return PathResult::Unbounded(
                  UnboundReason::Overflow,
                  instr.offset,
                  [],
                )
            }
          }
          PathResult::Unbounded(r, pos, ch) =>
            return PathResult::Unbounded(r, pos, ch)
        }
      }
      Tree::If(instr, then_body, else_body) => {
        let c = @cost.CostModel::cost_of(self.cm, 0x04)
        let t = self.path_seq(then_body, 0L)
        let e = self.path_seq(else_body, 0L)
        // 无界性在分支合并中优先：任一侧无界则整体无界（D04）。
        let max_branch : Int64 = match (t, e) {
          (PathResult::Ok(a, _), PathResult::Ok(b, _)) =>
            if a > b {
              a
            } else {
              b
            }
          (PathResult::Ok(_), PathResult::Unbounded(r, pos, ch)) =>
            return PathResult::Unbounded(r, pos, ch)
          (PathResult::Unbounded(r, pos, ch), PathResult::Ok(_)) =>
            return PathResult::Unbounded(r, pos, ch)
          (PathResult::Unbounded(r1, pos, ch), PathResult::Unbounded(_, _, _)) =>
            return PathResult::Unbounded(r1, pos, ch)
        }
        let max_imp : Int64 = match (t, e) {
          (PathResult::Ok(a, ia), PathResult::Ok(b, ib)) =>
            if a > b || (a == b && ia >= ib) {
              ia
            } else {
              ib
            }
          _ => 0L
        }
        let _ = instr
        match add3(acc, c.to_int64(), max_branch) {
          Some(v) => acc = v
          None =>
            return PathResult::Unbounded(
              UnboundReason::Overflow,
              instr.offset,
              [],
            )
        }
        match add_cost(imp, max_imp) {
          Some(v) => imp = v
          None =>
            return PathResult::Unbounded(
              UnboundReason::Overflow,
              instr.offset,
              [],
            )
        }
      }
      Tree::End(instr) => {
        let end_c = @cost.CostModel::cost_of(self.cm, instr.opcode).to_int64()
        match add_cost(acc, end_c) {
          Some(v) => acc = v
          None =>
            return PathResult::Unbounded(
              UnboundReason::Overflow,
              instr.offset,
              [],
            )
        }
      }
    }
  }
  PathResult::Ok(acc, imp)
}

///|
/// A loop without any branch to its label executes its body at most once.
/// Each nested control construct adds one relative label depth.
fn has_loop_back_edge(items : Array[Tree], depth : Int32) -> Bool {
  for item in items {
    match item {
      Tree::Block(_, body) =>
        if has_loop_back_edge(body, depth + 1) {
          return true
        }
      Tree::If(_, then_body, else_body) =>
        if has_loop_back_edge(then_body, depth + 1) ||
          has_loop_back_edge(else_body, depth + 1) {
          return true
        }
      Tree::Plain(instr) =>
        match instr.opcode {
          0x0C | 0x0D | 0xD5 | 0xD6 =>
            match instr.imm {
              @wasm.Imm::Idx(target) => if target == depth { return true }
              _ => return true
            }
          0x0E =>
            match instr.imm {
              @wasm.Imm::BrTable(targets, default_target) =>
                if default_target == depth || targets.contains(depth) {
                  return true
                }
              _ => return true
            }
          _ => ()
        }
      Tree::End(instr) => {
        let _ = instr
      }
    }
  }
  false
}

///|
/// 指令的静态成本；`call` 指向导入函数时用固定权重。
fn Analyser::instr_cost(self : Analyser, instr : @wasm.Instr) -> Int64 {
  if instr.opcode == 0x10 {
    match instr.imm {
      @wasm.Imm::Idx(idx) =>
        if idx < self.imported_funcs {
          self.cm.import_call_cost.to_int64()
        } else {
          @cost.CostModel::cost_of(self.cm, 0x10).to_int64()
        }
      _ => @cost.CostModel::cost_of(self.cm, 0x10).to_int64()
    }
  } else {
    // 含动态指令的常数部分（table.grow / table.fill 的固定 100）。
    @cost.CostModel::segment_cost(self.cm, instr.opcode).to_int64()
  }
}

///|
/// 指令是否动态成本（成本依赖运行期操作数）。
///
/// `table.grow` / `table.fill` 不在此列：cost-v1 给它们是常数 100，
/// `segment_cost` 已把它并入静态累计，因此它们有可静态确定的上界。
fn is_dynamic_code(code : Int32) -> Bool {
  match code {
    0x40 | 0xFC08 | 0xFC0A | 0xFC0B | 0xFC0C | 0xFC0E => true
    _ => false
  }
}
