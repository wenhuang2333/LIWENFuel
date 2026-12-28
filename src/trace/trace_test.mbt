///|
/// `src/trace` 单元测试：两种 trace-v1 模式、LCOV/JSON 渲染。

///|
/// 构造一条指令。
fn x_ins(opcode : Int32, imm : @wasm.Imm) -> @wasm.Instr {
  { opcode, name: @wasm.opcode_name(opcode), imm, offset: 0, }
}

///|
/// 无立即数指令。
fn x_op(opcode : Int32) -> @wasm.Instr {
  x_ins(opcode, @wasm.Imm::None)
}

///|
/// 带索引立即数指令。
fn x_idx(opcode : Int32, i : Int32) -> @wasm.Instr {
  x_ins(opcode, @wasm.Imm::Idx(i))
}

///|
/// `i32.const`。
fn x_i32(v : Int32) -> @wasm.Instr {
  x_ins(0x41, @wasm.Imm::I32(v))
}

///|
/// 函数体。
fn x_body(instrs : Array[@wasm.Instr]) -> @wasm.FuncBody {
  { locals: [], instrs, }
}

///|
test "trace hash constants match the blueprint hex values" {
  // 0x9E3779B185EBCA87 / 0xBF58476D1CE4E5B9 的有符号 i64
  assert_eq(@trace.TRACE_HASH_INIT, -7046029288634856825L)
  assert_eq(@trace.TRACE_SPLITMIX_MUL, -4658895280553007687L)
}

///|
test "make_edge_id packs function and block ordinal" {
  assert_eq(@trace.make_edge_id(0, 0), 0L)
  assert_eq(@trace.make_edge_id(1, 0), 0x1_0000_0000L)
  assert_eq(@trace.make_edge_id(3, 5), 0x3_0000_0005L)
  assert_eq(@trace.make_edge_id(7, 0x12345678), 0x7_1234_5678L)
}

///|
test "digest snippet has the canonical 12-instruction shape" {
  let snippet = @trace.build_digest_snippet(2, 3, 0x1_0000_0002L)
  assert_eq(snippet.length(), 12)
  let opcodes : Array[Int32] = []
  for ins in snippet {
    opcodes.push(ins.opcode)
  }
  assert_eq(opcodes, [
    0x23, 0x42, 0x85, 0x42, 0x7E, 0x42, 0x7C, 0x24, 0x23, 0x42, 0x7C, 0x24,
  ])
  match snippet[1].imm {
    @wasm.Imm::I64(v) => assert_eq(v, 0x1_0000_0002L)
    _ => abort("expected i64 immediate")
  }
  match snippet[3].imm {
    @wasm.Imm::I64(v) => assert_eq(v, @trace.TRACE_SPLITMIX_MUL)
    _ => abort("expected i64 immediate")
  }
  match snippet[0].imm {
    @wasm.Imm::Idx(i) => assert_eq(i, 2)
    _ => abort("expected global index")
  }
  match snippet[8].imm {
    @wasm.Imm::Idx(i) => assert_eq(i, 3)
    _ => abort("expected global index")
  }
}

///|
test "digest instrumentation inserts one edge at function entry" {
  let body = x_body([x_op(0x01), x_op(0x0B)])
  let (out, metas) = @trace.instrument_body_trace_digest(body, 5, 0, 1)
  assert_eq(metas.length(), 1)
  assert_eq(metas[0].func_index, 5)
  assert_eq(metas[0].block_ordinal, 0)
  assert_eq(metas[0].instr_index, 0)
  assert_eq(metas[0].edge_id, @trace.make_edge_id(5, 0))
  assert_eq(out.instrs.length(), 12 + 2)
  assert_eq(out.instrs[12].opcode, 0x01)
  assert_eq(out.instrs[13].opcode, 0x0B)
}

