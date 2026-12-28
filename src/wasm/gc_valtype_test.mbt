///|
test "gc valtypes: unknown bytes are malformed at admission" {
  let header = b"\x00\x61\x73\x6d\x01\x00\x00\x00"
  let param_unknown = header + b"\x01\x05\x01\x60\x01\x7A\x00"
  let result_unknown = header + b"\x01\x05\x01\x60\x00\x01\x7A"
  let global_unknown = header + b"\x06\x04\x01\x7A\x00\x0B"
  let local_unknown = header +
    b"\x01\x04\x01\x60\x00\x00" +
    b"\x03\x02\x01\x00" +
    b"\x0A\x06\x01\x04\x01\x01\x7A\x0B"
  let table_unknown = header + b"\x04\x04\x01\x7A\x00\x00"
  let import_table_unknown = header +
    b"\x02\x09\x01\x01\x6D\x01\x74\x01\x7A\x00\x00"
  let element_unknown = header + b"\x09\x04\x01\x05\x7A\x00"
  let select_unknown = header +
    b"\x01\x04\x01\x60\x00\x00" +
    b"\x03\x02\x01\x00" +
    b"\x0A\x0B\x01\x09\x00\x41\x00\x41\x00\x1C\x01\x7A\x0B"
  let block_unknown = header +
    b"\x01\x04\x01\x60\x00\x00" +
    b"\x03\x02\x01\x00" +
    b"\x0A\x08\x01\x06\x00\x02\x7A\x01\x0B\x0B"
  let cases : Array[Bytes] = [
    param_unknown, result_unknown, global_unknown, local_unknown, table_unknown,
    import_table_unknown, element_unknown, select_unknown, block_unknown,
  ]
  for bytes in cases {
    let err = try @wasm.decode_module(bytes) catch {
      err => err
    } noraise {
      _ => abort("expected unknown type byte rejection")
    }
    assert_eq(err.code(), "LF-E001")
  }
  let param_err = try @wasm.decode_module(param_unknown) catch {
    err => err
  } noraise {
    _ => abort("expected unknown value type rejection")
  }
  assert_eq(param_err.reason(), "unknown value type 0x7a")
  let table_err = try @wasm.decode_module(table_unknown) catch {
    err => err
  } noraise {
    _ => abort("expected bad reftype rejection")
  }
  assert_eq(table_err.reason(), "bad reftype 0x7a")
  let import_table_err = try @wasm.decode_module(import_table_unknown) catch {
    err => err
  } noraise {
    _ => abort("expected bad import reftype rejection")
  }
  assert_eq(import_table_err.reason(), "bad reftype 0x7a")
  let select_err = try @wasm.decode_module(select_unknown) catch {
    err => err
  } noraise {
    _ => abort("expected unknown select valtype rejection")
  }
  assert_eq(select_err.reason(), "unknown value type 0x7a")
  let block_err = try @wasm.decode_module(block_unknown) catch {
    err => err
  } noraise {
    _ => abort("expected negative block type rejection")
  }
  assert_eq(block_err.reason(), "negative block type index")
  let graph_table = try @wasm.parse_gc_type_graph(table_unknown) catch {
    err => err
  } noraise {
    _ => abort("expected graph rejection")
  }
  assert_eq(graph_table.code(), "LF-E001")
  let inventory_block = try @wasm.scan_gc_instructions(block_unknown) catch {
    err => err
  } noraise {
    _ => abort("expected inventory rejection")
  }
  assert_eq(inventory_block.code(), "LF-E001")
  let _ = @wasm.parse_gc_type_graph(block_unknown)
}

