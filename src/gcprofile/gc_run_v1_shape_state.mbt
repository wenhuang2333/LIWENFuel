///|
/// C77：入口直线段建立的常量局部。入口直线段内每一次针对同一局部的
/// `local.set`/`local.tee` 都求值出同一个非负常量与同一类型，且至少一次
/// 写入；窗口规则与 C74 相同（字面常量、纯数值运算与
/// `condition_i32`/`condition_i64` 给出的已知全局）。C78 起窗口的
/// `local.get` 叶子还可读取入口直线段内较早写入的常量局部：求值按指令
/// 顺序推进，每次写入后用该写入的已知值更新当前状态，后续窗口读取的是
/// 最近一次已执行写入的值；读取尚未写入或写入未知的局部保持未知。
/// C79 起，非参数且声明为 i32/i64 的局部以声明的零初值开始：入口窗口在
/// 首次写入之前读取它时得到 0，首个控制流指令的条件读取没有入口写入的
/// 此类局部时也得到 0；参数局部的初值来自调用实参，非整数局部与未声明
/// 的索引仍未知。入口写入都先于首个控制流指令执行，因此首个控制流指令
/// 的条件读取看到的该局部值就是此常量。返回按局部索引对齐的 i32/i64
/// 数组，未知为 -1。
fn gc_run_entry_local_values(
  instrs : Array[@wasm.Instr],
  condition_i32 : Array[Int64],
  condition_i64 : Array[Int64],
  local_kinds : Array[Int32],
  param_count : Int32,
  constant_i64_results : Array[Int64],
  calls : GcRunCallContext,
) -> (Array[Int64], Array[Int64]) {
  let entry_end = gc_run_first_control_index(instrs)
  let written : Array[Bool] = []
  let first_kinds : Array[Int32] = []
  let first_i32 : Array[Int64] = []
  let first_i64 : Array[Int64] = []
  let state_kinds : Array[Int32] = []
  let state_i32 : Array[Int64] = []
  let state_i64 : Array[Int64] = []
  let conflicts : Array[Bool] = []
  let mut init = 0
  while init < local_kinds.length() {
    written.push(false)
    first_kinds.push(-1)
    first_i32.push(-1L)
    first_i64.push(-1L)
    conflicts.push(false)
    if init >= param_count && local_kinds[init] == 0x7f {
      state_kinds.push(1)
      state_i32.push(0L)
      state_i64.push(-1L)
    } else if init >= param_count && local_kinds[init] == 0x7e {
      state_kinds.push(0)
      state_i32.push(-1L)
      state_i64.push(0L)
    } else {
      state_kinds.push(-1)
      state_i32.push(-1L)
      state_i64.push(-1L)
    }
    init = init + 1
  }
  let mut w = 0
  while w < entry_end {
    let op = instrs[w].opcode
    if op == 0x21 || op == 0x22 {
      match instrs[w].imm {
        @wasm.Imm::Idx(target) =>
          if target >= 0 {
            while written.length() <= target {
              written.push(false)
              first_kinds.push(-1)
              first_i32.push(-1L)
              first_i64.push(-1L)
              state_kinds.push(-1)
              state_i32.push(-1L)
              state_i64.push(-1L)
              conflicts.push(false)
            }
            written[target] = true
            let (value, kind) = gc_run_literal_window_value(
              instrs, w, state_i32, state_i64, condition_i32, condition_i64, constant_i64_results,
              calls,
            )
            if value < 0L || kind < 0 || kind > 1 {
              conflicts[target] = true
              state_kinds[target] = -1
              state_i32[target] = -1L
              state_i64[target] = -1L
            } else {
              if first_kinds[target] < 0 {
                first_kinds[target] = kind
                if kind == 1 {
                  first_i32[target] = value
                } else {
                  first_i64[target] = value
                }
              } else if first_kinds[target] != kind {
                conflicts[target] = true
              } else if kind == 1 && first_i32[target] != value {
                conflicts[target] = true
              } else if kind == 0 && first_i64[target] != value {
                conflicts[target] = true
              }
              state_kinds[target] = kind
              if kind == 1 {
                state_i32[target] = value
                state_i64[target] = -1L
              } else {
                state_i64[target] = value
                state_i32[target] = -1L
              }
            }
          }
        _ => ()
      }
    }
    w = w + 1
  }
  let result_i32 : Array[Int64] = []
  let result_i64 : Array[Int64] = []
  let mut q = 0
  while q < written.length() {
    if written[q] && !conflicts[q] {
      result_i32.push(first_i32[q])
      result_i64.push(first_i64[q])
    } else if !written[q] &&
      q < local_kinds.length() &&
      q >= param_count &&
      local_kinds[q] == 0x7f {
      result_i32.push(0L)
      result_i64.push(-1L)
    } else if !written[q] &&
      q < local_kinds.length() &&
      q >= param_count &&
      local_kinds[q] == 0x7e {
      result_i32.push(-1L)
      result_i64.push(0L)
    } else {
      result_i32.push(-1L)
      result_i64.push(-1L)
    }
    q = q + 1
  }
  (result_i32, result_i64)
}

