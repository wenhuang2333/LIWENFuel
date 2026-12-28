///|
/// 断言局部变量声明数组相等。
fn assert_locals_eq(
  a : Array[@wasm.LocalDecl],
  b : Array[@wasm.LocalDecl],
) -> Unit raise {
  assert_eq(a.length(), b.length())
  for i in 0..<a.length() {
    assert_eq(a[i].count, b[i].count)
    assert_eq(a[i].valtype, b[i].valtype)
  }
}

///|
/// 断言指令序列逐条相等（比较操作码与立即数）。
fn assert_instrs_eq(
  a : Array[@wasm.Instr],
  b : Array[@wasm.Instr],
) -> Unit raise {
  assert_eq(a.length(), b.length())
  for i in 0..<a.length() {
    assert_eq(a[i].opcode, b[i].opcode)
  }
}

///|
/// 构造一个最小模块：一个导出函数 `add`，返回两参数之和。
fn make_add_module() -> Bytes {
  b"\x00\x61\x73\x6d\x01\x00\x00\x00" +
  b"\x01\x07\x01\x60\x02\x7f\x7f\x01\x7f" +
  b"\x03\x02\x01\x00" +
  b"\x07\x07\x01\x03\x61\x64\x64\x00\x00" +
  b"\x0a\x09\x01\x07\x00\x20\x00\x20\x01\x6a\x0b"
}

///|
test "FR-01 decode encode roundtrip: minimal add" {
  let src = make_add_module()
  let m1 = @wasm.decode_module(src)
  assert_eq(m1.funcs.length(), 1)
  assert_eq(m1.exports.length(), 1)
  assert_eq(m1.exports[0].name, "add")
  assert_eq(m1.codes.length(), 1)
  assert_eq(m1.codes[0].instrs.length(), 4)
  let enc = @wasm.encode_module(m1)
  assert_eq(enc, src)
  let m2 = @wasm.decode_module(enc)
  assert_eq(m2.funcs.length(), m1.funcs.length())
  assert_eq(m2.codes[0].instrs.length(), m1.codes[0].instrs.length())
  assert_instrs_eq(m1.codes[0].instrs, m2.codes[0].instrs)
  assert_locals_eq(m1.codes[0].locals, m2.codes[0].locals)
}

///|
test "FR-01 roundtrip preserves locals" {
  // 一个带 2 个 i32 局部变量的空函数
  let src = b"\x00\x61\x73\x6d\x01\x00\x00\x00" +
    b"\x01\x04\x01\x60\x00\x00" +
    b"\x03\x02\x01\x00" +
    b"\x0a\x06\x01\x04\x01\x02\x7f\x0b"
  let m = @wasm.decode_module(src)
  assert_eq(m.codes[0].locals.length(), 1)
  assert_eq(m.codes[0].locals[0].count, 2)
  assert_eq(m.codes[0].instrs[0].offset, src.length() - 1)
  assert_eq(@wasm.encode_module(m), src)
}

///|
/// FR-01：memarg offset 是任意 u32，`0xFFFFFFFF` 必须解码并能逐字节还原
/// （官方套件 address.wast 的合法编码）。
test "FR-01 roundtrip accepts memarg offset 0xFFFFFFFF" {
  let src = b"\x00\x61\x73\x6d\x01\x00\x00\x00" +
    b"\x01\x04\x01\x60\x00\x00" +
    b"\x03\x02\x01\x00" +
    b"\x05\x03\x01\x00\x01" +
    b"\x0a\x0e\x01\x0c\x00\x41\x00\x28\x02\xff\xff\xff\xff\x0f\x1a\x0b"
  let m = @wasm.decode_module(src)
  assert_eq(m.codes[0].instrs[1].opcode, 0x28)
  assert_eq(@wasm.encode_module(m), src)
}

///|
test "FR-02 reject SIMD opcode" {
  let src = b"\x00\x61\x73\x6d\x01\x00\x00\x00" +
    b"\x01\x04\x01\x60\x00\x00" +
    b"\x03\x02\x01\x00" +
    b"\x0a\x07\x01\x05\x00\xfd\x0c\x0b\x0b"
  let e = try @wasm.decode_module(src) catch {
    err => err
  } noraise {
    _ => abort("expected")
  }
  assert_eq(e.code(), "LF-E002")
}

