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
pub(all) struct FuncBound {
  /// 函数索引
  func_index : Int
  /// 上界
  bound : Bound
}

///|
/// 分析报告。
pub(all) struct BoundReport {
  /// 各函数的上界
  funcs : Array[FuncBound]
  /// 导出函数名 -> 结果
  exports : Array[(String, Bound)]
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
    let b = analyser.bound_func(i)
    funcs.push({ func_index: i, bound: b })
    i = i + 1
  }
  // 导出函数
  let exports : Array[(String, Bound)] = []
  for e in m.exports {
    if e.kind == 0x00 {
      let local_idx = e.index - n_imp_f
      if local_idx >= 0 && local_idx < funcs.length() {
        match export_name {
          Some(want) => {
            if e.name == want {
              exports.push((e.name, funcs[local_idx].bound))
            }
          }
          None => exports.push((e.name, funcs[local_idx].bound))
        }
      }
    }
  }
  { funcs, exports }
}

///|
/// 分析器状态。
priv struct Analyser {
  m : @wasm.Module
  cm : @cost.CostModel
  imported_funcs : Int
  memo : Array[Bound?]
  visiting : Array[Bool]
}

///|
/// 计算某个函数的上界（带记忆化与递归检测）。
fn Analyser::bound_func(self : Analyser, func_index : Int) -> Bound {
  if func_index < 0 || func_index >= self.m.funcs.length() {
    return Bound::Unbounded(UnboundReason::Undecodable)
  }
  match self.memo[func_index] {
    Some(b) => b
    None => {
      if self.visiting[func_index] {
        // 调用图成环
        return Bound::Unbounded(UnboundReason::Recursion)
      }
      self.visiting[func_index] = true
      let body = self.m.codes[func_index]
      let tree = build_tree(body.instrs) catch {
        _ => {
          self.visiting[func_index] = false
          return Bound::Unbounded(UnboundReason::Undecodable)
        }
      }
      let acc = self.path_seq(tree, 0)
      self.visiting[func_index] = false
      let b = match acc {
        PathResult::Ok(fall) => Bound::Bounded(fall)
        PathResult::Unbounded(r) => Bound::Unbounded(r)
      }
      self.memo[func_index] = Some(b)
      b
    }
  }
}

///|
/// 最长路径结果。
priv enum PathResult {
  /// 正常落到序列末尾，携带累计成本
  Ok(Int64)
  /// 无法给出上界
  Unbounded(UnboundReason)
}

///|
/// 计算一段序列从入口到退出的最大成本（DOC-06 §6.5 的 `path`）。
///
/// 简化实现：无循环代码中所有分支都向前，因此对结构化控制流取各分支 maxima。
/// 遇到 loop / call_indirect / 动态指令 / 递归调用即判无上界。
fn Analyser::path_seq(self : Analyser, items : Array[Tree], base : Int) -> PathResult {
  let mut acc : Int64 = Int64::from_int(base)
  for it in items {
    match it {
      Tree::Plain(instr) => {
        if is_dynamic_code(instr.opcode) {
          return PathResult::Unbounded(UnboundReason::DataDependent)
        }
        if instr.opcode == 0x11 || instr.opcode == 0x13 {
          return PathResult::Unbounded(UnboundReason::IndirectCall)
        }
        // call_ref / return_call_ref 通过函数引用调用，目标无法静态确定，同样无上界。
        if instr.opcode == 0x14 || instr.opcode == 0x15 {
          return PathResult::Unbounded(UnboundReason::IndirectCall)
        }
        // br_on_null / br_on_non_null 是条件分支，可能跳过后续计费，不能按直线累计。
        if instr.opcode == 0xD5 || instr.opcode == 0xD6 {
          return PathResult::Unbounded(UnboundReason::IndirectCall)
        }
        let c = self.instr_cost(instr)
        if instr.opcode == 0x10 {
          match instr.imm {
            @wasm.Imm::Idx(t) => {
              let local_idx = t - self.imported_funcs
              if local_idx >= 0 {
                match self.bound_func(local_idx) {
                  Bound::Bounded(b) => acc = acc + c + b
                  Bound::Unbounded(r) => return PathResult::Unbounded(r)
                }
              } else {
                // 导入函数：固定权重
                acc = acc + c
              }
            }
            _ => acc = acc + c
          }
        } else if instr.opcode == 0x0F {
          // return：不落到末尾
          return PathResult::Ok(acc + c)
        } else if instr.opcode == 0x0C || instr.opcode == 0x0E {
          // br / br_table：不落到末尾
          return PathResult::Ok(acc + c)
        } else if instr.opcode == 0x00 {
          // unreachable
          return PathResult::Ok(acc + c)
        } else {
          acc = acc + c
        }
      }
      Tree::Block(instr, body) => {
        if instr.opcode == 0x03 {
          // loop：无上界
          return PathResult::Unbounded(UnboundReason::Loop)
        }
        // block：取“落到末尾”的最大值
        match self.path_seq(body, 0) {
          PathResult::Ok(c) => acc = acc + c
          PathResult::Unbounded(r) => return PathResult::Unbounded(r)
        }
      }
      Tree::If(_instr, then_body, else_body) => {
        let c = @cost.CostModel::cost_of(self.cm, 0x04)
        let t = self.path_seq(then_body, 0)
        let e = self.path_seq(else_body, 0)
        // 无界性在分支合并中优先：任一侧无界则整体无界（D04）。
        // 只要一侧无界，该分支就可能被执行且成本无上界，上界不成立。
        let max_branch = match (t, e) {
          (PathResult::Ok(a), PathResult::Ok(b)) => if a > b { a } else { b }
          (PathResult::Ok(_), PathResult::Unbounded(r)) => return PathResult::Unbounded(r)
          (PathResult::Unbounded(r), PathResult::Ok(_)) => return PathResult::Unbounded(r)
          (PathResult::Unbounded(r1), PathResult::Unbounded(_)) => return PathResult::Unbounded(r1)
        }
        acc = acc + Int64::from_int(c) + max_branch
      }
      Tree::End(_) => ()
    }
  }
  PathResult::Ok(acc)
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
