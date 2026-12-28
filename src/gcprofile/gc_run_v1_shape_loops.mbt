///|
/// C88：规范循环的步长可以来自字面常量、已知非计数器局部或已知不可变
/// 全局。返回（步长值, 局部索引）；字面量与全局的局部索引为 -1。未知
/// 局部、类型不符、值为 0 或被读作步长的计数器本身都返回 (-1, -1)。
/// C93 起入口值未知的步长局部还可以来自循环体内最近的同值写入：
/// `gc_run_loop_body_step_source` 从读取处向前扫描到循环头，求值该写入的
/// 纯常量窗口；窗口只读常量、条件全局与常量来源调用结果，因此每轮相同。
/// 入口值已知的步长局部仍要求循环体内的每次写入折叠为同一值，由
/// `gc_run_loop_trip` 的结体扫描检查。C94 起 i64 形状的步长槽位还可以是
/// 常量来源的零参数单 i64 结果直接调用（0x10），结果须至少为 1；i32 形状
/// 的调用结果需要包裹、占两个槽位，尾部位置不变式尚未重构，保持
/// `loop-cycle`。
fn gc_run_loop_step_value(
  instrs : Array[@wasm.Instr],
  at : Int32,
  start : Int32,
  kind : Int32,
  counter : Int32,
  local_kinds : Array[Int32],
  known_values : Array[Int64],
  global_values : Array[Int64],
  i64_local_values : Array[Int64],
  i64_global_values : Array[Int64],
  i64_results : Array[Int64],
) -> (Int64, Int32) {
  let ins = instrs[at]
  if kind == 0x7f && ins.opcode == 0x41 {
    match ins.imm {
      @wasm.Imm::I32(value) => return (value.to_int64(), -1)
      _ => ()
    }
  } else if kind == 0x7e && ins.opcode == 0x42 {
    match ins.imm {
      @wasm.Imm::I64(value) => return (value, -1)
      _ => ()
    }
  } else if ins.opcode == 0x20 {
    match ins.imm {
      @wasm.Imm::Idx(index) =>
        if index >= 0 &&
          index < local_kinds.length() &&
          local_kinds[index] == kind &&
          index != counter {
          let value = if kind == 0x7f {
            known_values[index]
          } else {
            i64_local_values[index]
          }
          if value >= 1L {
            return (value, index)
          }
          let expected = if kind == 0x7f { 1 } else { 0 }
          let (body_value, body_index) = gc_run_loop_body_step_source(
            instrs, at, start, index, expected, global_values, i64_global_values,
            i64_results,
          )
          if body_index >= 0 {
            return (body_value, body_index)
          }
        }
      _ => ()
    }
  } else if ins.opcode == 0x23 {
    match ins.imm {
      @wasm.Imm::Idx(index) =>
        if kind == 0x7f {
          if index >= 0 &&
            index < global_values.length() &&
            global_values[index] >= 1L {
            return (global_values[index], -1)
          }
        } else if index >= 0 &&
          index < i64_global_values.length() &&
          i64_global_values[index] >= 1L {
          return (i64_global_values[index], -1)
        }
      _ => ()
    }
  } else if ins.opcode == 0x10 && kind == 0x7e {
    // C94：i64 步长槽位可以是常量来源的零参数 i64 直接调用。`i64_results`
    // 由已知全局值构建：不可变全局与全程序写入不变的可变全局已知，读取
    // 写入异值可变全局的被调者为未知。结果在整个分析中为常量；结果未知、
    // 为零或为负时不作步长。i32 形状的包裹结果占两个槽位，尾部位置不变式
    // 尚未重构，仍保持 `loop-cycle`。
    let target = match ins.imm {
      @wasm.Imm::Idx(value) => value
      _ => -1
    }
    let value = gc_run_direct_i64_result_at(i64_results, target)
    if value >= 1L {
      return (value, -1)
    }
  }
  (-1L, -1)
}