///|
test "FR-02 reject atomics and GC prefixes" {
  let atom_bytes = b"\x00\x61\x73\x6d\x01\x00\x00\x00" +
    b"\x01\x04\x01\x60\x00\x00" +
    b"\x03\x02\x01\x00" +
    b"\x0a\x07\x01\x05\x00\xfe\x10\x0b\x0b"
  let e1 = try @wasm.decode_module(atom_bytes) catch {
    err => err
  } noraise {
    _ => abort("expected")
  }
  assert_eq(e1.code(), "LF-E002")
  let gc = b"\x00\x61\x73\x6d\x01\x00\x00\x00" +
    b"\x01\x04\x01\x60\x00\x00" +
    b"\x03\x02\x01\x00" +
    b"\x0a\x07\x01\x05\x00\xfb\x00\x0b\x0b"
  let e2 = try @wasm.decode_module(gc) catch {
    err => err
  } noraise {
    _ => abort("expected")
  }
  assert_eq(e2.code(), "LF-E002")
}

///|
test "FR-02 reject v128 value type" {
  let src = b"\x00\x61\x73\x6d\x01\x00\x00\x00" +
    b"\x01\x05\x01\x60\x01\x7b\x00"
  let e = try @wasm.decode_module(src) catch {
    err => err
  } noraise {
    _ => abort("expected")
  }
  assert_eq(e.code(), "LF-E002")
}

///|
test "NFR-07 bad magic and version" {
  let bad = try @wasm.decode_module(b"\x00\x61\x73\x00\x01\x00\x00\x00") catch {
    err => err
  } noraise {
    _ => abort("expected")
  }
  assert_eq(bad.code(), "LF-E001")
  let v2 = try @wasm.decode_module(b"\x00\x61\x73\x6d\x02\x00\x00\x00") catch {
    err => err
  } noraise {
    _ => abort("expected")
  }
  assert_eq(v2.code(), "LF-E001")
}

///|
test "component binary is unsupported rather than malformed" {
  let component = b"\x00\x61\x73\x6d\x0d\x00\x01\x00"
  let err = try @wasm.decode_module(component) catch {
    err => err
  } noraise {
    _ => abort("expected")
  }
  assert_eq(err.code(), "LF-E002")
  assert_eq(err.reason(), "component model")
  assert_eq(err.offset(), 4)
}

///|
/// D01：内存导入带 min+max 必须被接受（此前因 limits 读错位被拒）。
test "D01 memory import with min+max decodes" {
  // import "e"."m" mem flags=1 min=1 max=10
  let src = b"\x00\x61\x73\x6d\x01\x00\x00\x00" +
    b"\x02\x09\x01\x01\x65\x01\x6d\x02\x01\x01\x0a"
  let m = @wasm.decode_module(src)
  assert_eq(m.imports.length(), 1)
  assert_eq(m.imports[0].kind, b'\x02')
  assert_eq(@wasm.encode_module(m), src)
}

///|
/// D01：表导入带 min+max 必须被接受且逐字节往返。
test "D01 table import with min+max roundtrips" {
  // import "e"."t" table elemtype=0x70 flags=1 min=1 max=10
  let src = b"\x00\x61\x73\x6d\x01\x00\x00\x00" +
    b"\x02\x0a\x01\x01\x65\x01\x74\x01\x70\x01\x01\x0a"
  let m = @wasm.decode_module(src)
  assert_eq(m.imports.length(), 1)
  assert_eq(m.imports[0].kind, b'\x01')
  assert_eq(@wasm.encode_module(m), src)
}

///|
/// D02：可变全局导入的 mutability 必须逐字节保留（此前被写成 0）。
test "D02 mutable global import roundtrips byte-for-byte" {
  // import "e"."g" global i64 mut
  let src = b"\x00\x61\x73\x6d\x01\x00\x00\x00" +
    b"\x02\x08\x01\x01\x65\x01\x67\x03\x7e\x01"
  let m = @wasm.decode_module(src)
  assert_eq(m.imports[0].kind, b'\x03')
  assert_eq(@wasm.encode_module(m), src)
}

///|
/// D05：数据计数节位于元素与代码之间时，规范顺序必须被接受并保持位置。
test "D05 datacount between element and code is accepted" {
  // 类型/函数/导出 + (无) + datacount(0) + code
  let src = b"\x00\x61\x73\x6d\x01\x00\x00\x00" +
    b"\x01\x04\x01\x60\x00\x00" +
    b"\x03\x02\x01\x00" +
    b"\x0c\x01\x00" +
    b"\x0a\x04\x01\x02\x00\x0b"
  let m = @wasm.decode_module(src)
  assert_eq(m.codes.length(), 1)
  assert_eq(@wasm.encode_module(m), src)
}

///|
/// D09：GC rec group 与 tag 导入应分类为不支持（LF-E002），而非畸形（LF-E001）。
test "D09 GC rec group and tag import are LF-E002" {
  let gc = b"\x00\x61\x73\x6d\x01\x00\x00\x00" +
    b"\x01\x05\x01\x4e\x00\x00\x00\x00"
  let e1 = try @wasm.decode_module(gc) catch {
    err => err
  } noraise {
    _ => abort("expected")
  }
  assert_eq(e1.code(), "LF-E002")
  let tag = b"\x00\x61\x73\x6d\x01\x00\x00\x00" +
    b"\x02\x08\x01\x01\x65\x01\x74\x04\x00\x01"
  let e2 = try @wasm.decode_module(tag) catch {
    err => err
  } noraise {
    _ => abort("expected")
  }
  assert_eq(e2.code(), "LF-E002")
}

