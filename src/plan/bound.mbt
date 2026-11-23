///|
/// 静态燃料上界（FR-17，DOC-06 §6.5）。
///
/// 对无循环、无递归、无间接调用的导出函数给出可证明的最坏燃料上界；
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
  func_index : Int
  /// 上界
  bound : Bound
  /// 上界值；无上界时为 0
  cost : Int64
  /// 最坏路径上导入函数调用的成本合计（`Bounded` 时有效）
  import_call_cost : Int64
  /// 拒绝点：模块绝对字节偏移（与 `inspect` 的口径一致）；有上界时为 -1
  reason_pos : Int
  /// 依赖链：导致无上界的函数索引序列（含自身）；有上界时为空
  chain : Array[Int]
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
          exports.push((e.name, funcs[local_idx].bound))
          export_details.push((e.name, funcs[local_idx]))
        }
      }
    }
  }
  { funcs, exports, export_details }
}

///|
/// 把内部结论转成对外结果。
fn to_func_bound(func_index : Int, a : Analysis) -> FuncBound {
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
  imported_funcs : Int
  memo : Array[Analysis?]
  visiting : Array[Bool]
}

///|
/// 内部结论：有上界（含导入调用成本合计）或失败（原因、模块绝对字节偏移、依赖链）。
priv enum Analysis {
  Done(Int64, Int64)
  Fail(UnboundReason, Int, Array[Int])
}

///|
/// 计算某个函数的上界（带记忆化与递归检测）。
fn Analyser::analyse(self : Analyser, func_index : Int) -> Analysis {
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
          let c : Array[Int] = [func_index]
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
  Unbounded(UnboundReason, Int, Array[Int])
}

///|
/// 计算一段序列从入口到退出的最大成本（DOC-06 §6.5 的 `path`）。
///
/// 简化实现：无循环代码中所有分支都向前，因此对结构化控制流取各分支 maxima。
/// 遇到 loop / call_indirect / 动态指令 / 递归调用即判无上界，并记录首个
/// 触发位置与依赖链（路线图 §4.3 层级 A）。
fn Analyser::path_seq(self : Analyser, items : Array[Tree], base : Int64) -> PathResult {
  let mut acc : Int64 = base
  let mut imp : Int64 = 0L
  for it in items {
    match it {
      Tree::Plain(instr) => {
        if is_dynamic_code(instr.opcode) {
          return PathResult::Unbounded(UnboundReason::DataDependent, instr.offset, [])
        }
        if instr.opcode == 0x11 || instr.opcode == 0x13 {
          return PathResult::Unbounded(UnboundReason::IndirectCall, instr.offset, [])
        }
        // call_ref / return_call_ref 通过函数引用调用，目标无法静态确定，同样无上界。
        if instr.opcode == 0x14 || instr.opcode == 0x15 {
          return PathResult::Unbounded(UnboundReason::IndirectCall, instr.offset, [])
        }
        // br_on_null / br_on_non_null 是条件分支，可能跳过后续计费，不能按直线累计。
        if instr.opcode == 0xD5 || instr.opcode == 0xD6 {
          return PathResult::Unbounded(UnboundReason::IndirectCall, instr.offset, [])
        }
        let c = self.instr_cost(instr)
        if instr.opcode == 0x10 {
          match instr.imm {
            @wasm.Imm::Idx(t) => {
              let local_idx = t - self.imported_funcs
              if local_idx >= 0 {
                match self.analyse(local_idx) {
                  Analysis::Done(b, _) => acc = acc + c + b
                  Analysis::Fail(r, _, chain) =>
                    return PathResult::Unbounded(r, instr.offset, chain)
                }
              } else {
                // 导入函数：固定权重，单列统计。
                acc = acc + c
                imp = imp + c
              }
            }
            _ => acc = acc + c
          }
        } else if instr.opcode == 0x0F {
          // return：不落到末尾
          return PathResult::Ok(acc + c, imp)
        } else if instr.opcode == 0x0C || instr.opcode == 0x0E {
          // br / br_table：不落到末尾
          return PathResult::Ok(acc + c, imp)
        } else if instr.opcode == 0x00 {
          // unreachable
          return PathResult::Ok(acc + c, imp)
        } else {
          acc = acc + c
        }
      }
      Tree::Block(instr, body) => {
        if instr.opcode == 0x03 {
          // loop：无上界
          return PathResult::Unbounded(UnboundReason::Loop, instr.offset, [])
        }
        // block：取“落到末尾”的最大值
        match self.path_seq(body, 0L) {
          PathResult::Ok(c, i2) => {
            acc = acc + c
            imp = imp + i2
          }
          PathResult::Unbounded(r, pos, ch) => return PathResult::Unbounded(r, pos, ch)
        }
      }
      Tree::If(instr, then_body, else_body) => {
        let c = @cost.CostModel::cost_of(self.cm, 0x04)
        let t = self.path_seq(then_body, 0L)
        let e = self.path_seq(else_body, 0L)
        // 无界性在分支合并中优先：任一侧无界则整体无界（D04）。
        let max_branch : Int64 = match (t, e) {
          (PathResult::Ok(a, _), PathResult::Ok(b, _)) => if a > b { a } else { b }
          (PathResult::Ok(_), PathResult::Unbounded(r, pos, ch)) =>
            return PathResult::Unbounded(r, pos, ch)
          (PathResult::Unbounded(r, pos, ch), PathResult::Ok(_)) =>
            return PathResult::Unbounded(r, pos, ch)
          (PathResult::Unbounded(r1, pos, ch), PathResult::Unbounded(_, _, _)) =>
            return PathResult::Unbounded(r1, pos, ch)
        }
        let max_imp : Int64 = match (t, e) {
          (PathResult::Ok(a, ia), PathResult::Ok(b, ib)) => if a > b { ia } else { ib }
          _ => 0L
        }
        let _ = instr
        acc = acc + Int64::from_int(c) + max_branch
        imp = imp + max_imp
      }
      Tree::End(_) => ()
    }
  }
  PathResult::Ok(acc, imp)
}

///|
/// 指令的静态成本；`call` 指向导入函数时用固定权重。
fn Analyser::instr_cost(self : Analyser, instr : @wasm.Instr) -> Int64 {
  if instr.opcode == 0x10 {
    match instr.imm {
      @wasm.Imm::Idx(idx) => {
        if idx < self.imported_funcs {
          Int64::from_int(self.cm.import_call_cost)
        } else {
          Int64::from_int(@cost.CostModel::cost_of(self.cm, 0x10))
        }
      }
      _ => Int64::from_int(@cost.CostModel::cost_of(self.cm, 0x10))
    }
  } else {
    Int64::from_int(@cost.CostModel::cost_of(self.cm, instr.opcode))
  }
}

///|
/// 指令是否动态成本。
fn is_dynamic_code(code : Int) -> Bool {
  match code {
    0x40 | 0xFC08 | 0xFC0A | 0xFC0B | 0xFC0C | 0xFC0E | 0xFC0F | 0xFC11 => true
    _ => false
  }
}
