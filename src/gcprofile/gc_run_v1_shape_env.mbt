///|
/// 一个函数体的局部变量类型：0 表示非整数，0x7f 表示 i32，0x7e 表示 i64。
/// 参数在前，声明局部在后。
fn gc_run_local_kinds(
  graph : @wasm.GcTypeGraph,
  m : @wasm.Module,
  body_index : Int32,
) -> Array[Int32] {
  let kinds : Array[Int32] = []
  let mut params : Array[String] = []
  if body_index >= 0 && body_index < m.funcs.length() {
    let type_index = m.funcs[body_index]
    for def in graph.types {
      if def.index == type_index {
        params = def.params
      }
    }
  }
  for param in params {
    let kind = if param == "i32" {
      0x7f
    } else if param == "i64" {
      0x7e
    } else {
      0
    }
    kinds.push(kind)
  }
  for decl in m.codes[body_index].locals {
    let kind = match decl.valtype_byte() {
      Some(b) if b == b'\x7f' => 0x7f
      Some(b) if b == b'\x7e' => 0x7e
      _ => 0
    }
    let mut i = 0
    while i < decl.count {
      kinds.push(kind)
      i = i + 1
    }
  }
  kinds
}

///|
/// C79：函数体的参数个数。类型索引无法在已解析的图中找到时返回 -1，
/// 调用方据此关闭零初始化，避免把实参局部当成声明的零初值局部。
fn gc_run_param_count(
  graph : @wasm.GcTypeGraph,
  m : @wasm.Module,
  body_index : Int32,
) -> Int32 {
  if body_index >= 0 && body_index < m.funcs.length() {
    let type_index = m.funcs[body_index]
    for def in graph.types {
      if def.index == type_index {
        return def.params.length()
      }
    }
  }
  -1
}

///|
/// 函数体的参数局部类型：0 表示非整数，0x7f 表示 i32，0x7e 表示 i64。
fn gc_run_param_kinds(
  graph : @wasm.GcTypeGraph,
  m : @wasm.Module,
  body_index : Int32,
) -> Array[Int32] {
  let kinds : Array[Int32] = []
  if body_index >= 0 && body_index < m.funcs.length() {
    let type_index = m.funcs[body_index]
    for def in graph.types {
      if def.index == type_index {
        for param in def.params {
          let kind = if param == "i32" {
            0x7f
          } else if param == "i64" {
            0x7e
          } else {
            0
          }
          kinds.push(kind)
        }
      }
    }
  }
  kinds
}

///|
/// C98：条件窗口内的带参数直接调用上下文。按绝对函数索引保存可求值的
/// 被调函数：必须是定义函数、参数全部为 i32/i64、恰返回一个 i64，且
/// 函数体以 `end` 结束、可按单表达式扫描覆盖。导入函数、多结果、非 i64
/// 结果、非整数参数与无函数体的条目一律不可用，调用保持未知。
priv struct GcRunCallContext {
  usable : Array[Bool]
  param_kinds : Array[Array[Int32]]
  body_instrs : Array[Array[@wasm.Instr]]
  body_locals : Array[Array[Int32]]
}

///|
/// C98：空上下文：所有直接调用都按 C92 的零参数规则求值。
fn gc_run_empty_call_context() -> GcRunCallContext {
  { usable: [], param_kinds: [], body_instrs: [], body_locals: [], }
}

///|
/// C98：被调函数是否恰返回一个 i64。
fn gc_run_single_i64_result(
  graph : @wasm.GcTypeGraph,
  m : @wasm.Module,
  body_index : Int32,
) -> Bool {
  if body_index >= 0 && body_index < m.funcs.length() {
    let type_index = m.funcs[body_index]
    for def in graph.types {
      if def.index == type_index {
        return def.results.length() == 1 && def.results[0] == "i64"
      }
    }
  }
  false
}