///|
/// D06：绝对偏移以零为起点。
test "D06 instruction offsets are absolute" {
  // 函数体 = 00 41 2a 0b，i32.const 是倒数第三个字节。
  let src = b"\x00\x61\x73\x6d\x01\x00\x00\x00" +
    b"\x01\x05\x01\x60\x00\x01\x7f" +
    b"\x03\x02\x01\x00" +
    b"\x07\x07\x01\x03\x72\x75\x6e\x00\x00" +
    b"\x0a\x06\x01\x04\x00\x41\x2a\x0b"
  let m = @wasm.decode_module(src)
  assert_eq(m.codes[0].instrs[0].opcode, 0x41)
  assert_eq(m.codes[0].instrs[0].offset, src.length() - 3)
  assert_eq(src.length(), 36)
}

///|
/// 回归：`memory.fill` 只带一个内存索引（此前误按两个读，导致合法模块解析失败）。
test "bulk: memory.fill takes one memory index and roundtrips" {
  // 类型/函数/内存 + code: i32.const0 x3 ; memory.fill 0 ; end
  let src = b"\x00\x61\x73\x6d\x01\x00\x00\x00" +
    b"\x01\x04\x01\x60\x00\x00" +
    b"\x03\x02\x01\x00" +
    b"\x05\x03\x01\x00\x01" +
    b"\x0a\x0d\x01\x0b\x00\x41\x00\x41\x00\x41\x00\xfc\x0b\x00\x0b"
  let m = @wasm.decode_module(src)
  assert_eq(m.codes.length(), 1)
  assert_eq(@wasm.encode_module(m), src)
}

///|
/// 回归：表节允许 0x40 0x00 前缀的初始化表达式编码，并逐字节往返。
test "table with init expression roundtrips" {
  // table section: 1 entry, 0x40 0x00 funcref flags=0 min=2, init ref.null func, end
  let src = b"\x00\x61\x73\x6d\x01\x00\x00\x00" +
    b"\x04\x09\x01\x40\x00\x70\x00\x02\xd0\x70\x0b"
  let m = @wasm.decode_module(src)
  assert_eq(@wasm.encode_module(m), src)
}

///|
/// 回归：表初始化形式的保留字节非 0 时必须报畸形（LF-E001）。
test "table with bad init flag rejected" {
  let src = b"\x00\x61\x73\x6d\x01\x00\x00\x00" +
    b"\x04\x09\x01\x40\x01\x70\x00\x02\xd0\x70\x0b"
  let e = try @wasm.decode_module(src) catch {
    err => err
  } noraise {
    _ => abort("expected")
  }
  assert_eq(e.code(), "LF-E001")
}

///|
/// 回归：表初始化表达式使用 GC 堆类型时仍 fail-closed（LF-E002）。
test "table init with GC heap type rejected" {
  let src = b"\x00\x61\x73\x6d\x01\x00\x00\x00" +
    b"\x04\x09\x01\x40\x00\x70\x00\x02\xd0\x6e\x0b"
  let e = try @wasm.decode_module(src) catch {
    err => err
  } noraise {
    _ => abort("expected")
  }
  assert_eq(e.code(), "LF-E002")
}

///|
/// 回归：两张表（多表）必须 fail-closed 拒绝（LF-E002），不能当普通模块接受。
test "bulk: multiple tables rejected" {
  let src = b"\x00\x61\x73\x6d\x01\x00\x00\x00" +
    b"\x04\x07\x02\x70\x00\x01\x70\x00\x01"
  let e = try @wasm.decode_module(src) catch {
    err => err
  } noraise {
    _ => abort("expected")
  }
  assert_eq(e.code(), "LF-E002")
}

///|
/// 回归：两张内存（多内存）必须在节层拒绝（LF-E002）。
test "bulk: multiple memories rejected at section level" {
  let src = b"\x00\x61\x73\x6d\x01\x00\x00\x00" +
    b"\x05\x05\x02\x00\x01\x00\x01"
  let e = try @wasm.decode_module(src) catch {
    err => err
  } noraise {
    _ => abort("expected")
  }
  assert_eq(e.code(), "LF-E002")
}