///|
/// C72：函数体内的条件常量局部。入口直线段是首个控制流指令（0x00、
/// 0x02..0x0F、0x12..0x15）之前的前缀。C74 起判定规则为：局部在入口
/// 直线段内至少有一次 `local.set`/`local.tee`，且函数体内每一次针对该
/// 局部的写入，其紧邻的纯字面表达式窗口都求值出同一个非负常量与同一
/// 类型。入口写入先于任何控制流条件执行（条件本身就是控制流指令）；此后
/// 即使分支或循环体再次写入，值也不变，因此所有条件读取都看到该常量。
/// 写入窗口见 `gc_run_literal_window_value`：可含字面常量、纯数值运算与
/// `condition_i32`/`condition_i64` 给出的已知全局，但不读取其他局部；
/// C92 起窗口内的直接调用按 `constant_i64_results` 读取常量来源的已知结果。
/// 只把 `reachable` 为真的写入计入“全部写入”：C76 起可达映射由已知字面
/// 条件（条件窗口与条件全局）给出，C77 起首个控制流指令的条件还可读取
/// `entry_i32`/`entry_i64` 给出的入口常量局部；未执行臂中的异值或未知
/// 窗口写入不参与判定。没有入口写入的局部仍保持未知，但 C75 起：若
/// 函数首个控制流指令是 void `if`/`else`、两臂均为直线型，则按首分支条件
/// 的实际执行路径建立：条件为真（1）时只要求 then 臂（含无 `else` 的跳过
/// 路径）；条件为假（0）时只要求含 `else` 的 else 臂；条件未知时仍要求
/// 两臂都写入。该局部的 `local.get` 还必须全部出现在 `if` 的 `end` 之后，
/// 因为 Wasm 局部以 0 初始化而本规则不建模零初始化，`end` 之前的读取可能
/// 先于写入。C79 起，函数体内从未被写入、非参数且声明为 i32/i64 的局部
/// 以声明的零初值为常量：它在任何位置读取都是 0，不受 `end` 前读取限制
/// 影响。C80 起写入不再一律使该规则失效：只要每一次条件可达的写入都折叠
/// 出同一类型与声明的非负常量 0，或者针对该局部的写入全部条件不可达，
/// 读取仍是 0——写入前读到声明的零初值，写入后读到折叠的 0，两者相同；
/// 任一可达写入未知、异值或类型不符时保持未知。参数局部的初值来自调用
/// 实参，非整数局部仍未知。返回按局部索引对齐的 i32/i64 已知值数组，
/// 未知为 -1。
fn gc_run_stable_local_values(
  instrs : Array[@wasm.Instr],
  condition_i32 : Array[Int64],
  condition_i64 : Array[Int64],
  entry_i32 : Array[Int64],
  entry_i64 : Array[Int64],
  reachable : Array[Bool],
  local_kinds : Array[Int32],
  param_count : Int32,
  constant_i64_results : Array[Int64],
  calls : GcRunCallContext,
) -> (Array[Int64], Array[Int64]) {
  let n = instrs.length()
  let entry_end = gc_run_first_control_index(instrs)
  let written : Array[Bool] = []
  let mut j = 0
  while j < n {
    let op = instrs[j].opcode
    if op == 0x21 || op == 0x22 {
      match instrs[j].imm {
        @wasm.Imm::Idx(target) =>
          if target >= 0 {
            while written.length() <= target {
              written.push(false)
            }
            written[target] = true
          }
        _ => ()
      }
    }
    j = j + 1
  }
  while written.length() < local_kinds.length() {
    written.push(false)
  }
  let stable_i32 : Array[Int64] = []
  let stable_i64 : Array[Int64] = []
  let conflicts : Array[Bool] = []
  let entry_written : Array[Bool] = []
  let kinds : Array[Int32] = []
  let mut l = 0
  while l < written.length() {
    stable_i32.push(-1L)
    stable_i64.push(-1L)
    conflicts.push(false)
    entry_written.push(false)
    kinds.push(-1)
    l = l + 1
  }
  let no_stable_i32 : Array[Int64] = []
  let no_stable_i64 : Array[Int64] = []
  let mut w = 0
  while w < n {
    let op = instrs[w].opcode
    if op == 0x21 || op == 0x22 {
      match instrs[w].imm {
        @wasm.Imm::Idx(target) =>
          if target >= 0 &&
            target < written.length() &&
            w < reachable.length() &&
            reachable[w] {
            if w < entry_end {
              entry_written[target] = true
            }
            let (value, kind) = gc_run_literal_window_value(
              instrs, w, no_stable_i32, no_stable_i64, condition_i32, condition_i64,
              constant_i64_results, calls,
            )
            if value < 0L || kind < 0 || kind > 1 {
              conflicts[target] = true
            } else if kinds[target] < 0 {
              kinds[target] = kind
              if kind == 1 {
                stable_i32[target] = value
              } else {
                stable_i64[target] = value
              }
            } else if kinds[target] != kind {
              conflicts[target] = true
            } else if kind == 1 && stable_i32[target] != value {
              conflicts[target] = true
            } else if kind == 0 && stable_i64[target] != value {
              conflicts[target] = true
            }
          }
        _ => ()
      }
    }
    w = w + 1
  }
  let mut first_if_else = -1
  let mut first_if_end = -1
  let mut first_if_cond = -1L
  if entry_end < n && instrs[entry_end].opcode == 0x04 {
    let (merge_else, merge_end) = gc_run_if_merge_layout(instrs, entry_end)
    first_if_else = merge_else
    first_if_end = merge_end
    if merge_end >= 0 {
      first_if_cond = gc_run_literal_condition(
        instrs, entry_end, entry_i32, entry_i64, condition_i32, condition_i64, constant_i64_results,
        calls,
      )
    }
  }
  let mut q = 0
  while q < written.length() {
    let mut established = entry_written[q]
    if !established &&
      first_if_end >= 0 &&
      !gc_run_local_read_before(instrs, first_if_end, q) {
      let then_hi = if first_if_else >= 0 {
        first_if_else
      } else {
        first_if_end
      }
      let then_writes = gc_run_local_written_between(
        instrs,
        entry_end + 1,
        then_hi,
        q,
        reachable,
      )
      let else_writes = first_if_else >= 0 &&
        gc_run_local_written_between(
          instrs,
          first_if_else + 1,
          first_if_end,
          q,
          reachable,
        )
      if first_if_cond == 1L {
        established = then_writes
      } else if first_if_cond == 0L {
        established = first_if_else >= 0 && else_writes
      } else {
        established = first_if_else >= 0 && then_writes && else_writes
      }
    }
    let zero_stable = !conflicts[q] &&
      q < local_kinds.length() &&
      q >= param_count &&
      (
        kinds[q] < 0 ||
        (local_kinds[q] == 0x7f && kinds[q] == 1 && stable_i32[q] == 0L) ||
        (local_kinds[q] == 0x7e && kinds[q] == 0 && stable_i64[q] == 0L)
      )
    if (conflicts[q] || !established) && !zero_stable {
      stable_i32[q] = -1L
      stable_i64[q] = -1L
    }
    if zero_stable {
      if local_kinds[q] == 0x7f {
        stable_i32[q] = 0L
        stable_i64[q] = -1L
      } else if local_kinds[q] == 0x7e {
        stable_i32[q] = -1L
        stable_i64[q] = 0L
      }
    }
    q = q + 1
  }
  (stable_i32, stable_i64)
}

