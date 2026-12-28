///|
/// 一次 `global.set` 之前的写入表达式窗口起点：从 `last` 向前按栈效果收集
/// 恰好一个值。C53 起允许 `i32.const`/`i64.const`、`i32.eqz`/`i64.eqz`、
/// 0x46..0x4F 与 0x51..0x5A 的 i32/i64 比较、0x6A..0x78 与 0x7C..0x8A 的
/// i32/i64 二元运算；C54 起 `local.get`（0x20）也是取值叶子，其值由同一直线
/// 段内最近一次 `local.set`/`local.tee` 的窗口提供，C55 起还可由入口直线段内
/// 最早一次同值写入的窗口提供；C57 起常量初始化的不可变定义全局的
/// `global.get`（0x23）也是取值叶子；C58 起已知表还包括按最大不动点证明为
/// 常量的可变定义全局，读取它们的 `global.get` 同样是取值叶子。C92 起直接
/// 调用（0x10）在 `constant_i64_results` 给出被调函数的已知结果时也是取值
/// 叶子（零参数、返回 i64、只依赖常量来源，见 `gc_run_constant_i64_results`）；
/// C92 同一批次把 `i32.wrap_i64`（0xA7）加入单目运算，窗口因此可以消费已知
/// i64 调用结果包裹后的 i32 值。其他操作码（局部/全局写入、未知结果的调用、
/// 未列出的转换、控制流）都返回 -1。
fn gc_run_write_expression_start(
  instrs : Array[@wasm.Instr],
  last : Int32,
  constant_i64_results : Array[Int64],
) -> Int32 {
  if last < 0 || last >= instrs.length() {
    return -1
  }
  let mut i = last
  let mut need = 1
  while need > 0 {
    if i < 0 {
      return -1
    }
    let op = instrs[i].opcode
    if op == 0x41 || op == 0x42 || op == 0x20 || op == 0x23 {
      need = need - 1
    } else if op == 0x10 {
      let target = match instrs[i].imm {
        @wasm.Imm::Idx(value) => value
        _ => -1
      }
      if gc_run_direct_i64_result_at(constant_i64_results, target) >= 0L {
        need = need - 1
      } else {
        return -1
      }
    } else if op == 0x45 || op == 0x50 || op == 0xA7 {
      ()
    } else if (op >= 0x46 && op <= 0x4F) ||
      (op >= 0x51 && op <= 0x5A) ||
      (op >= 0x6A && op <= 0x78) ||
      (op >= 0x7C && op <= 0x8A) {
      need = need + 1
    } else {
      return -1
    }
    i = i - 1
  }
  i + 1
}