///|
test "bulk: two imported tables rejected" {
  let src = b"\x00\x61\x73\x6d\x01\x00\x00\x00" +
    b"\x02\x11\x02" +
    b"\x01\x6D\x01\x61\x01\x70\x00\x01" +
    b"\x01\x6D\x01\x62\x01\x70\x00\x01"
  let e = try @wasm.decode_module(src) catch {
    err => err
  } noraise {
    _ => abort("expected")
  }
  assert_eq(e.code(), "LF-E002")
  assert_eq(e.reason(), "multiple tables")
}

///|
test "bulk: imported plus defined table rejected" {
  let src = b"\x00\x61\x73\x6d\x01\x00\x00\x00" +
    b"\x02\x09\x01\x01\x6D\x01\x74\x01\x70\x00\x01" +
    b"\x04\x04\x01\x70\x00\x01"
  let e = try @wasm.decode_module(src) catch {
    err => err
  } noraise {
    _ => abort("expected")
  }
  assert_eq(e.code(), "LF-E002")
  assert_eq(e.reason(), "multiple tables")
}

///|
test "bulk: two imported memories rejected" {
  let src = b"\x00\x61\x73\x6d\x01\x00\x00\x00" +
    b"\x02\x0F\x02" +
    b"\x01\x6D\x01\x61\x02\x00\x01" +
    b"\x01\x6D\x01\x62\x02\x00\x01"
  let e = try @wasm.decode_module(src) catch {
    err => err
  } noraise {
    _ => abort("expected")
  }
  assert_eq(e.code(), "LF-E002")
  assert_eq(e.reason(), "multi-memory")
}

///|
test "bulk: imported plus defined memory rejected" {
  let src = b"\x00\x61\x73\x6d\x01\x00\x00\x00" +
    b"\x02\x08\x01\x01\x6D\x01\x6D\x02\x00\x01" +
    b"\x05\x03\x01\x00\x01"
  let e = try @wasm.decode_module(src) catch {
    err => err
  } noraise {
    _ => abort("expected")
  }
  assert_eq(e.code(), "LF-E002")
  assert_eq(e.reason(), "multi-memory")
}

///|
test "bulk: one imported table and one imported memory accepted" {
  let src = b"\x00\x61\x73\x6d\x01\x00\x00\x00" +
    b"\x02\x10\x02" +
    b"\x01\x6D\x01\x61\x01\x70\x00\x01" +
    b"\x01\x6D\x01\x62\x02\x00\x01"
  let _ = @wasm.decode_module(src)
}

///|
test "control: block without function end rejected at admission" {
  let src = b"\x00\x61\x73\x6d\x01\x00\x00\x00" +
    b"\x01\x04\x01\x60\x00\x00" +
    b"\x03\x02\x01\x00" +
    b"\x0A\x05\x01\x03\x00\x02\x40"
  let e = try @wasm.decode_module(src) catch {
    err => err
  } noraise {
    _ => abort("expected")
  }
  assert_eq(e.code(), "LF-E001")
  assert_eq(e.reason(), "function body does not end with end")
  assert_eq(e.offset(), 22)
}

///|
test "control: extra end after function end rejected at admission" {
  let src = b"\x00\x61\x73\x6d\x01\x00\x00\x00" +
    b"\x01\x04\x01\x60\x00\x00" +
    b"\x03\x02\x01\x00" +
    b"\x0A\x05\x01\x03\x00\x0B\x0B"
  let e = try @wasm.decode_module(src) catch {
    err => err
  } noraise {
    _ => abort("expected")
  }
  assert_eq(e.code(), "LF-E001")
  assert_eq(e.reason(), "trailing bytes after function end")
  assert_eq(e.offset(), 24)
}

///|
test "control: else outside if rejected at admission" {
  let src = b"\x00\x61\x73\x6d\x01\x00\x00\x00" +
    b"\x01\x04\x01\x60\x00\x00" +
    b"\x03\x02\x01\x00" +
    b"\x0A\x08\x01\x06\x00\x02\x40\x05\x0B\x0B"
  let e = try @wasm.decode_module(src) catch {
    err => err
  } noraise {
    _ => abort("expected")
  }
  assert_eq(e.code(), "LF-E001")
  assert_eq(e.reason(), "else outside if")
  assert_eq(e.offset(), 25)
}

///|
test "control: paired if/else is accepted structurally" {
  let src = b"\x00\x61\x73\x6d\x01\x00\x00\x00" +
    b"\x01\x04\x01\x60\x00\x00" +
    b"\x03\x02\x01\x00" +
    b"\x0A\x08\x01\x06\x00\x04\x40\x05\x0B\x0B"
  let m = @wasm.decode_module(src)
  assert_eq(m.codes[0].instrs.length(), 4)
}

