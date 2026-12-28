///|
/// 覆盖率聚合与 LCOV / JSON 渲染（Doc 07 §1.3）。
///
/// 输入是运行期读回的线性内存位图与静态 `EdgeTable`。输出为
/// `src/cfg` 基本块粒度的函数覆盖率、边覆盖率与 LCOV 记录，供 CLI 与
/// Studio v2 的 CFG 视图直接消费。

///|
/// `trace-v1` 的两种模式。
pub(all) enum TraceMode {
  /// 零线性内存入侵的确定性摘要
  Digest
  /// 线性内存尾部页位图
  Bitmap
}

///|
/// 插桩选项。
pub(all) struct TraceOptions {
  /// 模式
  mode : TraceMode
  /// 位图起始偏移（DigestMode 忽略）
  base_offset : Int32
  /// 是否累计边计数
  include_edges : Bool
}

///|
/// 从 `@cost.TracePolicyIdentity` 构造选项；`mode` 只接受 `digest`/`bitmap`。
pub fn TraceOptions::from_policy(
  policy : @cost.TracePolicyIdentity,
  base_offset : Int32,
) -> TraceOptions {
  let mode = if policy.mode == "bitmap" {
    TraceMode::Bitmap
  } else {
    TraceMode::Digest
  }
  { mode, base_offset, include_edges: policy.include_edges, }
}

///|
/// 一条边的动态覆盖结果。
pub(all) struct EdgeCoverage {
  /// 全局边序号
  edge_ordinal : Int32
  /// 函数绝对索引
  func_idx : Int32
  /// 指令字节偏移
  instr_offset : Int32
  /// 所属区域 id
  region_id : Int32
  /// 是否命中
  hit : Bool
}

///|
/// 单函数覆盖率。
pub(all) struct FuncCoverage {
  /// 函数绝对索引
  func_idx : Int32
  /// 边总数
  edges_total : Int32
  /// 命中的边数
  edges_hit : Int32
  /// 最小指令偏移（LCOV 的 `FN` 行号）
  first_instr_offset : Int32
}

///|
/// 一条源码行（这里以指令字节偏移为行号）的覆盖状态。
pub(all) struct LineCoverage {
  /// 指令字节偏移
  offset : Int32
  /// 是否有任意边命中
  hit : Bool
}

///|
/// 覆盖率汇总。
pub(all) struct CoverageSummary {
  /// 源文件标识
  source_file : String
  /// 边明细（按 `edge_ordinal` 升序）
  edges : Array[EdgeCoverage]
  /// 函数汇总（按 `func_idx` 升序）
  functions : Array[FuncCoverage]
  /// 行明细（按偏移升序）
  lines : Array[LineCoverage]
  /// 边总数
  edges_total : Int32
  /// 命中边数
  edges_hit : Int32
  /// 行总数
  lines_total : Int32
  /// 命中行数
  lines_hit : Int32
}

///|
/// 从运行期位图解码覆盖率。
///
/// `bitmap_bytes` 是包含位图页的线性内存快照；绝对下标为
/// `table.base_offset + (edge_ordinal >> 3)`。越界一律视为未命中。
pub fn decode_edge_bitmap(
  bitmap_bytes : Bytes,
  table : EdgeTable,
) -> CoverageSummary {
  let edges : Array[EdgeCoverage] = []
  let func_ids : Array[Int32] = []
  let func_slot : Map[Int32, Int32] = Map([])
  let func_total : Array[Int32] = []
  let func_hit : Array[Int32] = []
  let func_first : Array[Int32] = []
  let lines_map : Map[Int32, Bool] = Map([])
  let mut edges_total = 0
  let mut edges_hit = 0
  for entry in table.entries {
    let byte_index = table.base_offset + (entry.edge_ordinal >> 3)
    let hit = if byte_index >= 0 && byte_index < bitmap_bytes.length() {
      ((bitmap_bytes[byte_index].to_int() >> (entry.edge_ordinal & 7)) & 1) != 0
    } else {
      false
    }
    edges.push({
      edge_ordinal: entry.edge_ordinal,
      func_idx: entry.func_idx,
      instr_offset: entry.instr_offset,
      region_id: entry.region_id,
      hit,
    })
    edges_total = edges_total + 1
    if hit {
      edges_hit = edges_hit + 1
    }
    let slot = match func_slot.get(entry.func_idx) {
      Some(s) => s
      None => {
        let s = func_ids.length()
        func_slot.set(entry.func_idx, s)
        func_ids.push(entry.func_idx)
        func_total.push(0)
        func_hit.push(0)
        func_first.push(entry.instr_offset)
        s
      }
    }
    func_total[slot] = func_total[slot] + 1
    if hit {
      func_hit[slot] = func_hit[slot] + 1
    }
    if entry.instr_offset < func_first[slot] {
      func_first[slot] = entry.instr_offset
    }
    let prev = match lines_map.get(entry.instr_offset) {
      Some(v) => v
      None => false
    }
    lines_map.set(entry.instr_offset, prev || hit)
  }
  edges.sort_by_key(fn(e) { e.edge_ordinal })
  let functions : Array[FuncCoverage] = []
  let mut s = 0
  while s < func_ids.length() {
    functions.push({
      func_idx: func_ids[s],
      edges_total: func_total[s],
      edges_hit: func_hit[s],
      first_instr_offset: func_first[s],
    })
    s = s + 1
  }
  functions.sort_by_key(fn(f) { f.func_idx })
  let line_offsets : Array[Int32] = []
  for k in lines_map.keys() {
    line_offsets.push(k)
  }
  line_offsets.sort()
  let lines : Array[LineCoverage] = []
  let mut lines_hit = 0
  for offset in line_offsets {
    let hit = match lines_map.get(offset) {
      Some(v) => v
      None => false
    }
    if hit {
      lines_hit = lines_hit + 1
    }
    lines.push({ offset, hit, })
  }
  {
    source_file: "",
    edges,
    functions,
    lines,
    edges_total,
    edges_hit,
    lines_total: lines.length(),
    lines_hit,
  }
}