///|
/// C59：按结构化控制边界标记每条指令是否可能执行计算。函数入口视为可达；
/// `block`/`loop`/`if` 记录进入时的可达性，`else` 与 `end` 恢复到该层进入
/// 时的可达性。`unreachable`、`br`、`br_table`、`return`、`return_call`、
/// `return_call_indirect` 与 `return_call_ref` 之后的同层指令不可达。
/// C60 起，`if`（0x04）按已知条件收窄两臂：条件为 0 时 then 臂不可达，
/// 条件非 0 时 else 臂不可达；C61 起 `br_if`（0x0D）条件已知非 0 时，
/// 同层后续指令不可达（分支必然发生）。C62 起条件不再限于紧邻的
/// `i32.const`，还可以是 `i32.eqz`、0x46..0x4F 的 i32 比较与 0x6A..0x78
/// 的 i32 二元运算组成的自闭合字面窗口；C63 起窗口还接受 `i64.const`、
/// `i64.eqz`、0x51..0x5A 的 i64 比较、0x7C..0x8A 的 i64 二元运算、
/// 0xAC/0xAD 的类型扩展与 0xC2..0xC4 的 i64 有符号扩展组成的 i64
/// 子表达式，最终条件仍须为 i32；C64 起窗口还可读取
/// `condition_i32`/`condition_i64` 中的不可变字面初始化定义全局值。
/// C72 起，条件窗口还可读取 `stable_i32`/`stable_i64` 给出的本函数入口
/// 常量局部值（见 `gc_run_stable_local_values`），其他局部读取仍未知。
/// C92 起条件窗口内的直接调用读取 `constant_i64_results` 给出的常量来源
/// 已知结果，未知调用的条件仍未知。
/// 条件为 0 或未知时两臂/后续指令仍按进入状态可达。未识别的操作码保持
/// 当前状态，因此只会多算可达，不会漏算可达指令。四个数组为空时与 C63
/// 完全一致（`global.get` 与 `local.get` 叶子一律未知）。
/// C77 起可只在 `first_at` 下标处改用 `first_i32`/`first_i64` 求值条件：
/// 该下标是入口直线段的终点，其条件窗口完全位于入口，入口常量局部在此
/// 仍有效；其他下标的条件仍用 `stable_i32`/`stable_i64`。
fn gc_run_reachable_instrs_at(
  instrs : Array[@wasm.Instr],
  stable_i32 : Array[Int64],
  stable_i64 : Array[Int64],
  condition_i32 : Array[Int64],
  condition_i64 : Array[Int64],
  first_at : Int32,
  first_i32 : Array[Int64],
  first_i64 : Array[Int64],
  constant_i64_results : Array[Int64],
  calls : GcRunCallContext,
) -> Array[Bool] {
  let n = instrs.length()
  let reachable : Array[Bool] = []
  let mut i = 0
  while i < n {
    reachable.push(false)
    i = i + 1
  }
  let entry : Array[Bool] = []
  let then_live : Array[Bool] = []
  let else_live : Array[Bool] = []
  let mut live = true
  let mut k = 0
  while k < n {
    let op = instrs[k].opcode
    reachable[k] = live
    if op == 0x02 || op == 0x03 {
      entry.push(live)
      then_live.push(live)
      else_live.push(live)
    } else if op == 0x04 {
      entry.push(live)
      let (at_i32, at_i64) = if k == first_at {
        (first_i32, first_i64)
      } else {
        (stable_i32, stable_i64)
      }
      let condition = gc_run_literal_condition(
        instrs, k, at_i32, at_i64, condition_i32, condition_i64, constant_i64_results,
        calls,
      )
      if condition == 0L {
        then_live.push(false)
        else_live.push(live)
        live = false
      } else if condition == 1L {
        then_live.push(live)
        else_live.push(false)
      } else {
        then_live.push(live)
        else_live.push(live)
      }
    } else if op == 0x05 {
      if else_live.length() > 0 {
        live = else_live[else_live.length() - 1]
      } else {
        live = false
      }
    } else if op == 0x0B {
      if entry.length() > 0 {
        let was_live = entry[entry.length() - 1]
        let _ = entry.pop()
        let _ = then_live.pop()
        let _ = else_live.pop()
        live = was_live
      } else {
        live = false
      }
    } else if op == 0x0D {
      let (at_i32, at_i64) = if k == first_at {
        (first_i32, first_i64)
      } else {
        (stable_i32, stable_i64)
      }
      if gc_run_literal_condition(
          instrs, k, at_i32, at_i64, condition_i32, condition_i64, constant_i64_results,
          calls,
        ) ==
        1L {
        live = false
      }
    } else if op == 0x00 ||
      op == 0x0C ||
      op == 0x0E ||
      op == 0x0F ||
      op == 0x12 ||
      op == 0x13 ||
      op == 0x15 {
      live = false
    }
    k = k + 1
  }
  reachable
}