///|
/// C98：构建条件窗口的带参数调用上下文。参数须全部为 i32/i64；结果须
/// 恰为一个 i64；函数体以 `end` 结束。条目只记录可求值的被调函数，其余
/// 位置保持不可用。
fn gc_run_call_context(
  graph : @wasm.GcTypeGraph,
  m : @wasm.Module,
) -> GcRunCallContext {
  let imported = m.imported_func_count()
  let total = imported + m.codes.length()
  let usable : Array[Bool] = []
  let param_kinds : Array[Array[Int32]] = []
  let body_instrs : Array[Array[@wasm.Instr]] = []
  let body_locals : Array[Array[Int32]] = []
  let mut i = 0
  while i < total {
    usable.push(false)
    param_kinds.push([])
    body_instrs.push([])
    body_locals.push([])
    i = i + 1
  }
  let mut k = 0
  while k < m.codes.length() {
    let kinds = gc_run_param_kinds(graph, m, k)
    let mut numeric = kinds.length() > 0
    for kind in kinds {
      if kind == 0 {
        numeric = false
      }
    }
    if numeric && gc_run_single_i64_result(graph, m, k) {
      let instrs = m.codes[k].instrs
      if instrs.length() >= 2 && instrs[instrs.length() - 1].opcode == 0x0B {
        usable[imported + k] = true
        param_kinds[imported + k] = kinds
        body_instrs[imported + k] = instrs
        body_locals[imported + k] = gc_run_local_kinds(graph, m, k)
      }
    }
    k = k + 1
  }
  { usable, param_kinds, body_instrs, body_locals, }
}

///|
/// C98：可求值被调函数的参数个数；不可用时返回 -1。
fn gc_run_call_context_param_count(
  calls : GcRunCallContext,
  target : Int32,
) -> Int32 {
  if target >= 0 && target < calls.usable.length() && calls.usable[target] {
    calls.param_kinds[target].length()
  } else {
    -1
  }
}

///|
/// C98：在调用点按已知实参元组求值一个带参数被调函数。函数体按
/// `gc_run_i64_expression_value` 求值，参数局部按实参种子，其余局部保持
/// 未知初值；表达式内的直接调用仍只用零参数规则（`i64_results`），因此
/// 带参数的嵌套调用保持未知。结果须非负，否则返回 -1。
fn gc_run_call_context_value(
  calls : GcRunCallContext,
  target : Int32,
  args_i32 : Array[Int64],
  args_i64 : Array[Int64],
  global_values : Array[Int64],
  i64_global_values : Array[Int64],
  i64_results : Array[Int64],
) -> Int64 {
  if target < 0 || target >= calls.usable.length() || !calls.usable[target] {
    return -1L
  }
  let instrs = calls.body_instrs[target]
  if instrs.length() < 2 || instrs[instrs.length() - 1].opcode != 0x0B {
    return -1L
  }
  let last = instrs.length() - 2
  if gc_run_i64_expression_start(instrs, last, i64_results) != 0 {
    return -1L
  }
  let kinds = calls.body_locals[target]
  let i32_values : Array[Int64] = []
  let i64_values : Array[Int64] = []
  let mut i = 0
  while i < kinds.length() {
    i32_values.push(-1L)
    i64_values.push(-1L)
    i = i + 1
  }
  let params = calls.param_kinds[target]
  let mut p = 0
  while p < params.length() {
    if params[p] == 0x7f {
      if p < args_i32.length() {
        i32_values[p] = args_i32[p]
      }
    } else if params[p] == 0x7e {
      if p < args_i64.length() {
        i64_values[p] = args_i64[p]
      }
    }
    p = p + 1
  }
  gc_run_i64_expression_value(
    instrs, last, kinds, global_values, i64_global_values, i32_values, i64_values,
    -1, i64_results,
  )
}