///|
test "gc valtypes: defined GC bytes remain unsupported at admission" {
  let header = b"\x00\x61\x73\x6d\x01\x00\x00\x00"
  let param_gc = header + b"\x01\x05\x01\x60\x01\x6B\x00"
  let global_gc = header + b"\x06\x04\x01\x6B\x00\x0B"
  let table_gc = header + b"\x04\x04\x01\x6B\x00\x00"
  let import_table_gc = header + b"\x02\x09\x01\x01\x6D\x01\x74\x01\x6B\x00\x00"
  let element_gc = header + b"\x09\x04\x01\x05\x6B\x00"
  let select_gc = header +
    b"\x01\x04\x01\x60\x00\x00" +
    b"\x03\x02\x01\x00" +
    b"\x0A\x0B\x01\x09\x00\x41\x00\x41\x00\x1C\x01\x6B\x0B"
  let block_gc = header +
    b"\x01\x04\x01\x60\x00\x00" +
    b"\x03\x02\x01\x00" +
    b"\x0A\x08\x01\x06\x00\x02\x6B\x01\x0B\x0B"
  let cases : Array[Bytes] = [
    param_gc, global_gc, table_gc, import_table_gc, element_gc, select_gc, block_gc,
  ]
  for bytes in cases {
    let err = try @wasm.decode_module(bytes) catch {
      err => err
    } noraise {
      _ => abort("expected GC type rejection")
    }
    assert_eq(err.code(), "LF-E002")
  }
  let block_err = try @wasm.decode_module(block_gc) catch {
    err => err
  } noraise {
    _ => abort("expected GC block type rejection")
  }
  assert_eq(block_err.reason(), "GC (struct heap type)")
  let _ = @wasm.parse_gc_type_graph(block_gc)
  let _ = @wasm.scan_gc_instructions(block_gc)
  let _ = @wasm.parse_gc_type_graph(select_gc)
  let _ = @wasm.scan_gc_instructions(select_gc)
}

///|
test "gc valtypes: block type indices decode through s33" {
  let header = b"\x00\x61\x73\x6d\x01\x00\x00\x00"
  let padded = header +
    b"\x01\x07\x02\x60\x00\x00\x60\x00\x00" +
    b"\x03\x02\x01\x01" +
    b"\x0A\x09\x01\x07\x00\x02\x81\x00\x01\x0B\x0B"
  let m = @wasm.decode_module(padded)
  match m.codes[0].instrs[0].imm {
    @wasm.Imm::BlockTypeIdx(i) => assert_eq(i, 1)
    _ => abort("expected block type index")
  }
  assert_eq(@wasm.encode_instr(m.codes[0].instrs[0]), b"\x02\x01")
  let wide = @wasm.Instr::{
    opcode: 0x02,
    name: "block",
    imm: @wasm.Imm::BlockTypeIdx(64),
    offset: 0,
  }
  assert_eq(@wasm.encode_instr(wide), b"\x02\xc0\x00")
}

///|
test "gc valtypes: invalid block type indices are malformed" {
  let header = b"\x00\x61\x73\x6d\x01\x00\x00\x00"
  let prefix = header +
    b"\x01\x07\x02\x60\x00\x00\x60\x00\x00" +
    b"\x03\x02\x01\x01"
  let cases : Array[(Bytes, String)] = [
    (
      prefix + b"\x0A\x0C\x01\x0A\x00\x02\xFF\xFF\xFF\xFF\x7F\x01\x0B\x0B",
      "block type index overflow",
    ),
    (
      prefix + b"\x0A\x0D\x01\x0B\x00\x02\x80\x80\x80\x80\x80\x00\x01\x0B\x0B",
      "block type LEB too long",
    ),
    (
      prefix + b"\x0A\x0C\x01\x0A\x00\x02\x80\x80\x80\x80\x08\x01\x0B\x0B",
      "block type index exceeds addressable range",
    ),
  ]
  for (bytes, reason) in cases {
    let err = try @wasm.decode_module(bytes) catch {
      err => err
    } noraise {
      _ => abort("expected invalid block type index rejection")
    }
    assert_eq(err.code(), "LF-E001")
    assert_eq(err.reason(), reason)
  }
}