///|
/// C59：按结构化控制边界标记每条指令是否可能执行计算；不带 C77 的入口
/// 首条件覆盖，等价于 `first_at = -1` 的 `gc_run_reachable_instrs_at`。
/// 这里没有模块上下文，C92 的常量来源调用结果传空数组：条件窗口内的
/// 直接调用保持未知。
fn gc_run_reachable_instrs(
  instrs : Array[@wasm.Instr],
  stable_i32 : Array[Int64],
  stable_i64 : Array[Int64],
  condition_i32 : Array[Int64],
  condition_i64 : Array[Int64],
) -> Array[Bool] {
  gc_run_reachable_instrs_at(
    instrs,
    stable_i32,
    stable_i64,
    condition_i32,
    condition_i64,
    -1,
    stable_i32,
    stable_i64,
    [],
    gc_run_empty_call_context(),
  )
}

///|
/// C46：把循环体前缀中下标 `w` 的 `local.set`/`local.tee` 应用到状态。
/// 参数、写过的参数与非 i32/i64 局部写入后保持未知；i32 局部按
/// `gc_run_value_at`、i64 局部按纯 i64 窗口求值。
fn gc_run_loop_prefix_write(
  instrs : Array[@wasm.Instr],
  w : Int32,
  local_kinds : Array[Int32],
  param_count : Int32,
  i32_state : Array[Int64],
  i64_state : Array[Int64],
  global_values : Array[Int64],
  i64_global_values : Array[Int64],
  i64_results : Array[Int64],
  written : Array[Bool],
) -> Unit {
  if w <= 0 {
    return
  }
  let op = instrs[w].opcode
  if op != 0x21 && op != 0x22 {
    return
  }
  match instrs[w].imm {
    @wasm.Imm::Idx(target) =>
      if target >= 0 && target < local_kinds.length() {
        written[target] = true
        if target < param_count {
          i32_state[target] = -1L
          i64_state[target] = -1L
        } else if local_kinds[target] == 0x7f {
          let value = gc_run_value_at(instrs, w - 1, i32_state)
          i32_state[target] = if value >= 0L { value } else { -1L }
          i64_state[target] = -1L
        } else if local_kinds[target] == 0x7e {
          let value = gc_run_i64_expression_value(
            instrs,
            w - 1,
            local_kinds,
            global_values,
            i64_global_values,
            i32_state,
            i64_state,
            -1,
            i64_results,
          )
          i64_state[target] = if value >= 0L { value } else { -1L }
          i32_state[target] = -1L
        } else {
          i32_state[target] = -1L
          i64_state[target] = -1L
        }
      }
    _ => ()
  }
}

