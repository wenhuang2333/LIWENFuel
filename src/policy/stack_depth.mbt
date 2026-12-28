///|
/// Pass 4：跨引擎确定性调用栈深度与加权帧守卫（Doc 03 §2.2，定理 3.2）。
///
/// 关键正确性点：
/// 1. 函数体（除末尾 `end` 外）被包进一个与函数签名同型的 `block`；
///    任意路径出函数都会经过唯一的 Unified Epilogue，零 `G_DEPTH` 泄漏。
/// 2. 每条 `return` 前插入 `G_DEPTH -= weight` 后原样保留 `return`。该片段
///    净操作数栈效果为零，因此逆序擦除可以逐字节还原原始 `return`，
///    定理 3.3 的 `erased_sha256 == orig_sha256` 对提前返回同样成立。
///    原有 `br`/`br_if`/`br_table` 的相对深度**不变**：包裹 `block` 恰好
///    顶替了函数隐式外层标签的位置。
/// 3. `return_call` / `return_call_indirect` / `return_call_ref` 前先减去
///    当前函数权重；尾调用复用当前帧，净栈深为 `D - W(f) + W(g)`。
/// 4. 检查用 `i32.gt_u`：`weight <= check_weight <= 65536` 且
///    `G_DEPTH_MAX <= 0x7FFF_0000`，`G_DEPTH + check_weight` 永不回绕。

///|
/// 单函数帧权重上限。
pub const MAX_FRAME_WEIGHT : Int32 = 65536

///|
/// `WeightedFrame` 估算里一次调用的保守操作数栈增量。
///
/// 函数体级估算拿不到被调函数类型，因此把 `call` 视为可能压入 8 个值。
/// 这是**上界**方向：只会让权重更大、守卫更严，不会漏判。
const CALL_OPERAND_ALLOWANCE : Int32 = 8

///|
/// 计算函数帧权重。
///
/// - `UnitDepth`：恒为 1。
/// - `WeightedFrame`：`1 + local_slots + ceil(max_operand_depth / 4)`，
///   结果夹到 `[1, 65536]`。
pub fn compute_frame_weight(
  body : @wasm.FuncBody,
  mode : @cost.StackLimitMode,
) -> Int32 {
  match mode {
    @cost.StackLimitMode::UnitDepth => 1
    @cost.StackLimitMode::WeightedFrame => {
      let locals = @wasm.func_local_count(body)
      let depth = estimate_max_operand_depth(body)
      let raw = 1 + locals + (depth + 3) / 4
      if raw < 1 {
        1
      } else if raw > MAX_FRAME_WEIGHT {
        MAX_FRAME_WEIGHT
      } else {
        raw
      }
    }
  }
}

