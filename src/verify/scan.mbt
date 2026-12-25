///|
/// 独立重新切分（LFS-1 §4.8 V2，ADR-008）。
///
/// 与 plan 的树形递归刻意不同：这里是**平铺线扫**，用显式控制栈维护
/// 死区深度与分段边界。规划器有 bug 时验证器不会同样出错。
///
/// 返回擦除后的指令序列、每个位置上的扣费记录，以及分段清单。
pub struct ScanResult {
  /// 擦除全部片段后的指令序列
  erased : Array[@wasm.Instr]
  /// 扣费记录：(擦除后位置, 金额)
  charges : Array[Charge]
  /// 重新切分得到的分段：(起点在擦除后序列中的下标, 成本)
  segments : Array[SegReq]
  /// 最大分段成本
  max_segment_cost : Int
  /// 游离片段数
  stray : Int
  /// 动态调用记录：(擦除后位置, 辅助函数索引)
  dyn_calls : Array[(Int, Int)]
  /// 擦除后序列中的动态成本指令：(位置, 操作码)。
  ///
  /// V2 用它与 `dyn_calls` 独立比对：每个动态点前必须恰有一条正确种类的
  /// 辅助调用。位置口径与 `dyn_calls` 相同（擦除后序列下标）。
  dyn_sites : Array[(Int, Int)]
}

///|
/// 一条扣费记录。
pub(all) struct Charge {
  /// 擦除后序列中的下标
  pos : Int
  /// 金额
  amount : Int64
  /// 是否含检查（eager 片段为真，charge-only 为假）
  has_check : Bool
}

///|
/// 一个分段的要求。
pub(all) struct SegReq {
  /// 起点在擦除后序列中的下标
  start : Int
  /// 分段长度（指令条数）
  length : Int
  /// 分段成本
  cost : Int
  /// 是否环头
  is_loop_head : Bool
  /// 是否函数入口
  is_entry : Bool
  /// 分段内最后一条 `call` 的目标索引（无调用为 -1）
  call_target : Int
}

///|
/// 片段模板识别结果。
priv struct FragMatch {
  /// 片段种类：`eager` / `charge` / `check` / `dyn`
  kind : String
  /// 扣费金额（charge/eager）
  amount : Int64
  /// 动态调用目标（dyn）
  target : Int
  /// 片段长度
  len : Int
}

///|
/// 识别 `instrs[i]` 起是否是一个合法片段。
///
/// 只按指令**形态**匹配（操作码序列 + 全局/函数索引），金额由调用方核对。
fn match_fragment(
  instrs : Array[@wasm.Instr],
  i : Int,
  fuel_global : Int,
  _status_global : Int,
  exhaust_func : Int,
  dyn_funcs : Array[Int],
) -> FragMatch? {
  let n = instrs.length()
  // 1. eager：23 / 42 / 7D / 24 / 23 / 42 / 53 / 04 / 10 / 0B
  if i + 9 < n &&
    instrs[i].opcode == 0x23 && idx_is(instrs[i].imm, fuel_global) &&
    instrs[i + 1].opcode == 0x42 &&
    instrs[i + 2].opcode == 0x7D &&
    instrs[i + 3].opcode == 0x24 && idx_is(instrs[i + 3].imm, fuel_global) &&
    instrs[i + 4].opcode == 0x23 && idx_is(instrs[i + 4].imm, fuel_global) &&
    instrs[i + 5].opcode == 0x42 &&
    instrs[i + 6].opcode == 0x53 &&
    instrs[i + 7].opcode == 0x04 && void_block_is(instrs[i + 7].imm) &&
    instrs[i + 8].opcode == 0x10 && idx_is(instrs[i + 8].imm, exhaust_func) &&
    instrs[i + 9].opcode == 0x0B {
    let amount = match instrs[i + 1].imm {
      @wasm.Imm::I64(v) => v
      _ => 0L
    }
    // 检查比较必须是 i64.const 0 + i64.lt_s
    let zero = match instrs[i + 5].imm {
      @wasm.Imm::I64(v) => v == 0L
      _ => false
    }
    if !zero {
      return None
    }
    return Some({ kind: "eager", amount, target: -1, len: 10 })
  }
  // 2. charge-only：23 / 42 / 7D / 24
  if i + 3 < n &&
    instrs[i].opcode == 0x23 && idx_is(instrs[i].imm, fuel_global) &&
    instrs[i + 1].opcode == 0x42 &&
    instrs[i + 2].opcode == 0x7D &&
    instrs[i + 3].opcode == 0x24 && idx_is(instrs[i + 3].imm, fuel_global) {
    let amount = match instrs[i + 1].imm {
      @wasm.Imm::I64(v) => v
      _ => 0L
    }
    return Some({ kind: "charge", amount, target: -1, len: 4 })
  }
  // 3. check-only：23 / 42 0 / 53 / 04 / 10 / 0B
  if i + 5 < n &&
    instrs[i].opcode == 0x23 && idx_is(instrs[i].imm, fuel_global) &&
    instrs[i + 1].opcode == 0x42 &&
    instrs[i + 2].opcode == 0x53 &&
    instrs[i + 3].opcode == 0x04 && void_block_is(instrs[i + 3].imm) &&
    instrs[i + 4].opcode == 0x10 && idx_is(instrs[i + 4].imm, exhaust_func) &&
    instrs[i + 5].opcode == 0x0B {
    let zero = match instrs[i + 1].imm {
      @wasm.Imm::I64(v) => v == 0L
      _ => false
    }
    if !zero {
      return None
    }
    return Some({ kind: "check", amount: 0L, target: -1, len: 6 })
  }
  // 4. dyn call：10 / <dyn func>
  if i < n && instrs[i].opcode == 0x10 {
    match instrs[i].imm {
      @wasm.Imm::Idx(t) => {
        if contains_int(dyn_funcs, t) {
          return Some({ kind: "dyn", amount: 0L, target: t, len: 1 })
        }
      }
      _ => ()
    }
  }
  None
}

