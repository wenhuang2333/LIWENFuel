///|
/// 条件上界形态分析（从 CLI 移入，供 `bound`、调用前准入和 Bound Proof 共用）。
///
/// 这里只做符号化成本推导：直线指令按成本表累加，直接调用递归展开，
/// 可证明的倒计时循环按参数表达式计费，动态指令的操作数必须来自稳定参数
/// 或常数。分支按全部执行累计，因此结果是上界而不是精确值。
///

///|
/// 形态的完整成本表达式（常数部分 + 参数相关部分）。
pub fn SymShape::expression(self : SymShape) -> Expr {
  let fixed = Expr::Const(self.static_cost)
  match self.dynamic {
    Some(cost) => Expr::Add(fixed, cost)
    None => fixed
  }
}

///|
pub(all) struct SymShape {
  /// 与参数无关的成本合计
  static_cost : Int64
  /// 参数相关部分；`None` 表示成本与参数无关
  dynamic : Expr?
  loops : Array[SymLoopProof]
}

///|
pub(all) struct SymLoopProof {
  func : Int32
  offset : Int32
  counter : Int32
  iterations : Expr
  zero_check_cost : Int64
  iteration_cost : Int64
}

///|
/// 形态分析失败的原因。每一种都意味着“无法给出条件上界”，必须拒绝，
/// 而不是回落到一个可能偏小的常数。
pub(all) suberror SymShapeError {
  /// 含循环：执行次数无法静态限定
  SymLoop(Int32, Array[Int32])
  /// 含间接调用：目标不在代码内
  SymIndirectCall(Int32)
  /// 含条件分支：br_on_null / br_on_non_null 的后继依赖运行期引用值
  SymConditionalBranch(Int32)
  /// 调用图成环
  SymRecursion(Int32)
  /// 动态指令的操作数既不是参数也不是常数
  SymDynamicOperand(Int32)
  /// 直接调用的实参无法表达成 caller 的参数表达式（R-07）
  SymCallArgument(Int32)
  /// 成本累加溢出 i64（R-06）
  SymOverflow(Int32)
}

///|
/// 失败原因的可读描述（附模块内字节偏移）。
pub fn describe_sym(e : SymShapeError) -> String {
  match e {
    SymShapeError::SymLoop(off, _) =>
      "cannot prove a loop iteration limit at offset " + off.to_string()
    SymShapeError::SymIndirectCall(off) =>
      "indirect call at offset " + off.to_string()
    SymShapeError::SymConditionalBranch(off) =>
      "conditional branch on a reference value at offset " + off.to_string()
    SymShapeError::SymRecursion(fi) =>
      "call graph cycle through function " + fi.to_string()
    SymShapeError::SymDynamicOperand(off) =>
      "dynamic cost at offset " +
      off.to_string() +
      " takes its size from a value that is not a parameter or constant"
    SymShapeError::SymCallArgument(off) =>
      "call at offset " +
      off.to_string() +
      " passes an argument that cannot be expressed in the caller's parameters"
    SymShapeError::SymOverflow(off) =>
      "cost accumulation overflows i64 at offset " + off.to_string()
  }
}

///|
/// 这对操作码是否是需要操作数才能计费的动态指令。
///
/// `table.grow` / `table.fill` 不在其中：它们的成本是常数 100，与操作数无关。
fn sym_dynamic_operand_code(code : Int32) -> Bool {
  match code {
    0x40 | 0xFC08 | 0xFC0A | 0xFC0B | 0xFC0C | 0xFC0E => true
    _ => false
  }
}

///|
/// 合并两个可选表达式。
fn combine_expr(a : Expr?, b : Expr?) -> Expr? {
  match (a, b) {
    (None, x) => x
    (x, None) => x
    (Some(x), Some(y)) => Some(Expr::Add(x, y))
  }
}

