///|
/// `trace-v1` 模式 A：零线性内存入侵的确定性控制流摘要（Doc 07 §1.2）。
///
/// 仅使用两个私有可变全局：
/// - `G_TRACE_HASH : (mut i64)`，初始 `0x9E3779B185EBCA87`；
/// - `G_TRACE_EDGES : (mut i64)`，初始 `0`。
///
/// 每个可达基本块入口执行一次无分支 SplitMix64 步进：
/// `H = (H ^ edge_id) * 0xBF58476D1CE4E5B9 + 1`，并递增边计数。
/// 片段只读写全局，不触碰操作数栈，因此可插在任意块入口。

///|
/// `G_TRACE_HASH` 初始种子。
///
/// 注意：任务说明里的十进制 `-7046029254386353081` 对应
/// `0x9e3779b97f4a7c47`，与括号中的 `0x9E3779B185EBCA87` 不一致。
/// 本实现以 Doc 02 §3.1、Doc 07 §1.2 与 `@cost.abi_v2_canonical()` 的
/// 十六进制值为准：`0x9E3779B185EBCA87` 的有符号 i64 是
/// `-7046029288634856825`。
pub const TRACE_HASH_INIT : Int64 = -7046029288634856825L

///|
/// SplitMix64 乘子 `0xBF58476D1CE4E5B9` 的有符号 i64。
pub const TRACE_SPLITMIX_MUL : Int64 = -4658895280553007687L

///|
/// 一条被插桩的控制流边。
pub(all) struct TraceEdgeMeta {
  /// 函数绝对索引（导入函数在前）
  func_index : Int32
  /// 函数内块序号（从 0 开始）
  block_ordinal : Int32
  /// 片段插入位置（注入到该指令之前）
  instr_index : Int32
  /// 规范边标识 `(func_idx << 32) | block_ordinal`
  edge_id : Int64
}

///|
/// 构造规范边标识。
pub fn make_edge_id(func_idx : Int32, block_ordinal : Int32) -> Int64 {
  (func_idx.to_int64() << 32) | (block_ordinal.to_int64() & 0xFFFF_FFFFL)
}

///|
/// 构造一条无立即数指令。
fn top(opcode : Int32) -> @wasm.Instr {
  { opcode, name: @wasm.opcode_name(opcode), imm: @wasm.Imm::None, offset: -1, }
}

///|
/// 构造一条 `global.get` / `global.set`。
fn gidx(opcode : Int32, i : Int32) -> @wasm.Instr {
  {
    opcode,
    name: @wasm.opcode_name(opcode),
    imm: @wasm.Imm::Idx(i),
    offset: -1,
  }
}

///|
/// 构造一条 `i64.const`。
fn ti64(v : Int64) -> @wasm.Instr {
  { opcode: 0x42, name: "i64.const", imm: @wasm.Imm::I64(v), offset: -1, }
}

///|
/// SplitMix64 摘要片段：
/// ```
/// global.get G_TRACE_HASH
/// i64.const <edge_id>
/// i64.xor
/// i64.const 0xBF58476D1CE4E5B9
/// i64.mul
/// i64.const 1
/// i64.add
/// global.set G_TRACE_HASH
/// global.get G_TRACE_EDGES
/// i64.const 1
/// i64.add
/// global.set G_TRACE_EDGES
/// ```
pub fn build_digest_snippet(
  g_trace_hash : Int32,
  g_trace_edges : Int32,
  edge_id : Int64,
) -> Array[@wasm.Instr] {
  [
    gidx(0x23, g_trace_hash),
    ti64(edge_id),
    top(0x85), // i64.xor
    ti64(TRACE_SPLITMIX_MUL),
    top(0x7E), // i64.mul
    ti64(1L),
    top(0x7C), // i64.add
    gidx(0x24, g_trace_hash),
    gidx(0x23, g_trace_edges),
    ti64(1L),
    top(0x7C), // i64.add
    gidx(0x24, g_trace_edges),
  ]
}

///|
/// 追加一个位置，保持严格递增。
fn add_position(positions : Array[Int32], p : Int32) -> Unit {
  if p >= 0 &&
    (positions.length() == 0 || positions[positions.length() - 1] < p) {
    positions.push(p)
  }
}

///|
/// 标记 `br k` 的目标结构“可被跳出到其 end”。
///
/// `k` 从最内层标签起算；`loop` 的标签指向循环头而不是出口，因此忽略。
fn mark_target(k : Int32, kinds : Array[Int32], targeted : Array[Bool]) -> Unit {
  if k >= 0 && k < kinds.length() {
    let frame = kinds.length() - 1 - k
    if kinds[frame] != 1 {
      targeted[frame] = true
    }
  }
}