///|
/// 写入表达式窗口的已知值：返回 `(值, 类型)`，类型 1 为 i32、0 为 i64。
/// 窗口内每个常量与中间值都必须在非负已知值域（i32 为 0..2^31-1，i64 为
/// 0..2^63-1）；二元运算与比较沿用 `gc_run_i32_binop`/`gc_run_i64_binop` 与
/// 两个比较函数的折叠规则；`local.get` 读取 `gc_run_local_value_before`
/// 给出的同段写入值或入口全部同值写入的折叠值；C57 起 `global.get` 读取
/// 常量初始化的不可变定义全局；C92 起直接调用按 `constant_i64_results`
/// 读取常量来源的已知 i64 结果，`i32.wrap_i64`（0xA7）把已知 i64 值按 32 位
/// 环绕后压成 i32（只保留非负结果），`i64.eqz` 与 i64 比较把结果类型改成
/// i32。任一中间值未知、栈效果不符或 `depth` 超过 64 时返回 `(-1, -1)`。
fn gc_run_write_expression_value(
  instrs : Array[@wasm.Instr],
  last : Int32,
  depth : Int32,
  known_i32 : Array[Int64],
  known_i64 : Array[Int64],
  constant_i64_results : Array[Int64],
) -> (Int64, Int32) {
  if depth > 64 {
    return (-1L, -1)
  }
  let start = gc_run_write_expression_start(instrs, last, constant_i64_results)
  if start < 0 {
    return (-1L, -1)
  }
  let stack : Array[Int64] = []
  let kinds : Array[Int32] = []
  let mut sp = 0
  let mut failed = false
  let mut k = start
  while k <= last && !failed {
    let op = instrs[k].opcode
    if op == 0x41 {
      match instrs[k].imm {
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
      match instrs[k].imm {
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
    } else if op == 0x20 {
      match instrs[k].imm {
        @wasm.Imm::Idx(source) => {
          let (value, kind) = gc_run_local_value_before(
            instrs,
            k - 1,
            source,
            depth + 1,
            known_i32,
            known_i64,
            constant_i64_results,
          )
          if value < 0L || (kind != 0 && kind != 1) {
            failed = true
          } else {
            if sp < stack.length() {
              stack[sp] = value
            } else {
              stack.push(value)
            }
            if sp < kinds.length() {
              kinds[sp] = kind
            } else {
              kinds.push(kind)
            }
            sp = sp + 1
          }
        }
        _ => failed = true
      }
    } else if op == 0x23 {
      match instrs[k].imm {
        @wasm.Imm::Idx(source) =>
          if source >= 0 &&
            source < known_i32.length() &&
            known_i32[source] >= 0L {
            let value = known_i32[source]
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
            source < known_i64.length() &&
            known_i64[source] >= 0L {
            let value = known_i64[source]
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
    } else if op == 0x10 {
      let target = match instrs[k].imm {
        @wasm.Imm::Idx(value) => value
        _ => -1
      }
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
    } else if op == 0x45 {
      if sp < 1 || kinds[sp - 1] != 1 {
        failed = true
      } else {
        stack[sp - 1] = if stack[sp - 1] == 0L { 1L } else { 0L }
      }
    } else if op == 0x50 {
      if sp < 1 || kinds[sp - 1] != 0 {
        failed = true
      } else {
        stack[sp - 1] = if stack[sp - 1] == 0L { 1L } else { 0L }
        kinds[sp - 1] = 1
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
    } else {
      failed = true
    }
    k = k + 1
  }
  if failed || sp != 1 || stack[0] < 0L {
    return (-1L, -1)
  }
  (stack[0], kinds[0])
}

///|
/// 同一直线段内 `local.get` 读取的最近一次写入值：从 `last` 向前扫描，
/// 目标局部的 `local.set`/`local.tee` 用其写前窗口求值；0x00、0x02..0x0F
/// 与 0x12..0x15 的控制流停止同段扫描；调用与其他指令不改变帧内局部，继续
/// 向前。没有同段写入时回退到 C55/C56 的跨段规则：入口直线段内最早一次
/// 写入且全部写入同值（见 `gc_run_entry_local_value`）仍然生效；没有该写入
/// 时返回未知。C92 起写入窗口内的直接调用按 `constant_i64_results` 读取
/// 常量来源的已知结果。
fn gc_run_local_value_before(
  instrs : Array[@wasm.Instr],
  last : Int32,
  source : Int32,
  depth : Int32,
  known_i32 : Array[Int64],
  known_i64 : Array[Int64],
  constant_i64_results : Array[Int64],
) -> (Int64, Int32) {
  if depth > 64 {
    return (-1L, -1)
  }
  let mut i = last
  while i >= 0 {
    let op = instrs[i].opcode
    if op == 0x21 || op == 0x22 {
      match instrs[i].imm {
        @wasm.Imm::Idx(target) =>
          if target == source {
            return gc_run_write_expression_value(
              instrs,
              i - 1,
              depth + 1,
              known_i32,
              known_i64,
              constant_i64_results,
            )
          }
        _ => ()
      }
    } else if op == 0x00 ||
      (op >= 0x02 && op <= 0x0F) ||
      (op >= 0x12 && op <= 0x15) {
      break
    }
    i = i - 1
  }
  gc_run_entry_local_value(
    instrs,
    last + 1,
    source,
    depth,
    known_i32,
    known_i64,
    constant_i64_results,
  )
}

///|
/// 跨控制流仍成立的局部来源：`read` 处的 `local.get` 读取入口直线段内最早
/// 一次 `local.set`/`local.tee` 的折叠值，并要求函数体对同一局部的每一次
/// 写入都折叠出同一 `(值, 类型)`。入口直线段是该函数首个控制流指令
/// （0x00、0x02..0x0F、0x12..0x15）之前的前缀；入口写入必须早于 `read`，
/// 因此任何到达 `read` 的路径都先执行该写入，之后无论执行哪一次同值写入
/// 都不会改变该值。调用不改变当前帧局部，可以穿过。没有入口写入、入口
/// 写入晚于读取，或任一次写入折叠值不同/未知时返回未知。C59 起
/// `gc_run_reachable_instrs` 判定为不可达的写入不计入“全部写入”，
/// 因为它们在任何执行路径上都不会发生；C60 起字面常量条件的未执行
/// `if` 臂、C61 起字面非 0 条件的 `br_if` 之后指令也由该函数标记为不可达。
/// C64 的不可变全局条件、C72 的无写入可变全局与入口常量局部条件只用于
/// `gc_run_blocked_globals` 的写入扫描；本函数没有模块上下文，向可达性
/// 传入空的条件与入口常量局部数组，`global.get` 与 `local.get` 条件保持
/// 未知。C92 起写入窗口内的直接调用按 `constant_i64_results` 读取常量来源
/// 的已知结果。
fn gc_run_entry_local_value(
  instrs : Array[@wasm.Instr],
  read : Int32,
  source : Int32,
  depth : Int32,
  known_i32 : Array[Int64],
  known_i64 : Array[Int64],
  constant_i64_results : Array[Int64],
) -> (Int64, Int32) {
  if depth > 64 {
    return (-1L, -1)
  }
  let n = instrs.length()
  let no_stable_i32 : Array[Int64] = []
  let no_stable_i64 : Array[Int64] = []
  let no_condition_i32 : Array[Int64] = []
  let no_condition_i64 : Array[Int64] = []
  let reachable = gc_run_reachable_instrs(
    instrs, no_stable_i32, no_stable_i64, no_condition_i32, no_condition_i64,
  )
  let mut entry_end = n
  let mut i = 0
  while i < n && entry_end == n {
    let op = instrs[i].opcode
    if op == 0x00 || (op >= 0x02 && op <= 0x0F) || (op >= 0x12 && op <= 0x15) {
      entry_end = i
    } else {
      i = i + 1
    }
  }
  let mut entry_write = -1
  let mut j = 0
  while j < n {
    let op = instrs[j].opcode
    if op == 0x21 || op == 0x22 {
      match instrs[j].imm {
        @wasm.Imm::Idx(target) =>
          if target == source &&
            j < entry_end &&
            reachable[j] &&
            entry_write < 0 {
            entry_write = j
          }
        _ => ()
      }
    }
    j = j + 1
  }
  if entry_write < 0 || entry_write >= read {
    return (-1L, -1)
  }
  let (value, kind) = gc_run_write_expression_value(
    instrs,
    entry_write - 1,
    depth + 1,
    known_i32,
    known_i64,
    constant_i64_results,
  )
  if value < 0 {
    return (-1L, -1)
  }
  let mut k = 0
  while k < n {
    let op = instrs[k].opcode
    if op == 0x21 || op == 0x22 {
      match instrs[k].imm {
        @wasm.Imm::Idx(target) =>
          if target == source && k != entry_write && reachable[k] {
            let (other, other_kind) = gc_run_write_expression_value(
              instrs,
              k - 1,
              depth + 1,
              known_i32,
              known_i64,
              constant_i64_results,
            )
            if other < 0 || other != value || other_kind != kind {
              return (-1L, -1)
            }
          }
        _ => ()
      }
    }
    k = k + 1
  }
  (value, kind)
}

///|
/// 定义的可变全局条目在一次 `global.set` 之下是否仍等于初始化常量。C52
/// 起，紧邻写入之前的单个同类型同值常量不阻止；C53 起写入者可折叠纯常量
/// 表达式；C54 起窗口的 `local.get` 叶子还可以读取同一直线段内最近一次
/// `local.set`/`local.tee` 的折叠值，C55 起还可读取入口直线段内最早一次、
/// 全部写入同值的写入，C57 起还可读取常量初始化的不可变定义全局，C58 起
/// 还可读取按最大不动点证明为常量的可变定义全局。未证明为常量的可变全局
/// 读取、调用、异值写入、不可变目标条目与未知初始化都返回假，由调用方将
/// 全局记为未知。C92 起写入值是常量来源已知结果的直接调用时同样参与折叠；
/// 依赖可变全局的调用结果不参与，写入窗口内这类调用保持未知。
fn gc_run_global_write_keeps_constant(
  instrs : Array[@wasm.Instr],
  last : Int32,
  entry : Bytes,
  known_i32 : Array[Int64],
  known_i64 : Array[Int64],
  constant_i64_results : Array[Int64],
) -> Bool {
  if entry.length() < 5 || entry[1].to_int() != 0x01 {
    return false
  }
  let (value, kind) = gc_run_write_expression_value(
    instrs, last, 0, known_i32, known_i64, constant_i64_results,
  )
  if value < 0L {
    return false
  }
  if entry[0].to_int() == 0x7F {
    let known = gc_run_global_entry_value(entry, true)
    kind == 1 && known >= 0L && known == value
  } else if entry[0].to_int() == 0x7E {
    let known = gc_run_i64_global_entry_value(entry, true)
    kind == 0 && known >= 0L && known == value
  } else {
    false
  }
}

///|
/// 全局初始化表达式的折叠求值：按栈解释 `i32.const`/`i64.const` 与
/// 0x6A..0x6C、0x7C..0x7E 的 add/sub/mul，返回栈上唯一的最终值。
/// `result_kind` 为 1 表示 i32、0 表示 i64；最终值类型必须相同。任一
/// 常量或中间结果为负、任一操作类型不符、栈深不符、出现其他操作码或
/// 没有恰好读完整个表达式时返回 -1（未知）。i32 运算按 32 位环绕，
/// i64 运算沿用 C38 的加法/乘法溢出检查；越界结果保持未知。
fn gc_run_const_expr_value(expr : Bytes, result_kind : Int32) -> Int64 {
  let r = @wasm.Reader::new(expr)
  let values : Array[Int64] = []
  let kinds : Array[Int32] = []
  let mut done = false
  while !done {
    let b = r.read_byte() catch { _ => return -1L }
    let code = b.to_int()
    if code == 0x0B {
      done = true
    } else if code == 0x41 {
      let v = @wasm.read_sleb32(r) catch { _ => return -1L }
      let wrapped = gc_run_wrap_i32(v.to_int64())
      if wrapped < 0L {
        return -1L
      }
      values.push(wrapped)
      kinds.push(1)
    } else if code == 0x42 {
      let v = @wasm.read_sleb64(r) catch { _ => return -1L }
      if v < 0L {
        return -1L
      }
      values.push(v)
      kinds.push(0)
    } else if code == 0x6A ||
      code == 0x6B ||
      code == 0x6C ||
      code == 0x7C ||
      code == 0x7D ||
      code == 0x7E {
      let kind = if code < 0x7C { 1 } else { 0 }
      let n = values.length()
      if n < 2 || kinds[n - 1] != kind || kinds[n - 2] != kind {
        return -1L
      }
      let folded = if kind == 1 {
        gc_run_i32_binop(code, values[n - 2], values[n - 1])
      } else {
        gc_run_i64_binop(code, values[n - 2], values[n - 1])
      }
      if folded < 0L {
        return -1L
      }
      values[n - 2] = folded
      kinds[n - 2] = kind
      let _ = values.pop()
      let _ = kinds.pop()
    } else {
      return -1L
    }
  }
  if !r.at_end() || values.length() != 1 || kinds[0] != result_kind {
    return -1L
  }
  values[0]
}

///|
/// 定义全局条目（globaltype + 初始化表达式）的已知值。接受 `0x7F 0x00`
/// 的不可变 i32 类型与折叠出非负 i32 的常量初始化；C51 起 `0x7F 0x01`
/// 的可变 i32 在 `allow_mutable` 为真时同样接受；C82 起初始化表达式可以
/// 是扩展常量表达式：`i32.const` 与 0x6A..0x6C 的 add/sub/mul、`i64.const`
/// 与 0x7C..0x7E 的 i64 add/sub/mul（结果类型须为 i32）。其他值类型、
/// 被阻塞的可变全局、`global.get` 等导入引用、尾随字节、负值或越界都
/// 记为未知。C38 起 `i32.const 0` 初始化的不可变全局是已知 0。
fn gc_run_global_entry_value(entry : Bytes, allow_mutable : Bool) -> Int64 {
  if entry.length() < 5 {
    return -1L
  }
  if entry[0].to_int() != 0x7F {
    return -1L
  }
  let mutable = entry[1].to_int() == 0x01
  if entry[1].to_int() != 0x00 && !(mutable && allow_mutable) {
    return -1L
  }
  gc_run_const_expr_value(entry[2:entry.length()].to_owned(), 1)
}

///|
/// 模块全局索引空间的逐项已知 i64 值。导入全局没有初始化表达式，记为未知；
/// 定义全局按原始条目解析，只有不可变且初始化表达式恰为
/// `i64.const 0..2^63-1` 时才是已知值。索引顺序与 wasm 的全局索引空间
/// 一致：先导入，后定义。
fn gc_run_known_i64_global_values(
  graph : @wasm.GcTypeGraph,
  m : @wasm.Module,
) -> Array[Int64] {
  let values : Array[Int64] = []
  let mut i = 0
  while i < m.imported_global_count() {
    values.push(-1L)
    i = i + 1
  }
  let blocked = gc_run_blocked_globals(graph, m)
  let imported = m.imported_global_count()
  let mut defined = 0
  for entry in m.globals {
    let index = imported + defined
    let allow_mutable = index >= 0 &&
      index < blocked.length() &&
      !blocked[index]
    values.push(gc_run_i64_global_entry_value(entry, allow_mutable))
    defined = defined + 1
  }
  values
}

///|
/// 定义 i64 全局条目的已知值。接受 `0x7E 0x00` 的不可变 i64 类型与
/// 折叠出非负 i64 的常量初始化；C51 起 `0x7E 0x01` 的可变 i64 在
/// `allow_mutable` 为真时同样接受；C82 起初始化表达式可以是扩展常量
/// 表达式：`i64.const` 与 0x7C..0x7E 的 i64 add/sub/mul（结果类型须为
/// i64）。其他值类型、被阻塞的可变全局、`global.get` 等导入引用、尾随
/// 字节、负值或越界都记为未知。C38 起 `i64.const 0` 初始化的不可变
/// 全局是已知 0。
fn gc_run_i64_global_entry_value(entry : Bytes, allow_mutable : Bool) -> Int64 {
  if entry.length() < 5 {
    return -1L
  }
  if entry[0].to_int() != 0x7E {
    return -1L
  }
  let mutable = entry[1].to_int() == 0x01
  if entry[1].to_int() != 0x00 && !(mutable && allow_mutable) {
    return -1L
  }
  gc_run_const_expr_value(entry[2:entry.length()].to_owned(), 0)
}

///|
/// 32 位循环左移。移位量按 wasm 语义取低 5 位；结果为无符号 32 位值，
/// 由调用方再交给 `gc_run_wrap_i32` 过滤。
fn gc_run_rotl_i32(a : Int64, b : Int64) -> Int64 {
  let n = (b & 31L).to_int()
  if n == 0 {
    a
  } else {
    ((a << n) | (a >> (32 - n))) & 0xFFFFFFFFL
  }
}

///|
/// 32 位循环右移。移位量按 wasm 语义取低 5 位；结果为无符号 32 位值。
fn gc_run_rotr_i32(a : Int64, b : Int64) -> Int64 {
  let n = (b & 31L).to_int()
  if n == 0 {
    a
  } else {
    ((a >> n) | (a << (32 - n))) & 0xFFFFFFFFL
  }
}

///|
/// 64 位循环左移。移位量按 wasm 语义取低 6 位；结果在 64 位内环绕，
/// 移入符号位时为负值，只有仍落在 0..2^63-1 时才是已知值，否则返回
/// 未知（-1）。C38 起 0 操作数旋转仍为已知 0。
fn gc_run_rotl_i64(a : Int64, b : Int64) -> Int64 {
  let n = (b & 63L).to_int()
  if n == 0 {
    a
  } else {
    let rotated = (a << n) | (a >> (64 - n))
    if rotated < 0L {
      -1L
    } else {
      rotated
    }
  }
}

///|
/// 64 位循环右移。移位量按 wasm 语义取低 6 位；结果在 64 位内环绕，
/// 移入符号位时为负值，只有仍落在 0..2^63-1 时才是已知值，否则返回
/// 未知（-1）。C38 起 0 操作数旋转仍为已知 0。
fn gc_run_rotr_i64(a : Int64, b : Int64) -> Int64 {
  let n = (b & 63L).to_int()
  if n == 0 {
    a
  } else {
    let rotated = (a >> n) | (a << (64 - n))
    if rotated < 0L {
      -1L
    } else {
      rotated
    }
  }
}

///|
/// i32 二元运算的窗口求值：操作码 0x6A..0x78 覆盖加减乘、有符号/无符号
/// 除法与取余、位与/或/异或、左右移位与循环移位。任一操作数未知（-1）
/// 时结果为未知；C38 起已知操作数可以是 0..2^31-1，但除数或取余数为 0
/// 时按运行期 Trap 记为未知。移位量取低 5 位；结果统一按 32 位环绕并只
/// 保留 0..2^31-1 的已知值。
fn gc_run_i32_binop(op : Int32, a : Int64, b : Int64) -> Int64 {
  if a < 0L || b < 0L {
    return -1L
  }
  if b == 0L && (op == 0x6D || op == 0x6E || op == 0x6F || op == 0x70) {
    return -1L
  }
  if op == 0x6A {
    gc_run_wrap_i32(a + b)
  } else if op == 0x6B {
    gc_run_wrap_i32(a - b)
  } else if op == 0x6C {
    gc_run_wrap_i32(a * b)
  } else if op == 0x6D || op == 0x6E {
    gc_run_wrap_i32(a / b)
  } else if op == 0x6F || op == 0x70 {
    gc_run_wrap_i32(a % b)
  } else if op == 0x71 {
    gc_run_wrap_i32(a & b)
  } else if op == 0x72 {
    gc_run_wrap_i32(a | b)
  } else if op == 0x73 {
    gc_run_wrap_i32(a ^ b)
  } else if op == 0x74 {
    gc_run_wrap_i32(a << (b & 31L).to_int())
  } else if op == 0x75 || op == 0x76 {
    gc_run_wrap_i32(a >> (b & 31L).to_int())
  } else if op == 0x77 {
    gc_run_wrap_i32(gc_run_rotl_i32(a, b))
  } else {
    gc_run_wrap_i32(gc_run_rotr_i32(a, b))
  }
}

///|
/// i32 比较运算的窗口求值：0x46..0x4F 覆盖相等/不等、有符号与无符号的
/// 小于/大于/小于等于/大于等于。两个操作数都必须是已知值（0..2^31-1），
/// 此时有符号与无符号比较结果相同；C38 起比较为真返回 1，为假返回 0。
/// 任一操作数未知时返回 -1。
fn gc_run_i32_compare(op : Int32, a : Int64, b : Int64) -> Int64 {
  if a < 0L || b < 0L {
    return -1L
  }
  let result = if op == 0x46 {
    a == b
  } else if op == 0x47 {
    a != b
  } else if op == 0x48 || op == 0x49 {
    a < b
  } else if op == 0x4A || op == 0x4B {
    a > b
  } else if op == 0x4C || op == 0x4D {
    a <= b
  } else {
    a >= b
  }
  if result {
    1L
  } else {
    0L
  }
}

///|
/// 从 `call_index` 向前按栈效果累计 `arity` 个待产生值，确定实参窗口的
/// 起点；窗口内的指令必须全部是白名单操作码，遇到其他操作码或控制流即
/// 停止。`local.set`/`local.tee` 净效果为负或零，会把待产生计数推高或保持不变，
/// 因此窗口可以穿过它们继续向前找生产者；起点之前留在栈底的值不属于任何
/// 实参槽位。
fn gc_run_argument_window_start(
  instrs : Array[@wasm.Instr],
  call_index : Int32,
  arity : Int32,
  i64_results : Array[Int64],
) -> Int32 {
  let mut need = arity
  let mut start = -1
  let mut i = call_index - 1
  while i >= 0 {
    let op = instrs[i].opcode
    let mut pops = 0
    let mut pushes = 0
    if op == 0x10 {
      let target = match instrs[i].imm {
        @wasm.Imm::Idx(value) => value
        _ => -1
      }
      if gc_run_direct_i64_result_at(i64_results, target) < 0L {
        break
      }
      pushes = 1
    } else {
      let (p, q) = gc_run_arg_window_effect(op)
      if p < 0 {
        break
      }
      pops = p
      pushes = q
    }
    need = need - pushes + pops
    if need <= 0 {
      if need == 0 {
        start = i
      }
      break
    }
    i = i - 1
  }
  start
}

///|
/// 从 `last` 向前按栈效果收集恰好一个纯 i32 值，返回该表达式的首指令
/// 索引；只允许 `i32.const`、`local.get`、`global.get`、0x6A..0x78 的
/// i32 二元运算、0x45..0x4F 的 i32 比较运算，以及 C84 起结果已知的直接
/// `call`（0x10）后接 `i32.wrap_i64`（0xA7）。C39 起 `local.set` 按其
/// 弹出一个值的净效果计入栈分析，`local.tee` 按弹出一个值并压回同值处理，
/// 窗口因此可以穿过对非计数器局部的写入继续向前找生产者；其他操作码或
/// 无法闭合时返回 -1。
fn gc_run_loop_expression_start(
  instrs : Array[@wasm.Instr],
  last : Int32,
  i64_results : Array[Int64],
) -> Int32 {
  if last < 0 || last >= instrs.length() {
    return -1
  }
  let mut i = last
  let mut need = 1
  while need > 0 {
    if i < 0 {
      return -1
    }
    let op = instrs[i].opcode
    if op == 0x41 || op == 0x20 || op == 0x23 {
      need = need - 1
    } else if op == 0x10 {
      let target = match instrs[i].imm {
        @wasm.Imm::Idx(value) => value
        _ => -1
      }
      if gc_run_direct_i64_result_at(i64_results, target) < 0L {
        return -1
      }
      need = need - 1
    } else if op == 0x21 {
      need = need + 1
    } else if op == 0x45 || op == 0x22 || op == 0xA7 {
      ()
    } else if (op >= 0x46 && op <= 0x4F) || (op >= 0x6A && op <= 0x78) {
      need = need + 1
    } else {
      return -1
    }
    i = i - 1
  }
  i + 1
}

///|
/// 规范循环初值或上界的一个纯 i32 表达式窗口：从 `last` 向前按栈效果
/// 收集恰好一个值，只允许 `i32.const`、已知 `local.get`、已知不可变 i32
/// 全局的 `global.get`、0x6A..0x78 的 i32 二元运算、0x45..0x4F 的 i32
/// 比较运算，以及 C84 起结果已知且非负的直接 `call`（0x10）与紧随其后的
/// `i32.wrap_i64`（0xA7）。C38 起窗口内的已知值域是 0..2^31-1：假比较与
/// `i32.eqz` 可以得到已知 0 作为中间值，但最终结果仍须在 1..2^31-1，0
/// 交给调用方按 `loop-cycle` 拒绝。C39 起窗口可以包含对非计数器 i32 局部
/// 的 `local.set`/`local.tee`：写入的已知值在窗口内重建，后续 `local.get`
/// 读取该局部时优先取窗口内写入值；写入计数器 `forbidden_local`、类型
/// 不符或写入未知值时失败。C84 的 `i32.wrap_i64` 按 32 位环绕，只保留
/// 非负结果；调用结果未知、环绕为负或裸调用未经 `i32.wrap_i64` 时失败。
/// 其他操作码、读取 `forbidden_local` 或越界索引时返回 -1。
fn gc_run_loop_expression_value(
  instrs : Array[@wasm.Instr],
  last : Int32,
  local_kinds : Array[Int32],
  known_values : Array[Int64],
  global_values : Array[Int64],
  forbidden_local : Int32,
  i64_results : Array[Int64],
) -> Int64 {
  let start = gc_run_loop_expression_start(instrs, last, i64_results)
  if start < 0 {
    return -1L
  }
  let stack : Array[Int64] = []
  let kinds : Array[Int32] = []
  let window_values : Array[Int64] = []
  let window_written : Array[Bool] = []
  let mut w = 0
  while w < local_kinds.length() {
    window_values.push(-1L)
    window_written.push(false)
    w = w + 1
  }
  let mut sp = 0
  let mut failed = false
  let mut k = start
  while k <= last && !failed {
    let op = instrs[k].opcode
    if op == 0x41 {
      match instrs[k].imm {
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
    } else if op == 0x10 {
      let target = match instrs[k].imm {
        @wasm.Imm::Idx(value) => value
        _ => -1
      }
      let value = gc_run_direct_i64_result_at(i64_results, target)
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
    } else if op == 0x20 {
      match instrs[k].imm {
        @wasm.Imm::Idx(source) =>
          if source == forbidden_local ||
            source < 0 ||
            source >= known_values.length() ||
            source >= local_kinds.length() ||
            source >= window_written.length() ||
            local_kinds[source] != 0x7f {
            failed = true
          } else {
            let mut value = known_values[source]
            if window_written[source] {
              value = window_values[source]
            }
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
    } else if op == 0x21 {
      match instrs[k].imm {
        @wasm.Imm::Idx(target) =>
          if target < 0 ||
            target >= local_kinds.length() ||
            target >= window_written.length() ||
            target == forbidden_local ||
            local_kinds[target] != 0x7f ||
            sp < 1 {
            failed = true
          } else {
            let value = stack[sp - 1]
            sp = sp - 1
            window_written[target] = true
            window_values[target] = value
          }
        _ => failed = true
      }
    } else if op == 0x22 {
      match instrs[k].imm {
        @wasm.Imm::Idx(target) =>
          if target < 0 ||
            target >= local_kinds.length() ||
            target >= window_written.length() ||
            target == forbidden_local ||
            local_kinds[target] != 0x7f ||
            sp < 1 {
            failed = true
          } else {
            window_written[target] = true
            window_values[target] = stack[sp - 1]
          }
        _ => failed = true
      }
    } else if op == 0x23 {
      match instrs[k].imm {
        @wasm.Imm::Idx(source) =>
          if source < 0 ||
            source >= global_values.length() ||
            global_values[source] < 0L {
            failed = true
          } else {
            let value = global_values[source]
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
    } else if op >= 0x46 && op <= 0x4F {
      if sp < 2 || kinds[sp - 1] != 1 || kinds[sp - 2] != 1 {
        failed = true
      } else {
        let b = stack[sp - 1]
        let a = stack[sp - 2]
        sp = sp - 1
        stack[sp - 1] = gc_run_i32_compare(op, a, b)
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
    } else if sp < 2 || kinds[sp - 1] != 1 || kinds[sp - 2] != 1 {
      failed = true
    } else {
      let b = stack[sp - 1]
      let a = stack[sp - 2]
      sp = sp - 1
      stack[sp - 1] = gc_run_i32_binop(op, a, b)
    }
    k = k + 1
  }
  if failed || sp != 1 || kinds[0] != 1 {
    return -1L
  }
  stack[0]
}

///|
/// 从 `last` 向前按栈效果收集恰好一个纯 i64 值，返回该表达式的首指令
/// 索引；允许 `i64.const`、已知 i64 局部的 `local.get`、`global.get`、
/// 0x7C..0x8A 的 i64 二元运算、0x50..0x5A 的 i64 比较、0xC2..0xC4 的
/// i64 有符号扩展与 0xAC/0xAD 的 i32-to-i64 扩展。C39 起 `local.set`
/// 按其弹出一个值的净效果计入栈分析，`local.tee` 按弹出一个值并压回同值
/// 处理，窗口因此可以穿过对非计数器局部的写入继续向前找生产者；其他
/// 操作码或无法闭合时返回 -1。
fn gc_run_i64_expression_start(
  instrs : Array[@wasm.Instr],
  last : Int32,
  i64_results : Array[Int64],
) -> Int32 {
  if last < 0 || last >= instrs.length() {
    return -1
  }
  let mut i = last
  let mut need = 1
  while need > 0 {
    if i < 0 {
      return -1
    }
    let op = instrs[i].opcode
    if op == 0x41 || op == 0x42 || op == 0x20 || op == 0x23 {
      need = need - 1
    } else if op == 0x10 {
      let target = match instrs[i].imm {
        @wasm.Imm::Idx(value) => value
        _ => -1
      }
      if gc_run_direct_i64_result_at(i64_results, target) >= 0L {
        need = need - 1
      } else {
        return -1
      }
    } else if op == 0x21 {
      need = need + 1
    } else if op == 0x45 ||
      op == 0x50 ||
      op == 0xAC ||
      op == 0xAD ||
      op == 0x22 ||
      (op >= 0xC2 && op <= 0xC4) {
      ()
    } else if (op >= 0x7C && op <= 0x8A) ||
      (op >= 0x46 && op <= 0x5A) ||
      (op >= 0x6A && op <= 0x78) {
      need = need + 1
    } else {
      return -1
    }
    i = i - 1
  }
  i + 1
}

///|
/// i64 二元运算的窗口求值：0x7C..0x8A 覆盖加减乘、有符号/无符号除法与
/// 取余、位与/或/异或、左移、右移与循环移位。C38 起两个操作数都可在
/// 0..2^63-1；除数或取余数为 0 时按运行期 Trap 记为未知。加法与乘法先
/// 检查溢出，减法、取余、位运算、移位、循环移位与除法结果不在 0..2^63-1
/// 时记为未知。移位量取低 6 位；循环移位在 64 位内环绕，移入符号位的
/// 结果为未知。
fn gc_run_i64_binop(op : Int32, a : Int64, b : Int64) -> Int64 {
  if a < 0L || b < 0L {
    return -1L
  }
  if b == 0L && (op == 0x7F || op == 0x80 || op == 0x81 || op == 0x82) {
    return -1L
  }
  if op == 0x7C {
    if a > 9223372036854775807L - b {
      return -1L
    }
    let result = a + b
    if result < 0L {
      -1L
    } else {
      result
    }
  } else if op == 0x7D {
    let result = a - b
    if result < 0L {
      -1L
    } else {
      result
    }
  } else if op == 0x7E {
    if a == 0L || b == 0L {
      return 0L
    }
    if a > 9223372036854775807L / b {
      return -1L
    }
    let result = a * b
    if result < 0L {
      -1L
    } else {
      result
    }
  } else if op == 0x7F || op == 0x80 {
    let result = a / b
    if result < 0L {
      -1L
    } else {
      result
    }
  } else if op == 0x81 || op == 0x82 {
    let result = a % b
    if result < 0L {
      -1L
    } else {
      result
    }
  } else if op == 0x83 {
    let result = a & b
    if result < 0L {
      -1L
    } else {
      result
    }
  } else if op == 0x84 || op == 0x85 {
    let result = if op == 0x84 { a | b } else { a ^ b }
    if result < 0L {
      -1L
    } else {
      result
    }
  } else if op == 0x86 {
    let n = (b & 63L).to_int()
    if n == 0 {
      a
    } else if a > 9223372036854775807L >> n {
      -1L
    } else {
      a << n
    }
  } else if op == 0x87 || op == 0x88 {
    let result = a >> (b & 63L).to_int()
    if result < 0L {
      -1L
    } else {
      result
    }
  } else if op == 0x89 {
    gc_run_rotl_i64(a, b)
  } else if op == 0x8A {
    gc_run_rotr_i64(a, b)
  } else {
    -1L
  }
}

///|
/// i64 有符号扩展的窗口折叠：`i64.extend8_s`（0xC2）、`i64.extend16_s`
/// （0xC3）与 `i64.extend32_s`（0xC4）把操作数的低 8/16/32 位按符号扩展
/// 到 64 位。C38 起已知操作数可在 0..2^63-1；只在扩展结果仍为非负且在
/// 0..2^63-1 时才是已知值，低 8/16/32 位的高位为 1（扩展后为负）时
/// 返回未知。
fn gc_run_i64_sign_extend(op : Int32, a : Int64) -> Int64 {
  if a < 0L {
    return -1L
  }
  let limit = if op == 0xC2 {
    127L
  } else if op == 0xC3 {
    32767L
  } else {
    2147483647L
  }
  if a > limit {
    -1L
  } else {
    a
  }
}

///|
/// i64 比较的窗口折叠：两个操作数都须在 0..2^63-1，C38 起比较为真得 1，
/// 为假得 0。有符号与无符号比较在非负操作数上结果相同；任一操作数未知
/// 时返回 -1。
fn gc_run_i64_compare(op : Int32, a : Int64, b : Int64) -> Int64 {
  if a < 0L || b < 0L {
    return -1L
  }
  let result = if op == 0x51 {
    a == b
  } else if op == 0x52 {
    a != b
  } else if op == 0x53 || op == 0x54 {
    a < b
  } else if op == 0x55 || op == 0x56 {
    a > b
  } else if op == 0x57 || op == 0x58 {
    a <= b
  } else {
    a >= b
  }
  if result {
    1L
  } else {
    0L
  }
}

///|
/// 规范 i64 循环初值/上界与入口直线段 i64 局部初值的一个纯 i64 表达式
/// 窗口：从 `last` 向前收集恰好一个 i64 值，允许 `i64.const`、`i32.const`、
/// 已知 i64 局部与已知 i32/i64 局部/i32/i64 参数（C12/C35 的 `--arg` 绑定
/// 或 C13–C19 的已知元组传播）的 `local.get`、已知不可变 i64/i32 全局的
/// `global.get`、0x7C..0x8A 的 i64 二元运算、0x6A..0x78 的 i32 二元运算、
/// 0x45..0x5A 的 i32/i64 比较、0xAC/0xAD 的 i32-to-i64 扩展与
/// 0xC2..0xC4 的 i64 有符号扩展。求值维护 i32/i64 两种栈类型：i32 叶子以
/// i32 入栈，i32 二元运算按 32 位环绕并只保留 0..2^31-1，i32 比较与 i64
/// 比较都产生 i32，扩展把 i32 转回 i64，i64 二元运算只取 i64。C38 起
/// 比较为真折叠为 1、为假为 0，`i32.eqz`/`i64.eqz` 对已知 0 给 1、对已知
/// 正数给 0。C39 起窗口可以包含对非计数器局部的 `local.set`/`local.tee`：
/// 写入的已知值在窗口内按局部类型重建，后续 `local.get` 读取该局部时优先
/// 取窗口内写入值；写入计数器 `forbidden_local`、类型不符或写入未知值时
/// 失败。窗口内出现其他操作码、越界索引、类型不符或负值结果时返回
/// -1；循环位置由调用方再拒绝 0，入口直线段的 i64 局部初值接受 0。
fn gc_run_i64_expression_value(
  instrs : Array[@wasm.Instr],
  last : Int32,
  local_kinds : Array[Int32],
  global_values : Array[Int64],
  i64_global_values : Array[Int64],
  i32_local_values : Array[Int64],
  i64_local_values : Array[Int64],
  forbidden_local : Int32,
  i64_results : Array[Int64],
) -> Int64 {
  let start = gc_run_i64_expression_start(instrs, last, i64_results)
  if start < 0 {
    return -1L
  }
  let stack : Array[Int64] = []
  let kinds : Array[Int32] = []
  let window_values : Array[Int64] = []
  let window_written : Array[Bool] = []
  let mut w = 0
  while w < local_kinds.length() {
    window_values.push(-1L)
    window_written.push(false)
    w = w + 1
  }
  let mut sp = 0
  let mut failed = false
  let mut k = start
  while k <= last && !failed {
    let op = instrs[k].opcode
    if op == 0x10 {
      let target = match instrs[k].imm {
        @wasm.Imm::Idx(value) => value
        _ => -1
      }
      let value = gc_run_direct_i64_result_at(i64_results, target)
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
    } else if op == 0x42 {
      match instrs[k].imm {
        @wasm.Imm::I64(value) => {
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
    } else if op == 0x41 {
      match instrs[k].imm {
        @wasm.Imm::I32(value) =>
          if value < 0 || value > 2147483647 {
            failed = true
          } else {
            let value64 = value.to_int64()
            if sp < stack.length() {
              stack[sp] = value64
            } else {
              stack.push(value64)
            }
            if sp < kinds.length() {
              kinds[sp] = 1
            } else {
              kinds.push(1)
            }
            sp = sp + 1
          }
        _ => failed = true
      }
    } else if op == 0x20 {
      match instrs[k].imm {
        @wasm.Imm::Idx(source) =>
          if source == forbidden_local ||
            source < 0 ||
            source >= local_kinds.length() ||
            source >= window_written.length() {
            failed = true
          } else if window_written[source] {
            let value = window_values[source]
            if value < 0L {
              failed = true
            } else {
              let kind = if local_kinds[source] == 0x7e { 0 } else { 1 }
              if sp < stack.length() {
                stack[sp] = value
              } else {
                stack.push(value)
              }
              if sp < kinds.length() {
                kinds[sp] = kind
              } else {
                kinds.push(kind)
              }
              sp = sp + 1
            }
          } else if local_kinds[source] == 0x7e {
            if source >= i64_local_values.length() ||
              i64_local_values[source] < 0L {
              failed = true
            } else {
              let value = i64_local_values[source]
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
          } else if local_kinds[source] == 0x7f {
            if source >= i32_local_values.length() ||
              i32_local_values[source] < 0L {
              failed = true
            } else {
              let value = i32_local_values[source]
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
          } else {
            failed = true
          }
        _ => failed = true
      }
    } else if op == 0x21 {
      match instrs[k].imm {
        @wasm.Imm::Idx(target) =>
          if target < 0 ||
            target >= local_kinds.length() ||
            target >= window_written.length() ||
            target == forbidden_local ||
            sp < 1 {
            failed = true
          } else {
            let local_kind = local_kinds[target]
            let value_kind = kinds[sp - 1]
            if (local_kind == 0x7e && value_kind != 0) ||
              (local_kind == 0x7f && value_kind != 1) ||
              (local_kind != 0x7e && local_kind != 0x7f) {
              failed = true
            } else {
              let value = stack[sp - 1]
              sp = sp - 1
              window_written[target] = true
              window_values[target] = value
            }
          }
        _ => failed = true
      }
    } else if op == 0x22 {
      match instrs[k].imm {
        @wasm.Imm::Idx(target) =>
          if target < 0 ||
            target >= local_kinds.length() ||
            target >= window_written.length() ||
            target == forbidden_local ||
            sp < 1 {
            failed = true
          } else {
            let local_kind = local_kinds[target]
            let value_kind = kinds[sp - 1]
            if (local_kind == 0x7e && value_kind != 0) ||
              (local_kind == 0x7f && value_kind != 1) ||
              (local_kind != 0x7e && local_kind != 0x7f) {
              failed = true
            } else {
              window_written[target] = true
              window_values[target] = stack[sp - 1]
            }
          }
        _ => failed = true
      }
    } else if op == 0x23 {
      match instrs[k].imm {
        @wasm.Imm::Idx(source) =>
          if source < 0 ||
            source >= i64_global_values.length() ||
            source >= global_values.length() {
            failed = true
          } else if i64_global_values[source] >= 0L {
            let value = i64_global_values[source]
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
          } else if global_values[source] >= 0L {
            let value = global_values[source]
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
        kinds[sp - 1] = 1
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
    } else if op == 0xAC || op == 0xAD {
      if sp < 1 || kinds[sp - 1] != 1 {
        failed = true
      } else {
        kinds[sp - 1] = 0
      }
    } else if op >= 0xC2 && op <= 0xC4 {
      if sp < 1 || kinds[sp - 1] != 0 {
        failed = true
      } else {
        stack[sp - 1] = gc_run_i64_sign_extend(op, stack[sp - 1])
      }
    } else if sp < 2 || kinds[sp - 1] != 0 || kinds[sp - 2] != 0 {
      failed = true
    } else {
      let b = stack[sp - 1]
      let a = stack[sp - 2]
      sp = sp - 1
      stack[sp - 1] = gc_run_i64_binop(op, a, b)
    }
    k = k + 1
  }
  if failed || sp != 1 || kinds[0] != 0 {
    return -1L
  }
  stack[0]
}