///|
/// 动态指令的成本拆成“固定部分 + 操作数决定的表达式”。
///
/// 操作数取紧邻的、可识别的栈生产指令。上一条是 `local.get K`
/// 且 K 是函数体内从未写入的参数时，
/// 成本才能表达成参数表达式；上一条是 `i32.const C` 时，成本是一个已知常数。
/// 其余情况（`i32.mul` 的结果、`block/if` 的 `end` 等）无从得知取值，拒绝。
fn dynamic_term(
  instrs : Array[@wasm.Instr],
  i : Int32,
  stable_params : Array[Bool],
) -> (Int64, Expr?)? {
  let code = instrs[i].opcode
  if code == 0xFC0F || code == 0xFC11 {
    // 固定权重：与操作数无关
    return Some((@cost.TABLE_FIXED_COST.to_int64(), None))
  }
  if i == 0 {
    return None
  }
  let prev = instrs[i - 1]
  if prev.opcode == 0x41 {
    // i32.const C：成本是一个可直接代入的常数
    match prev.imm {
      @wasm.Imm::I32(c) =>
        if c < 0 {
          None
        } else {
          Some((@cost.dynamic_cost(code, c.to_int64()), None))
        }
      _ => None
    }
  } else if prev.opcode == 0x20 {
    // local.get K：只有函数参数才有调用方可校验的约束
    match prev.imm {
      @wasm.Imm::Idx(k) =>
        if k < 0 || k >= stable_params.length() || !stable_params[k] {
          None
        } else {
          let base = match code {
            0x40 => @cost.GROW_BASE.to_int64()
            _ => @cost.DYN_BASE.to_int64()
          }
          let unit = match code {
            0x40 =>
              // 200 + 8192 * delta
              Expr::MulConst(Expr::Param(k), @cost.GROW_PER_PAGE.to_int64())
            0xFC0A | 0xFC0B =>
              // 10 + ceil(n / 8)
              Expr::CeilDiv(Expr::Param(k), 8L)
            _ =>
              // 10 + n
              Expr::Param(k)
          }
          Some((base, Some(unit)))
        }
      _ => None
    }
  } else {
    None
  }
}

///|
/// 读一个函数类型条目的参数类型字节；无法解析时返回空数组。
///
/// 条件上界需要的不只是“第几个参数”，还需要这个参数在 Wasm 里的类型：
/// 只有 i32 参数才能作为 `memory.fill` 等指令的规模操作数，按无符号解释。
pub fn func_param_types(m : @wasm.Module, fi : Int32) -> Array[Byte] {
  let out : Array[Byte] = []
  if fi < 0 || fi >= m.funcs.length() {
    return out
  }
  let ti = m.funcs[fi]
  if ti < 0 || ti >= m.types.length() {
    return out
  }
  let t = m.types[ti]
  if t.length() < 2 || t[0].to_int() != 0x60 {
    return out
  }
  let mut i = 1
  let mut n = 0
  let mut shift = 0
  while i < t.length() {
    let b = t[i].to_int()
    n = n | ((b & 0x7F) << shift)
    i = i + 1
    if (b & 0x80) == 0 {
      break
    }
    shift = shift + 7
  }
  let mut k = 0
  while k < n && i < t.length() {
    out.push(t[i])
    i = i + 1
    k = k + 1
  }
  out
}

///|
/// 读一个函数类型条目的参数个数；无法解析时返回 0。
fn func_param_count(m : @wasm.Module, fi : Int32) -> Int32 {
  if fi < 0 || fi >= m.funcs.length() {
    return 0
  }
  let ti = m.funcs[fi]
  if ti < 0 || ti >= m.types.length() {
    return 0
  }
  let t = m.types[ti]
  if t.length() < 2 || t[0].to_int() != 0x60 {
    return 0
  }
  let mut i = 1
  let mut n = 0
  let mut shift = 0
  while i < t.length() {
    let b = t[i].to_int()
    n = n | ((b & 0x7F) << shift)
    i = i + 1
    if (b & 0x80) == 0 {
      break
    }
    shift = shift + 7
  }
  n
}