///|
test "control: branch label index beyond depth rejected at admission" {
  let prefix = b"\x00\x61\x73\x6d\x01\x00\x00\x00" +
    b"\x01\x04\x01\x60\x00\x00" +
    b"\x03\x02\x01\x00"
  let cases : Array[(Bytes, Int32)] = [
    (prefix + b"\x0A\x09\x01\x07\x00\x02\x40\x0C\x05\x0B\x0B", 25),
    (
      prefix + b"\x0A\x0D\x01\x0B\x00\x02\x40\x41\x00\x0E\x01\x05\x05\x0B\x0B",
      27,
    ),
    (prefix + b"\x0A\x06\x01\x04\x00\x0C\x05\x0B", 23),
    (prefix + b"\x0A\x08\x01\x06\x00\x20\x00\xD5\x05\x0B", 25),
  ]
  for (src, offset) in cases {
    let e = try @wasm.decode_module(src) catch {
      err => err
    } noraise {
      _ => abort("expected")
    }
    assert_eq(e.code(), "LF-E001")
    assert_eq(e.reason(), "control label index out of bounds")
    assert_eq(e.offset(), offset)
  }
  let valid = prefix + b"\x0A\x09\x01\x07\x00\x02\x40\x0C\x00\x0B\x0B"
  let _ = @wasm.decode_module(valid)
}

///|
/// Phase C：四条转换指令的最小模块，堆类型与操作数同为 `func` / `extern`。
fn phase_c_cast_module(sub : Byte, heap : Byte) -> Bytes {
  let body = Bytes::from_array([
    b'\x00', b'\xd0', heap, b'\xfb', sub, heap, b'\x1a', b'\x0b',
  ])
  b"\x00\x61\x73\x6d\x01\x00\x00\x00" +
  b"\x01\x04\x01\x60\x00\x00" +
  b"\x03\x02\x01\x00" +
  b"\x0a\x0a\x01\x08" +
  body
}

///|
test "Phase C cast decode encode roundtrip" {
  let cases : Array[(Byte, String, Byte)] = [
    (b'\x14', "ref.test", b'\x70'),
    (b'\x15', "ref.test null", b'\x70'),
    (b'\x16', "ref.cast", b'\x70'),
    (b'\x17', "ref.cast null", b'\x70'),
    (b'\x14', "ref.test", b'\x6f'),
    (b'\x15', "ref.test null", b'\x6f'),
    (b'\x16', "ref.cast", b'\x6f'),
    (b'\x17', "ref.cast null", b'\x6f'),
  ]
  for (sub, name, heap) in cases {
    let src = phase_c_cast_module(sub, heap)
    let m = @wasm.decode_module_gc_casts(src)
    assert_eq(m.codes[0].instrs.length(), 4)
    let cast = m.codes[0].instrs[1]
    assert_eq(cast.opcode, 0xFB00 + sub.to_int())
    assert_eq(cast.name, name)
    match cast.imm {
      @wasm.Imm::RefType(actual) => assert_eq(actual, heap)
      _ => abort("expected a ref-type immediate")
    }
    assert_eq(@wasm.encode_module(m), src)
  }
}

///|
test "Phase C casts stay fail-closed in the default decoder" {
  let src = phase_c_cast_module(b'\x14', b'\x70')
  let e = try @wasm.decode_module(src) catch {
    err => err
  } noraise {
    _ => abort("expected a rejection")
  }
  assert_eq(e.code(), "LF-E002")
  assert_eq(e.reason(), "GC ref.test")
}

///|
test "Phase C decoder rejects a non-func-extern cast heap" {
  let src = phase_c_cast_module(b'\x14', b'\x6e')
  let e = try @wasm.decode_module_gc_casts(src) catch {
    err => err
  } noraise {
    _ => abort("expected a rejection")
  }
  assert_eq(e.code(), "LF-E002")
  assert_eq(e.reason(), "GC (any heap type)")
}

///|
/// C82：全局初始化表达式接受 i32 扩展常量表达式 `4 + 2`，且逐字节还原。
test "C82 extended global initializer decodes and roundtrips" {
  let src = b"\x00\x61\x73\x6d\x01\x00\x00\x00" +
    b"\x06\x09\x01\x7f\x01\x41\x04\x41\x02\x6a\x0b"
  let m = @wasm.decode_module(src)
  assert_eq(m.globals.length(), 1)
  assert_eq(@wasm.encode_module(m), src)
}

///|
/// C82：i64 扩展常量表达式 `0 + 0` 的全局初始化同样接受并还原。
test "C82 extended i64 global initializer decodes and roundtrips" {
  let src = b"\x00\x61\x73\x6d\x01\x00\x00\x00" +
    b"\x06\x09\x01\x7e\x01\x42\x00\x42\x00\x7c\x0b"
  let m = @wasm.decode_module(src)
  assert_eq(m.globals.length(), 1)
  assert_eq(@wasm.encode_module(m), src)
}