///|
/// C47：循环体前缀不允许的结构控制除 void `if` 外都使扫描失败：`block`、
/// `loop`、`else`、`end`、分支、跳转、尾/间接/函数引用调用与尾调用环。
fn gc_run_loop_prefix_op_forbidden(op : Int32) -> Bool {
  (op >= 0x02 && op <= 0x03) ||
  op == 0x05 ||
  (op >= 0x0B && op <= 0x0F) ||
  (op >= 0x11 && op <= 0x15) ||
  op == 0xD5 ||
  op == 0xD6
}

///|
/// C47：检查循环体前缀的嵌套 void `if` 形状。每个 `if` 的匹配 `end` 必须
/// 位于当前范围之内；范围顶层最多一个 `else`；臂内允许继续嵌套 void `if`，
/// 其他结构控制、分支与跳转拒绝。深度超过 64 时 fail-closed 返回 false。
fn gc_run_loop_prefix_shape_ok(
  instrs : Array[@wasm.Instr],
  start : Int32,
  end : Int32,
  open_ends : Array[Int32],
  depth : Int32,
) -> Bool {
  if depth > 64 {
    return false
  }
  let mut q = start
  while q < end {
    let op = instrs[q].opcode
    if op == 0x04 {
      let e = open_ends[q]
      if e <= q || e >= end {
        return false
      }
      let mut else_at = -1
      let mut r = q + 1
      while r < e {
        let ro = instrs[r].opcode
        if ro == 0x04 {
          let re = open_ends[r]
          if re <= r || re >= e {
            return false
          }
          r = re + 1
        } else if ro == 0x05 {
          if else_at >= 0 {
            return false
          }
          else_at = r
          r = r + 1
        } else if gc_run_loop_prefix_op_forbidden(ro) {
          return false
        } else {
          r = r + 1
        }
      }
      let then_end = if else_at >= 0 { else_at } else { e }
      if !gc_run_loop_prefix_shape_ok(
          instrs,
          q + 1,
          then_end,
          open_ends,
          depth + 1,
        ) {
        return false
      }
      if else_at >= 0 &&
        !gc_run_loop_prefix_shape_ok(
          instrs,
          else_at + 1,
          e,
          open_ends,
          depth + 1,
        ) {
        return false
      }
      q = e + 1
    } else if gc_run_loop_prefix_op_forbidden(op) {
      return false
    } else {
      q = q + 1
    }
  }
  true
}