///|
/// 渲染标准 LCOV 记录。
pub fn render_lcov(summary : CoverageSummary, source_file : String) -> String {
  let b = StringBuilder()
  let safe_sf = StringBuilder()
  for i in 0..<source_file.length() {
    let c = source_file[i].to_int()
    if c != 0x0A && c != 0x0D {
      safe_sf.write_char(c.unsafe_to_char())
    }
  }
  b.write_string("TN:\n")
  b.write_string("SF:" + safe_sf.to_string() + "\n")
  let functions = summary.functions.copy()
  functions.sort_by_key(fn(f) { f.func_idx })
  for f in functions {
    b.write_string(
      "FN:" +
      f.first_instr_offset.to_string() +
      ",f" +
      f.func_idx.to_string() +
      "\n",
    )
  }
  for f in functions {
    b.write_string(
      "FNDA:" + f.edges_hit.to_string() + ",f" + f.func_idx.to_string() + "\n",
    )
  }
  b.write_string("FNF:" + functions.length().to_string() + "\n")
  let mut fnh = 0
  for f in functions {
    if f.edges_hit > 0 {
      fnh = fnh + 1
    }
  }
  b.write_string("FNH:" + fnh.to_string() + "\n")
  let edges = summary.edges.copy()
  edges.sort_by_key(fn(e) { e.edge_ordinal })
  for e in edges {
    let taken = if e.hit { "1" } else { "-" }
    b.write_string(
      "BRDA:" +
      e.instr_offset.to_string() +
      ",0," +
      e.edge_ordinal.to_string() +
      "," +
      taken +
      "\n",
    )
  }
  b.write_string("BRF:" + summary.edges_total.to_string() + "\n")
  b.write_string("BRH:" + summary.edges_hit.to_string() + "\n")
  for line in summary.lines {
    b.write_string(
      "DA:" +
      line.offset.to_string() +
      "," +
      (if line.hit { "1" } else { "0" }) +
      "\n",
    )
  }
  b.write_string("LF:" + summary.lines_total.to_string() + "\n")
  b.write_string("LH:" + summary.lines_hit.to_string() + "\n")
  b.write_string("end_of_record\n")
  b.to_string()
}

///|
/// 渲染 `trace-coverage-v1` JSON。
pub fn render_coverage_json(summary : CoverageSummary) -> String {
  let b = StringBuilder()
  let source_sha = @cert.sha256_hex(@utf8.encode(summary.source_file))
  b.write_string("{\n")
  b.write_string("  \"schema_version\": \"trace-coverage-v1\",\n")
  b.write_string(
    "  \"source_file\": \"" + @cert.json_escape(summary.source_file) + "\",\n",
  )
  b.write_string("  \"source_sha256\": \"" + source_sha + "\",\n")
  b.write_string(
    "  \"edges_total\": " + summary.edges_total.to_string() + ",\n",
  )
  b.write_string("  \"edges_hit\": " + summary.edges_hit.to_string() + ",\n")
  b.write_string(
    "  \"lines_total\": " + summary.lines_total.to_string() + ",\n",
  )
  b.write_string("  \"lines_hit\": " + summary.lines_hit.to_string() + ",\n")
  b.write_string("  \"functions\": [")
  let mut first = true
  for f in summary.functions {
    if !first {
      b.write_string(",")
    }
    first = false
    b.write_string(
      "\n    {\"func_index\": " +
      f.func_idx.to_string() +
      ", \"edges_total\": " +
      f.edges_total.to_string() +
      ", \"edges_hit\": " +
      f.edges_hit.to_string() +
      ", \"first_instr_offset\": " +
      f.first_instr_offset.to_string() +
      "}",
    )
  }
  b.write_string("\n  ],\n")
  b.write_string("  \"edges\": [")
  first = true
  for e in summary.edges {
    if !first {
      b.write_string(",")
    }
    first = false
    b.write_string(
      "\n    {\"edge_ordinal\": " +
      e.edge_ordinal.to_string() +
      ", \"func_index\": " +
      e.func_idx.to_string() +
      ", \"instr_offset\": " +
      e.instr_offset.to_string() +
      ", \"region_id\": " +
      e.region_id.to_string() +
      ", \"hit\": " +
      (if e.hit { "true" } else { "false" }) +
      "}",
    )
  }
  b.write_string("\n  ]\n}\n")
  b.to_string()
}