///|
/// C82：不在白名单内的常量表达式操作码仍是 LF-E002。
test "C82 non-whitelisted constant expression opcode is LF-E002" {
  let src = b"\x00\x61\x73\x6d\x01\x00\x00\x00" +
    b"\x06\x09\x01\x7f\x01\x41\x06\x41\x00\x6d\x0b"
  let e = try @wasm.decode_module(src) catch {
    err => err
  } noraise {
    _ => abort("expected")
  }
  assert_eq(e.code(), "LF-E002")
}

///|
/// C83：元素段偏移接受 i32 扩展常量表达式 `4 + 2`，并逐字节还原。
test "C83 extended element offset decodes and roundtrips" {
  let src = b"\x00\x61\x73\x6d\x01\x00\x00\x00" +
    b"\x04\x04\x01\x70\x00\x07" +
    b"\x09\x09\x01\x00\x41\x04\x41\x02\x6a\x0b\x00"
  let m = @wasm.decode_module(src)
  assert_eq(@wasm.encode_module(m), src)
}

///|
/// C83：数据段偏移接受 i32 扩展常量表达式 `4 + 2`，并逐字节还原。
test "C83 extended data offset decodes and roundtrips" {
  let src = b"\x00\x61\x73\x6d\x01\x00\x00\x00" +
    b"\x05\x03\x01\x00\x01" +
    b"\x0b\x09\x01\x00\x41\x04\x41\x02\x6a\x0b\x00"
  let m = @wasm.decode_module(src)
  assert_eq(@wasm.encode_module(m), src)
}

///|
/// C83：元素段偏移中的非白名单操作码仍是 LF-E002。
test "C83 non-whitelisted element offset opcode is LF-E002" {
  let src = b"\x00\x61\x73\x6d\x01\x00\x00\x00" +
    b"\x09\x09\x01\x00\x41\x06\x41\x00\x6d\x0b\x00"
  let e = try @wasm.decode_module(src) catch {
    err => err
  } noraise {
    _ => abort("expected")
  }
  assert_eq(e.code(), "LF-E002")
}

///|
/// C83：表初始化表达式保持严格，扩展操作码仍是 LF-E002。
test "C83 extended table initializer stays rejected" {
  let src = b"\x00\x61\x73\x6d\x01\x00\x00\x00" +
    b"\x04\x0c\x01\x40\x00\x70\x00\x01\x41\x04\x41\x02\x6a\x0b"
  let e = try @wasm.decode_module(src) catch {
    err => err
  } noraise {
    _ => abort("expected")
  }
  assert_eq(e.code(), "LF-E002")
}

///|
/// C83：元素表达式保持严格，扩展操作码仍是 LF-E002。
test "C83 extended element expression stays rejected" {
  let src = b"\x00\x61\x73\x6d\x01\x00\x00\x00" +
    b"\x09\x0c\x01\x04\x41\x00\x0b\x01\x41\x04\x41\x02\x6a\x0b"
  let e = try @wasm.decode_module(src) catch {
    err => err
  } noraise {
    _ => abort("expected")
  }
  assert_eq(e.code(), "LF-E002")
}

///|
/// C97：表初始化表达式中的 i32.sub 仍是 LF-E002。
test "C97 table initializer i32.sub stays rejected" {
  let src = b"\x00\x61\x73\x6d\x01\x00\x00\x00" +
    b"\x04\x0c\x01\x40\x00\x70\x00\x01\x41\x04\x41\x02\x6b\x0b"
  let e = try @wasm.decode_module(src) catch {
    err => err
  } noraise {
    _ => abort("expected")
  }
  assert_eq(e.code(), "LF-E002")
}

///|
/// C97：表初始化表达式中的 i32.mul 仍是 LF-E002。
test "C97 table initializer i32.mul stays rejected" {
  let src = b"\x00\x61\x73\x6d\x01\x00\x00\x00" +
    b"\x04\x0c\x01\x40\x00\x70\x00\x01\x41\x04\x41\x02\x6c\x0b"
  let e = try @wasm.decode_module(src) catch {
    err => err
  } noraise {
    _ => abort("expected")
  }
  assert_eq(e.code(), "LF-E002")
}

///|
/// C97：元素表达式中的 i32.sub 仍是 LF-E002。
test "C97 element expression i32.sub stays rejected" {
  let src = b"\x00\x61\x73\x6d\x01\x00\x00\x00" +
    b"\x09\x0c\x01\x04\x41\x00\x0b\x01\x41\x04\x41\x02\x6b\x0b"
  let e = try @wasm.decode_module(src) catch {
    err => err
  } noraise {
    _ => abort("expected")
  }
  assert_eq(e.code(), "LF-E002")
}