///|
/// 求一个零参数、返回单个 i64 的函数体的已知结果。函数体须是一条覆盖
/// 全体的纯 i64 表达式：常量、已知不可变 i32/i64 全局、窗口内
/// `local.set`/`local.tee` 写入的已知局部、i32/i64 二元运算与比较、
/// i32 到 i64 扩展与 i64 有符号扩展，按 `gc_run_i64_expression_value`
/// 求值，结果须非负。`i64_results` 提供表达式内直接调用叶子的已知值；
/// 未知叶子使扫描或求值失败并返回 -1。带参数、多个结果、非 i64 结果、
/// 表达式之外的指令与未知局部叶子都返回 -1。
fn gc_run_direct_i64_body_value(
  graph : @wasm.GcTypeGraph,
  m : @wasm.Module,
  b : Int32,
  global_values : Array[Int64],
  i64_global_values : Array[Int64],
  i64_results : Array[Int64],
) -> Int64 {
  if b < 0 || b >= m.codes.length() || b >= m.funcs.length() {
    return -1L
  }
  let type_index = m.funcs[b]
  let mut is_i64 = false
  for def in graph.types {
    if def.index == type_index {
      is_i64 = def.params.length() == 0 &&
        def.results.length() == 1 &&
        def.results[0] == "i64"
    }
  }
  if !is_i64 {
    return -1L
  }
  let instrs = m.codes[b].instrs
  if instrs.length() < 2 || instrs[instrs.length() - 1].opcode != 0x0B {
    return -1L
  }
  let last = instrs.length() - 2
  if gc_run_i64_expression_start(instrs, last, i64_results) != 0 {
    return -1L
  }
  let local_kinds = gc_run_local_kinds(graph, m, b)
  let i32_local_values : Array[Int64] = []
  let i64_local_values : Array[Int64] = []
  let mut k = 0
  while k < local_kinds.length() {
    i32_local_values.push(-1L)
    i64_local_values.push(-1L)
    k = k + 1
  }
  let computed = gc_run_i64_expression_value(
    instrs, last, local_kinds, global_values, i64_global_values, i32_local_values,
    i64_local_values, -1, i64_results,
  )
  if computed >= 0L {
    computed
  } else {
    -1L
  }
}

///|
/// C92：只依赖常量来源的零参数 i64 函数体结果摘要。数组按绝对函数索引
/// 排列，-1 表示未知。与 `gc_run_direct_i64_results` 的区别是这里的全局
/// 已知值只取**不可变**字面初始化的定义全局：不读取任何可变全局，因此
/// 不依赖 `gc_run_blocked_globals` 的写入不动点，整个分析过程中是常量。
/// 函数体读取可变全局时返回 -1，不论该全局此刻是否被证明为常量——条件
/// 窗口与写入窗口的已知值反过来决定哪些写入可达，若让依赖可变全局的
/// 调用结果进入这两个窗口，求值会成环。被调函数本身也须是常量来源。
fn gc_run_constant_i64_results(
  graph : @wasm.GcTypeGraph,
  m : @wasm.Module,
  imported : Int32,
  body_count : Int32,
) -> Array[Int64] {
  let immutable_i32 : Array[Int64] = []
  let immutable_i64 : Array[Int64] = []
  let total_globals = m.imported_global_count() + m.globals.length()
  let mut g = 0
  while g < total_globals {
    immutable_i32.push(-1L)
    immutable_i64.push(-1L)
    g = g + 1
  }
  let imported_globals = m.imported_global_count()
  let mut d = 0
  while d < m.globals.length() {
    let entry = m.globals[d]
    if entry.length() >= 2 && entry[1].to_int() == 0x00 {
      immutable_i32[imported_globals + d] = gc_run_global_entry_value(
        entry, false,
      )
      immutable_i64[imported_globals + d] = gc_run_i64_global_entry_value(
        entry, false,
      )
    }
    d = d + 1
  }
  gc_run_direct_i64_results(
    graph, m, imported, body_count, immutable_i32, immutable_i64,
  )
}

///|
/// 零参数、返回单个 i64 的函数体结果摘要。数组按绝对函数索引（导入函数
/// 各占一个 -1 占位）排列，-1 表示未知。C44 只接受恰为 `i64.const C`
/// 的常量函数体；C48 起函数体可以是一个覆盖全体的纯 i64 表达式；C49 起
/// 表达式内的直接调用可以引用其他函数体的已知结果，按最小不动点解析：
/// 初始全部未知，每轮只对仍未知的函数体求值，一次成功求值把一个函数体
/// 从 -1 翻成已知值，已知值不再改变；最多 body_count 轮翻转，随后一轮
/// 无变化即停止。自递归或互相调用的函数体永远拿不到已知的被调结果，
/// 保持未知，因此函数间结果依赖有终止证明。
fn gc_run_direct_i64_results(
  graph : @wasm.GcTypeGraph,
  m : @wasm.Module,
  imported : Int32,
  body_count : Int32,
  global_values : Array[Int64],
  i64_global_values : Array[Int64],
) -> Array[Int64] {
  let results : Array[Int64] = []
  let mut i = 0
  while i < imported {
    results.push(-1L)
    i = i + 1
  }
  let mut b = 0
  while b < body_count {
    results.push(-1L)
    b = b + 1
  }
  let mut changed = true
  let mut passes = 0
  while changed && passes <= body_count {
    changed = false
    let mut k = 0
    while k < body_count {
      if results[imported + k] < 0L {
        let value = gc_run_direct_i64_body_value(
          graph, m, k, global_values, i64_global_values, results,
        )
        if value >= 0L {
          results[imported + k] = value
          changed = true
        }
      }
      k = k + 1
    }
    passes = passes + 1
  }
  results
}