///|
/// C46/C47：把一个 void `if` 的两臂状态合并到汇合前状态。两臂都写同一
/// 局部且值相同则采用该值；无 `else` 时 then 臂未写或写入汇合前相同值则
/// 保留原值；其余情况置为未知。
fn gc_run_loop_prefix_merge(
  local_kinds : Array[Int32],
  base_i32 : Array[Int64],
  base_i64 : Array[Int64],
  then_i32 : Array[Int64],
  then_i64 : Array[Int64],
  then_written : Array[Bool],
  else_i32 : Array[Int64],
  else_i64 : Array[Int64],
  else_written : Array[Bool],
  has_else : Bool,
) -> (Array[Int64], Array[Int64]) {
  let merged_i32 = gc_run_copy_values(base_i32)
  let merged_i64 = gc_run_copy_values(base_i64)
  let mut t = 0
  while t < local_kinds.length() {
    let kind = local_kinds[t]
    if kind == 0x7f {
      let tw = then_written[t]
      let ew = else_written[t]
      if !tw && !ew {
        ()
      } else if has_else {
        if tw && ew && then_i32[t] >= 0L && then_i32[t] == else_i32[t] {
          merged_i32[t] = then_i32[t]
        } else {
          merged_i32[t] = -1L
        }
      } else if !tw || (then_i32[t] >= 0L && then_i32[t] == base_i32[t]) {
        ()
      } else {
        merged_i32[t] = -1L
      }
      merged_i64[t] = -1L
    } else if kind == 0x7e {
      let tw = then_written[t]
      let ew = else_written[t]
      if !tw && !ew {
        ()
      } else if has_else {
        if tw && ew && then_i64[t] >= 0L && then_i64[t] == else_i64[t] {
          merged_i64[t] = then_i64[t]
        } else {
          merged_i64[t] = -1L
        }
      } else if !tw || (then_i64[t] >= 0L && then_i64[t] == base_i64[t]) {
        ()
      } else {
        merged_i64[t] = -1L
      }
      merged_i32[t] = -1L
    } else if then_written[t] || else_written[t] {
      merged_i32[t] = -1L
      merged_i64[t] = -1L
    }
    t = t + 1
  }
  (merged_i32, merged_i64)
}