///|
/// 计算每个可达基本块入口的注入位置。
///
/// 结构帧的 `kind`：0 = block，1 = loop，2 = if。
/// 可达性规则：
/// - `br` / `br_table` / `return` / `unreachable` / `return_call*` 后为死区；
/// - `br_if` 保留 fallthrough；
/// - `end` 的出口可达性 = 当前分支正常 fallthrough、另一分支 fallthrough
///   （`if`）、或被 `br` 直接跳到该 `end`；
/// - `loop` 只能由正常 fallthrough 退出，`br` 到 loop 是回边。
fn trace_injection_positions(instrs : Array[@wasm.Instr]) -> Array[Int32] {
  let positions : Array[Int32] = []
  let n = instrs.length()
  if n == 0 {
    return positions
  }
  add_position(positions, 0) // 函数入口
  let kinds : Array[Int32] = []
  let entry_reach : Array[Bool] = []
  let then_fall : Array[Bool] = []
  let targeted : Array[Bool] = []
  let saw_else : Array[Bool] = []
  let mut reachable = true
  let mut i = 0
  while i < n {
    let ins = instrs[i]
    let opcode = ins.opcode
    let next = i + 1
    if opcode == 0x02 || opcode == 0x03 {
      if reachable {
        add_position(positions, next)
      }
      kinds.push(if opcode == 0x03 { 1 } else { 0 })
      entry_reach.push(reachable)
      then_fall.push(false)
      targeted.push(false)
      saw_else.push(false)
    } else if opcode == 0x04 {
      if reachable {
        add_position(positions, next)
      }
      kinds.push(2)
      entry_reach.push(reachable)
      then_fall.push(false)
      targeted.push(false)
      saw_else.push(false)
    } else if opcode == 0x05 {
      if kinds.length() > 0 {
        let top = kinds.length() - 1
        if kinds[top] == 2 {
          then_fall[top] = reachable
          saw_else[top] = true
          reachable = entry_reach[top]
          if reachable {
            add_position(positions, next)
          }
        }
      }
    } else if opcode == 0x0B {
      if kinds.length() > 0 {
        let top = kinds.length() - 1
        let kind = kinds[top]
        let after = if kind == 1 {
          reachable
        } else if kind == 2 {
          if saw_else[top] {
            then_fall[top] || reachable || targeted[top]
          } else {
            entry_reach[top] || reachable || targeted[top]
          }
        } else {
          reachable || targeted[top]
        }
        let _ = kinds.pop()
        let _ = entry_reach.pop()
        let _ = then_fall.pop()
        let _ = targeted.pop()
        let _ = saw_else.pop()
        reachable = after
      } else {
        // 函数末尾 end：之后没有可达代码
        reachable = false
      }
      if reachable {
        add_position(positions, next)
      }
    } else if opcode == 0x0C {
      match ins.imm {
        @wasm.Imm::Idx(k) => mark_target(k, kinds, targeted)
        _ => ()
      }
      reachable = false
    } else if opcode == 0x0D || opcode == 0xD5 || opcode == 0xD6 {
      match ins.imm {
        @wasm.Imm::Idx(k) => mark_target(k, kinds, targeted)
        _ => ()
      }
      if reachable {
        add_position(positions, next)
      }
    } else if opcode == 0xFB18 || opcode == 0xFB19 {
      match ins.imm {
        @wasm.Imm::BrOnCast(_, k, _, _) => mark_target(k, kinds, targeted)
        _ => ()
      }
      if reachable {
        add_position(positions, next)
      }
    } else if opcode == 0x0E {
      match ins.imm {
        @wasm.Imm::BrTable(targets, default) => {
          for k in targets {
            mark_target(k, kinds, targeted)
          }
          mark_target(default, kinds, targeted)
        }
        _ => ()
      }
      reachable = false
    } else if opcode == 0x0F ||
      opcode == 0x00 ||
      opcode == 0x12 ||
      opcode == 0x13 ||
      opcode == 0x15 {
      reachable = false
    }
    i = i + 1
  }
  positions
}

///|
/// 在可达基本块入口注入 SplitMix64 摘要片段。
///
/// 返回 `(新函数体, 边元数据)`；元数据按 `block_ordinal` 升序。
pub fn instrument_body_trace_digest(
  body : @wasm.FuncBody,
  func_idx : Int32,
  g_trace_hash : Int32,
  g_trace_edges : Int32,
) -> (@wasm.FuncBody, Array[TraceEdgeMeta]) {
  let positions = trace_injection_positions(body.instrs)
  let instrs : Array[@wasm.Instr] = []
  let metas : Array[TraceEdgeMeta] = []
  let mut pi = 0
  let mut ordinal = 0
  let mut i = 0
  while i < body.instrs.length() {
    while pi < positions.length() && positions[pi] == i {
      let edge_id = make_edge_id(func_idx, ordinal)
      for ins in build_digest_snippet(g_trace_hash, g_trace_edges, edge_id) {
        instrs.push(ins)
      }
      metas.push({
        func_index: func_idx,
        block_ordinal: ordinal,
        instr_index: i,
        edge_id,
      })
      ordinal = ordinal + 1
      pi = pi + 1
    }
    instrs.push(body.instrs[i])
    i = i + 1
  }
  ({ locals: body.locals, instrs, }, metas)
}

///|
/// `() -> i64`：读取 `G_TRACE_HASH`。
pub fn build_trace_get_body(g_trace_hash : Int32) -> @wasm.FuncBody {
  { locals: [], instrs: [gidx(0x23, g_trace_hash), top(0x0B)], }
}

///|
/// `() -> i64`：读取 `G_TRACE_EDGES`。
pub fn build_trace_edges_get_body(g_trace_edges : Int32) -> @wasm.FuncBody {
  { locals: [], instrs: [gidx(0x23, g_trace_edges), top(0x0B)], }
}

///|
/// `() -> ()`：`G_TRACE_HASH = TRACE_HASH_INIT; G_TRACE_EDGES = 0`。
pub fn build_trace_reset_body(
  g_trace_hash : Int32,
  g_trace_edges : Int32,
) -> @wasm.FuncBody {
  {
    locals: [],
    instrs: [
      ti64(TRACE_HASH_INIT),
      gidx(0x24, g_trace_hash),
      ti64(0L),
      gidx(0x24, g_trace_edges),
      top(0x0B),
    ],
  }
}