///|
/// 按绝对函数索引读取 C44 的 i64 常量返回摘要；越界或非零参数常量返回
/// 都返回 -1。
fn gc_run_direct_i64_result_at(
  i64_results : Array[Int64],
  target : Int32,
) -> Int64 {
  if target >= 0 && target < i64_results.length() {
    i64_results[target]
  } else {
    -1L
  }
}

///|
/// 配对每个结构化控制指令到其 `end` 下标。解码器已保证 `block`/`loop`/
/// `if` 的配对，这里只重建区间，不重复校验。C45 用它判定调用点被哪些
/// 循环包围。
fn gc_run_open_ends(instrs : Array[@wasm.Instr]) -> Array[Int32] {
  let open_ends : Array[Int32] = []
  let mut i = 0
  while i < instrs.length() {
    open_ends.push(-1)
    i = i + 1
  }
  let starts : Array[Int32] = []
  let mut k = 0
  while k < instrs.length() {
    let op = instrs[k].opcode
    if op == 0x02 || op == 0x03 || op == 0x04 {
      starts.push(k)
    } else if op == 0x0B && starts.length() > 0 {
      let start = starts[starts.length() - 1]
      let _ = starts.pop()
      open_ends[start] = k
    }
    k = k + 1
  }
  open_ends
}