///|
/// C93：循环体内同值步长来源。从步长读取处向前扫描到循环头为止，取最近的
/// 同类型非计数器局部写入，用空局部表求值其写前窗口：窗口只读常量、条件
/// 全局与常量来源调用结果时，该值在每一轮相同。遇到控制、分支、跳转或
/// 尾部调用指令即停止，只接受每条到达读取处的路径都会执行的写入。入口
/// 前缀内的每次写入还须折叠为同一个值：入口写入不同值时本函数保持
/// `loop-cycle`，作为本轮保守的安全切片。返回（值, 局部索引）；找不到
/// 写入、窗口未知、类型不符或值小于 1 时返回 (-1, -1)。
fn gc_run_loop_body_step_source(
  instrs : Array[@wasm.Instr],
  at : Int32,
  start : Int32,
  source : Int32,
  expected_kind : Int32,
  global_values : Array[Int64],
  i64_global_values : Array[Int64],
  i64_results : Array[Int64],
) -> (Int64, Int32) {
  let no_i32 : Array[Int64] = []
  let no_i64 : Array[Int64] = []
  let mut i = at - 1
  while i > start {
    let op = instrs[i].opcode
    if op == 0x21 || op == 0x22 {
      match instrs[i].imm {
        @wasm.Imm::Idx(target) =>
          if target == source {
            let (value, kind) = gc_run_literal_window_value(
              instrs,
              i,
              no_i32,
              no_i64,
              global_values,
              i64_global_values,
              i64_results,
              gc_run_empty_call_context(),
            )
            if value < 0L || kind < 0 || kind != expected_kind || value < 1L {
              return (-1L, -1)
            }
            // 入口前缀内的每次写入也须折叠为同一个值。入口写入不同值时
            // 保持 C88 的 loop-cycle（如 i32-step-written：入口 2、体内 1），
            // 这是本轮保守的安全切片。
            let mut e = 0
            while e < start {
              let ep = instrs[e].opcode
              if ep == 0x21 || ep == 0x22 {
                match instrs[e].imm {
                  @wasm.Imm::Idx(target) =>
                    if target == source {
                      let (entry_value, entry_kind) = gc_run_literal_window_value(
                        instrs,
                        e,
                        no_i32,
                        no_i64,
                        global_values,
                        i64_global_values,
                        i64_results,
                        gc_run_empty_call_context(),
                      )
                      if entry_value < 1L ||
                        entry_kind != expected_kind ||
                        entry_value != value {
                        return (-1L, -1)
                      }
                    }
                  _ => ()
                }
              }
              e = e + 1
            }
            return (value, source)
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
  (-1L, -1)
}

///|
/// 识别一个规范的有界递减或递增循环并返回迭代次数。
///
/// i32 递减形状：
/// `i32.const C; local.set L; loop … local.get L; i32.const S; i32.sub;
/// local.tee L; br_if 0; end`，C ≥ 1、S ≥ 1 且 C 是 S 的整数倍，迭代
/// 次数为 C/S；
/// i64 递减形状：
/// `i64.const C; local.set L; loop … local.get L; i64.const S; i64.sub;
/// local.tee L; i64.eqz; i32.eqz; br_if 0; end`，条件同上；
/// i32/i64 递增形状：
/// `const 0; local.set L; loop … local.get L; const S; add; local.tee L;
/// const C; lt_u; br_if 0; end`，C ≥ 1、S ≥ 1，迭代次数为
/// `ceil(C/S)`。
/// i32 形状中的初值 `C`（递减）或上界 `C`（递增）可以是指令 `local.get P`
/// 读取的 i32 局部；此时 `known_values[P]` 必须来自导出调用实参、C13 的
/// 直接调用点传播，或入口直线段中赋值一次的 i32 局部。参数或局部在函数
/// 体内被多次写入、来源未知或赋值位于控制流之后时保持未知。
/// i32 形状中的初值/上界是一个纯 i32 表达式窗口：从 `local.set L` 前或
/// `lt_u` 前的最后一条指令向前按栈效果收集一个值，只允许 `i32.const`、
/// 已知 `local.get`、已知 `global.get` 与 0x6A..0x78 的全部 i32 二元运算
/// （32 位环绕；C38 起窗口内的中间值可以是 0，但最终结果仍须在
/// 1..2^31-1）；C39 起窗口可以写入非计数器局部并在窗口内重建其已知值，
/// 但不得写入或读取计数器 L。`global.get G`
/// 的值来自已知全局值域：只有不可变 i32、单个 `i32.const 0..2^31-1`
/// 初始化的定义全局才可得；导入、可变、负值及其他初始化形式保持
/// `loop-cycle`，C38 起零值全局是已知 0 但作为循环界仍保持 `loop-cycle`。
/// C50 起 i64 初值与上界窗口还可以包含结果为已知的非负 `i64` 的直接调用
/// （0x10）：被调函数按 C48/C49 的纯表达式规则求值，调用点在递减形状的
/// 初值处只执行一次，在递增形状的上界处每轮执行一次但结果是常量；i32
/// 窗口与循环步长仍只接受原有操作码，直接调用保持 `loop-cycle`。
/// C88 起四种规范形状的步长 S 可以是已知非计数器 `local.get` 或已知
/// `global.get`：局部步长按入口已知值求值，循环体内任何对它的
/// 0x21/0x22 写入都使形状回到 `loop-cycle`；全局步长来自已知全局值域，
/// 含 C51 起证明写入不变的可变全局。C93 起入口值未知的局部步长还可以
/// 来自循环体内最近的同值写入：从步长读取处向前扫描到循环头，最近的
/// 同类型写入须由空局部表上的纯窗口求值（只读常量、条件全局与常量来源
/// 调用结果），且入口前缀内对同一步长局部的每次写入折叠为同一个值；
/// 结体扫描要求循环体内的其余写入也折叠为该值，条件分支内的写入因回扫
/// 遇到控制指令而保持 `loop-cycle`。入口与体内写入值不同时（如入口 2、
/// 体内 1）仍回到 `loop-cycle`：本轮按“全程序同值”证明，最近的体内写入
/// 在读取处占优这一更强事实只在单测中描述。步长值仍须至少为 1，等零递减
/// 形状仍要求初值整除步长。C94 起 i64 递减（`eqz` 与有符号比较）与 i64
/// 递增形状的步长槽位可以是常量来源的零参数单 i64 直接调用：被调函数按
/// C48/C49 的纯表达式规则求值，读取的全局须在已知全局数组中（不可变全局
/// 与全程序写入不变的可变全局），结果在整个分析中为常量且
/// 至少为 1；i32 形状的包裹结果占两个槽位，尾部位置不变式未重构，保持
/// `loop-cycle`。C95 起 i64 递减尾部还可以是 `call, local.set L,
/// local.get L, i64.eqz, i32.eqz, br_if`：被调者的零参数单 i64 已知结果
/// 每轮把计数器刷新为同一个值，结果为零时第一轮刷新后条件退出、循环恰
/// 执行一轮；结果未知或非零保持 `loop-cycle`。C89 起规范递减形状还接受
/// `i32.ge_s`/`i64.ge_s`
/// 与字面零的比较：循环在计数器非负时继续，迭代次数为
/// `floor(初值/步长) + 1`；初值至少为 1，商达到 i64 最大值（步长 1、
/// 初值为 i64 最大值）时上界溢出，按 `loop-cycle` 拒绝。C90 起同一规范
/// 尾部还接受 `eq`/`ne`/`lt_s`/`le_s` 与字面 0/1 的比较，以及
/// `gt_s`/`ge_s` 与 1 的比较：`gt_s` 按 `ceil((初值-常量)/步长)`（初值
/// 不大于常量时 1 次）、`ge_s` 按 `floor((初值-常量)/步长) + 1`、
/// `lt_s`/`le_s` 只在首轮结果已使比较为假时接受 1 次、`eq` 在首轮结果
/// 恰等于常量时 2 次否则 1 次、`ne` 只在初值大于常量且差整除步长时接受
/// `(初值-常量)/步长`；其余组合的计数器继续减小且比较恒真，按
/// `loop-cycle` 拒绝。无符号比较与 2 以上的常量保持 `loop-cycle`。
/// 循环体内除以 `local.tee L` 更新计数器或 C95 的单次刷新 `local.set L`
/// 外不得写 L，也不得包含不可枚举的间接调用；直接调用、直接尾调用与可枚举
/// 目标集合的 `call_indirect` 按外层循环迭代次数加权计入调用边。任何不匹配
/// 都按 `loop-cycle` 拒绝。
fn gc_run_loop_trip(
  instrs : Array[@wasm.Instr],
  start : Int32,
  end : Int32,
  local_kinds : Array[Int32],
  allow_indirect : Bool,
  known_values : Array[Int64],
  global_values : Array[Int64],
  i64_global_values : Array[Int64],
  i64_local_values : Array[Int64],
  i64_results : Array[Int64],
) -> Int64 raise @wasm.LfError {
  let loop_offset = instrs[start].offset
  match instrs[start].imm {
    @wasm.Imm::BlockType(value) =>
      if value.to_int() != 0x40 {
        gc_run_loop_unbounded(loop_offset)
      }
    _ => gc_run_loop_unbounded(loop_offset)
  }
  if start < 2 || end < start + 5 {
    gc_run_loop_unbounded(loop_offset)
  }
  let init_const = instrs[start - 2]
  let init_set = instrs[start - 1]
  if init_set.opcode != 0x21 {
    gc_run_loop_unbounded(init_set.offset)
  }
  let mut init_kind = 0
  let mut init_i32 = 0
  let mut init_i64 : Int64 = 0L
  let counter = match init_set.imm {
    @wasm.Imm::Idx(value) => value
    _ => {
      gc_run_loop_unbounded(init_set.offset)
      0
    }
  }
  let counter_kind = if counter >= 0 && counter < local_kinds.length() {
    local_kinds[counter]
  } else {
    0
  }
  if init_const.opcode == 0x42 {
    init_kind = 0x7e
    match init_const.imm {
      @wasm.Imm::I64(value) => init_i64 = value
      _ => gc_run_loop_unbounded(init_const.offset)
    }
  } else if counter_kind == 0x7e {
    let value = gc_run_i64_expression_value(
      instrs,
      start - 2,
      local_kinds,
      global_values,
      i64_global_values,
      known_values,
      i64_local_values,
      counter,
      i64_results,
    )
    if value < 1L {
      gc_run_loop_unbounded(init_const.offset)
    }
    init_kind = 0x7e
    init_i64 = value
  } else {
    let zero_init = if init_const.opcode == 0x41 {
      match init_const.imm {
        @wasm.Imm::I32(value) => value == 0
        _ => false
      }
    } else {
      false
    }
    if zero_init {
      init_kind = 0x7f
      init_i32 = 0
    } else {
      let value = gc_run_loop_expression_value(
        instrs,
        start - 2,
        local_kinds,
        known_values,
        global_values,
        counter,
        i64_results,
      )
      if value < 1L {
        gc_run_loop_unbounded(init_const.offset)
      }
      init_kind = 0x7f
      init_i32 = value.to_int()
    }
  }
  if counter < 0 ||
    counter >= local_kinds.length() ||
    local_kinds[counter] != init_kind {
    gc_run_loop_unbounded(init_set.offset)
  }
  let br = instrs[end - 1]
  if br.opcode != 0x0D {
    gc_run_loop_unbounded(br.offset)
  }
  let tail_head = instrs[end - 2].opcode
  let mut signed_desc = tail_head == 0x46 ||
    tail_head == 0x47 ||
    tail_head == 0x4A ||
    tail_head == 0x4C ||
    tail_head == 0x4E ||
    tail_head == 0x51 ||
    tail_head == 0x52 ||
    tail_head == 0x55 ||
    tail_head == 0x57 ||
    tail_head == 0x59
  if (tail_head == 0x48 || tail_head == 0x53) && end >= start + 7 {
    // lt_s 同时是递增形状的比较操作码；只有 get/sub/tee 三者都指向计数器
    // 时才按递减形状处理，否则留给递增分支。
    let get = instrs[end - 7]
    let sub = instrs[end - 5]
    let tee = instrs[end - 4]
    if get.opcode == 0x20 &&
      tee.opcode == 0x22 &&
      (sub.opcode == 0x6B || sub.opcode == 0x7D) {
      let get_local = match get.imm {
        @wasm.Imm::Idx(value) => value
        _ => -1
      }
      let tee_local = match tee.imm {
        @wasm.Imm::Idx(value) => value
        _ => -1
      }
      if get_local == counter && tee_local == counter {
        signed_desc = true
      }
    }
  }
  let mut trip : Int64 = 0L
  let mut tee_index = -1
  let mut refresh_index = -1
  let mut step_local = -1
  let mut step_total : Int64 = 0L
  if tail_head == 0x22 {
    // i32 递减：get, const 1, sub, tee, br_if。tee 留下的 i32 直接作为条件。
    if init_kind != 0x7f || end < start + 5 {
      gc_run_loop_unbounded(loop_offset)
    }
    let get = instrs[end - 5]
    let one = instrs[end - 4]
    let sub = instrs[end - 3]
    let tee = instrs[end - 2]
    if get.opcode != 0x20 || tee.opcode != 0x22 || sub.opcode != 0x6B {
      gc_run_loop_unbounded(br.offset)
    }
    let get_local = match get.imm {
      @wasm.Imm::Idx(value) => value
      _ => {
        gc_run_loop_unbounded(get.offset)
        0
      }
    }
    let tee_local = match tee.imm {
      @wasm.Imm::Idx(value) => value
      _ => {
        gc_run_loop_unbounded(tee.offset)
        0
      }
    }
    if get_local != counter || tee_local != counter {
      gc_run_loop_unbounded(br.offset)
    }
    let (step_value, step_index) = gc_run_loop_step_value(
      instrs,
      end - 4,
      start,
      0x7f,
      counter,
      local_kinds,
      known_values,
      global_values,
      i64_local_values,
      i64_global_values,
      i64_results,
    )
    step_local = step_index
    step_total = step_value
    if step_value < 1L {
      gc_run_loop_unbounded(one.offset)
    }
    let step = step_value
    let count = init_i32.to_int64()
    if count < 1L || count % step != 0L {
      gc_run_loop_unbounded(init_const.offset)
    }
    trip = count / step
    tee_index = end - 2
  } else if tail_head == 0x45 {
    // i64 递减：get, i64.const 1, i64.sub, tee, i64.eqz, i32.eqz, br_if。
    if init_kind != 0x7e || end < start + 7 {
      gc_run_loop_unbounded(loop_offset)
    }
    let maybe_call = instrs[end - 6]
    let maybe_set = instrs[end - 5]
    let maybe_get = instrs[end - 4]
    let maybe_eqz64 = instrs[end - 3]
    let maybe_eqz32 = instrs[end - 2]
    let refresh_shape = maybe_call.opcode == 0x10 &&
      maybe_set.opcode == 0x21 &&
      maybe_get.opcode == 0x20 &&
      maybe_eqz64.opcode == 0x50 &&
      maybe_eqz32.opcode == 0x45
    if refresh_shape {
      // C95：i64 递减逐轮刷新：call, 计数器 local.set, 计数器 local.get,
      // i64.eqz, i32.eqz, br_if。被调者的已知 i64 结果在整个分析中为常量，
      // 每轮都把计数器刷新为同一个值；结果为零时第一轮刷新后条件立即退出，
      // 循环恰执行一轮。结果未知或非零时保持 `loop-cycle`：非零刷新使条件
      // 恒为继续，循环不终止；未知结果没有逐轮值域证明。
      let set_local = match maybe_set.imm {
        @wasm.Imm::Idx(value) => value
        _ => -1
      }
      let get_local = match maybe_get.imm {
        @wasm.Imm::Idx(value) => value
        _ => -1
      }
      if set_local != counter || get_local != counter {
        gc_run_loop_unbounded(br.offset)
      }
      let target = match maybe_call.imm {
        @wasm.Imm::Idx(value) => value
        _ => -1
      }
      let value = gc_run_direct_i64_result_at(i64_results, target)
      if value != 0L {
        gc_run_loop_unbounded(maybe_call.offset)
      }
      trip = 1L
      refresh_index = end - 5
    } else {
      let get = instrs[end - 7]
      let one = instrs[end - 6]
      let sub = instrs[end - 5]
      let tee = instrs[end - 4]
      let eqz64 = instrs[end - 3]
      let eqz32 = instrs[end - 2]
      if get.opcode != 0x20 ||
        tee.opcode != 0x22 ||
        sub.opcode != 0x7D ||
        eqz64.opcode != 0x50 ||
        eqz32.opcode != 0x45 {
        gc_run_loop_unbounded(br.offset)
      }
      let get_local = match get.imm {
        @wasm.Imm::Idx(value) => value
        _ => {
          gc_run_loop_unbounded(get.offset)
          0
        }
      }
      let tee_local = match tee.imm {
        @wasm.Imm::Idx(value) => value
        _ => {
          gc_run_loop_unbounded(tee.offset)
          0
        }
      }
      if get_local != counter || tee_local != counter {
        gc_run_loop_unbounded(br.offset)
      }
      let (step_value, step_index) = gc_run_loop_step_value(
        instrs,
        end - 6,
        start,
        0x7e,
        counter,
        local_kinds,
        known_values,
        global_values,
        i64_local_values,
        i64_global_values,
        i64_results,
      )
      step_local = step_index
      step_total = step_value
      if step_value < 1L {
        gc_run_loop_unbounded(one.offset)
      }
      let step = step_value
      if init_i64 < 1L || init_i64 % step != 0L {
        gc_run_loop_unbounded(init_const.offset)
      }
      trip = init_i64 / step
      tee_index = end - 4
    }
  } else if signed_desc {
    // 有符号递减：get, 步长, sub, tee, 常量 0/1, 有符号比较, br_if。
    // C87 起接受 gt_s（0x4A/0x55）与 0，C89 起接受 ge_s（0x4E/0x59）
    // 与 0；C90 起接受 eq（0x46/0x51）、ne（0x47/0x52）、lt_s
    // （0x48/0x53）、le_s（0x4C/0x57）与 0/1 常量，以及 gt_s/ge_s 与 1。
    if end < start + 7 {
      gc_run_loop_unbounded(loop_offset)
    }
    let get = instrs[end - 7]
    let one = instrs[end - 6]
    let sub = instrs[end - 5]
    let tee = instrs[end - 4]
    let bound_const = instrs[end - 3]
    let compare = instrs[end - 2]
    if get.opcode != 0x20 || tee.opcode != 0x22 || compare.opcode != tail_head {
      gc_run_loop_unbounded(br.offset)
    }
    let get_local = match get.imm {
      @wasm.Imm::Idx(value) => value
      _ => {
        gc_run_loop_unbounded(get.offset)
        0
      }
    }
    let tee_local = match tee.imm {
      @wasm.Imm::Idx(value) => value
      _ => {
        gc_run_loop_unbounded(tee.offset)
        0
      }
    }
    if get_local != counter || tee_local != counter {
      gc_run_loop_unbounded(br.offset)
    }
    let i32_compare = tail_head == 0x46 ||
      tail_head == 0x47 ||
      tail_head == 0x48 ||
      tail_head == 0x4A ||
      tail_head == 0x4C ||
      tail_head == 0x4E
    let mut compare_const : Int64 = 0L
    if i32_compare {
      if init_kind != 0x7f || sub.opcode != 0x6B || bound_const.opcode != 0x41 {
        gc_run_loop_unbounded(br.offset)
      }
      match bound_const.imm {
        @wasm.Imm::I32(value) => compare_const = value.to_int64()
        _ => gc_run_loop_unbounded(bound_const.offset)
      }
    } else {
      if init_kind != 0x7e || sub.opcode != 0x7D || bound_const.opcode != 0x42 {
        gc_run_loop_unbounded(br.offset)
      }
      match bound_const.imm {
        @wasm.Imm::I64(value) => compare_const = value
        _ => gc_run_loop_unbounded(bound_const.offset)
      }
    }
    let step_kind = if i32_compare { 0x7f } else { 0x7e }
    if compare_const != 0L && compare_const != 1L {
      gc_run_loop_unbounded(bound_const.offset)
    }
    let (step_value, step_index) = gc_run_loop_step_value(
      instrs,
      end - 6,
      start,
      step_kind,
      counter,
      local_kinds,
      known_values,
      global_values,
      i64_local_values,
      i64_global_values,
      i64_results,
    )
    step_local = step_index
    step_total = step_value
    if step_value < 1L {
      gc_run_loop_unbounded(one.offset)
    }
    let step = step_value
    let count = if i32_compare { init_i32.to_int64() } else { init_i64 }
    if count < 1L {
      gc_run_loop_unbounded(init_const.offset)
    }
    if tail_head == 0x4A || tail_head == 0x55 {
      // gt_s：计数器大于常量时继续；停在第一个不大于常量的值。
      let gap = count - compare_const
      if gap < 1L {
        trip = 1L
      } else {
        trip = gap / step
        if gap % step != 0L {
          trip = trip + 1L
        }
      }
    } else if tail_head == 0x4E || tail_head == 0x59 {
      // ge_s：停在第一个小于常量的值；商达到 i64 最大值时上界溢出。
      let quotient = (count - compare_const) / step
      if quotient == 9223372036854775807L {
        gc_run_loop_unbounded(init_const.offset)
      }
      trip = quotient + 1L
    } else if tail_head == 0x48 || tail_head == 0x53 {
      // lt_s：只有首轮结果不小于常量时停止；否则计数器继续减小，
      // 首轮之后的比较恒为真。
      if count - step < compare_const {
        gc_run_loop_unbounded(init_const.offset)
      }
      trip = 1L
    } else if tail_head == 0x4C || tail_head == 0x57 {
      // le_s：只有首轮结果大于常量时停止；否则同理恒为真。
      if count - step <= compare_const {
        gc_run_loop_unbounded(init_const.offset)
      }
      trip = 1L
    } else if tail_head == 0x46 || tail_head == 0x51 {
      // eq：序列严格递减，只有首轮恰好等于常量时再执行一轮。
      if count - step == compare_const {
        trip = 2L
      } else {
        trip = 1L
      }
    } else {
      // ne：只有序列恰好到达常量时停止；否则比较恒为真。
      if compare_const >= count || (count - compare_const) % step != 0L {
        gc_run_loop_unbounded(init_const.offset)
      }
      trip = (count - compare_const) / step
    }
    tee_index = end - 4
  } else if tail_head == 0x49 ||
    tail_head == 0x54 ||
    tail_head == 0x48 ||
    tail_head == 0x53 {
    // 递增：get, const 1, add, tee, 初值/上界表达式, lt_u, br_if。
    if end < start + 7 {
      gc_run_loop_unbounded(loop_offset)
    }
    let bound = instrs[end - 3]
    let lt = instrs[end - 2]
    let mut bound_start = end - 3
    if bound.opcode == 0x42 {
      bound_start = end - 3
    } else if init_kind == 0x7e {
      bound_start = gc_run_i64_expression_start(instrs, end - 3, i64_results)
    } else {
      bound_start = gc_run_loop_expression_start(instrs, end - 3, i64_results)
    }
    if bound_start < start + 5 {
      gc_run_loop_unbounded(bound.offset)
    }
    let get = instrs[bound_start - 4]
    let one = instrs[bound_start - 3]
    let add = instrs[bound_start - 2]
    let tee = instrs[bound_start - 1]
    if get.opcode != 0x20 || tee.opcode != 0x22 {
      gc_run_loop_unbounded(br.offset)
    }
    let get_local = match get.imm {
      @wasm.Imm::Idx(value) => value
      _ => {
        gc_run_loop_unbounded(get.offset)
        0
      }
    }
    let tee_local = match tee.imm {
      @wasm.Imm::Idx(value) => value
      _ => {
        gc_run_loop_unbounded(tee.offset)
        0
      }
    }
    if get_local != counter || tee_local != counter {
      gc_run_loop_unbounded(br.offset)
    }
    let (step_value, step_index) = gc_run_loop_step_value(
      instrs,
      bound_start - 3,
      start,
      init_kind,
      counter,
      local_kinds,
      known_values,
      global_values,
      i64_local_values,
      i64_global_values,
      i64_results,
    )
    step_local = step_index
    step_total = step_value
    if step_value < 1L {
      gc_run_loop_unbounded(one.offset)
    }
    let step = step_value
    if init_kind == 0x7f {
      if add.opcode != 0x6A || (lt.opcode != 0x49 && lt.opcode != 0x48) {
        gc_run_loop_unbounded(br.offset)
      }
      let bound_value = gc_run_loop_expression_value(
        instrs,
        end - 3,
        local_kinds,
        known_values,
        global_values,
        counter,
        i64_results,
      )
      if bound_value < 1L {
        gc_run_loop_unbounded(bound.offset)
      }
      if lt.opcode == 0x48 && bound_value > 2147483647L - (step - 1L) {
        gc_run_loop_unbounded(bound.offset)
      }
      let b = bound_value
      let init = init_i32.to_int64()
      if b <= init {
        trip = 1L
      } else {
        let span = b - init
        trip = span / step
        if span % step != 0L {
          trip = trip + 1L
        }
      }
    } else {
      if add.opcode != 0x7C || (lt.opcode != 0x54 && lt.opcode != 0x53) {
        gc_run_loop_unbounded(br.offset)
      }
      let bound_value = gc_run_i64_expression_value(
        instrs,
        end - 3,
        local_kinds,
        global_values,
        i64_global_values,
        known_values,
        i64_local_values,
        counter,
        i64_results,
      )
      if bound_value < 1L {
        gc_run_loop_unbounded(bound.offset)
      }
      if lt.opcode == 0x53 && bound_value > 9223372036854775807L - (step - 1L) {
        gc_run_loop_unbounded(bound.offset)
      }
      let b = bound_value
      if b <= init_i64 {
        trip = 1L
      } else {
        let span = b - init_i64
        trip = span / step
        if span % step != 0L {
          trip = trip + 1L
        }
      }
    }
    tee_index = bound_start - 1
  } else {
    gc_run_loop_unbounded(br.offset)
  }
  let no_i32 : Array[Int64] = []
  let no_i64 : Array[Int64] = []
  let mut k = start + 1
  while k < end {
    let op = instrs[k].opcode
    if gc_run_indirect_opcode(op) &&
      !(op == 0x12 || (op == 0x11 && allow_indirect)) {
      gc_run_loop_unbounded(instrs[k].offset)
    }
    if (op == 0x21 || op == 0x22) && k != tee_index && k != refresh_index {
      match instrs[k].imm {
        @wasm.Imm::Idx(value) =>
          if value == counter {
            gc_run_loop_unbounded(instrs[k].offset)
          } else if step_local >= 0 && value == step_local {
            // C93：步长局部在循环体内写入时，只有每轮写入同一个已知值才
            // 保留有界判定；窗口只读常量、条件全局与常量来源调用结果，
            // 与入口值未知时的求值口径相同。
            let (written, written_kind) = gc_run_literal_window_value(
              instrs,
              k,
              no_i32,
              no_i64,
              global_values,
              i64_global_values,
              i64_results,
              gc_run_empty_call_context(),
            )
            let expected = if value >= 0 &&
              value < local_kinds.length() &&
              local_kinds[value] == 0x7e {
              0
            } else {
              1
            }
            if written < 0L || written_kind != expected || written != step_total {
              gc_run_loop_unbounded(instrs[k].offset)
            }
          }
        _ => ()
      }
    }
    k = k + 1
  }
  trip
}