///|
/// 保守估算函数体的最大操作数栈深度。
///
/// 只做单趟结构化扫描，不构造 CFG：对 `block`/`loop`/`if` 记录入口高度，
/// `else`/`end` 回到入口高度；对无法静态确定类型的 `call` 取上界增量。
/// 这个过程是启发式上界，足够支撑 `WeightedFrame` 的防御性限额。
pub fn estimate_max_operand_depth(body : @wasm.FuncBody) -> Int32 {
  let mut h = 0
  let mut max_h = 0
  let entries : Array[Int32] = [0]
  let instrs = body.instrs
  let mut i = 0
  while i < instrs.length() {
    let ins = instrs[i]
    let op = ins.opcode
    if op == 0x02 || op == 0x03 {
      entries.push(h)
    } else if op == 0x04 {
      // if 先弹出条件
      h = h - 1
      if h < 0 {
        h = 0
      }
      entries.push(h)
    } else if op == 0x05 {
      // else：回到 if 的入口高度
      h = entries[entries.length() - 1]
    } else if op == 0x0B {
      // end：弹出结构入口
      if entries.length() > 1 {
        let _ = entries.pop()
        h = entries[entries.length() - 1]
      } else {
        h = 0
      }
    } else if op == 0x0C {
      // br：无条件转移，后序为死区
      h = branch_target_height(ins, entries)
    } else if op == 0x0D {
      // br_if：弹出条件，fallthrough 继续
      h = h - 1
    } else if op == 0x0E {
      // br_table：无条件转移
      h = 0
    } else if op == 0x0F || op == 0x12 || op == 0x13 || op == 0x15 || op == 0x00 {
      h = 0
    } else if op == 0x10 || op == 0x11 || op == 0x14 {
      h = h + CALL_OPERAND_ALLOWANCE
    } else if op == 0x1A {
      h = h - 1
    } else if op == 0x1B || op == 0x1C {
      h = h - 2
    } else if op == 0x20 || op == 0x23 {
      h = h + 1
    } else if op == 0x21 || op == 0x24 {
      h = h - 1
    } else if op == 0x22 {
      // local.tee：弹 1 压 1
    } else if op >= 0x25 && op <= 0x26 {
      // table.get / table.set
      if op == 0x26 {
        h = h - 2
      }
    } else if op >= 0x28 && op <= 0x35 {
      // 加载：弹地址压值
    } else if op >= 0x36 && op <= 0x3E {
      h = h - 2
    } else if op == 0x3F {
      h = h + 1
    } else if op == 0x40 {
      // memory.grow：弹 delta 压结果
    } else if op >= 0x41 && op <= 0x44 {
      h = h + 1
    } else if op == 0x45 || op == 0x50 {
      // i32.eqz / i64.eqz
    } else if (op >= 0x46 && op <= 0x4F) || (op >= 0x51 && op <= 0x66) {
      h = h - 1
    } else if op == 0x67 ||
      op == 0x68 ||
      op == 0x69 ||
      op == 0x79 ||
      op == 0x7A ||
      op == 0x7B {
      // clz / ctz / popcnt
    } else if (op >= 0x6A && op <= 0x78) || (op >= 0x7C && op <= 0x8A) {
      h = h - 1
    } else if (op >= 0x8B && op <= 0x91) ||
      (op >= 0x99 && op <= 0x9F) ||
      (op >= 0xA7 && op <= 0xBF) {
      // 浮点一元 / 转换 / 重解释
    } else if (op >= 0x92 && op <= 0x98) || (op >= 0xA0 && op <= 0xA6) {
      // 浮点二元
      h = h - 1
    } else if op >= 0xC0 && op <= 0xC4 {
      // 符号扩展
    } else if op == 0xD0 || op == 0xD2 {
      h = h + 1
    } else if op == 0xD3 {
      h = h - 1
    } else if op >= 0xD1 && op <= 0xD6 {
      // ref.is_null / ref.as_non_null / br_on_null / br_on_non_null
    } else if op >= 0xFC00 && op <= 0xFC07 {
      // 饱和截断转换
    } else if op == 0xFC08 ||
      op == 0xFC0A ||
      op == 0xFC0B ||
      op == 0xFC0C ||
      op == 0xFC0E ||
      op == 0xFC11 {
      h = h - 3
    } else if op == 0xFC0F {
      h = h - 1
    } else if op == 0xFC10 {
      h = h + 1
    }
    if h < 0 {
      h = 0
    }
    if h > max_h {
      max_h = h
    }
    i = i + 1
  }
  max_h
}

///|
/// `br k` 目标结构入口的操作数栈高度；不可解析时回到 0。
fn branch_target_height(ins : @wasm.Instr, entries : Array[Int32]) -> Int32 {
  match ins.imm {
    @wasm.Imm::Idx(k) =>
      if k >= 0 && k < entries.length() {
        entries[entries.length() - 1 - k]
      } else {
        0
      }
    _ => 0
  }
}

///|
/// 构造 `G_DEPTH -= weight` 片段（不触碰操作数栈）。
fn depth_decrement(g_depth : Int32, weight : Int32) -> Array[@wasm.Instr] {
  [idx(0x23, g_depth), i32_const(weight), op(0x6B), idx(0x24, g_depth)]
}