///|
/// 纯字面表达式窗口的类型化求值：从 `k - 1` 向前按栈效果收集恰好一个
/// 自闭合的纯表达式，窗口内只允许字面常量与纯数值运算：`i32.const`、
/// `i64.const`、`i32.eqz`（0x45）、`i64.eqz`（0x50）、0x46..0x4F 的 i32
/// 比较、0x51..0x5A 的 i64 比较、0x6A..0x78 的 i32 二元运算、0x7C..0x8A
/// 的 i64 二元运算、0xAC/0xAD 的 i32 到 i64 扩展、0xA7 的 `i32.wrap_i64`
/// 与 0xC2..0xC4 的 i64 有符号扩展，除取值叶子外不含调用或控制流。C92 起直接调用（0x10）也是
/// 取值叶子：被调函数须是零参数、返回 i64 且结果只依赖常量来源（见
/// `gc_run_constant_i64_results`），按 `constant_i64_results` 给出的
/// 已知 i64 结果压栈；其他调用使窗口未知。C63 起窗口按类型化栈求值：
/// i32 操作数与结果须在 0..2^31-1，i64 操作数与结果须在 0..2^63-1，比较与
/// `eqz` 产生 i32，扩展改变类型。C64 起窗口中的
/// `global.get`（0x23）也是取值叶子：按 `condition_i32`/`condition_i64`
/// 给出的不可变、字面初始化定义全局的已知值压栈，类型由已知值所在数组
/// 决定；可变定义全局与导入全局在这两个数组中为 -1，读取它们仍使窗口
/// 未知。C72 起窗口中的 `local.get`（0x20）在 `stable_i32`/`stable_i64`
/// 给出的入口常量局部上同样是取值叶子，压栈类型由已知值所在数组决定；
/// 其他局部读取仍使窗口未知。成功时返回栈顶的非负值与类型（1 为 i32、
/// 0 为 i64）。遇到其他操作码、无法闭合、栈类型不符或求值失败（除零、
/// 溢出或值超出对应范围）时返回 (-1, -1)。
fn gc_run_literal_window_value(
  instrs : Array[@wasm.Instr],
  k : Int32,
  stable_i32 : Array[Int64],
  stable_i64 : Array[Int64],
  condition_i32 : Array[Int64],
  condition_i64 : Array[Int64],
  constant_i64_results : Array[Int64],
  calls : GcRunCallContext,
) -> (Int64, Int32) {
  if k <= 0 || k > instrs.length() {
    return (-1L, -1)
  }
  let mut i = k - 1
  let mut need = 1
  while need > 0 {
    if i < 0 {
      return (-1L, -1)
    }
    let op = instrs[i].opcode
    if op == 0x41 || op == 0x42 || op == 0x23 || op == 0x20 {
      need = need - 1
    } else if op == 0x10 {
      let target = match instrs[i].imm {
        @wasm.Imm::Idx(value) => value
        _ => -1
      }
      let param_count = gc_run_call_context_param_count(calls, target)
      if param_count > 0 {
        need = need + param_count - 1
      } else if gc_run_direct_i64_result_at(constant_i64_results, target) >= 0L {
        need = need - 1
      } else {
        return (-1L, -1)
      }
    } else if op == 0x45 ||
      op == 0x50 ||
      op == 0xAC ||
      op == 0xAD ||
      op == 0xA7 ||
      (op >= 0xC2 && op <= 0xC4) {
      ()
    } else if (op >= 0x46 && op <= 0x4F) ||
      (op >= 0x51 && op <= 0x5A) ||
      (op >= 0x6A && op <= 0x78) ||
      (op >= 0x7C && op <= 0x8A) {
      need = need + 1
    } else {
      return (-1L, -1)
    }
    i = i - 1
  }
  let start = i + 1
  let stack : Array[Int64] = []
  let kinds : Array[Int32] = []
  let mut sp = 0
  let mut failed = false
  let mut j = start
  while j < k && !failed {
    let op = instrs[j].opcode
    if op == 0x41 {
      match instrs[j].imm {
        @wasm.Imm::I32(value) => {
          let value = gc_run_wrap_i32(value.to_int64())
          if value < 0L {
            failed = true
          } else {
            if sp < stack.length() {
              stack[sp] = value
            } else {
              stack.push(value)
            }
            if sp < kinds.length() {
              kinds[sp] = 1
            } else {
              kinds.push(1)
            }
            sp = sp + 1
          }
        }
        _ => failed = true
      }
    } else if op == 0x42 {
      match instrs[j].imm {
        @wasm.Imm::I64(value) =>
          if value < 0L {
            failed = true
          } else {
            if sp < stack.length() {
              stack[sp] = value
            } else {
              stack.push(value)
            }
            if sp < kinds.length() {
              kinds[sp] = 0
            } else {
              kinds.push(0)
            }
            sp = sp + 1
          }
        _ => failed = true
      }
    } else if op == 0x10 {
      let target = match instrs[j].imm {
        @wasm.Imm::Idx(value) => value
        _ => -1
      }
      let param_count = gc_run_call_context_param_count(calls, target)
      if param_count > 0 {
        if sp < param_count {
          failed = true
        } else {
          let args_i32 : Array[Int64] = []
          let args_i64 : Array[Int64] = []
          let mut q = 0
          while q < param_count {
            args_i32.push(-1L)
            args_i64.push(-1L)
            q = q + 1
          }
          let params = calls.param_kinds[target]
          let base = sp - param_count
          let mut usable_args = true
          let mut a = 0
          while a < param_count {
            let value_kind = kinds[base + a]
            let value = stack[base + a]
            if params[a] == 0x7f {
              if value_kind != 1 || value < 0L {
                usable_args = false
              } else {
                args_i32[a] = value
              }
            } else if params[a] == 0x7e {
              if value_kind != 0 || value < 0L {
                usable_args = false
              } else {
                args_i64[a] = value
              }
            } else {
              usable_args = false
            }
            a = a + 1
          }
          if !usable_args {
            failed = true
          } else {
            let value = gc_run_call_context_value(
              calls, target, args_i32, args_i64, condition_i32, condition_i64, constant_i64_results,
            )
            if value < 0L {
              failed = true
            } else {
              sp = base
              if sp < stack.length() {
                stack[sp] = value
              } else {
                stack.push(value)
              }
              if sp < kinds.length() {
                kinds[sp] = 0
              } else {
                kinds.push(0)
              }
              sp = sp + 1
            }
          }
        }
      } else {
        let value = gc_run_direct_i64_result_at(constant_i64_results, target)
        if value < 0L {
          failed = true
        } else {
          if sp < stack.length() {
            stack[sp] = value
          } else {
            stack.push(value)
          }
          if sp < kinds.length() {
            kinds[sp] = 0
          } else {
            kinds.push(0)
          }
          sp = sp + 1
        }
      }
    } else if op == 0x23 {
      match instrs[j].imm {
        @wasm.Imm::Idx(source) =>
          if source >= 0 &&
            source < condition_i32.length() &&
            condition_i32[source] >= 0L {
            let value = condition_i32[source]
            if sp < stack.length() {
              stack[sp] = value
            } else {
              stack.push(value)
            }
            if sp < kinds.length() {
              kinds[sp] = 1
            } else {
              kinds.push(1)
            }
            sp = sp + 1
          } else if source >= 0 &&
            source < condition_i64.length() &&
            condition_i64[source] >= 0L {
            let value = condition_i64[source]
            if sp < stack.length() {
              stack[sp] = value
            } else {
              stack.push(value)
            }
            if sp < kinds.length() {
              kinds[sp] = 0
            } else {
              kinds.push(0)
            }
            sp = sp + 1
          } else {
            failed = true
          }
        _ => failed = true
      }
    } else if op == 0x20 {
      match instrs[j].imm {
        @wasm.Imm::Idx(source) =>
          if source >= 0 &&
            source < stable_i32.length() &&
            stable_i32[source] >= 0L {
            let value = stable_i32[source]
            if sp < stack.length() {
              stack[sp] = value
            } else {
              stack.push(value)
            }
            if sp < kinds.length() {
              kinds[sp] = 1
            } else {
              kinds.push(1)
            }
            sp = sp + 1
          } else if source >= 0 &&
            source < stable_i64.length() &&
            stable_i64[source] >= 0L {
            let value = stable_i64[source]
            if sp < stack.length() {
              stack[sp] = value
            } else {
              stack.push(value)
            }
            if sp < kinds.length() {
              kinds[sp] = 0
            } else {
              kinds.push(0)
            }
            sp = sp + 1
          } else {
            failed = true
          }
        _ => failed = true
      }
    } else if op == 0x45 {
      if sp < 1 || kinds[sp - 1] != 1 {
        failed = true
      } else {
        let value = stack[sp - 1]
        stack[sp - 1] = if value < 0L {
          -1L
        } else if value == 0L {
          1L
        } else {
          0L
        }
      }
    } else if op == 0x50 {
      if sp < 1 || kinds[sp - 1] != 0 {
        failed = true
      } else {
        let value = stack[sp - 1]
        stack[sp - 1] = if value < 0L {
          -1L
        } else if value == 0L {
          1L
        } else {
          0L
        }
        kinds[sp - 1] = 1
      }
    } else if op >= 0x46 && op <= 0x4F {
      if sp < 2 || kinds[sp - 1] != 1 || kinds[sp - 2] != 1 {
        failed = true
      } else {
        let b = stack[sp - 1]
        let a = stack[sp - 2]
        sp = sp - 1
        stack[sp - 1] = gc_run_i32_compare(op, a, b)
      }
    } else if op >= 0x51 && op <= 0x5A {
      if sp < 2 || kinds[sp - 1] != 0 || kinds[sp - 2] != 0 {
        failed = true
      } else {
        let b = stack[sp - 1]
        let a = stack[sp - 2]
        sp = sp - 1
        stack[sp - 1] = gc_run_i64_compare(op, a, b)
        kinds[sp - 1] = 1
      }
    } else if op >= 0x6A && op <= 0x78 {
      if sp < 2 || kinds[sp - 1] != 1 || kinds[sp - 2] != 1 {
        failed = true
      } else {
        let b = stack[sp - 1]
        let a = stack[sp - 2]
        sp = sp - 1
        stack[sp - 1] = gc_run_i32_binop(op, a, b)
      }
    } else if op >= 0x7C && op <= 0x8A {
      if sp < 2 || kinds[sp - 1] != 0 || kinds[sp - 2] != 0 {
        failed = true
      } else {
        let b = stack[sp - 1]
        let a = stack[sp - 2]
        sp = sp - 1
        stack[sp - 1] = gc_run_i64_binop(op, a, b)
      }
    } else if op == 0xAC || op == 0xAD {
      if sp < 1 || kinds[sp - 1] != 1 {
        failed = true
      } else {
        kinds[sp - 1] = 0
      }
    } else if op == 0xA7 {
      if sp < 1 || kinds[sp - 1] != 0 {
        failed = true
      } else {
        let value = gc_run_wrap_i32(stack[sp - 1])
        if value < 0L {
          failed = true
        } else {
          stack[sp - 1] = value
          kinds[sp - 1] = 1
        }
      }
    } else if op >= 0xC2 && op <= 0xC4 {
      if sp < 1 || kinds[sp - 1] != 0 {
        failed = true
      } else {
        stack[sp - 1] = gc_run_i64_sign_extend(op, stack[sp - 1])
      }
    } else {
      failed = true
    }
    j = j + 1
  }
  if failed || sp != 1 {
    return (-1L, -1)
  }
  let value = stack[0]
  if value < 0L {
    return (-1L, -1)
  }
  (value, kinds[0])
}