///|
/// C47：递归重放循环体前缀的一个范围，返回范围末状态与写过的局部集合。
/// 遇到 void `if` 时递归重放两臂，再按同值规则合并；嵌套 `if` 按
/// `open_ends` 跳过，因此多层汇合可以逐层生效。
fn gc_run_loop_prefix_range(
  instrs : Array[@wasm.Instr],
  start : Int32,
  end : Int32,
  local_kinds : Array[Int32],
  param_count : Int32,
  base_i32 : Array[Int64],
  base_i64 : Array[Int64],
  global_values : Array[Int64],
  i64_global_values : Array[Int64],
  i64_results : Array[Int64],
  open_ends : Array[Int32],
) -> (Array[Int64], Array[Int64], Array[Bool]) {
  let n = local_kinds.length()
  let written = Array::make(n, false)
  let mut i32_state = gc_run_copy_values(base_i32)
  let mut i64_state = gc_run_copy_values(base_i64)
  let mut w = start
  while w < end {
    let op = instrs[w].opcode
    if op == 0x04 {
      let e = open_ends[w]
      let mut else_at = -1
      let mut q = w + 1
      while q < e {
        let qo = instrs[q].opcode
        if qo == 0x04 {
          q = open_ends[q] + 1
        } else {
          if qo == 0x05 {
            else_at = q
          }
          q = q + 1
        }
      }
      let then_end = if else_at >= 0 { else_at } else { e }
      let (then_i32, then_i64, then_written) = gc_run_loop_prefix_range(
        instrs,
        w + 1,
        then_end,
        local_kinds,
        param_count,
        i32_state,
        i64_state,
        global_values,
        i64_global_values,
        i64_results,
        open_ends,
      )
      let (else_i32, else_i64, else_written) = if else_at >= 0 {
        gc_run_loop_prefix_range(
          instrs,
          else_at + 1,
          e,
          local_kinds,
          param_count,
          i32_state,
          i64_state,
          global_values,
          i64_global_values,
          i64_results,
          open_ends,
        )
      } else {
        (
          gc_run_copy_values(i32_state),
          gc_run_copy_values(i64_state),
          Array::make(n, false),
        )
      }
      let (merged_i32, merged_i64) = gc_run_loop_prefix_merge(
        local_kinds,
        i32_state,
        i64_state,
        then_i32,
        then_i64,
        then_written,
        else_i32,
        else_i64,
        else_written,
        else_at >= 0,
      )
      i32_state = merged_i32
      i64_state = merged_i64
      let mut t = 0
      while t < n {
        if then_written[t] || else_written[t] {
          written[t] = true
        }
        t = t + 1
      }
      w = e + 1
    } else {
      gc_run_loop_prefix_write(
        instrs, w, local_kinds, param_count, i32_state, i64_state, global_values,
        i64_global_values, i64_results, written,
      )
      w = w + 1
    }
  }
  (i32_state, i64_state, written)
}

///|
/// C45/C46/C47：直接调用点被至少一层 `loop` 包围，且从最内层循环头到
/// 调用点的指令为直线型或由嵌套 void `if`/`else` 臂组成的汇合前缀时，
/// 重建调用点的 i32/i64 局部已知值。循环体任意位置的写入都是循环携带值，
/// 先在循环头处失效；随后按前缀的写入顺序恢复。C46 起 void `if`/`else`
/// 两臂对同一局部写入相同已知值时在汇合点采用该值；无 `else` 的 void `if`
/// 在条件为假时保留汇合前的值，只有 then 臂写入该相同值才合并。C47 起
/// 汇合可以嵌套在多级 void `if` 中。参数一旦被写入即保持未观测。返回空
/// 数组表示调用点不在可分析的循环体前缀内。
fn gc_run_loop_prefix_values(
  instrs : Array[@wasm.Instr],
  call_index : Int32,
  local_kinds : Array[Int32],
  param_count : Int32,
  caller_values : Array[Int64],
  caller_i64_values : Array[Int64],
  global_values : Array[Int64],
  i64_global_values : Array[Int64],
  i64_results : Array[Int64],
  open_ends : Array[Int32],
) -> (Array[Int64], Array[Int64]) {
  let mut innermost = -1
  let mut k = 0
  while k < call_index {
    if instrs[k].opcode == 0x03 && open_ends[k] > call_index {
      innermost = k
    }
    k = k + 1
  }
  if innermost < 0 {
    return ([], [])
  }
  if !gc_run_loop_prefix_shape_ok(
      instrs,
      innermost + 1,
      call_index,
      open_ends,
      0,
    ) {
    return ([], [])
  }
  let i32_state = gc_run_copy_values(caller_values)
  let i64_state = gc_run_copy_values(caller_i64_values)
  let mut h = 0
  while h < call_index {
    if instrs[h].opcode == 0x03 && open_ends[h] > call_index {
      let mut w = h + 1
      while w < open_ends[h] {
        let op = instrs[w].opcode
        if op == 0x21 || op == 0x22 {
          match instrs[w].imm {
            @wasm.Imm::Idx(target) =>
              if target >= 0 && target < local_kinds.length() {
                i32_state[target] = -1L
                i64_state[target] = -1L
              }
            _ => ()
          }
        }
        w = w + 1
      }
    }
    h = h + 1
  }
  let (prefix_i32, prefix_i64, _) = gc_run_loop_prefix_range(
    instrs,
    innermost + 1,
    call_index,
    local_kinds,
    param_count,
    i32_state,
    i64_state,
    global_values,
    i64_global_values,
    i64_results,
    open_ends,
  )
  (prefix_i32, prefix_i64)
}