///|
/// blocktype 是否为规范的空类型。
fn void_block_is(imm : @wasm.Imm) -> Bool {
  match imm {
    @wasm.Imm::BlockType(v) => v == b'\x40'
    _ => false
  }
}

///|
/// 立即数是否为指定索引。
fn idx_is(imm : @wasm.Imm, want : Int) -> Bool {
  match imm {
    @wasm.Imm::Idx(i) => i == want
    _ => false
  }
}

///|
/// 整数是否在数组中。
fn contains_int(xs : Array[Int], v : Int) -> Bool {
  for x in xs {
    if x == v {
      return true
    }
  }
  false
}

///|
/// 擦除片段并重新切分一个函数体。
pub fn scan_function(
  instrs : Array[@wasm.Instr],
  cm : @cost.CostModel,
  imported_funcs : Int,
  fuel_global : Int,
  status_global : Int,
  exhaust_func : Int,
  dyn_funcs : Array[Int],
) -> ScanResult {
  let erased : Array[@wasm.Instr] = []
  let charges : Array[Charge] = []
  let dyn_calls : Array[(Int, Int)] = []
  let dyn_sites : Array[(Int, Int)] = []
  let stray = 0
  // R4 死区：无条件转移后到匹配的 else/end 之间不计量。动态点与辅助调用
  // 同样按这个口径收集，否则官方套件里的 `memory.grow (br ...)` 会把
  // 死区中的动态指令误报成 VF-205。
  let mut dead = false
  let mut dead_depth = 0
  let mut i = 0
  while i < instrs.length() {
    match match_fragment(instrs, i, fuel_global, status_global, exhaust_func, dyn_funcs) {
      Some(frag) => {
        // 片段是原子单位，内部结构不改变外层死区状态。
        if frag.kind == "dyn" {
          if !dead {
            dyn_calls.push((erased.length(), frag.target))
          }
        } else {
          charges.push({
            pos: erased.length(),
            amount: frag.amount,
            has_check: frag.kind == "eager" || frag.kind == "check",
          })
        }
        i = i + frag.len
      }
      None => {
        let code = instrs[i].opcode
        // 动态成本指令必须在擦除后序列里留下记录，供 V2 与辅助调用比对；
        // 死区里的指令不执行，也不参与计量。
        if dyn_kind_code(code) >= 0 && !dead {
          dyn_sites.push((erased.length(), code))
        }
        erased.push(instrs[i])
        if dead {
          if code == 0x02 || code == 0x03 || code == 0x04 {
            // 死区中的嵌套结构：直到它自己的 end 前都保持死区。
            dead_depth = dead_depth + 1
          } else if code == 0x05 {
            // 只有最外层 if 的 else 才恢复可达。
            if dead_depth == 0 {
              dead = false
            }
          } else if code == 0x0B {
            if dead_depth > 0 {
              dead_depth = dead_depth - 1
            } else {
              dead = false
            }
          }
        } else if is_unconditional(code) {
          dead = true
          dead_depth = 0
        }
        i = i + 1
      }
    }
  }
  // 对擦除后的序列做平铺线扫，独立重新切分
  let segments = rescan(erased, cm, imported_funcs)
  let max_seg = 0
  let mut max_seg_mut = max_seg
  for s in segments {
    if s.cost > max_seg_mut {
      max_seg_mut = s.cost
    }
  }
  {
    erased,
    charges,
    segments,
    max_segment_cost: max_seg_mut,
    stray: stray,
    dyn_calls,
    dyn_sites,
  }
}