///|
test "digest instrumentation covers both if arms and the join" {
  let body = x_body([
    x_i32(1),
    x_ins(0x04, @wasm.Imm::BlockType(0x40)),
    x_op(0x01),
    x_op(0x05),
    x_op(0x01),
    x_op(0x0B),
    x_op(0x01),
    x_op(0x0B),
  ])
  let (_, metas) = @trace.instrument_body_trace_digest(body, 2, 0, 1)
  assert_eq(metas.length(), 4)
  let ordinals : Array[Int32] = []
  let indices : Array[Int32] = []
  for m in metas {
    ordinals.push(m.block_ordinal)
    indices.push(m.instr_index)
  }
  assert_eq(ordinals, [0, 1, 2, 3])
  assert_eq(indices, [0, 2, 4, 6])
}

///|
test "code after br is dead and the targeted end is a join" {
  let body = x_body([
    x_ins(0x02, @wasm.Imm::BlockType(0x40)),
    x_idx(0x0C, 0), // br 0
    x_op(0x01), // dead nop
    x_op(0x0B), // end: reachable from br
    x_op(0x01),
    x_op(0x0B),
  ])
  let (_, metas) = @trace.instrument_body_trace_digest(body, 0, 0, 1)
  assert_eq(metas.length(), 3)
  let indices : Array[Int32] = []
  for m in metas {
    indices.push(m.instr_index)
  }
  assert_eq(indices, [0, 1, 4])
}

///|
test "return ends reachability" {
  let body = x_body([x_op(0x0F), x_op(0x01), x_op(0x0B)])
  let (_, metas) = @trace.instrument_body_trace_digest(body, 0, 0, 1)
  assert_eq(metas.length(), 1)
  assert_eq(metas[0].instr_index, 0)
}

///|
test "trace accessor bodies read and reset the globals" {
  let get = @trace.build_trace_get_body(4)
  assert_eq(get.instrs.length(), 2)
  assert_eq(get.instrs[0].opcode, 0x23)
  match get.instrs[0].imm {
    @wasm.Imm::Idx(i) => assert_eq(i, 4)
    _ => abort("expected global index")
  }
  let edges = @trace.build_trace_edges_get_body(5)
  match edges.instrs[0].imm {
    @wasm.Imm::Idx(i) => assert_eq(i, 5)
    _ => abort("expected global index")
  }
  let reset = @trace.build_trace_reset_body(4, 5)
  assert_eq(reset.instrs.length(), 5)
  match reset.instrs[0].imm {
    @wasm.Imm::I64(v) => assert_eq(v, @trace.TRACE_HASH_INIT)
    _ => abort("expected i64 seed")
  }
  assert_eq(reset.instrs[1].opcode, 0x24)
  match reset.instrs[2].imm {
    @wasm.Imm::I64(v) => assert_eq(v, 0L)
    _ => abort("expected zero")
  }
  assert_eq(reset.instrs[3].opcode, 0x24)
}

///|
test "bitmap snippet writes the right byte and mask" {
  let snippet = @trace.build_bitmap_snippet(65536, 9)
  assert_eq(snippet.length(), 6)
  let opcodes : Array[Int32] = []
  for ins in snippet {
    opcodes.push(ins.opcode)
  }
  assert_eq(opcodes, [0x41, 0x41, 0x2D, 0x41, 0x72, 0x3A])
  match snippet[0].imm {
    @wasm.Imm::I32(v) => assert_eq(v, 65537)
    _ => abort("expected address")
  }
  match snippet[3].imm {
    @wasm.Imm::I32(v) => assert_eq(v, 2)
    _ => abort("expected mask")
  }
  match snippet[2].imm {
    @wasm.Imm::MemArg(align, offset) => {
      assert_eq(align, 0)
      assert_eq(offset, 0)
    }
    _ => abort("expected memarg")
  }
}