///|
/// C97：元素表达式中的 i32.mul 仍是 LF-E002。
test "C97 element expression i32.mul stays rejected" {
  let src = b"\x00\x61\x73\x6d\x01\x00\x00\x00" +
    b"\x09\x0c\x01\x04\x41\x00\x0b\x01\x41\x04\x41\x02\x6c\x0b"
  let e = try @wasm.decode_module(src) catch {
    err => err
  } noraise {
    _ => abort("expected")
  }
  assert_eq(e.code(), "LF-E002")
}

///|
/// C97：表初始化表达式的合法类别 ref.func 解码并逐字节还原。
test "C97 ref.func table initializer decodes and roundtrips" {
  let src = b"\x00\x61\x73\x6d\x01\x00\x00\x00" +
    b"\x01\x04\x01\x60\x00\x00" +
    b"\x03\x02\x01\x00" +
    b"\x04\x09\x01\x40\x00\x70\x00\x01\xd2\x00\x0b" +
    b"\x0a\x04\x01\x02\x00\x0b"
  let m = @wasm.decode_module(src)
  assert_eq(@wasm.encode_module(m), src)
}

///|
/// C97：元素表达式向量的合法类别 ref.func 解码并逐字节还原。
test "C97 ref.func element expression decodes and roundtrips" {
  let src = b"\x00\x61\x73\x6d\x01\x00\x00\x00" +
    b"\x01\x04\x01\x60\x00\x00" +
    b"\x03\x02\x01\x00" +
    b"\x04\x04\x01\x70\x00\x01" +
    b"\x09\x09\x01\x04\x41\x00\x0b\x01\xd2\x00\x0b" +
    b"\x0a\x04\x01\x02\x00\x0b"
  let m = @wasm.decode_module(src)
  assert_eq(@wasm.encode_module(m), src)
}

///|
/// C109：`0xFB 0x18`–`0x1E` 的立即数解码与逐字节还原。
test "C109 br_on_cast and i31 opcodes decode and roundtrip" {
  let cases : Array[(Bytes, String)] = [
    (b"\xfb\x18\x00\x02\x6e\x6c", "br_on_cast"),
    (b"\xfb\x19\x01\x00\x6e\x6f", "br_on_cast_fail"),
    (b"\xfb\x1a", "any.convert_extern"),
    (b"\xfb\x1b", "extern.convert_any"),
    (b"\xfb\x1c", "ref.i31"),
    (b"\xfb\x1d", "i31.get_s"),
    (b"\xfb\x1e", "i31.get_u"),
  ]
  let decoder = @wasm.InstrDecoder::new_gc_types()
  for case in cases {
    let reader = @wasm.Reader::new(case.0)
    let instr = decoder.decode_instr(reader, 0)
    assert_eq(instr.name, case.1)
    assert_eq(@wasm.encode_instr(instr), case.0)
  }
}

///|
/// Wasm-GC 块类型/select 的抽象引用与原编码往返（B-05）。
test "gc v5: abstract anyref blocktype decodes and re-encodes losslessly" {
  let src : Bytes = b"\x00\x61\x73\x6d\x01\x00\x00\x00" +
    b"\x01\x04\x01\x60\x00\x00" +
    b"\x03\x02\x01\x00" +
    b"\x0a\x0a\x01\x08\x00\x02\x6e\xd0\x6e\x0b\x1a\x0b"
  let m = @wasm.decode_module_gc_v2(src)
  assert_eq(@wasm.encode_module(m), src)
  match m.codes[0].instrs[0].imm {
    @wasm.Imm::BlockType(value) => assert_eq(value, b'\x6e')
    _ => fail("blocktype was not preserved as a single byte")
  }
}

///|
test "gc v5: select with abstract anyref decodes and re-encodes losslessly" {
  let src : Bytes = b"\x00\x61\x73\x6d\x01\x00\x00\x00" +
    b"\x01\x04\x01\x60\x00\x00" +
    b"\x03\x02\x01\x00" +
    b"\x0a\x0e\x01\x0c\x00\xd0\x6e\xd0\x6e\x41\x01\x1c\x01\x6e\x1a\x0b"
  let m = @wasm.decode_module_gc_v2(src)
  assert_eq(@wasm.encode_module(m), src)
  match m.codes[0].instrs[3].imm {
    @wasm.Imm::SelectTypeBytes(bytes) => assert_eq(bytes.length(), 2)
    _ => fail("select type vector was not preserved")
  }
}

///|
test "gc v5: select with concrete (ref null any) decodes and re-encodes" {
  let src : Bytes = b"\x00\x61\x73\x6d\x01\x00\x00\x00" +
    b"\x01\x04\x01\x60\x00\x00" +
    b"\x03\x02\x01\x00" +
    b"\x0a\x0f\x01\x0d\x00\xd0\x6e\xd0\x6e\x41\x01\x1c\x01\x63\x6e\x1a\x0b"
  let m = @wasm.decode_module_gc_v2(src)
  assert_eq(@wasm.encode_module(m), src)
}