///|
/// 动态成本指令的种类：0 = grow，1 = bulk8，2 = bulk1，-1 = 非动态。
///
/// 验证器**不查插桩器的操作码表**，而是按 LFS-1 §4.6 的固定清单独立判断。
/// 两边各自写一份清单，正是为了不让同一份表同时定义“应该插什么”和“插对了没有”。
pub fn dyn_kind_code(opcode : Int) -> Int {
  match opcode {
    0x40 => 0
    0xFC0A | 0xFC0B => 1
    0xFC08 | 0xFC0C | 0xFC0E => 2
    _ => -1
  }
}

///|
/// 平铺线扫：用显式控制栈维护死区深度，按 LFS-1 §4.4 重新切分。
///
/// 与 plan 的树形递归实现不同（ADR-008）。
///|
fn rescan(
  instrs : Array[@wasm.Instr],
  cm : @cost.CostModel,
  imported_funcs : Int,
) -> Array[SegReq] {
  let out : Array[SegReq] = []
  let mut seg_start = 0
  let mut seg_cost = 0
  let mut seg_is_loop = false
  let mut seen_instr_in_seg = false
  let mut seg_call_target = -1
  // 下一个分段是否为环头：`loop` 指令之后的第一个分段（LFS-1 §4.4.2）
  let mut next_is_loop_head = false
  let mut dead = false
  // 死区嵌套深度：无条件转移后进入嵌套 block/loop/if 时，其内部仍是死区，
  // 直到对应的 `end` 才结束（LFS-1 §4.4.1 R4）。用计数而不是布尔，
  // 否则进入嵌套结构会把 `dead` 清掉，使死区内出现假的 VF-201。
  let mut dead_depth = 0
  let mut i = 0
  while i < instrs.length() {
    let instr = instrs[i]
    let code = instr.opcode
    if code == 0x02 || code == 0x03 || code == 0x04 {
      // block/loop/if 属于当前分段；if 的静态成本为 2（LFS-1 §4.5 K2）
      if !dead {
        if !seen_instr_in_seg {
          seg_start = i
        }
        let op_cost = cost_of(cm, imported_funcs, instr)
        seg_cost = seg_cost + op_cost
        if next_is_loop_head && seg_cost > 0 {
          seg_is_loop = true
          next_is_loop_head = false
        }
        seen_instr_in_seg = true
      } else {
        // 死区中的嵌套结构：进入更深一层，直到其 `end` 前都保持死区。
        dead_depth = dead_depth + 1
      }
      // 关闭当前分段（block/loop/if 本身属于该分段）
      flush_seg(out, seg_start, i + 1, seg_cost, seg_is_loop, i == 0, seg_call_target)
      seg_cost = 0
      seg_is_loop = false
      seg_call_target = -1
      seen_instr_in_seg = false
      if code == 0x03 {
        next_is_loop_head = true
      }
      i = i + 1
    } else if code == 0x05 {
      // else：属于当前分段且是最后一条（LFS-1 §4.4.1 R2）
      if !dead {
        if !seen_instr_in_seg {
          seg_start = i
        }
        seg_cost = seg_cost + cost_of(cm, imported_funcs, instr)
        seen_instr_in_seg = true
      }
      flush_seg(out, seg_start, i + 1, seg_cost, seg_is_loop, i == 0, seg_call_target)
      seg_cost = 0
      seg_is_loop = false
      seg_call_target = -1
      seen_instr_in_seg = false
      // else 结束的是 if 的 then 分支；仅当不在死区嵌套中才清除死区。
      if dead_depth == 0 {
        dead = false
      }
      i = i + 1
    } else if code == 0x0B {
      // end：终结当前分段；`end` 自身不计成本，也不属于分段
      flush_seg(out, seg_start, i, seg_cost, seg_is_loop, i == 0, seg_call_target)
      seg_cost = 0
      seg_is_loop = false
      seg_call_target = -1
      seen_instr_in_seg = false
      // 关闭一层死区嵌套；只有最外层 `end` 才真正退出死区。
      if dead_depth > 0 {
        dead_depth = dead_depth - 1
      } else {
        dead = false
      }
      i = i + 1
    } else if is_terminator(code) {
      if !dead {
        if !seen_instr_in_seg {
          seg_start = i
          if next_is_loop_head {
            seg_is_loop = true
            next_is_loop_head = false
          }
        }
        seg_cost = seg_cost + cost_of(cm, imported_funcs, instr)
        if code == 0x12 {
          match instr.imm {
            @wasm.Imm::Idx(t) => seg_call_target = t
            _ => seg_call_target = 0
          }
        } else if code == 0x13 || code == 0x15 {
          seg_call_target = 0
        }
        seen_instr_in_seg = true
      }
      flush_seg(out, seg_start, i + 1, seg_cost, seg_is_loop, i == 0, seg_call_target)
      seg_cost = 0
      seg_is_loop = false
      seg_call_target = -1
      seen_instr_in_seg = false
      if is_unconditional(code) {
        dead = true
      }
      i = i + 1
    } else {
      if !dead {
        if !seen_instr_in_seg {
          seg_start = i
          if next_is_loop_head {
            seg_is_loop = true
            next_is_loop_head = false
          }
        }
        seg_cost = seg_cost + cost_of(cm, imported_funcs, instr)
        // 记下段内最后一条 call / call_ref 的目标；用于检查点完整性（VF-204）。
        if code == 0x10 || code == 0x14 {
          match instr.imm {
            @wasm.Imm::Idx(t) => seg_call_target = t
            _ => seg_call_target = 0
          }
        } else if code == 0x11 {
          seg_call_target = 0
        }
        seen_instr_in_seg = true
      }
      i = i + 1
    }
  }
  flush_seg(out, seg_start, instrs.length(), seg_cost, seg_is_loop, false, seg_call_target)
  out
}