///|
test "bitmap instrumentation numbers edges from the start ordinal" {
  let body = x_body([
    x_i32(1),
    x_ins(0x04, @wasm.Imm::BlockType(0x40)),
    x_op(0x01),
    x_op(0x05),
    x_op(0x01),
    x_op(0x0B),
    x_op(0x01),
    x_op(0x0B),
  ])
  let (out, table) = @trace.instrument_body_bitmap(body, 6, 0, 4)
  assert_eq(table.base_offset, 0)
  assert_eq(table.entries.length(), 4)
  assert_eq(table.entries[0].edge_ordinal, 4)
  assert_eq(table.entries[3].edge_ordinal, 7)
  assert_eq(table.entries[0].func_idx, 6)
  assert_eq(out.instrs.length(), 4 * 6 + 8)
}

///|
test "bitmap base offset follows initial memory pages" {
  let with_mem : @wasm.Module = {
    types: [],
    imports: [],
    funcs: [],
    globals: [],
    exports: [],
    start: None,
    codes: [],
    passthrough: [(@wasm.SEC_MEMORY, b"\x01\x00\x02")],
    customs: [],
  }
  assert_eq(@trace.bitmap_base_offset(with_mem), Some(131072))
  let no_mem : @wasm.Module = {
    types: [],
    imports: [],
    funcs: [],
    globals: [],
    exports: [],
    start: None,
    codes: [],
    passthrough: [],
    customs: [],
  }
  assert_eq(@trace.bitmap_base_offset(no_mem), None)
}

///|
test "bitmap decoding aggregates edges, functions, and lines" {
  let table = @trace.EdgeTable::{
    base_offset: 0,
    entries: [
      @trace.EdgeTableEntry::{
        edge_ordinal: 0,
        func_idx: 7,
        instr_offset: 10,
        region_id: 0,
      },
      @trace.EdgeTableEntry::{
        edge_ordinal: 1,
        func_idx: 7,
        instr_offset: 20,
        region_id: 1,
      },
      @trace.EdgeTableEntry::{
        edge_ordinal: 9,
        func_idx: 8,
        instr_offset: 30,
        region_id: 0,
      },
    ],
  }
  // 字节 0 的 bit0 置位；字节 1 的 bit1 置位（边序号 9）
  let bitmap : Bytes = Bytes::from_array([0x01, 0x02])
  let summary = @trace.decode_edge_bitmap(bitmap, table)
  assert_eq(summary.edges_total, 3)
  assert_eq(summary.edges_hit, 2)
  assert_eq(summary.functions.length(), 2)
  assert_eq(summary.functions[0].func_idx, 7)
  assert_eq(summary.functions[0].edges_total, 2)
  assert_eq(summary.functions[0].edges_hit, 1)
  assert_eq(summary.functions[0].first_instr_offset, 10)
  assert_eq(summary.functions[1].func_idx, 8)
  assert_eq(summary.functions[1].edges_hit, 1)
  assert_eq(summary.lines_total, 3)
  assert_eq(summary.lines_hit, 2)
  assert_false(summary.edges[1].hit)
  assert_true(summary.edges[2].hit)
}

///|
test "out-of-range bitmap bytes count as unhit" {
  let table = @trace.EdgeTable::{
    base_offset: 100,
    entries: [
      @trace.EdgeTableEntry::{
        edge_ordinal: 0,
        func_idx: 0,
        instr_offset: 0,
        region_id: 0,
      },
    ],
  }
  let summary = @trace.decode_edge_bitmap(Bytes::from_array([0xFF]), table)
  assert_eq(summary.edges_total, 1)
  assert_eq(summary.edges_hit, 0)
  assert_eq(summary.lines_hit, 0)
}