///|
/// 为函数体插入栈深守卫。
///
/// - `check_weight >= weight`：检查阶段用完整有效权重（Pass 3 叶函数消除时
///   由调用方把被调叶函数余量加进来）；提交阶段只加本函数权重。
/// - `func_result_blocktype`：0 结果用 `BlockType(0x40)`，1 个 Core 结果用
///   `BlockType(valtype)`，多值用 `BlockTypeIdx(helper_type)`。
pub fn rewrite_body_stack_depth(
  body : @wasm.FuncBody,
  func_result_blocktype : @wasm.Imm,
  weight : Int32,
  check_weight : Int32,
  g_depth : Int32,
  g_depth_max : Int32,
  g_status : Int32,
) -> @wasm.FuncBody {
  let instrs : Array[@wasm.Instr] = []
  // 1. 检查：(G_DEPTH + check_weight) >_u G_DEPTH_MAX -> G_STATUS=2, trap
  instrs.push(idx(0x23, g_depth))
  instrs.push(i32_const(check_weight))
  instrs.push(op(0x6A)) // i32.add
  instrs.push(idx(0x23, g_depth_max))
  instrs.push(op(0x4B)) // i32.gt_u
  instrs.push(block(0x04, @wasm.Imm::BlockType(0x40)))
  instrs.push(i32_const(2))
  instrs.push(idx(0x24, g_status))
  instrs.push(op(0x00)) // unreachable
  instrs.push(end())
  // 2. 提交：G_DEPTH += weight
  instrs.push(idx(0x23, g_depth))
  instrs.push(i32_const(weight))
  instrs.push(op(0x6A)) // i32.add
  instrs.push(idx(0x24, g_depth))
  // 3. 包裹 block（与函数结果同型）
  instrs.push(block(0x02, func_result_blocktype))
  let n = body.instrs.length()
  let mut depth = 0
  let mut i = 0
  while i < n {
    let ins = body.instrs[i]
    let is_final_end = i == n - 1 && ins.opcode == 0x0B
    if is_final_end {
      i = i + 1
      continue
    }
    let op = ins.opcode
    if op == 0x0F {
      // 提前 return：先退掉本帧权重，再原样保留 return（净栈效果为零）。
      for d in depth_decrement(g_depth, weight) {
        instrs.push(d)
      }
      instrs.push(ins)
    } else if op == 0x12 || op == 0x13 || op == 0x15 {
      // 尾调用前先退掉本帧权重
      for d in depth_decrement(g_depth, weight) {
        instrs.push(d)
      }
      instrs.push(ins)
    } else if op == 0x02 || op == 0x03 || op == 0x04 {
      instrs.push(ins)
      depth = depth + 1
    } else if op == 0x0B {
      if depth > 0 {
        depth = depth - 1
      }
      instrs.push(ins)
    } else {
      instrs.push(ins)
    }
    i = i + 1
  }
  instrs.push(end()) // end 包裹 block
  // 4. Unified Epilogue：G_DEPTH -= weight（不读操作数栈）
  for d in depth_decrement(g_depth, weight) {
    instrs.push(d)
  }
  instrs.push(end()) // end 函数
  { locals: body.locals, instrs, }
}

///|
/// 依据函数结果列表选择 blocktype。
///
/// 0 结果 -> void；1 个 Core 结果 -> 单字节 valtype；多值或 GC 引用类型
/// （`0x63`/`0x64` 带堆类型立即数）-> 调用方预先追加的
/// `() -> (results...)` 类型索引。
pub fn result_blocktype(
  results : Array[Byte],
  helper_type_idx : Int32,
) -> @wasm.Imm {
  if results.length() == 0 {
    @wasm.Imm::BlockType(0x40)
  } else if results.length() == 1 &&
    results[0] != b'\x63' &&
    results[0] != b'\x64' {
    @wasm.Imm::BlockType(results[0])
  } else {
    @wasm.Imm::BlockTypeIdx(helper_type_idx)
  }
}