///|
/// C62：判定 `if`（0x04）或 `br_if`（0x0D）的条件是否为已知字面值。
/// 当前一条指令是 `i32.const` 时直接返回 0 或 1（非 0 都算真，与 C61 的
/// 字面条件一致）；否则用 `gc_run_literal_window_value` 求值条件窗口，
/// 只有窗口成功且结果类型为 i32 时才返回 0 或 1，否则返回 -1 表示未知。
/// C64/C72 的取值叶子与窗口规则见 `gc_run_literal_window_value`；C92 起
/// 窗口内的直接调用按 `constant_i64_results` 读取常量来源的已知结果。
fn gc_run_literal_condition(
  instrs : Array[@wasm.Instr],
  k : Int32,
  stable_i32 : Array[Int64],
  stable_i64 : Array[Int64],
  condition_i32 : Array[Int64],
  condition_i64 : Array[Int64],
  constant_i64_results : Array[Int64],
  calls : GcRunCallContext,
) -> Int64 {
  if k <= 0 || k > instrs.length() {
    return -1L
  }
  if instrs[k - 1].opcode == 0x41 {
    let mut literal_known = false
    let mut literal_truth = false
    match instrs[k - 1].imm {
      @wasm.Imm::I32(value) => {
        literal_known = true
        literal_truth = value.to_int64() != 0L
      }
      _ => ()
    }
    if literal_known {
      if literal_truth {
        return 1L
      }
      return 0L
    }
    return -1L
  }
  let (value, kind) = gc_run_literal_window_value(
    instrs, k, stable_i32, stable_i64, condition_i32, condition_i64, constant_i64_results,
    calls,
  )
  if kind != 1 {
    return -1L
  }
  if value == 0L {
    0L
  } else {
    1L
  }
}

