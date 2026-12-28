///|
/// `trace-v1` 模式 B：热边覆盖率位图（Doc 07 §1.3）。
///
/// 位图放在线性内存末尾保留的一个额外页里（静态扩展 `memory.initial + 1`）。
/// 每个边序号 `e` 对应字节 `base_offset + (e >> 3)` 的第 `e & 7` 位。
/// 置位片段无分支，且不改变操作数栈：
/// ```
/// i32.const addr
/// i32.const addr
/// i32.load8_u 0 0
/// i32.const mask
/// i32.or
/// i32.store8 0 0
/// ```
///
/// 与摘要模式不同，位图模式需要线性内存；Wasm-GC 模块请使用 DigestMode。

///|
/// 一个保留页的字节数。
pub const BITMAP_PAGE_BYTES : Int32 = 65536

///|
/// 一条边的静态元数据。
pub(all) struct EdgeTableEntry {
  /// 全局边序号（决定位偏移）
  edge_ordinal : Int32
  /// 函数绝对索引
  func_idx : Int32
  /// 指令在模块中的绝对字节偏移
  instr_offset : Int32
  /// 所属 `src/cfg` 区域 id
  region_id : Int32
}

///|
/// 边表。
pub(all) struct EdgeTable {
  /// 位图在线性内存中的起始偏移
  base_offset : Int32
  /// 按 `edge_ordinal` 升序的边
  entries : Array[EdgeTableEntry]
}

///|
/// 构造一条无立即数指令。
fn bop(opcode : Int32) -> @wasm.Instr {
  { opcode, name: @wasm.opcode_name(opcode), imm: @wasm.Imm::None, offset: -1, }
}

///|
/// 构造一条 `i32.const`。
fn bi32(v : Int32) -> @wasm.Instr {
  { opcode: 0x41, name: "i32.const", imm: @wasm.Imm::I32(v), offset: -1, }
}

///|
/// 构造一条带 memarg 的指令。
fn bmem(opcode : Int32) -> @wasm.Instr {
  {
    opcode,
    name: @wasm.opcode_name(opcode),
    imm: @wasm.Imm::MemArg(0, 0),
    offset: -1,
  }
}

///|
/// 构造无分支置位片段。
pub fn build_bitmap_snippet(
  base_offset : Int32,
  edge_ordinal : Int32,
) -> Array[@wasm.Instr] {
  let addr = base_offset + (edge_ordinal >> 3)
  let mask = 1 << (edge_ordinal & 7)
  [
    bi32(addr),
    bi32(addr),
    bmem(0x2D), // i32.load8_u
    bi32(mask),
    bop(0x72), // i32.or
    bmem(0x3A), // i32.store8
  ]
}

///|
/// 找到包含某指令的最内层区域 id；找不到时返回根区域 0。
fn region_id_for(tree : @cfg.RegionTree, idx : Int32) -> Int32 {
  let mut best = 0
  let mut best_depth = -1
  for node in tree.nodes {
    if idx >= node.start_idx && idx <= node.end_idx {
      let d = tree.depth(node.id)
      if d >= best_depth {
        best_depth = d
        best = node.id
      }
    }
  }
  best
}

///|
/// 在可达基本块入口注入位图置位片段。
///
/// 边序号从 `start_ordinal` 起递增。返回 `(新函数体, 该函数的边表)`；
/// 调用方把各函数的 `EdgeTable.entries` 依次拼接成模块级边表。
pub fn instrument_body_bitmap(
  body : @wasm.FuncBody,
  func_idx : Int32,
  base_offset : Int32,
  start_ordinal : Int32,
) -> (@wasm.FuncBody, EdgeTable) {
  let positions = trace_injection_positions(body.instrs)
  let tree = @cfg.build_region_tree(body.instrs)
  let instrs : Array[@wasm.Instr] = []
  let entries : Array[EdgeTableEntry] = []
  let mut pi = 0
  let mut ordinal = start_ordinal
  let mut i = 0
  while i < body.instrs.length() {
    while pi < positions.length() && positions[pi] == i {
      for ins in build_bitmap_snippet(base_offset, ordinal) {
        instrs.push(ins)
      }
      entries.push({
        edge_ordinal: ordinal,
        func_idx,
        instr_offset: body.instrs[i].offset,
        region_id: region_id_for(tree, i),
      })
      ordinal = ordinal + 1
      pi = pi + 1
    }
    instrs.push(body.instrs[i])
    i = i + 1
  }
  ({ locals: body.locals, instrs, }, { base_offset, entries, })
}

///|
/// 位图页的起始偏移：当前初始内存页数 × 64 KiB。
///
/// 返回 `None` 表示模块没有定义或导入线性内存，位图模式不可用。
pub fn bitmap_base_offset(mod : @wasm.Module) -> Int32? {
  // 内存 0 若为导入内存，instrument_v2 只扩展定义内存节，位图偏移将越界。
  for imp in mod.imports {
    if imp.kind == 0x02 {
      return None
    }
  }
  let limits = try @wasm.decode_memory_limits(mod) catch {
    _ => return None
  } noraise {
    v => v
  }
  if limits.length() == 0 {
    return None
  }
  let min_pages = limits[0].min
  // 防止 min_pages * 65536 在有符号 32 位 Int 内溢出（>= 32768 页即 >= 2 GiB）。
  if min_pages < 0 || min_pages >= 32768 {
    None
  } else {
    Some(min_pages * BITMAP_PAGE_BYTES)
  }
}