///|
test "gc valtypes: typed select result arity must be one" {
  let header = b"\x00\x61\x73\x6d\x01\x00\x00\x00"
  let prefix = header + b"\x01\x04\x01\x60\x00\x00" + b"\x03\x02\x01\x00"
  let zero = prefix + b"\x0A\x06\x01\x04\x00\x1C\x00\x0B"
  let two = prefix + b"\x0A\x08\x01\x06\x00\x1C\x02\x7F\x7F\x0B"
  for bytes in [zero, two] {
    let err = try @wasm.decode_module(bytes) catch {
      err => err
    } noraise {
      _ => abort("expected select arity rejection")
    }
    assert_eq(err.code(), "LF-E001")
    assert_eq(err.reason(), "select result arity must be 1")
    let scan = try @wasm.scan_gc_instructions(bytes) catch {
      err => err
    } noraise {
      _ => abort("expected select arity rejection")
    }
    assert_eq(scan.code(), "LF-E001")
    assert_eq(scan.reason(), "select result arity must be 1")
  }
  let one = prefix + b"\x0A\x07\x01\x05\x00\x1C\x01\x7F\x0B"
  let _ = @wasm.decode_module(one)
  let _ = @wasm.scan_gc_instructions(one)
}

///|
/// rec group 是类型节的一个原始条目，但占多个类型索引；追加布局的类型
/// 基址必须按索引空间计数，不能按条目数计数。
test "gc v5: type index count expands rec groups" {
  let entries : Array[Bytes] = [b"\x4e\x03", b"\x60\x00\x00"]
  assert_eq(@wasm.type_index_count(entries), 4)
  let plain : Array[Bytes] = [b"\x60\x00\x00", b"\x5e\x7f\x00"]
  assert_eq(@wasm.type_index_count(plain), 2)
}

///|
test "CM-11 br_on_cast rejects OOB label and heaptype in decode_module_gc_v2" {
  let header = b"\x00\x61\x73\x6d\x01\x00\x00\x00"
  let prefix = header + b"\x01\x04\x01\x60\x00\x00" + b"\x03\x02\x01\x00"
  // br_on_cast flags=0 label=2 (OOB, frames=0) heap1=eq(0x6D) heap2=i31(0x6C)
  let oob_label = prefix + b"\x0A\x09\x01\x07\x00\xFB\x18\x00\x02\x6D\x6C\x0B"
  let err1 = try @wasm.decode_module_gc_v2(oob_label) catch {
    err => err
  } noraise {
    _ => abort("expected LF-E001 for br_on_cast OOB label")
  }
  assert_eq(err1.code(), "LF-E001")
  // br_on_cast flags=0 label=0 heap1=type#5 (OOB, only 1 type) heap2=i31(0x6C)
  let oob_heap = prefix + b"\x0A\x09\x01\x07\x00\xFB\x18\x00\x00\x05\x6C\x0B"
  let err2 = try @wasm.decode_module_gc_v2(oob_heap) catch {
    err => err
  } noraise {
    _ => abort("expected LF-E001 for br_on_cast OOB heaptype")
  }
  assert_eq(err2.code(), "LF-E001")
}

///|
/// P2-2 回归：exn (0x69) 与 noexn (0x74) 抽象堆类型在 GC v2 解码中必须作为不支持特性拒绝。
test "p2-2: exn and noexn heap types are rejected as unsupported" {
  let header = b"\x00\x61\x73\x6d\x01\x00\x00\x00"
  let exn_mod = header + b"\x01\x06\x01\x60\x01\x63\x69\x00"
  let noexn_mod = header + b"\x01\x06\x01\x60\x01\x63\x74\x00"
  for mod_bytes in [exn_mod, noexn_mod] {
    let err = try @wasm.decode_module_gc_v2(mod_bytes) catch {
      e => e
    } noraise {
      _ => abort("expected LF-E002 for exception handling heap type")
    }
    assert_eq(err.code(), "LF-E002")
  }
  let r_exn = @wasm.Reader::new(b"\x69")
  let e1 = try @wasm.read_heaptype_imm(r_exn) catch {
    e => e
  } noraise {
    _ => abort("expected read_heaptype_imm to reject 0x69")
  }
  assert_eq(e1.code(), "LF-E002")
  let r_noexn = @wasm.Reader::new(b"\x74")
  let e2 = try @wasm.read_heaptype_imm(r_noexn) catch {
    e => e
  } noraise {
    _ => abort("expected read_heaptype_imm to reject 0x74")
  }
  assert_eq(e2.code(), "LF-E002")
}