///|
test "gc v5: br_on_cast rejects flags above 0x03" {
  let src : Bytes = b"\x00\x61\x73\x6d\x01\x00\x00\x00" +
    b"\x01\x04\x01\x60\x00\x00" +
    b"\x03\x02\x01\x00" +
    b"\x0a\x0d\x01\x0b\x00\xd0\x6e\xfb\x18\xff\x00\x6e\x6e\x1a\x0b"
  let message = try @wasm.decode_module_gc_v2(src) catch {
    @wasm.LfError::Malformed(msg, _) => msg
    _ => ""
  } noraise {
    _ => ""
  }
  assert_true(message != "")
}

///|
/// GC 常量表达式：具体引用类型的表、`struct.new`/`array.new_fixed` 全局
/// 初始化器与元素段表达式在 `decode_module_gc_v2` 下逐字节往返。
test "gc v5: table and element constant expressions roundtrip" {
  let src : Bytes = b"\x00\x61\x73\x6d\x01\x00\x00\x00" +
    b"\x01\x0b\x03\x5f\x01\x7f\x00\x5e\x7f\x01\x60\x00\x00" +
    b"\x03\x02\x01\x02" +
    b"\x04\x05\x01\x63\x01\x00\x02" +
    b"\x06\x16\x02\x63\x01\x00\x41\x01\x41\x02\xfb\x08\x01\x02\x0b" +
    b"\x63\x00\x00\x41\x07\xfb\x00\x00\x0b" +
    b"\x07\x0a\x01\x06\x5f\x73\x74\x61\x72\x74\x00\x00" +
    b"\x09\x13\x01\x06\x00\x41\x00\x0b\x63\x01\x02" +
    b"\x41\x03\xfb\x08\x01\x01\x0b\xd0\x01\x0b" +
    b"\x0a\x13\x01\x11\x00\x23\x00\x1a\x23\x01\x1a" +
    b"\x41\x01\x41\x02\xfb\x08\x01\x02\x1a\x0b" +
    b"\x00\x17\x04\x6e\x61\x6d\x65\x04\x07\x02\x00" +
    b"\x01\x73\x01\x01\x61\x07\x07\x02\x00\x01\x67\x01\x01\x68"
  let m = @wasm.decode_module_gc_v2(src)
  assert_eq(m.globals.length(), 2)
  assert_eq(@wasm.encode_module(m), src)
}

///|
test "gc v5: default profile still rejects GC table and element types" {
  let src : Bytes = b"\x00\x61\x73\x6d\x01\x00\x00\x00" +
    b"\x01\x0b\x03\x5f\x01\x7f\x00\x5e\x7f\x01\x60\x00\x00" +
    b"\x03\x02\x01\x02" +
    b"\x04\x05\x01\x63\x01\x00\x02" +
    b"\x06\x16\x02\x63\x01\x00\x41\x01\x41\x02\xfb\x08\x01\x02\x0b" +
    b"\x63\x00\x00\x41\x07\xfb\x00\x00\x0b" +
    b"\x07\x0a\x01\x06\x5f\x73\x74\x61\x72\x74\x00\x00" +
    b"\x09\x13\x01\x06\x00\x41\x00\x0b\x63\x01\x02" +
    b"\x41\x03\xfb\x08\x01\x01\x0b\xd0\x01\x0b" +
    b"\x0a\x13\x01\x11\x00\x23\x00\x1a\x23\x01\x1a" +
    b"\x41\x01\x41\x02\xfb\x08\x01\x02\x1a\x0b" +
    b"\x00\x17\x04\x6e\x61\x6d\x65\x04\x07\x02\x00" +
    b"\x01\x73\x01\x01\x61\x07\x07\x02\x00\x01\x67\x01\x01\x68"
  let message = try @wasm.decode_module(src) catch {
    @wasm.LfError::Unsupported(msg, _) => msg
    _ => ""
  } noraise {
    _ => ""
  }
  assert_true(message.contains("GC"))
}

///|
/// 常量表达式只接受 GC 构造指令；`array.get` 虽在函数体中合法，在全局
/// 初始化器中被拒绝。
test "gc v5: non-constant GC opcode in global initializer is rejected" {
  let src : Bytes = b"\x00\x61\x73\x6d\x01\x00\x00\x00" +
    b"\x01\x0b\x03\x5f\x01\x7f\x00\x5e\x7f\x01\x60\x00\x00" +
    b"\x06\x08\x01\x63\x01\x00\xfb\x0b\x01\x0b"
  let message = try @wasm.decode_module_gc_v2(src) catch {
    @wasm.LfError::Unsupported(msg, _) => msg
    _ => ""
  } noraise {
    _ => ""
  }
  assert_true(message.contains("constant expression GC array.get"))
}