///|
/// 登记一个分段（成本 > 0 才登记，LFS-1 §4.4.1 R6）。
///
/// `end_pos` 是分段之后第一条指令的下标（不含）。分段长度由它和 `start`
/// 共同确定，供超额上界的 CFG 分析定位分段末尾的控制流指令。
fn flush_seg(
  out : Array[SegReq],
  start : Int,
  end_pos : Int,
  cost : Int,
  is_loop : Bool,
  entry_hint : Bool,
  call_target : Int,
) -> Unit {
  if cost > 0 {
    // 函数入口分段的两条判据：调用方给的提示，或分段起点就是函数体首条指令。
    let is_entry = entry_hint || start == 0
    let length = if end_pos > start { end_pos - start } else { 0 }
    if length > 0 {
      out.push({
        start,
        length,
        cost,
        is_loop_head: is_loop,
        is_entry,
        call_target,
      })
    }
  }
}

///|
/// 指令成本；`call` 指向导入函数时用固定权重。
///
/// 动态指令的常数部分（`table.grow` / `table.fill` 的固定 100）同样计入分段，
/// 与插桩器的 `@cost.CostModel::segment_cost` 口径一致——两边各自重算，
/// 不一致就会表现为 VF-202。
fn cost_of(cm : @cost.CostModel, imported_funcs : Int, instr : @wasm.Instr) -> Int {
  if instr.opcode == 0x10 {
    match instr.imm {
      @wasm.Imm::Idx(idx) => {
        if idx < imported_funcs {
          cm.import_call_cost
        } else {
          cm.cost_of(0x10)
        }
      }
      _ => cm.cost_of(0x10)
    }
  } else {
    cm.segment_cost(instr.opcode)
  }
}

///|
/// 指令是否终结当前分段。
fn is_terminator(code : Int) -> Bool {
  match code {
    0x0C | 0x0D | 0x0E | 0x0F | 0x12 | 0x13 | 0x00 | 0xD5 | 0xD6 => true
    _ => false
  }
}

///|
/// 指令是否是无条件转移。
fn is_unconditional(code : Int) -> Bool {
  match code {
    0x0C | 0x0E | 0x0F | 0x12 | 0x13 | 0x00 => true
    _ => false
  }
}