///|
/// C75：`instrs[lo..hi)` 中是否有写入（`local.set`/`local.tee`）目标为
/// `target` 的指令。只按操作码与索引判断，不要求窗口可折叠。C76 起只统计
/// `reachable` 为真的写入：可达映射由已知字面条件（条件窗口与条件全局）
/// 给出，未执行臂中的写入不参与建立。
fn gc_run_local_written_between(
  instrs : Array[@wasm.Instr],
  lo : Int32,
  hi : Int32,
  target : Int32,
  reachable : Array[Bool],
) -> Bool {
  let mut i = lo
  while i < hi && i < instrs.length() {
    let op = instrs[i].opcode
    if op == 0x21 || op == 0x22 {
      match instrs[i].imm {
        @wasm.Imm::Idx(value) =>
          if value == target && i < reachable.length() && reachable[i] {
            return true
          }
        _ => ()
      }
    }
    i = i + 1
  }
  false
}

///|
/// C75：`instrs[0..limit)` 中是否有读取目标为 `target` 的 `local.get`。
/// `if` 的 `end` 之前的任何读取都可能先于两臂写入，因此该局部不能在那里
/// 使用汇合值。
fn gc_run_local_read_before(
  instrs : Array[@wasm.Instr],
  limit : Int32,
  target : Int32,
) -> Bool {
  let mut i = 0
  while i < limit && i < instrs.length() {
    if instrs[i].opcode == 0x20 {
      match instrs[i].imm {
        @wasm.Imm::Idx(value) => if value == target { return true }
        _ => ()
      }
    }
    i = i + 1
  }
  false
}

///|
/// C77：函数首个控制流指令的下标（0x00、0x02..0x0F、0x12..0x15 中最早的
/// 一条）；没有控制流指令时返回指令数。
fn gc_run_first_control_index(instrs : Array[@wasm.Instr]) -> Int32 {
  let n = instrs.length()
  let mut i = 0
  while i < n {
    let op = instrs[i].opcode
    if op == 0x00 || (op >= 0x02 && op <= 0x0F) || (op >= 0x12 && op <= 0x15) {
      return i
    }
    i = i + 1
  }
  n
}