///|
/// 导出函数在该次调用中的已知参数值：C38 起 i32 参数取 0..2^31-1，i64
/// 参数取 0..2^63-1。数组按参数索引排列，-1 表示未知或不在支持域内
/// （非整数、缺失、非十进制或越界）。0 可以参与比较、算术与调用点传播，
/// 但用作循环初值或上界的位置仍由循环分析按未知拒绝。
fn gc_run_known_params(
  graph : @wasm.GcTypeGraph,
  m : @wasm.Module,
  body_index : Int32,
  arguments : Array[String],
) -> Array[Int64] {
  let kinds = gc_run_param_kinds(graph, m, body_index)
  let values : Array[Int64] = []
  let mut i = 0
  while i < kinds.length() {
    let mut value = -1L
    if i < arguments.length() {
      match gc_run_parse_i64(arguments[i]) {
        Some(parsed) =>
          if kinds[i] == 0x7f && parsed >= 0L && parsed <= 2147483647L {
            value = parsed
          } else if kinds[i] == 0x7e &&
            parsed >= 0L &&
            parsed <= 9223372036854775807L {
            value = parsed
          }
        None => ()
      }
    }
    values.push(value)
    i = i + 1
  }
  values
}

///|
/// 实参窗口内一条指令的栈效果：(弹出, 压入)。`i32.const`、`i64.const`、
/// `local.get` 与 `global.get` 净压入一个值；`local.set` 净弹出一个值；
/// `local.tee` 弹出并压回同一个值；`i32.add` 到 `i32.rotr`（0x6A..0x78）
/// 的全部 i32 二元运算与 0x46..0x4F 的 i32 比较、`i64.add` 到 `i64.rotr`
/// （0x7C..0x8A）的全部 i64 二元运算与 0x51..0x5A 的 i64 比较弹两个压一个；
/// `i32.eqz`（0x45）、`i64.eqz`（0x50）、`i64.extend_i32_s/u`（0xAC/0xAD）
/// 与 `i64.extend8_s` 到 `i64.extend32_s`（0xC2..0xC4）弹一个压一个。
/// 其他操作码返回 (-1, -1)，表示不能作为实参窗口的一部分。
fn gc_run_arg_window_effect(op : Int32) -> (Int32, Int32) {
  if op == 0x41 || op == 0x42 || op == 0x20 || op == 0x23 {
    (0, 1)
  } else if op == 0x21 {
    (1, 0)
  } else if op == 0x22 ||
    op == 0x45 ||
    op == 0x50 ||
    op == 0xAC ||
    op == 0xAD ||
    (op >= 0xC2 && op <= 0xC4) {
    (1, 1)
  } else if (op >= 0x46 && op <= 0x4F) ||
    (op >= 0x51 && op <= 0x5A) ||
    (op >= 0x6A && op <= 0x78) ||
    (op >= 0x7C && op <= 0x8A) {
    (2, 1)
  } else {
    (-1, -1)
  }
}

///|
/// i32 运算结果按 32 位环绕后只保留 0..2^31-1 的已知值；负值或大于
/// 2^31-1 的结果记为未知（-1）。C38 起已知值域包含 0：0 可以参与比较与
/// 算术并作为实参，但用作循环初值或上界的位置仍由循环分析按未知拒绝。
fn gc_run_wrap_i32(value : Int64) -> Int64 {
  let wrapped = value & 0xFFFFFFFFL
  if wrapped >= 0L && wrapped <= 2147483647L {
    wrapped
  } else {
    -1L
  }
}

///|
/// 模块全局索引空间的逐项已知 i32 值。导入全局没有初始化表达式，记为未知；
/// 定义全局按原始条目解析，只有不可变且初始化表达式恰为
/// `i32.const 0..2^31-1` 时才是已知值。索引顺序与 wasm 的全局索引空间
/// 一致：先导入，后定义。
fn gc_run_known_global_values(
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
    values.push(gc_run_global_entry_value(entry, allow_mutable))
    defined = defined + 1
  }
  values
}