///|
/// Only an unchanged local is bound by an invocation's parameter constraint.
/// 递归分析一个函数的符号化成本形态。
///
/// 与旧实现的区别：旧实现只扫导出函数一层，把内部调用一律按 20 计、把循环
/// 当直线代码，得到的“条件上界”可能远小于实际成本。这里：
/// - 内部调用递归展开（带记忆化与成环检测）；
/// - 只接受可证明的循环，间接调用直接拒绝；
/// - 动态指令的操作数必须能追溯到函数参数或常数，否则拒绝。
///
/// 分支按“全部执行”累计（flat 指令序列求和），对直线代码精确、对分支是
/// 上界——方向正确。
pub fn analyse_sym_shape(
  m : @wasm.Module,
  cm : @cost.CostModel,
  fi : Int32,
  memo : Array[SymShape?],
  visiting : Array[Bool],
) -> SymShape raise SymShapeError {
  if fi < 0 || fi >= m.codes.length() {
    raise SymShapeError::SymIndirectCall(-1)
  }
  match memo[fi] {
    Some(s) => s
    None => {
      if visiting[fi] {
        raise SymShapeError::SymRecursion(fi)
      }
      visiting[fi] = true
      let instrs = m.codes[fi].instrs
      let types = func_param_types(m, fi)
      let writes = parameter_writes(instrs, types.length())
      let stable = writes.map(n => n == 0)
      let imported = m.imported_func_count()
      let mut st : Int64 = 0L
      let mut dynpart : Expr? = None
      let loops : Array[SymLoopProof] = []
      let mut i = 0
      while i < instrs.length() {
        let instr = instrs[i]
        let code = instr.opcode
        if code == 0x03 {
          let proof = match prove_countdown(instrs, i, types, writes, cm) {
            Some(p) => p
            None => raise SymShapeError::SymLoop(instr.offset, [fi])
          }
          let iterations = Expr::Param(proof.counter_param)
          st = sym_add(st, proof.zero_check_cost, instr.offset)
          dynpart = combine_expr(
            dynpart,
            Some(Expr::MulConst(iterations, proof.iteration_cost)),
          )
          loops.push({
            func: fi,
            offset: instr.offset,
            counter: proof.counter_param,
            iterations,
            zero_check_cost: proof.zero_check_cost,
            iteration_cost: proof.iteration_cost,
          })
          i = proof.end_index + 1
          continue
        }
        if code == 0x11 || code == 0x13 || code == 0x14 || code == 0x15 {
          raise SymShapeError::SymIndirectCall(instr.offset)
        }
        // br_on_null / br_on_non_null 的分支条件依赖运行期引用值；条件上界
        // 形态无法把两个后继合并成单一表达式，按条件分支拒绝并给出准确原因。
        if code == 0xD5 || code == 0xD6 {
          raise SymShapeError::SymConditionalBranch(instr.offset)
        }
        if code == 0x10 || code == 0x12 {
          match instr.imm {
            @wasm.Imm::Idx(t) => {
              let lf = t - imported
              if lf >= 0 && lf < m.codes.length() {
                // R-07：callee 的动态表达式写在自己的参数上，必须按调用点
                // 的实参表达式代换后才能合并进 caller。实参无法表达成
                // caller 参数/常数时 fail-closed，不能沿用 callee 的参数名。
                st = sym_add(st, cm.cost_of(code).to_int64(), instr.offset)
                let callee = analyse_sym_shape(m, cm, lf, memo, visiting) catch {
                  SymShapeError::SymLoop(off, chain) =>
                    raise SymShapeError::SymLoop(off, [fi] + chain)
                  e => raise e
                }
                st = sym_add(st, callee.static_cost, instr.offset)
                match callee.dynamic {
                  None => ()
                  Some(d) => {
                    let pcount = func_param_count(m, lf)
                    let arg_exprs = match
                      call_arg_exprs(instrs, i, pcount, stable) {
                      Some(a) => a
                      None => raise SymShapeError::SymCallArgument(instr.offset)
                    }
                    match d.substitute(arg_exprs) {
                      Some(x) => dynpart = combine_expr(dynpart, Some(x))
                      None => raise SymShapeError::SymCallArgument(instr.offset)
                    }
                    for proof in callee.loops {
                      match proof.iterations.substitute(arg_exprs) {
                        Some(iterations) => loops.push({ ..proof, iterations, })
                        None =>
                          raise SymShapeError::SymCallArgument(instr.offset)
                      }
                    }
                  }
                }
              } else {
                // 导入函数：`call` 用固定权重；`return_call` 用自身成本（spec §4.5）
                st = sym_add(
                  st,
                  (if code == 0x10 {
                    cm.import_call_cost
                  } else {
                    cm.cost_of(code)
                  }).to_int64(),
                  instr.offset,
                )
              }
            }
            _ => st = sym_add(st, cm.cost_of(code).to_int64(), instr.offset)
          }
        } else if sym_dynamic_operand_code(code) {
          match dynamic_term(instrs, i, stable) {
            Some((c, e)) => {
              st = sym_add(st, c, instr.offset)
              dynpart = combine_expr(dynpart, e)
            }
            None => raise SymShapeError::SymDynamicOperand(instr.offset)
          }
        } else {
          st = sym_add(st, cm.segment_cost(code).to_int64(), instr.offset)
        }
        i = i + 1
      }
      visiting[fi] = false
      let s = { static_cost: st, dynamic: dynpart, loops, }
      memo[fi] = Some(s)
      s
    }
  }
}