///|
test "LCOV rendering emits the standard record fields" {
  let summary = @trace.decode_edge_bitmap(Bytes::from_array([0x01, 0x02]), {
    base_offset: 0,
    entries: [
      @trace.EdgeTableEntry::{
        edge_ordinal: 0,
        func_idx: 7,
        instr_offset: 10,
        region_id: 0,
      },
      @trace.EdgeTableEntry::{
        edge_ordinal: 1,
        func_idx: 7,
        instr_offset: 20,
        region_id: 1,
      },
      @trace.EdgeTableEntry::{
        edge_ordinal: 9,
        func_idx: 8,
        instr_offset: 30,
        region_id: 0,
      },
    ],
  })
  let lcov = @trace.render_lcov(summary, "src/demo.mbt")
  assert_true(lcov.contains("TN:\n"))
  assert_true(lcov.contains("SF:src/demo.mbt\n"))
  assert_true(lcov.contains("FN:10,f7\n"))
  assert_true(lcov.contains("FNDA:1,f7\n"))
  assert_true(lcov.contains("FNF:2\n"))
  assert_true(lcov.contains("FNH:2\n"))
  assert_true(lcov.contains("BRDA:20,0,1,-\n"))
  assert_true(lcov.contains("BRF:3\n"))
  assert_true(lcov.contains("BRH:2\n"))
  assert_true(lcov.contains("DA:20,0\n"))
  assert_true(lcov.contains("LF:3\n"))
  assert_true(lcov.contains("LH:2\n"))
  assert_true(lcov.has_suffix("end_of_record\n"))
}

///|
test "coverage JSON carries trace-coverage-v1 fields" {
  let summary = @trace.decode_edge_bitmap(Bytes::from_array([0x01]), {
    base_offset: 0,
    entries: [
      @trace.EdgeTableEntry::{
        edge_ordinal: 0,
        func_idx: 3,
        instr_offset: 12,
        region_id: 2,
      },
    ],
  })
  let json = @trace.render_coverage_json({ ..summary, source_file: "demo.wat", })
  assert_true(json.contains("\"schema_version\": \"trace-coverage-v1\""))
  assert_true(json.contains("\"source_file\": \"demo.wat\""))
  assert_true(json.contains("\"source_sha256\": \""))
  assert_true(json.contains("\"func_index\": 3"))
  assert_true(json.contains("\"region_id\": 2"))
  assert_true(json.contains("\"hit\": true"))
}

///|
test "trace options follow the policy mode" {
  let digest = @trace.TraceOptions::from_policy(
    { enabled: true, mode: "digest", include_edges: true, },
    0,
  )
  match digest.mode {
    @trace.TraceMode::Digest => ()
    _ => abort("expected digest mode")
  }
  assert_true(digest.include_edges)
  let bitmap = @trace.TraceOptions::from_policy(
    { enabled: true, mode: "bitmap", include_edges: false, },
    65536,
  )
  match bitmap.mode {
    @trace.TraceMode::Bitmap => ()
    _ => abort("expected bitmap mode")
  }
  assert_eq(bitmap.base_offset, 65536)
  assert_false(bitmap.include_edges)
}

///|
test "CM-29 LCOV strips CR and LF from source_file" {
  let summary = @trace.decode_edge_bitmap(Bytes::from_array([0x01]), {
    base_offset: 0,
    entries: [
      @trace.EdgeTableEntry::{
        edge_ordinal: 0,
        func_idx: 0,
        instr_offset: 1,
        region_id: 0,
      },
    ],
  })
  let lcov = @trace.render_lcov(summary, "src/a\r\nSF:evil.mbt")
  assert_true(lcov.contains("SF:src/aSF:evil.mbt\n"))
  assert_false(lcov.contains("\nSF:evil.mbt"))
}

///|
test "CM-14 bitmap_base_offset rejects imported memory 0 and min >= 32768" {
  let imported_mem : @wasm.Module = {
    types: [],
    imports: [
      {
        module_name: "env",
        field_name: "mem",
        kind: b'\x02',
        desc: b"\x00\x01",
      },
    ],
    funcs: [],
    globals: [],
    exports: [],
    start: None,
    codes: [],
    passthrough: [],
    customs: [],
  }
  assert_eq(@trace.bitmap_base_offset(imported_mem), None)
  let huge_mem : @wasm.Module = {
    types: [],
    imports: [],
    funcs: [],
    globals: [],
    exports: [],
    start: None,
    codes: [],
    passthrough: [(@wasm.SEC_MEMORY, b"\x01\x00\x80\x80\x02")],
    customs: [],
  }
  assert_eq(@trace.bitmap_base_offset(huge_mem), None)
}
