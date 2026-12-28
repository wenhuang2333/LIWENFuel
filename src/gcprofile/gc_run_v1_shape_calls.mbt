///|
/// 实参窗口求值的类型化栈槽：在 `sp` 处压入 `kind`（0 表示 i64、1 表示
/// i32）的 `value`，返回新的栈深。
fn gc_run_slot_push(
  stack : Array[Int64],
  kinds : Array[Int32],
  sp : Int32,
  kind : Int32,
  value : Int64,
) -> Int32 {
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
  sp + 1
}

///|
/// 直接调用点传入的逐参数已知实参元组。先从调用指令向前按栈效果确定
/// 实参窗口，再从窗口起点正向解释白名单指令，按槽位类型分别求值：
/// i32 槽位接受 `i32.const`（0..2^31-1）、调用方已知 i32 局部的
/// `local.get`、已知不可变 i32 全局的 `global.get`、0x6A..0x78 的 i32
/// 二元运算与 0x45..0x4F 的 i32 比较；i64 槽位接受 `i64.const`
/// （0..2^63-1）、已知 i64 局部的 `local.get`、已知不可变 i64 全局、
/// 0x7C..0x8A 的 i64 二元运算、0x51..0x5A 的 i64 比较、0xAC/0xAD 的
/// i32-to-i64 扩展与 0xC2..0xC4 的有符号扩展。`local.tee` 压回同类型
/// 槽位，`local.set` 弹出。C20 起单参数与多参数共用这一窗口规则；C21、
/// C22 与 C25 扩展了 i32 运算、全局与比较；C37 起窗口按被调函数参数类型
/// 求值 i64 槽位，允许 i32 与 i64 混合的实参元组；C38 起已知值域包含 0，
/// 假比较与 `i32.eqz`/`i64.eqz` 得到已知 0，零值实参按已知元组传播。
/// 每个槽位类型必须与参数类型一致，值须落在各自的已知值域（i32 取
/// 0..2^31-1，i64 取 0..2^63-1）；窗口内的任何其他操作码、栈下溢或未知值
/// 都使整个元组保持未观测。C43 起非参数局部的 `local.get` 只要求该局部的
/// 最后一次写入位于读取之前，因此入口直线段多次写入与 C41/C42 汇合得到的
/// 已知值都可以作为实参；读取之后仍有写入（包括循环体内写入）时保持
/// 未观测，避免把晚写入的值用在更早的读取上。C45 起循环体内的调用点按
/// `dominance` 模式读取局部：循环体任意位置写入的局部先按跨迭代失效，
/// 再由循环头到调用的直线前缀写入重新建立，前缀内读取之后仍有写入时保持
/// 未观测；C46 起直线前缀中的 void `if`/`else` 按两臂同值汇合恢复局部，
/// 无 `else` 时只有 then 臂写入相同值才保留汇合前的值；C47 起汇合可以
/// 嵌套在多级 void `if` 中。
fn gc_run_call_arguments(
  instrs : Array[@wasm.Instr],
  call_index : Int32,
  param_kinds : Array[Int32],
  caller_param_kinds : Array[Int32],
  local_kinds : Array[Int32],
  caller_values : Array[Int64],
  caller_i64_values : Array[Int64],
  global_values : Array[Int64],
  i64_global_values : Array[Int64],
  i64_results : Array[Int64],
  dominance : Bool,
  dominance_i32 : Array[Int64],
  dominance_i64 : Array[Int64],
) -> Array[Int64] {
  let arity = param_kinds.length()
  let arguments : Array[Int64] = []
  if arity <= 0 || call_index <= 0 {
    return arguments
  }
  let start = gc_run_argument_window_start(
    instrs, call_index, arity, i64_results,
  )
  if start < 0 {
    return arguments
  }
  let caller_params = caller_param_kinds.length()
  let write_at : Array[Int32] = []
  let mut w = 0
  while w < local_kinds.length() {
    write_at.push(-1)
    w = w + 1
  }
  let mut wi = 0
  while wi < instrs.length() {
    let op = instrs[wi].opcode
    if op == 0x21 || op == 0x22 {
      match instrs[wi].imm {
        @wasm.Imm::Idx(target) =>
          if target >= 0 && target < write_at.length() {
            write_at[target] = wi
          }
        _ => ()
      }
    }
    wi = wi + 1
  }
  let last_write : Array[Int32] = []
  let mut lw = 0
  while lw < local_kinds.length() {
    last_write.push(-1)
    lw = lw + 1
  }
  lw = start
  while lw < call_index {
    let op = instrs[lw].opcode
    if op == 0x21 || op == 0x22 {
      match instrs[lw].imm {
        @wasm.Imm::Idx(target) =>
          if target >= 0 && target < last_write.length() {
            last_write[target] = lw
          }
        _ => ()
      }
    }
    lw = lw + 1
  }
  let stack : Array[Int64] = []
  let kinds : Array[Int32] = []
  let mut sp = 0
  let mut failed = false
  let mut i = start
  while i < call_index && !failed {
    let op = instrs[i].opcode
    if op == 0x10 {
      let target = match instrs[i].imm {
        @wasm.Imm::Idx(value) => value
        _ => -1
      }
      let value = gc_run_direct_i64_result_at(i64_results, target)
      if value < 0L {
        failed = true
      } else {
        sp = gc_run_slot_push(stack, kinds, sp, 0, value)
      }
    } else if op == 0x41 {
      let value = match instrs[i].imm {
        @wasm.Imm::I32(value) =>
          if value >= 0 && value <= 2147483647 {
            value.to_int64()
          } else {
            -1L
          }
        _ => -1L
      }
      sp = gc_run_slot_push(stack, kinds, sp, 1, value)
    } else if op == 0x42 {
      let value = match instrs[i].imm {
        @wasm.Imm::I64(value) => value
        _ => -1L
      }
      sp = gc_run_slot_push(stack, kinds, sp, 0, value)
    } else if op == 0x20 {
      match instrs[i].imm {
        @wasm.Imm::Idx(source) =>
          if source < 0 || source >= local_kinds.length() {
            failed = true
          } else {
            let kind = local_kinds[source]
            let mut value = -1L
            let mut usable = false
            if dominance {
              if kind == 0x7f {
                if source < dominance_i32.length() {
                  value = dominance_i32[source]
                }
              } else if kind == 0x7e {
                if source < dominance_i64.length() {
                  value = dominance_i64[source]
                }
              } else {
                failed = true
              }
              let mut later_write = false
              if source >= 0 &&
                source < last_write.length() &&
                last_write[source] > i {
                later_write = true
              }
              usable = value >= 0L && !later_write
            } else if kind == 0x7f {
              if source < caller_values.length() {
                value = caller_values[source]
              }
              usable = source < caller_params ||
                ((write_at[source] >= 0 && write_at[source] < i) && value >= 0L)
            } else if kind == 0x7e {
              if source < caller_i64_values.length() {
                value = caller_i64_values[source]
              }
              usable = source < caller_params ||
                ((write_at[source] >= 0 && write_at[source] < i) && value >= 0L)
            } else {
              failed = true
            }
            if !failed {
              if !usable {
                value = -1L
              }
              let slot_kind = if kind == 0x7e { 0 } else { 1 }
              sp = gc_run_slot_push(stack, kinds, sp, slot_kind, value)
            }
          }
        _ => failed = true
      }
    } else if op == 0x23 {
      match instrs[i].imm {
        @wasm.Imm::Idx(source) =>
          if source >= 0 &&
            source < i64_global_values.length() &&
            i64_global_values[source] >= 0L {
            sp = gc_run_slot_push(
              stack,
              kinds,
              sp,
              0,
              i64_global_values[source],
            )
          } else if source >= 0 &&
            source < global_values.length() &&
            global_values[source] >= 0L {
            sp = gc_run_slot_push(stack, kinds, sp, 1, global_values[source])
          } else {
            sp = gc_run_slot_push(stack, kinds, sp, 1, -1L)
          }
        _ => failed = true
      }
    } else if op == 0x22 {
      if sp == 0 {
        failed = true
      }
    } else if op == 0x21 {
      if sp == 0 {
        failed = true
      } else {
        sp = sp - 1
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
    } else if op >= 0xC2 && op <= 0xC4 {
      if sp < 1 || kinds[sp - 1] != 0 {
        failed = true
      } else {
        stack[sp - 1] = gc_run_i64_sign_extend(op, stack[sp - 1])
      }
    } else {
      failed = true
    }
    i = i + 1
  }
  if failed || sp < arity {
    return arguments
  }
  let base = sp - arity
  let mut k = 0
  while k < arity {
    let slot = base + k
    let expected = param_kinds[k]
    let kind_ok = if expected == 0x7f {
      kinds[slot] == 1
    } else if expected == 0x7e {
      kinds[slot] == 0
    } else {
      false
    }
    if !kind_ok || stack[slot] < 0L {
      return arguments
    }
    arguments.push(stack[slot])
    k = k + 1
  }
  arguments
}

///|
/// 两个实参元组是否逐分量相等，用于判定单值传播与候选去重。
fn gc_run_param_tuple_equal(first : Array[Int64], other : Array[Int64]) -> Bool {
  if first.length() != other.length() {
    return false
  }
  let mut i = 0
  while i < first.length() {
    if first[i] != other[i] {
      return false
    }
    i = i + 1
  }
  true
}

///|
/// 第 `index` 条指令留在栈顶的已知 i32 值：`i32.const` 的 0..2^31-1 常量、
/// `local.get` 读取的已知局部，或 `local.tee` 透传其前一条指令的值。其他形式
/// 返回 -1。`local.tee` 向前递归，链式写入不会绕过检查。
fn gc_run_value_at(
  instrs : Array[@wasm.Instr],
  index : Int32,
  values : Array[Int64],
) -> Int64 {
  if index < 0 || index >= instrs.length() {
    return -1L
  }
  let instr = instrs[index]
  match instr.opcode {
    0x41 =>
      match instr.imm {
        @wasm.Imm::I32(value) =>
          if value >= 0 && value <= 2147483647 {
            value.to_int64()
          } else {
            -1L
          }
        _ => -1L
      }
    0x20 =>
      match instr.imm {
        @wasm.Imm::Idx(source) =>
          if source >= 0 && source < values.length() {
            values[source]
          } else {
            -1L
          }
        _ => -1L
      }
    0x22 => gc_run_value_at(instrs, index - 1, values)
    _ => -1L
  }
}

///|
/// 控制流指令若为 void `if`，其臂均为直线型，返回 `(else 索引, end 索引)`；
/// 无 `else` 时 else 索引为 -1。嵌套结构、调用、跳转与带结果值的块都拒绝，
/// 无法找到匹配 `end` 时返回 `(-1, -1)`。
fn gc_run_if_merge_layout(
  instrs : Array[@wasm.Instr],
  start : Int32,
) -> (Int32, Int32) {
  match instrs[start].imm {
    @wasm.Imm::BlockType(value) => if value.to_int() != 0x40 { return (-1, -1) }
    _ => return (-1, -1)
  }
  let mut else_pos = -1
  let mut end_pos = -1
  let mut j = start + 1
  while j < instrs.length() {
    let op = instrs[j].opcode
    if op == 0x02 || op == 0x03 || op == 0x04 {
      return (-1, -1)
    } else if op == 0x05 {
      if else_pos >= 0 {
        return (-1, -1)
      }
      else_pos = j
    } else if op == 0x0B {
      end_pos = j
      break
    } else if gc_run_control_flow_opcode(op) {
      return (-1, -1)
    }
    j = j + 1
  }
  if end_pos < 0 {
    return (-1, -1)
  }
  (else_pos, end_pos)
}

///|
/// 把一条 `local.set`/`local.tee` 依次写入 i32 局部状态：参数写入即失效，
/// 非参数 i32 局部的右值按 `gc_run_value_at` 求值，未知右值置为未知。
fn gc_run_merge_write_i32(
  instrs : Array[@wasm.Instr],
  k : Int32,
  values : Array[Int64],
  local_kinds : Array[Int32],
  param_count : Int32,
) -> Unit {
  let op = instrs[k].opcode
  if (op == 0x21 || op == 0x22) && k > 0 {
    match instrs[k].imm {
      @wasm.Imm::Idx(target) =>
        if target >= 0 && target < values.length() {
          if target < param_count {
            values[target] = -1L
          } else if local_kinds[target] == 0x7f {
            let value = gc_run_value_at(instrs, k - 1, values)
            values[target] = if value >= 0L { value } else { -1L }
          }
        }
      _ => ()
    }
  }
}

///|
/// 复制一份局部状态数组。
fn gc_run_copy_values(base : Array[Int64]) -> Array[Int64] {
  let out : Array[Int64] = []
  let mut i = 0
  while i < base.length() {
    out.push(base[i])
    i = i + 1
  }
  out
}

///|
/// 在一条直线型分支臂上按指令顺序更新 i32 局部状态，返回臂末状态。
fn gc_run_merge_arm_i32(
  instrs : Array[@wasm.Instr],
  lo : Int32,
  hi : Int32,
  base : Array[Int64],
  local_kinds : Array[Int32],
  param_count : Int32,
) -> Array[Int64] {
  let arm : Array[Int64] = []
  let mut i = 0
  while i < base.length() {
    arm.push(base[i])
    i = i + 1
  }
  let mut k = lo
  while k < hi {
    gc_run_merge_write_i32(instrs, k, arm, local_kinds, param_count)
    k = k + 1
  }
  arm
}

///|
/// 函数体内的已知 i32 局部值。参数值只来自 `param_values`；参数一旦被
/// `local.set`/`local.tee` 写入即失效。非参数局部的已知值来自入口直线段
/// （首个控制流指令之前）的写入：同一局部可以多次写入，每次写入的来源须为
/// 0..2^31-1 的 `i32.const`、另一个已知值或透传已知值的 `local.tee`；来源
/// 未知的写入把值置为未知，其后仍可被已知写入恢复，最后一次写入的值在控制
/// 流之前生效。C41 起，若首个控制流指令是 void `if`/`else` 且两臂均为直线型，
/// 臂末对同一局部的值相同则在汇合点取该已知值；汇合后到首个循环之前的直线段
/// 继续按写入更新。C42 起无 `else` 的 void `if` 在条件为假时保留汇合前的值，
/// 只有 then 臂写入该相同已知值才合并；首个循环前连续的 void `if`/`else`
/// 汇合可以链式生效。C43 起直接 `call`（0x10）不改变调用方局部，入口与
/// 级间扫描按直线型穿过它；链在函数末尾结束且其后没有控制流时返回链末
/// 状态供调用实参分析使用。首个循环及其之后的任一写入仍使该局部保持未知，
/// 因为该写入可能不支配循环内的读取。`-1` 表示未知，C38 起 0 是已知值。
fn gc_run_known_local_values(
  instrs : Array[@wasm.Instr],
  local_kinds : Array[Int32],
  param_kinds : Array[Int32],
  param_values : Array[Int64],
) -> Array[Int64] {
  let values : Array[Int64] = []
  let mut i = 0
  while i < local_kinds.length() {
    let value = if i < param_values.length() &&
      i < param_kinds.length() &&
      param_kinds[i] == 0x7f {
      param_values[i]
    } else {
      -1L
    }
    values.push(value)
    i = i + 1
  }
  let param_count = param_kinds.length()
  let mut prefix_end = instrs.length()
  let mut scan = 0
  while scan < instrs.length() {
    if gc_run_local_state_barrier(instrs[scan].opcode) {
      prefix_end = scan
      break
    }
    scan = scan + 1
  }
  let mut k = 0
  while k < prefix_end {
    gc_run_merge_write_i32(instrs, k, values, local_kinds, param_count)
    k = k + 1
  }
  if prefix_end < instrs.length() && instrs[prefix_end].opcode == 0x04 {
    let state = gc_run_copy_values(values)
    let mut cursor = prefix_end
    while cursor < instrs.length() && instrs[cursor].opcode == 0x04 {
      let (else_pos, end_pos) = gc_run_if_merge_layout(instrs, cursor)
      if end_pos < 0 {
        break
      }
      let then_hi = if else_pos >= 0 { else_pos } else { end_pos }
      let then_arm = gc_run_merge_arm_i32(
        instrs,
        cursor + 1,
        then_hi,
        state,
        local_kinds,
        param_count,
      )
      let else_arm = if else_pos >= 0 {
        gc_run_merge_arm_i32(
          instrs,
          else_pos + 1,
          end_pos,
          state,
          local_kinds,
          param_count,
        )
      } else {
        gc_run_copy_values(state)
      }
      let mut m = 0
      while m < state.length() {
        let a = then_arm[m]
        let b = else_arm[m]
        state[m] = if a >= 0L && b == a { a } else { -1L }
        m = m + 1
      }
      let mut next = end_pos + 1
      while next < instrs.length() &&
            !gc_run_local_state_barrier(instrs[next].opcode) {
        gc_run_merge_write_i32(instrs, next, state, local_kinds, param_count)
        next = next + 1
      }
      if next >= instrs.length() {
        return state
      }
      if instrs[next].opcode == 0x03 {
        let mut w = next
        while w < instrs.length() {
          let op = instrs[w].opcode
          if op == 0x21 || op == 0x22 {
            match instrs[w].imm {
              @wasm.Imm::Idx(target) =>
                if target >= 0 && target < state.length() {
                  state[target] = -1L
                }
              _ => ()
            }
          }
          w = w + 1
        }
        return state
      }
      if instrs[next].opcode != 0x04 {
        break
      }
      cursor = next
    }
  }
  let mut w = prefix_end
  while w < instrs.length() {
    let op = instrs[w].opcode
    if op == 0x21 || op == 0x22 {
      match instrs[w].imm {
        @wasm.Imm::Idx(target) =>
          if target >= 0 && target < values.length() {
            values[target] = -1L
          }
        _ => ()
      }
    }
    w = w + 1
  }
  values
}

///|
/// 把一条 `local.set`/`local.tee` 依次写入 i32/i64 局部状态：参数写入即
/// 失效，i32 局部的右值按 `gc_run_value_at` 求值，i64 局部的右值按纯 i64
/// 表达式窗口求值，未知右值置为未知。
fn gc_run_merge_write_i64(
  instrs : Array[@wasm.Instr],
  k : Int32,
  i32_values : Array[Int64],
  i64_values : Array[Int64],
  local_kinds : Array[Int32],
  param_count : Int32,
  global_values : Array[Int64],
  i64_global_values : Array[Int64],
  i64_results : Array[Int64],
) -> Unit {
  let op = instrs[k].opcode
  if (op == 0x21 || op == 0x22) && k > 0 {
    match instrs[k].imm {
      @wasm.Imm::Idx(target) =>
        if target >= 0 && target < i64_values.length() {
          if target < param_count {
            i32_values[target] = -1L
            i64_values[target] = -1L
          } else if local_kinds[target] == 0x7f {
            let value = gc_run_value_at(instrs, k - 1, i32_values)
            i32_values[target] = if value >= 0L { value } else { -1L }
          } else if local_kinds[target] == 0x7e {
            let value = gc_run_i64_expression_value(
              instrs,
              k - 1,
              local_kinds,
              global_values,
              i64_global_values,
              i32_values,
              i64_values,
              -1,
              i64_results,
            )
            i64_values[target] = if value >= 0L { value } else { -1L }
          }
        }
      _ => ()
    }
  }
}

///|
/// 在一条直线型分支臂上按指令顺序更新 i32/i64 局部状态，返回
/// `(臂末 i32 状态, 臂末 i64 状态)`。
fn gc_run_merge_arm_i64(
  instrs : Array[@wasm.Instr],
  lo : Int32,
  hi : Int32,
  base_i32 : Array[Int64],
  base_i64 : Array[Int64],
  local_kinds : Array[Int32],
  param_count : Int32,
  global_values : Array[Int64],
  i64_global_values : Array[Int64],
  i64_results : Array[Int64],
) -> (Array[Int64], Array[Int64]) {
  let i32_arm : Array[Int64] = []
  let i64_arm : Array[Int64] = []
  let mut i = 0
  while i < base_i64.length() {
    i32_arm.push(base_i32[i])
    i64_arm.push(base_i64[i])
    i = i + 1
  }
  let mut k = lo
  while k < hi {
    gc_run_merge_write_i64(
      instrs, k, i32_arm, i64_arm, local_kinds, param_count, global_values, i64_global_values,
      i64_results,
    )
    k = k + 1
  }
  (i32_arm, i64_arm)
}

///|
/// 入口直线段（首个控制流指令之前）的 i64 局部已知值。已知 i64 参数来自
/// `param_values`：导出函数由 `--arg` 绑定，C37 起被调函数由直接调用点的
/// 已知元组传播；参数一旦被写入即失效。非参数局部的写入值由同一位置之前
/// 的纯 i64 表达式窗口求值，窗口可读取更早的已知 i64 局部、已知 i32 局部
/// 与已知 i32 全局常量。同一局部可以在控制流之前多次写入：来源未知的写入
/// 把值置为未知，其后仍可被已知写入恢复，最后一次写入的值在控制流之前
/// 生效。C41 起，若首个控制流指令是 void `if`/`else` 且两臂均为直线型，
/// 臂末对同一局部的值相同则在汇合点取该已知值；汇合后到首个循环之前的
/// 直线段继续按写入更新。C42 起无 `else` 的 void `if` 在条件为假时保留
/// 汇合前的值，只有 then 臂写入该相同已知值才合并；首个循环前连续的
/// void `if`/`else` 汇合可以链式生效。C43 起直接 `call`（0x10）不改变
/// 调用方局部，入口与级间扫描按直线型穿过它；链在函数末尾结束且其后没有
/// 控制流时返回链末状态供调用实参分析使用。首个循环及其之后的任一写入
/// 仍使该局部保持未知；来源未知或结果不在 0..2^63-1 时保持未知；C38 起
/// 零值写入是已知 0。
fn gc_run_known_i64_local_values(
  instrs : Array[@wasm.Instr],
  local_kinds : Array[Int32],
  param_kinds : Array[Int32],
  param_values : Array[Int64],
  global_values : Array[Int64],
  i64_global_values : Array[Int64],
  i32_local_values : Array[Int64],
  i64_results : Array[Int64],
) -> Array[Int64] {
  let values : Array[Int64] = []
  let mut i = 0
  while i < local_kinds.length() {
    let seeded = if i < param_kinds.length() &&
      param_kinds[i] == 0x7e &&
      i < param_values.length() {
      param_values[i]
    } else {
      -1L
    }
    values.push(seeded)
    i = i + 1
  }
  let param_count = param_kinds.length()
  let mut prefix_end = instrs.length()
  let mut scan = 0
  while scan < instrs.length() {
    if gc_run_local_state_barrier(instrs[scan].opcode) {
      prefix_end = scan
      break
    }
    scan = scan + 1
  }
  let mut k = 0
  while k < prefix_end {
    let op = instrs[k].opcode
    if (op == 0x21 || op == 0x22) && k > 0 {
      match instrs[k].imm {
        @wasm.Imm::Idx(target) =>
          if target >= 0 && target < values.length() {
            if target < param_count {
              values[target] = -1L
            } else if local_kinds[target] == 0x7e {
              let value = gc_run_i64_expression_value(
                instrs,
                k - 1,
                local_kinds,
                global_values,
                i64_global_values,
                i32_local_values,
                values,
                -1,
                i64_results,
              )
              values[target] = if value >= 0L { value } else { -1L }
            }
          }
        _ => ()
      }
    }
    k = k + 1
  }
  if prefix_end < instrs.length() && instrs[prefix_end].opcode == 0x04 {
    let state_i32 = gc_run_copy_values(i32_local_values)
    let state_i64 = gc_run_copy_values(values)
    let mut cursor = prefix_end
    while cursor < instrs.length() && instrs[cursor].opcode == 0x04 {
      let (else_pos, end_pos) = gc_run_if_merge_layout(instrs, cursor)
      if end_pos < 0 {
        break
      }
      let then_hi = if else_pos >= 0 { else_pos } else { end_pos }
      let (then_i32, then_i64) = gc_run_merge_arm_i64(
        instrs,
        cursor + 1,
        then_hi,
        state_i32,
        state_i64,
        local_kinds,
        param_count,
        global_values,
        i64_global_values,
        i64_results,
      )
      let (else_i32, else_i64) = if else_pos >= 0 {
        gc_run_merge_arm_i64(
          instrs,
          else_pos + 1,
          end_pos,
          state_i32,
          state_i64,
          local_kinds,
          param_count,
          global_values,
          i64_global_values,
          i64_results,
        )
      } else {
        (gc_run_copy_values(state_i32), gc_run_copy_values(state_i64))
      }
      let mut m = 0
      while m < state_i64.length() {
        let a32 = then_i32[m]
        let b32 = else_i32[m]
        state_i32[m] = if a32 >= 0L && b32 == a32 { a32 } else { -1L }
        let a64 = then_i64[m]
        let b64 = else_i64[m]
        state_i64[m] = if a64 >= 0L && b64 == a64 { a64 } else { -1L }
        m = m + 1
      }
      let mut next = end_pos + 1
      while next < instrs.length() &&
            !gc_run_local_state_barrier(instrs[next].opcode) {
        gc_run_merge_write_i64(
          instrs, next, state_i32, state_i64, local_kinds, param_count, global_values,
          i64_global_values, i64_results,
        )
        next = next + 1
      }
      if next >= instrs.length() {
        return state_i64
      }
      if instrs[next].opcode == 0x03 {
        let mut w = next
        while w < instrs.length() {
          let op = instrs[w].opcode
          if op == 0x21 || op == 0x22 {
            match instrs[w].imm {
              @wasm.Imm::Idx(target) =>
                if target >= 0 && target < state_i64.length() {
                  state_i32[target] = -1L
                  state_i64[target] = -1L
                }
              _ => ()
            }
          }
          w = w + 1
        }
        return state_i64
      }
      if instrs[next].opcode != 0x04 {
        break
      }
      cursor = next
    }
  }
  let mut w = prefix_end
  while w < instrs.length() {
    let op = instrs[w].opcode
    if op == 0x21 || op == 0x22 {
      match instrs[w].imm {
        @wasm.Imm::Idx(target) =>
          if target >= 0 && target < values.length() {
            values[target] = -1L
          }
        _ => ()
      }
    }
    w = w + 1
  }
  values
}

///|
/// 被调函数体是否可作为 C13–C19 参数传播的目标：至少一个参数且全部为
/// 整型（i32 或 i64），函数索引不在导出或元素段声明集合中，也不被常量
/// 表达式里的 `ref.func` 引用。这样该函数只能经直接调用进入，调用点的
/// 实参才能代表全部入口。C19 起两个及以上 i32 参数的函数体也可逐参数
/// 传播；C20 起实参由调用指令前的栈窗口求值，算术与 `local.set`/`local.tee`
/// 不再要求紧邻；C37 起 i64 参数与 i32/i64 混合参数也按逐参数元组传播。
fn gc_run_param_propagation_allowed(
  graph : @wasm.GcTypeGraph,
  m : @wasm.Module,
  imported : Int32,
  callee : Int32,
  declared : Array[Int32],
  const_uses : Array[@wasm.GcRefFuncUse],
) -> Bool {
  let kinds = gc_run_param_kinds(graph, m, callee)
  if kinds.length() == 0 {
    return false
  }
  for kind in kinds {
    if kind != 0x7f && kind != 0x7e {
      return false
    }
  }
  let index = imported + callee
  let mut allowed = true
  for item in declared {
    if item == index {
      allowed = false
    }
  }
  for entry in const_uses {
    if entry.value == index {
      allowed = false
    }
  }
  allowed
}

///|
/// 把直接调用点的已知实参传播到被调函数体。只处理至少一个参数且全部为
/// 整型（i32 或 i64）、不可被导出、元素段或常量 `ref.func` 间接进入的
/// 函数体。全部可达直接调用点给出同一个实参元组时，按该元组逐参数传播；
/// 给出多个已知元组时，把去重后的全部元组写入 `body_candidates`，由调用
/// 方逐个计算函数体最大成本并取最大值，`body_params` 仍记录逐分量最大的
/// 数值供布局使用。C38 起 i32 值取 0..2^31-1，i64 值取 0..2^63-1，零值
/// 元组按已知元组传播；0 落在被调函数的循环初值或上界位置时仍按
/// `loop-cycle` 拒绝。函数体可以
/// 继续包含调用：本轮按每个候选元组重建已知 i32 与 i64 局部，逐候选元组
/// 求调用点实参并把它作为下游被调函数的观测值，同时按候选元组枚举其调用
/// 边。实参统一由调用指令前的类型化栈窗口求值：`i32.const`/`i64.const`、
/// 调用方逐局部已知值数组中的 `local.get`、已知不可变 i32/i64 全局的
/// `global.get`、`local.set`/`local.tee`、全部 i32/i64 二元运算与比较，
/// 以及 0xAC/0xAD 与 0xC2..0xC4 的扩展；单参数与多参数共用同一窗口规则，
/// 槽位类型须与被调函数的参数类型一致。C45 起循环体内的调用点可以读取
/// 最内层循环头到调用的直线前缀写入：循环体任意位置的写入先按循环携带
/// 失效，再由前缀写入恢复，前缀内读取之后的写入仍使该值未观测。C46 起
/// 前缀中的 void `if`/`else` 按两臂同值汇合恢复局部，无 `else` 时只有 then
/// 臂写入相同值才保留汇合前的值；C47 起汇合可以嵌套在多级 void `if` 中。
///
/// `order` 是 DFS 后序，反转后即为调用图的拓扑序：先处理根，再处理被调
/// 函数，因此轮到某个函数体时，它的全部可达直接调用点都已累加完毕；本轮
/// 参数确定后立即重建该函数体的逐局部已知值，供其调用点使用。
fn gc_run_propagate_params(
  graph : @wasm.GcTypeGraph,
  m : @wasm.Module,
  imported : Int32,
  body_count : Int32,
  order : Array[Int32],
  body_params : Array[Array[Int64]],
  body_local_kinds : Array[Array[Int32]],
  body_values : Array[Array[Int64]],
  body_candidates : Array[Array[Array[Int64]]],
  declared : Array[Int32],
  const_uses : Array[@wasm.GcRefFuncUse],
) -> Unit {
  let allowed : Array[Bool] = []
  let calls : Array[Int32] = []
  let unknown : Array[Bool] = []
  let observed : Array[Array[Array[Int64]]] = []
  let param_kinds_all : Array[Array[Int32]] = []
  let mut init = 0
  while init < body_count {
    allowed.push(
      gc_run_param_propagation_allowed(
        graph, m, imported, init, declared, const_uses,
      ),
    )
    calls.push(0)
    unknown.push(false)
    observed.push([])
    param_kinds_all.push(gc_run_param_kinds(graph, m, init))
    init = init + 1
  }
  let global_values = gc_run_known_global_values(graph, m)
  let i64_global_values = gc_run_known_i64_global_values(graph, m)
  let i64_results = gc_run_direct_i64_results(
    graph, m, imported, body_count, global_values, i64_global_values,
  )
  let mut cursor = order.length()
  while cursor > 0 {
    cursor = cursor - 1
    let node = order[cursor]
    let instrs = m.codes[node].instrs
    if body_params[node].length() == 0 &&
      allowed[node] &&
      calls[node] > 0 &&
      !unknown[node] &&
      observed[node].length() > 0 {
      let first = observed[node][0]
      let mut same = true
      for tuple in observed[node] {
        if !gc_run_param_tuple_equal(first, tuple) {
          same = false
        }
      }
      if same {
        for value in first {
          body_params[node].push(value)
        }
      } else {
        let maxima : Array[Int64] = []
        for value in first {
          maxima.push(value)
        }
        for tuple in observed[node] {
          let mut present = false
          for cand in body_candidates[node] {
            if gc_run_param_tuple_equal(cand, tuple) {
              present = true
            }
          }
          if !present {
            body_candidates[node].push(tuple)
          }
          let mut i = 0
          while i < maxima.length() {
            if tuple[i] > maxima[i] {
              maxima[i] = tuple[i]
            }
            i = i + 1
          }
        }
        for value in maxima {
          body_params[node].push(value)
        }
      }
    }
    let param_kinds = param_kinds_all[node]
    body_values[node] = gc_run_known_local_values(
      instrs,
      body_local_kinds[node],
      param_kinds,
      body_params[node],
    )
    let i64_values = gc_run_known_i64_local_values(
      instrs,
      body_local_kinds[node],
      param_kinds,
      body_params[node],
      global_values,
      i64_global_values,
      body_values[node],
      i64_results,
    )
    let open_ends = gc_run_open_ends(instrs)
    let contexts : Array[(Array[Int64], Array[Int64])] = []
    if body_candidates[node].length() > 0 {
      for cand in body_candidates[node] {
        let cand_values = gc_run_known_local_values(
          instrs,
          body_local_kinds[node],
          param_kinds,
          cand,
        )
        contexts.push(
          (
            cand_values,
            gc_run_known_i64_local_values(
              instrs,
              body_local_kinds[node],
              param_kinds,
              cand,
              global_values,
              i64_global_values,
              cand_values,
              i64_results,
            ),
          ),
        )
      }
    } else {
      contexts.push((body_values[node], i64_values))
    }
    for context in contexts {
      let (caller_values, caller_i64_values) = context
      let mut k = 0
      while k < instrs.length() {
        let op = instrs[k].opcode
        if op == 0x10 || op == 0x12 {
          let target = match instrs[k].imm {
            @wasm.Imm::Idx(value) => value
            _ => -1
          }
          let callee = target - imported
          if callee >= 0 &&
            callee < body_count &&
            callee != node &&
            allowed[callee] {
            calls[callee] = calls[callee] + 1
            let arity = param_kinds_all[callee].length()
            let (dominance_i32, dominance_i64) = gc_run_loop_prefix_values(
              instrs,
              k,
              body_local_kinds[node],
              param_kinds.length(),
              caller_values,
              caller_i64_values,
              global_values,
              i64_global_values,
              i64_results,
              open_ends,
            )
            let arguments = gc_run_call_arguments(
              instrs,
              k,
              param_kinds_all[callee],
              param_kinds,
              body_local_kinds[node],
              caller_values,
              caller_i64_values,
              global_values,
              i64_global_values,
              i64_results,
              dominance_i32.length() > 0,
              dominance_i32,
              dominance_i64,
            )
            let mut known = arguments.length() == arity
            for value in arguments {
              if value < 0L {
                known = false
              }
            }
            if !known {
              unknown[callee] = true
            } else {
              observed[callee].push(arguments)
            }
          }
        }
        k = k + 1
      }
    }
  }
}