///|
/// checked 成本累加（R-06）：溢出即“无法给出条件上界”。
fn sym_add(st : Int64, c : Int64, off : Int32) -> Int64 raise SymShapeError {
  if st < 0L || c < 0L || st > 9223372036854775807L - c {
    raise SymShapeError::SymOverflow(off)
  }
  st + c
}

///|
/// 收集直接调用的实参表达式（R-07）。
///
/// 仅在紧邻调用点的 `pcount` 条指令均为单值栈生产者时进行代换：
/// - `local.get K`，K 是 caller 中未被写入的参数；
/// - `i32.const C`（非负常数）。
///
/// 其余（局部变量、算术结果、`block` 的 `end` 等）返回 `None`，由调用方
/// fail-closed。这不是保守到“总是拒绝”：常见的 `g(b)`、`g(0)`、`g(b, a)`
/// 都能给出正确公式。
fn call_arg_exprs(
  instrs : Array[@wasm.Instr],
  call_pos : Int32,
  pcount : Int32,
  caller_stable : Array[Bool],
) -> Array[Expr?]? {
  if pcount < 0 || call_pos < pcount {
    return None
  }
  let out : Array[Expr?] = Array::make(pcount, None)
  let mut k = 0
  while k < pcount {
    let x = instrs[call_pos - pcount + k]
    if x.opcode == 0x20 {
      match x.imm {
        @wasm.Imm::Idx(idx) =>
          if idx < 0 || idx >= caller_stable.length() || !caller_stable[idx] {
            return None
          } else {
            out[k] = Some(Expr::Param(idx))
          }
        _ => return None
      }
    } else if x.opcode == 0x41 {
      match x.imm {
        @wasm.Imm::I32(c) =>
          if c < 0 {
            return None
          } else {
            out[k] = Some(Expr::Const(c.to_int64()))
          }
        _ => return None
      }
    } else {
      return None
    }
    k = k + 1
  }
  Some(out)
}

///|
/// 表达式用到的参数下标（去重，升序）。
pub fn expr_params(e : Expr) -> Array[Int32] {
  let out : Array[Int32] = []
  collect_expr_params(e, out)
  out
}

///|
/// 递归收集参数下标。
fn collect_expr_params(e : Expr, out : Array[Int32]) -> Unit {
  match e {
    Expr::Const(_) => ()
    Expr::Param(i) => if !out.contains(i) { out.push(i) }
    Expr::Add(a, b) | Expr::Sub(a, b) => {
      collect_expr_params(a, out)
      collect_expr_params(b, out)
    }
    Expr::MulConst(a, _) | Expr::CeilDiv(a, _) => collect_expr_params(a, out)
  }
}

///|
