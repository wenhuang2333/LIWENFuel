///|
/// GC 类型完整性检查的单元测试（远期规划 §3.2 / §4.2）。

///|
fn tcc_module(payload : Bytes) -> Bytes {
  b"\x00\x61\x73\x6d\x01\x00\x00\x00" +
  b"\x01" +
  @wasm.encode_uleb32(payload.length().reinterpret_as_uint()) +
  payload
}

///|
/// 带一个导入表、一个函数与一个函数体的模块；被导入的表是表索引 0。
fn tcc_code_import_table_module(
  type_payload : Bytes,
  body : Bytes,
  import_table_payload : Bytes,
) -> Bytes {
  let func_payload = b"\x01\x00"
  let body_payload = b"\x01" +
    @wasm.encode_uleb32(body.length().reinterpret_as_uint()) +
    body
  b"\x00\x61\x73\x6d\x01\x00\x00\x00" +
  b"\x01" +
  @wasm.encode_uleb32(type_payload.length().reinterpret_as_uint()) +
  type_payload +
  b"\x02" +
  @wasm.encode_uleb32(import_table_payload.length().reinterpret_as_uint()) +
  import_table_payload +
  b"\x03" +
  @wasm.encode_uleb32(func_payload.length().reinterpret_as_uint()) +
  func_payload +
  b"\x0A" +
  @wasm.encode_uleb32(body_payload.length().reinterpret_as_uint()) +
  body_payload
}

///|
/// 带一个函数与一个 GC 指令函数体的模块；函数索引 0 使用类型 0。
fn tcc_code_module(type_payload : Bytes, body : Bytes) -> Bytes {
  let func_payload = b"\x01\x00"
  let body_payload = b"\x01" +
    @wasm.encode_uleb32(body.length().reinterpret_as_uint()) +
    body
  b"\x00\x61\x73\x6d\x01\x00\x00\x00" +
  b"\x01" +
  @wasm.encode_uleb32(type_payload.length().reinterpret_as_uint()) +
  type_payload +
  b"\x03" +
  @wasm.encode_uleb32(func_payload.length().reinterpret_as_uint()) +
  func_payload +
  b"\x0A" +
  @wasm.encode_uleb32(body_payload.length().reinterpret_as_uint()) +
  body_payload
}

///|
/// 由函数节条目数与代码节函数体数构造模块；两者可独立省略。
fn tcc_code_length_module(
  type_payload : Bytes,
  func_count : Int?,
  code_bodies : Int?,
) -> Bytes {
  let mut out = b"\x00\x61\x73\x6d\x01\x00\x00\x00" +
    b"\x01" +
    @wasm.encode_uleb32(type_payload.length().reinterpret_as_uint()) +
    type_payload
  match func_count {
    Some(n) => {
      let mut payload = @wasm.encode_uleb32(n.reinterpret_as_uint())
      let mut i = 0
      while i < n {
        payload = payload + b"\x00"
        i = i + 1
      }
      out = out +
        b"\x03" +
        @wasm.encode_uleb32(payload.length().reinterpret_as_uint()) +
        payload
    }
    None => ()
  }
  match code_bodies {
    Some(n) => {
      let body = b"\x00\x0B"
      let mut payload = @wasm.encode_uleb32(n.reinterpret_as_uint())
      let mut i = 0
      while i < n {
        payload = payload +
          @wasm.encode_uleb32(body.length().reinterpret_as_uint()) +
          body
        i = i + 1
      }
      out = out +
        b"\x0A" +
        @wasm.encode_uleb32(payload.length().reinterpret_as_uint()) +
        payload
    }
    None => ()
  }
  out
}

///|
/// 带一个函数、可选元素/DataCount/数据节的模块；用于段索引检查。
fn tcc_code_segments_module(
  type_payload : Bytes,
  body : Bytes,
  elem_payload : Bytes?,
  datacount_payload : Bytes?,
  data_payload : Bytes?,
) -> Bytes {
  let func_payload = b"\x01\x00"
  let body_payload = b"\x01" +
    @wasm.encode_uleb32(body.length().reinterpret_as_uint()) +
    body
  let mut out = b"\x00\x61\x73\x6d\x01\x00\x00\x00" +
    b"\x01" +
    @wasm.encode_uleb32(type_payload.length().reinterpret_as_uint()) +
    type_payload +
    b"\x03" +
    @wasm.encode_uleb32(func_payload.length().reinterpret_as_uint()) +
    func_payload
  match elem_payload {
    Some(payload) =>
      out = out +
        b"\x09" +
        @wasm.encode_uleb32(payload.length().reinterpret_as_uint()) +
        payload
    None => ()
  }
  match datacount_payload {
    Some(payload) =>
      out = out +
        b"\x0C" +
        @wasm.encode_uleb32(payload.length().reinterpret_as_uint()) +
        payload
    None => ()
  }
  out = out +
    b"\x0A" +
    @wasm.encode_uleb32(body_payload.length().reinterpret_as_uint()) +
    body_payload
  match data_payload {
    Some(payload) =>
      out = out +
        b"\x0B" +
        @wasm.encode_uleb32(payload.length().reinterpret_as_uint()) +
        payload
    None => ()
  }
  out
}

///|
/// 带一个函数、一个表与一个 Core 指令函数体的模块；函数索引 0 使用类型 0。
fn tcc_code_table_module(
  type_payload : Bytes,
  table_payload : Bytes,
  body : Bytes,
) -> Bytes {
  let func_payload = b"\x01\x00"
  let body_payload = b"\x01" +
    @wasm.encode_uleb32(body.length().reinterpret_as_uint()) +
    body
  b"\x00\x61\x73\x6d\x01\x00\x00\x00" +
  b"\x01" +
  @wasm.encode_uleb32(type_payload.length().reinterpret_as_uint()) +
  type_payload +
  b"\x03" +
  @wasm.encode_uleb32(func_payload.length().reinterpret_as_uint()) +
  func_payload +
  b"\x04" +
  @wasm.encode_uleb32(table_payload.length().reinterpret_as_uint()) +
  table_payload +
  b"\x0A" +
  @wasm.encode_uleb32(body_payload.length().reinterpret_as_uint()) +
  body_payload
}

///|
test "gc type check: an empty type section is valid" {
  let report = @gcprofile_legacy.gc_type_check_report(empty_module())
  assert_eq(report.status, "valid")
  assert_eq(report.type_count, 0)
  assert_eq(report.issues.length(), 0)
  assert_eq(report.check_sha256.length(), 64)
  assert_eq(
    report.check_sha256,
    @cert.sha256_hex(@utf8.encode(report.canonical())),
  )
}

///|
test "gc type check: a non-final struct subtype is valid" {
  // type0 = (sub (struct (field i32))); type1 = (sub 0 (struct (field i32)))
  let report = @gcprofile_legacy.gc_type_check_report(
    tcc_module(b"\x02\x50\x00\x5f\x01\x7f\x00\x50\x01\x00\x5f\x01\x7f\x00"),
  )
  assert_eq(report.status, "valid")
  assert_eq(report.type_count, 2)
  assert_eq(report.supertype_edges, 1)
  assert_eq(report.concrete_refs, 0)
  assert_eq(report.issues.length(), 0)
}

///|
test "gc type check: field and function rules are declared" {
  let report = @gcprofile_legacy.gc_type_check_report(empty_module())
  assert_eq(
    report.checks,
    [
      "type-index-bounds",
      "type-reference-order",
      "supertype-count",
      "supertype-kind",
      "supertype-final",
      "field-subtyping",
      "function-signature-subtyping",
      "gc-instruction-type-use",
      "gc-defaultable-storage-use",
      "field-access-compatibility",
      "array-copy-element-compatibility",
      "gc-segment-use",
      "core-instruction-type-use",
      "call-indirect-table-use",
      "ref-func-use",
      "table-defaultability",
      "element-segment-table-use",
      "module-shape-type-use",
      "limits-min-max-order",
      "memory-page-limit",
    ],
  )
  assert_eq(report.not_checked, ["stack-type-validity"])
}

///|
test "gc type check: table limits min must not exceed max" {
  let report = @gcprofile_legacy.gc_type_check_report(
    b"\x00\x61\x73\x6d\x01\x00\x00\x00" + b"\x04\x05\x01\x70\x01\x02\x01",
  )
  assert_eq(report.status, "invalid")
  assert_eq(report.issues.length(), 1)
  assert_eq(report.issues[0].code, "table-limit-min-greater-than-max")
  assert_eq(report.issues[0].offset, 12)
}

///|
test "gc type check: memory limits min must not exceed max" {
  let report = @gcprofile_legacy.gc_type_check_report(
    b"\x00\x61\x73\x6d\x01\x00\x00\x00" + b"\x05\x04\x01\x01\x02\x01",
  )
  assert_eq(report.status, "invalid")
  assert_eq(report.issues.length(), 1)
  assert_eq(report.issues[0].code, "memory-limit-min-greater-than-max")
  assert_eq(report.issues[0].offset, 11)
}

///|
test "gc type check: imported limits are checked" {
  let table_report = @gcprofile_legacy.gc_type_check_report(
    b"\x00\x61\x73\x6d\x01\x00\x00\x00" +
    b"\x02\x08\x01\x00\x00\x01\x70\x01\x02\x01",
  )
  assert_eq(table_report.status, "invalid")
  assert_eq(table_report.issues.length(), 1)
  assert_eq(table_report.issues[0].code, "table-limit-min-greater-than-max")
  assert_eq(table_report.issues[0].offset, 15)
  let memory_report = @gcprofile_legacy.gc_type_check_report(
    b"\x00\x61\x73\x6d\x01\x00\x00\x00" +
    b"\x02\x07\x01\x00\x00\x02\x01\x02\x01",
  )
  assert_eq(memory_report.status, "invalid")
  assert_eq(memory_report.issues.length(), 1)
  assert_eq(memory_report.issues[0].code, "memory-limit-min-greater-than-max")
  assert_eq(memory_report.issues[0].offset, 14)
}

///|
test "gc type check: equal or unbounded limits are valid" {
  for bytes in [
    b"\x00\x61\x73\x6d\x01\x00\x00\x00" + b"\x04\x05\x01\x70\x01\x01\x01",
    b"\x00\x61\x73\x6d\x01\x00\x00\x00" + b"\x05\x04\x01\x01\x01\x01",
    b"\x00\x61\x73\x6d\x01\x00\x00\x00" + b"\x04\x04\x01\x70\x00\x02",
    b"\x00\x61\x73\x6d\x01\x00\x00\x00" + b"\x05\x03\x01\x00\x02",
  ] {
    let report = @gcprofile_legacy.gc_type_check_report(bytes)
    assert_eq(report.status, "valid")
    assert_eq(report.issues.length(), 0)
  }
}

///|
test "gc type check: limits above 2^31-1 compare as unsigned and stay valid" {
  for bytes in [
    b"\x00\x61\x73\x6d\x01\x00\x00\x00" +
    b"\x04\x08\x01\x70\x00\xFF\xFF\xFF\xFF\x0F",
    b"\x00\x61\x73\x6d\x01\x00\x00\x00" +
    b"\x04\x09\x01\x70\x01\x01\xFF\xFF\xFF\xFF\x0F",
  ] {
    let report = @gcprofile_legacy.gc_type_check_report(bytes)
    assert_eq(report.status, "valid")
    assert_eq(report.issues.length(), 0)
  }
}

///|
test "gc type check: unsigned limits still reject min above max" {
  let table = @gcprofile_legacy.gc_type_check_report(
    b"\x00\x61\x73\x6d\x01\x00\x00\x00" +
    b"\x04\x09\x01\x70\x01\xFF\xFF\xFF\xFF\x0F\x01",
  )
  assert_eq(table.status, "invalid")
  assert_eq(table.issues.length(), 1)
  assert_eq(table.issues[0].code, "table-limit-min-greater-than-max")
  assert_eq(table.issues[0].offset, 12)
  let memory = @gcprofile_legacy.gc_type_check_report(
    b"\x00\x61\x73\x6d\x01\x00\x00\x00" +
    b"\x05\x08\x01\x01\x01\xFF\xFF\xFF\xFF\x0F",
  )
  assert_eq(memory.status, "invalid")
  assert_eq(memory.issues.length(), 1)
  assert_eq(memory.issues[0].code, "memory-limit-too-large")
  assert_eq(memory.issues[0].offset, 11)
}

///|
test "gc type check: memory limits must not exceed 65536 pages" {
  for bytes in [
    b"\x00\x61\x73\x6d\x01\x00\x00\x00" + b"\x05\x05\x01\x00\x81\x80\x04",
    b"\x00\x61\x73\x6d\x01\x00\x00\x00" + b"\x05\x06\x01\x01\x01\x81\x80\x04",
    b"\x00\x61\x73\x6d\x01\x00\x00\x00" + b"\x05\x08\x01\x01\x81\x80\x04\x81\x80\x04",
  ] {
    let report = @gcprofile_legacy.gc_type_check_report(bytes)
    assert_eq(report.status, "invalid")
    assert_eq(report.issues.length(), 1)
    assert_eq(report.issues[0].code, "memory-limit-too-large")
    assert_eq(report.issues[0].offset, 11)
  }
  let imported = @gcprofile_legacy.gc_type_check_report(
    b"\x00\x61\x73\x6d\x01\x00\x00\x00" +
    b"\x02\x08\x01\x00\x00\x02\x00\x81\x80\x04",
  )
  assert_eq(imported.status, "invalid")
  assert_eq(imported.issues[0].code, "memory-limit-too-large")
  assert_eq(imported.issues[0].offset, 14)
}

///|
test "gc type check: the page ceiling accepts 65536 and only applies to memory" {
  for bytes in [
    b"\x00\x61\x73\x6d\x01\x00\x00\x00" + b"\x05\x05\x01\x00\x80\x80\x04",
    b"\x00\x61\x73\x6d\x01\x00\x00\x00" + b"\x05\x08\x01\x01\x80\x80\x04\x80\x80\x04",
    b"\x00\x61\x73\x6d\x01\x00\x00\x00" + b"\x04\x06\x01\x70\x00\x81\x80\x04",
  ] {
    let report = @gcprofile_legacy.gc_type_check_report(bytes)
    assert_eq(report.status, "valid")
    assert_eq(report.issues.length(), 0)
  }
}

///|
test "gc type check: mutable fields are invariant" {
  // type1 extends type0 but changes the mutable field from i32 to i64.
  let report = @gcprofile_legacy.gc_type_check_report(
    tcc_module(b"\x02\x50\x00\x5f\x01\x7f\x01\x50\x01\x00\x5f\x01\x7e\x01"),
  )
  assert_eq(report.status, "invalid")
  assert_eq(report.issues.length(), 1)
  assert_eq(report.issues[0].code, "field-subtyping-mismatch")
  assert_eq(report.issues[0].type_index, 1)
}

///|
test "gc type check: immutable fields are covariant" {
  // type1 narrows the immutable field from (ref null struct) to (ref null none).
  let report = @gcprofile_legacy.gc_type_check_report(
    tcc_module(b"\x02\x50\x00\x5f\x01\x6b\x00\x50\x01\x00\x5f\x01\x71\x00"),
  )
  assert_eq(report.status, "valid")
  assert_eq(report.issues.length(), 0)
}

///|
test "gc type check: a struct subtype may append fields" {
  // type0 = (sub (struct (field i32))); type1 = (sub 0 (struct (field i32) (field i64)))
  let report = @gcprofile_legacy.gc_type_check_report(
    tcc_module(b"\x02\x50\x00\x5f\x01\x7f\x00\x50\x01\x00\x5f\x02\x7f\x00\x7e\x00"),
  )
  assert_eq(report.status, "valid")
  assert_eq(report.issues.length(), 0)
}

///|
test "gc type check: an appended field may be a non-null reference" {
  // type1 appends (ref func) after the two supertype fields.
  let report = @gcprofile_legacy.gc_type_check_report(
    tcc_module(b"\x02\x50\x00\x5f\x02\x7f\x00\x7e\x00\x50\x01\x00\x5f\x03\x7f\x00\x7e\x00\x64\x70\x00"),
  )
  assert_eq(report.status, "valid")
  assert_eq(report.issues.length(), 0)
}

///|
test "gc type check: a struct subtype may not drop supertype fields" {
  // type1 keeps only the first of the two supertype fields.
  let report = @gcprofile_legacy.gc_type_check_report(
    tcc_module(b"\x02\x50\x00\x5f\x02\x7f\x00\x7e\x00\x50\x01\x00\x5f\x01\x7f\x00"),
  )
  assert_eq(report.status, "invalid")
  assert_eq(report.issues.length(), 1)
  assert_eq(report.issues[0].code, "field-subtyping-mismatch")
  assert_eq(report.issues[0].type_index, 1)
}

///|
test "gc type check: a struct subtype must keep the supertype field prefix" {
  // type1 swaps the supertype's single i32 field for i64 and appends i32.
  let report = @gcprofile_legacy.gc_type_check_report(
    tcc_module(b"\x02\x50\x00\x5f\x01\x7f\x00\x50\x01\x00\x5f\x02\x7e\x00\x7f\x00"),
  )
  assert_eq(report.status, "invalid")
  assert_eq(report.issues.length(), 1)
  assert_eq(report.issues[0].code, "field-subtyping-mismatch")
  assert_eq(report.issues[0].type_index, 1)
}

///|
test "gc type check: function parameters are contravariant" {
  // type1 extends type0 but widens the parameter from i32 to i64.
  let report = @gcprofile_legacy.gc_type_check_report(
    tcc_module(b"\x02\x50\x00\x60\x01\x7f\x00\x50\x01\x00\x60\x01\x7e\x00"),
  )
  assert_eq(report.status, "invalid")
  assert_eq(report.issues.length(), 1)
  assert_eq(report.issues[0].code, "function-signature-mismatch")
  assert_eq(report.issues[0].type_index, 1)
}

///|
test "gc type check: function results are covariant" {
  // type1 narrows the result from (ref null struct) to (ref null none).
  let report = @gcprofile_legacy.gc_type_check_report(
    tcc_module(b"\x02\x50\x00\x60\x00\x01\x6b\x50\x01\x00\x60\x00\x01\x71"),
  )
  assert_eq(report.status, "valid")
  assert_eq(report.issues.length(), 0)
}

///|
test "gc type check: an array field follows field subtyping" {
  // type1 extends an array type but changes the mutable element type.
  let report = @gcprofile_legacy.gc_type_check_report(
    tcc_module(b"\x02\x50\x00\x5e\x7f\x01\x50\x01\x00\x5e\x7e\x01"),
  )
  assert_eq(report.status, "invalid")
  assert_eq(report.issues.length(), 1)
  assert_eq(report.issues[0].code, "field-subtyping-mismatch")
}

///|
test "gc type check: a final supertype is reported" {
  // type0 = (struct (field i32)) is final; type1 tries to extend it.
  let report = @gcprofile_legacy.gc_type_check_report(
    tcc_module(b"\x02\x5f\x01\x7f\x00\x50\x01\x00\x5f\x01\x7f\x00"),
  )
  assert_eq(report.status, "invalid")
  assert_eq(report.issues.length(), 1)
  assert_eq(report.issues[0].code, "final-supertype")
  assert_eq(report.issues[0].type_index, 1)
}

///|
test "gc type check: a kind mismatch is reported" {
  // type1 is a func subtype of a struct supertype.
  let report = @gcprofile_legacy.gc_type_check_report(
    tcc_module(b"\x02\x50\x00\x5f\x01\x7f\x00\x50\x01\x00\x60\x00\x00"),
  )
  assert_eq(report.status, "invalid")
  assert_eq(report.issues.length(), 1)
  assert_eq(report.issues[0].code, "supertype-kind-mismatch")
}

///|
test "gc type check: multiple supertypes are reported" {
  let report = @gcprofile_legacy.gc_type_check_report(
    tcc_module(
      b"\x03\x50\x00\x5f\x01\x7f\x00\x50\x00\x5f\x01\x7f\x00\x50\x02\x00\x01\x5f\x01\x7f\x00",
    ),
  )
  assert_eq(report.status, "invalid")
  assert_eq(report.issues.length(), 1)
  assert_eq(report.issues[0].code, "multiple-supertypes")
  assert_eq(report.issues[0].type_index, 2)
}

///|
test "gc type check: an out-of-range concrete reference is reported" {
  // (struct (field (ref null type#5))) in a module with one type.
  let report = @gcprofile_legacy.gc_type_check_report(
    tcc_module(b"\x01\x5f\x01\x63\x05\x00"),
  )
  assert_eq(report.status, "invalid")
  assert_eq(report.type_count, 1)
  assert_eq(report.concrete_refs, 1)
  assert_eq(report.issues.length(), 1)
  assert_eq(report.issues[0].code, "type-index-out-of-bounds")
  assert_eq(report.issues[0].type_index, 0)
}

///|
test "gc type check: forward references inside a rec group stay valid" {
  // Two mutually recursive structs referencing each other through fields.
  let report = @gcprofile_legacy.gc_type_check_report(
    tcc_module(b"\x01\x4e\x02\x5f\x01\x63\x01\x00\x5f\x01\x63\x00\x00"),
  )
  assert_eq(report.status, "valid")
  assert_eq(report.type_count, 2)
  assert_eq(report.concrete_refs, 2)
  assert_eq(report.issues.length(), 0)
}

///|
test "gc type check: a forward supertype fails at parse time" {
  let ok = try @gcprofile_legacy.gc_type_check_report(
    tcc_module(b"\x01\x4e\x02\x50\x01\x01\x5f\x01\x7f\x00\x50\x00\x5f\x01\x7f\x00"),
  ) catch {
    _ => false
  } noraise {
    _ => true
  }
  assert_false(ok)
}

///|
test "gc type check: the digest is deterministic and excludes itself" {
  let bytes = tcc_module(b"\x02\x50\x00\x5f\x01\x7f\x00\x50\x01\x00\x5f\x01\x7f\x00")
  let first = @gcprofile_legacy.gc_type_check_report(bytes)
  let second = @gcprofile_legacy.gc_type_check_report(bytes)
  assert_eq(first.check_sha256, second.check_sha256)
  assert_eq(
    first.check_sha256,
    @cert.sha256_hex(@utf8.encode(first.canonical())),
  )
}

///|
test "gc type check: a GC instruction type use is valid" {
  // type0 = func; type1 = struct (field i32); struct.new type1.
  let bytes = tcc_code_module(
    b"\x02\x60\x00\x00\x5F\x01\x7F\x00",
    b"\x00\x41\x07\xFB\x00\x01\x1A\x0B",
  )
  let report = @gcprofile_legacy.gc_type_check_report(bytes)
  assert_eq(report.status, "valid")
  assert_eq(report.runtime_type_uses, 1)
  assert_eq(report.issues.length(), 0)
}

///|
test "gc type check: a struct field index out of bounds is reported" {
  // struct.new_default type1; struct.get type1 field 1, one field defined.
  let bytes = tcc_code_module(
    b"\x02\x60\x00\x00\x5F\x01\x7F\x00",
    b"\x00\xFB\x01\x01\xFB\x02\x01\x01\x1A\x0B",
  )
  let report = @gcprofile_legacy.gc_type_check_report(bytes)
  assert_eq(report.status, "invalid")
  assert_eq(report.runtime_type_uses, 2)
  assert_eq(report.issues.length(), 1)
  assert_eq(report.issues[0].code, "field-index-out-of-bounds")
  assert_eq(report.issues[0].type_index, 1)
}

///|
test "gc type check: a GC instruction type kind mismatch is reported" {
  // array.new type0, but type0 is a function type.
  let bytes = tcc_code_module(
    b"\x01\x60\x00\x00",
    b"\x00\x41\x07\x41\x00\xFB\x06\x00\x1A\x0B",
  )
  let report = @gcprofile_legacy.gc_type_check_report(bytes)
  assert_eq(report.status, "invalid")
  assert_eq(report.runtime_type_uses, 1)
  assert_eq(report.issues.length(), 1)
  assert_eq(report.issues[0].code, "runtime-type-kind-mismatch")
  assert_eq(report.issues[0].type_index, 0)
}

///|
test "gc type check: a GC instruction type index out of bounds is reported" {
  let bytes = tcc_code_module(
    b"\x01\x60\x00\x00",
    b"\x00\x41\x07\x41\x00\xFB\x06\x05\x1A\x0B",
  )
  let report = @gcprofile_legacy.gc_type_check_report(bytes)
  assert_eq(report.status, "invalid")
  assert_eq(report.issues.length(), 1)
  assert_eq(report.issues[0].code, "runtime-type-index-out-of-bounds")
  assert_eq(report.issues[0].type_index, 5)
}

///|
test "gc type check: a concrete heap type outside the table is reported" {
  // ref.null any; ref.test type#5 in a one-type module.
  let bytes = tcc_code_module(
    b"\x01\x60\x00\x00",
    b"\x00\xD0\x6E\xFB\x14\x05\x1A\x0B",
  )
  let report = @gcprofile_legacy.gc_type_check_report(bytes)
  assert_eq(report.status, "invalid")
  assert_eq(report.runtime_type_uses, 1)
  assert_eq(report.issues.length(), 1)
  assert_eq(report.issues[0].code, "runtime-type-index-out-of-bounds")
  assert_eq(report.issues[0].type_index, 5)
}

///|
test "gc type check: an array instruction with an array type is valid" {
  // type0 = func; type1 = array (i32); array.new type1.
  let bytes = tcc_code_module(
    b"\x02\x60\x00\x00\x5E\x7F\x00",
    b"\x00\x41\x07\x41\x00\xFB\x06\x01\x1A\x0B",
  )
  let report = @gcprofile_legacy.gc_type_check_report(bytes)
  assert_eq(report.status, "valid")
  assert_eq(report.runtime_type_uses, 1)
  assert_eq(report.issues.length(), 0)
}

///|
test "gc type check: struct.new_default accepts nullable fields" {
  // type0 = func; type1 = struct (field (ref null func)); struct.new_default type1.
  let bytes = tcc_code_module(
    b"\x02\x60\x00\x00\x5F\x01\x63\x70\x00",
    b"\x00\xFB\x01\x01\x1A\x0B",
  )
  let report = @gcprofile_legacy.gc_type_check_report(bytes)
  assert_eq(report.status, "valid")
  assert_eq(report.runtime_type_uses, 1)
  assert_eq(report.issues.length(), 0)
}

///|
test "gc type check: struct.new_default reports a non-defaultable field" {
  // type1 = struct (field (ref func)); struct.new_default cannot initialise it.
  let bytes = tcc_code_module(
    b"\x02\x60\x00\x00\x5F\x01\x64\x70\x00",
    b"\x00\xFB\x01\x01\x1A\x0B",
  )
  let report = @gcprofile_legacy.gc_type_check_report(bytes)
  assert_eq(report.status, "invalid")
  assert_eq(report.runtime_type_uses, 1)
  assert_eq(report.issues.length(), 1)
  assert_eq(report.issues[0].code, "non-defaultable-field")
  assert_eq(report.issues[0].type_index, 1)
}

///|
test "gc type check: array.new_default accepts a nullable element" {
  // type1 = array (ref null func); array.new_default type1.
  let bytes = tcc_code_module(
    b"\x02\x60\x00\x00\x5E\x63\x70\x00",
    b"\x00\x41\x00\xFB\x07\x01\x1A\x0B",
  )
  let report = @gcprofile_legacy.gc_type_check_report(bytes)
  assert_eq(report.status, "valid")
  assert_eq(report.runtime_type_uses, 1)
  assert_eq(report.issues.length(), 0)
}

///|
test "gc type check: array.new_default reports a non-defaultable element" {
  // type1 = array (ref func); array.new_default cannot initialise it.
  let bytes = tcc_code_module(
    b"\x02\x60\x00\x00\x5E\x64\x70\x00",
    b"\x00\x41\x00\xFB\x07\x01\x1A\x0B",
  )
  let report = @gcprofile_legacy.gc_type_check_report(bytes)
  assert_eq(report.status, "invalid")
  assert_eq(report.runtime_type_uses, 1)
  assert_eq(report.issues.length(), 1)
  assert_eq(report.issues[0].code, "non-defaultable-field")
  assert_eq(report.issues[0].type_index, 1)
}

///|
test "gc type check: struct.new does not require defaultable fields" {
  let bytes = tcc_code_module(
    b"\x02\x60\x00\x00\x5F\x01\x64\x70\x00",
    b"\x00\x41\x07\xFB\x00\x01\x1A\x0B",
  )
  let report = @gcprofile_legacy.gc_type_check_report(bytes)
  assert_eq(report.status, "valid")
  assert_eq(report.issues.length(), 0)
}

///|
test "gc type check: a block type referencing a func type is valid" {
  let bytes = tcc_code_module(
    b"\x01\x60\x00\x00",
    b"\x00\x02\x00\x0B\x0B",
  )
  let report = @gcprofile_legacy.gc_type_check_report(bytes)
  assert_eq(report.status, "valid")
  assert_eq(report.runtime_type_uses, 1)
  assert_eq(report.issues.length(), 0)
}

///|
test "gc type check: a block type referencing a struct is reported" {
  let bytes = tcc_code_module(
    b"\x02\x60\x00\x00\x5F\x01\x7F\x00",
    b"\x00\x02\x01\x0B\x0B",
  )
  let report = @gcprofile_legacy.gc_type_check_report(bytes)
  assert_eq(report.status, "invalid")
  assert_eq(report.runtime_type_uses, 1)
  assert_eq(report.issues.length(), 1)
  assert_eq(report.issues[0].code, "runtime-type-kind-mismatch")
  assert_eq(report.issues[0].type_index, 1)
}

///|
test "gc type check: call_indirect with a func type is valid" {
  let bytes = tcc_code_table_module(
    b"\x01\x60\x00\x00",
    b"\x01\x70\x00\x00",
    b"\x00\x41\x00\x11\x00\x00\x0B",
  )
  let report = @gcprofile_legacy.gc_type_check_report(bytes)
  assert_eq(report.status, "valid")
  assert_eq(report.runtime_type_uses, 1)
  assert_eq(report.issues.length(), 0)
}

///|
test "gc type check: call_indirect with a struct type is reported" {
  let bytes = tcc_code_table_module(
    b"\x02\x60\x00\x00\x5F\x01\x7F\x00",
    b"\x01\x70\x00\x00",
    b"\x00\x41\x00\x11\x01\x00\x0B",
  )
  let report = @gcprofile_legacy.gc_type_check_report(bytes)
  assert_eq(report.status, "invalid")
  assert_eq(report.runtime_type_uses, 1)
  assert_eq(report.issues.length(), 1)
  assert_eq(report.issues[0].code, "runtime-type-kind-mismatch")
  assert_eq(report.issues[0].type_index, 1)
}

///|
test "gc type check: ref.null with a concrete type outside the table is reported" {
  let bytes = tcc_code_module(
    b"\x01\x60\x00\x00",
    b"\x00\xD0\x05\x1A\x0B",
  )
  let report = @gcprofile_legacy.gc_type_check_report(bytes)
  assert_eq(report.status, "invalid")
  assert_eq(report.runtime_type_uses, 1)
  assert_eq(report.issues.length(), 1)
  assert_eq(report.issues[0].code, "runtime-type-index-out-of-bounds")
  assert_eq(report.issues[0].type_index, 5)
}

///|
test "gc type check: ref.null with an in-bounds concrete type is valid" {
  let bytes = tcc_code_module(
    b"\x01\x60\x00\x00",
    b"\x00\xD0\x00\x1A\x0B",
  )
  let report = @gcprofile_legacy.gc_type_check_report(bytes)
  assert_eq(report.status, "valid")
  assert_eq(report.runtime_type_uses, 1)
  assert_eq(report.issues.length(), 0)
}

///|
test "gc type check: a typed select with a concrete type outside the table is reported" {
  let bytes = tcc_code_module(
    b"\x01\x60\x00\x00",
    b"\x00\x1C\x01\x63\x05\x1A\x0B",
  )
  let report = @gcprofile_legacy.gc_type_check_report(bytes)
  assert_eq(report.status, "invalid")
  assert_eq(report.runtime_type_uses, 1)
  assert_eq(report.issues.length(), 1)
  assert_eq(report.issues[0].code, "runtime-type-index-out-of-bounds")
  assert_eq(report.issues[0].type_index, 5)
}

///|
test "gc type check: a function section type index is recorded" {
  let bytes = tcc_code_module(
    b"\x02\x60\x00\x00\x5F\x01\x7F\x00",
    b"\x00\x0B",
  )
  let report = @gcprofile_legacy.gc_type_check_report(bytes)
  assert_eq(report.status, "valid")
  assert_eq(report.module_type_uses, 1)
}

///|
test "gc type check: an imported function with a struct type is reported" {
  let import_payload = b"\x01\x01m\x01f\x00\x01"
  let func_payload = b"\x00"
  let module_bytes = b"\x00\x61\x73\x6d\x01\x00\x00\x00" +
    b"\x01\x08\x02\x60\x00\x00\x5F\x01\x7F\x00" +
    b"\x02" + @wasm.encode_uleb32(import_payload.length().reinterpret_as_uint()) +
    import_payload +
    b"\x03" + @wasm.encode_uleb32(func_payload.length().reinterpret_as_uint()) +
    func_payload
  let report = @gcprofile_legacy.gc_type_check_report(module_bytes)
  assert_eq(report.status, "invalid")
  assert_eq(report.module_type_uses, 1)
  assert_eq(report.issues.length(), 1)
  assert_eq(report.issues[0].code, "runtime-type-kind-mismatch")
  assert_eq(report.issues[0].type_index, 1)
}

///|
test "gc type check: a concrete local reference outside the table is reported" {
  let bytes = tcc_code_module(
    b"\x01\x60\x00\x00",
    b"\x01\x01\x63\x05\x0B",
  )
  let report = @gcprofile_legacy.gc_type_check_report(bytes)
  assert_eq(report.status, "invalid")
  assert_eq(report.module_type_uses, 2)
  assert_eq(report.issues.length(), 1)
  assert_eq(report.issues[0].code, "runtime-type-index-out-of-bounds")
  assert_eq(report.issues[0].type_index, 5)
}

///|
test "gc type check: a table reference type outside the table is reported" {
  let bytes = tcc_code_table_module(
    b"\x01\x60\x00\x00",
    b"\x01\x63\x05\x00\x00",
    b"\x00\x0B",
  )
  let report = @gcprofile_legacy.gc_type_check_report(bytes)
  assert_eq(report.status, "invalid")
  assert_eq(report.module_type_uses, 2)
  assert_eq(report.issues.length(), 1)
  assert_eq(report.issues[0].code, "runtime-type-index-out-of-bounds")
  assert_eq(report.issues[0].type_index, 5)
}

///|
test "gc type check: call_ref with a func type is valid" {
  let bytes = tcc_code_export_module(
    b"\x01\x60\x00\x00",
    b"\x00\xD2\x00\x14\x00\x0B",
    b"\x01\x01f\x00\x00",
  )
  let report = @gcprofile_legacy.gc_type_check_report(bytes)
  assert_eq(report.status, "valid")
  assert_eq(report.runtime_type_uses, 1)
  assert_eq(report.issues.length(), 0)
}

///|
test "gc type check: call_ref with a struct type is reported" {
  let bytes = tcc_code_export_module(
    b"\x02\x60\x00\x00\x5F\x01\x7F\x00",
    b"\x00\xD2\x00\x14\x01\x0B",
    b"\x01\x01f\x00\x00",
  )
  let report = @gcprofile_legacy.gc_type_check_report(bytes)
  assert_eq(report.status, "invalid")
  assert_eq(report.runtime_type_uses, 1)
  assert_eq(report.issues.length(), 1)
  assert_eq(report.issues[0].code, "runtime-type-kind-mismatch")
  assert_eq(report.issues[0].type_index, 1)
}

///|
test "gc type check: call_ref with a type index out of bounds is reported" {
  let bytes = tcc_code_export_module(
    b"\x01\x60\x00\x00",
    b"\x00\xD2\x00\x14\x05\x0B",
    b"\x01\x01f\x00\x00",
  )
  let report = @gcprofile_legacy.gc_type_check_report(bytes)
  assert_eq(report.status, "invalid")
  assert_eq(report.runtime_type_uses, 1)
  assert_eq(report.issues.length(), 1)
  assert_eq(report.issues[0].code, "runtime-type-index-out-of-bounds")
  assert_eq(report.issues[0].type_index, 5)
}

///|
test "gc type check: return_call_ref with a func type is valid" {
  let bytes = tcc_code_export_module(
    b"\x01\x60\x00\x00",
    b"\x00\xD2\x00\x15\x00\x0B",
    b"\x01\x01f\x00\x00",
  )
  let report = @gcprofile_legacy.gc_type_check_report(bytes)
  assert_eq(report.status, "valid")
  assert_eq(report.runtime_type_uses, 1)
  assert_eq(report.issues.length(), 0)
}

///|
test "gc type check: struct.get accepts an unpacked field" {
  let bytes = tcc_code_module(
    b"\x02\x60\x00\x00\x5F\x01\x7F\x00",
    b"\x00\xFB\x02\x01\x00\x1A\x0B",
  )
  let report = @gcprofile_legacy.gc_type_check_report(bytes)
  assert_eq(report.status, "valid")
  assert_eq(report.runtime_type_uses, 1)
  assert_eq(report.issues.length(), 0)
}

///|
test "gc type check: struct.get rejects a packed field" {
  let bytes = tcc_code_module(
    b"\x02\x60\x00\x00\x5F\x01\x78\x00",
    b"\x00\xFB\x02\x01\x00\x1A\x0B",
  )
  let report = @gcprofile_legacy.gc_type_check_report(bytes)
  assert_eq(report.status, "invalid")
  assert_eq(report.runtime_type_uses, 1)
  assert_eq(report.issues.length(), 1)
  assert_eq(report.issues[0].code, "field-kind-mismatch")
  assert_eq(report.issues[0].type_index, 1)
}

///|
test "gc type check: struct.get_s accepts a packed field" {
  let bytes = tcc_code_module(
    b"\x02\x60\x00\x00\x5F\x01\x78\x00",
    b"\x00\xFB\x03\x01\x00\x1A\x0B",
  )
  let report = @gcprofile_legacy.gc_type_check_report(bytes)
  assert_eq(report.status, "valid")
  assert_eq(report.runtime_type_uses, 1)
  assert_eq(report.issues.length(), 0)
}

///|
test "gc type check: struct.get_s rejects an unpacked field" {
  let bytes = tcc_code_module(
    b"\x02\x60\x00\x00\x5F\x01\x7F\x00",
    b"\x00\xFB\x03\x01\x00\x1A\x0B",
  )
  let report = @gcprofile_legacy.gc_type_check_report(bytes)
  assert_eq(report.status, "invalid")
  assert_eq(report.runtime_type_uses, 1)
  assert_eq(report.issues.length(), 1)
  assert_eq(report.issues[0].code, "field-kind-mismatch")
  assert_eq(report.issues[0].type_index, 1)
}

///|
test "gc type check: struct.set accepts a mutable field" {
  let bytes = tcc_code_module(
    b"\x02\x60\x00\x00\x5F\x01\x7F\x01",
    b"\x00\xFB\x05\x01\x00\x1A\x0B",
  )
  let report = @gcprofile_legacy.gc_type_check_report(bytes)
  assert_eq(report.status, "valid")
  assert_eq(report.runtime_type_uses, 1)
  assert_eq(report.issues.length(), 0)
}

///|
test "gc type check: struct.set rejects an immutable field" {
  let bytes = tcc_code_module(
    b"\x02\x60\x00\x00\x5F\x01\x7F\x00",
    b"\x00\xFB\x05\x01\x00\x1A\x0B",
  )
  let report = @gcprofile_legacy.gc_type_check_report(bytes)
  assert_eq(report.status, "invalid")
  assert_eq(report.runtime_type_uses, 1)
  assert_eq(report.issues.length(), 1)
  assert_eq(report.issues[0].code, "immutable-field")
  assert_eq(report.issues[0].type_index, 1)
}

///|
test "gc type check: array.get accepts an unpacked element" {
  let bytes = tcc_code_module(
    b"\x02\x60\x00\x00\x5E\x7F\x00",
    b"\x00\xFB\x0B\x01\x1A\x0B",
  )
  let report = @gcprofile_legacy.gc_type_check_report(bytes)
  assert_eq(report.status, "valid")
  assert_eq(report.runtime_type_uses, 1)
  assert_eq(report.issues.length(), 0)
}

///|
test "gc type check: array.get rejects a packed element" {
  let bytes = tcc_code_module(
    b"\x02\x60\x00\x00\x5E\x78\x00",
    b"\x00\xFB\x0B\x01\x1A\x0B",
  )
  let report = @gcprofile_legacy.gc_type_check_report(bytes)
  assert_eq(report.status, "invalid")
  assert_eq(report.runtime_type_uses, 1)
  assert_eq(report.issues.length(), 1)
  assert_eq(report.issues[0].code, "field-kind-mismatch")
  assert_eq(report.issues[0].type_index, 1)
}

///|
test "gc type check: array.get_u accepts a packed element" {
  let bytes = tcc_code_module(
    b"\x02\x60\x00\x00\x5E\x78\x00",
    b"\x00\xFB\x0D\x01\x1A\x0B",
  )
  let report = @gcprofile_legacy.gc_type_check_report(bytes)
  assert_eq(report.status, "valid")
  assert_eq(report.runtime_type_uses, 1)
  assert_eq(report.issues.length(), 0)
}

///|
test "gc type check: array.get_u rejects an unpacked element" {
  let bytes = tcc_code_module(
    b"\x02\x60\x00\x00\x5E\x7F\x00",
    b"\x00\xFB\x0D\x01\x1A\x0B",
  )
  let report = @gcprofile_legacy.gc_type_check_report(bytes)
  assert_eq(report.status, "invalid")
  assert_eq(report.runtime_type_uses, 1)
  assert_eq(report.issues.length(), 1)
  assert_eq(report.issues[0].code, "field-kind-mismatch")
  assert_eq(report.issues[0].type_index, 1)
}

///|
test "gc type check: array.set accepts a mutable element" {
  let bytes = tcc_code_module(
    b"\x02\x60\x00\x00\x5E\x7F\x01",
    b"\x00\xFB\x0E\x01\x1A\x0B",
  )
  let report = @gcprofile_legacy.gc_type_check_report(bytes)
  assert_eq(report.status, "valid")
  assert_eq(report.runtime_type_uses, 1)
  assert_eq(report.issues.length(), 0)
}

///|
test "gc type check: array.set rejects an immutable element" {
  let bytes = tcc_code_module(
    b"\x02\x60\x00\x00\x5E\x7F\x00",
    b"\x00\xFB\x0E\x01\x1A\x0B",
  )
  let report = @gcprofile_legacy.gc_type_check_report(bytes)
  assert_eq(report.status, "invalid")
  assert_eq(report.runtime_type_uses, 1)
  assert_eq(report.issues.length(), 1)
  assert_eq(report.issues[0].code, "immutable-field")
  assert_eq(report.issues[0].type_index, 1)
}

///|
test "gc type check: array.fill accepts a mutable element" {
  let bytes = tcc_code_module(
    b"\x02\x60\x00\x00\x5E\x7F\x01",
    b"\x00\xFB\x10\x01\x1A\x0B",
  )
  let report = @gcprofile_legacy.gc_type_check_report(bytes)
  assert_eq(report.status, "valid")
  assert_eq(report.runtime_type_uses, 1)
  assert_eq(report.issues.length(), 0)
}

///|
test "gc type check: array.fill rejects an immutable element" {
  let bytes = tcc_code_module(
    b"\x02\x60\x00\x00\x5E\x7F\x00",
    b"\x00\xFB\x10\x01\x1A\x0B",
  )
  let report = @gcprofile_legacy.gc_type_check_report(bytes)
  assert_eq(report.status, "invalid")
  assert_eq(report.runtime_type_uses, 1)
  assert_eq(report.issues.length(), 1)
  assert_eq(report.issues[0].code, "immutable-field")
  assert_eq(report.issues[0].type_index, 1)
}

///|
test "gc type check: array.copy accepts a mutable destination" {
  let bytes = tcc_code_module(
    b"\x03\x60\x00\x00\x5E\x7F\x01\x5E\x7F\x00",
    b"\x00\x00\xFB\x11\x01\x02\x1A\x0B",
  )
  let report = @gcprofile_legacy.gc_type_check_report(bytes)
  assert_eq(report.status, "valid")
  assert_eq(report.runtime_type_uses, 2)
  assert_eq(report.issues.length(), 0)
}

///|
test "gc type check: array.copy rejects an immutable destination" {
  let bytes = tcc_code_module(
    b"\x03\x60\x00\x00\x5E\x7F\x00\x5E\x7F\x01",
    b"\x00\x00\xFB\x11\x01\x02\x1A\x0B",
  )
  let report = @gcprofile_legacy.gc_type_check_report(bytes)
  assert_eq(report.status, "invalid")
  assert_eq(report.runtime_type_uses, 2)
  assert_eq(report.issues.length(), 1)
  assert_eq(report.issues[0].code, "immutable-field")
  assert_eq(report.issues[0].type_index, 1)
}

///|
test "gc type check: array.new_data is valid with a declared data segment" {
  let bytes = tcc_code_segments_module(
    b"\x02\x60\x00\x00\x5E\x7F\x01",
    b"\x00\x41\x00\x41\x00\xFB\x09\x01\x00\x1A\x0B",
    None,
    Some(b"\x01"),
    Some(b"\x01\x01\x00"),
  )
  let report = @gcprofile_legacy.gc_type_check_report(bytes)
  assert_eq(report.status, "valid")
  assert_eq(report.runtime_type_uses, 1)
  assert_eq(report.issues.length(), 0)
}

///|
test "gc type check: array.new_data rejects an out-of-bounds data segment" {
  let bytes = tcc_code_segments_module(
    b"\x02\x60\x00\x00\x5E\x7F\x01",
    b"\x00\x41\x00\x41\x00\xFB\x09\x01\x00\x1A\x0B",
    None,
    Some(b"\x00"),
    None,
  )
  let report = @gcprofile_legacy.gc_type_check_report(bytes)
  assert_eq(report.status, "invalid")
  assert_eq(report.runtime_type_uses, 1)
  assert_eq(report.issues.length(), 1)
  assert_eq(report.issues[0].code, "data-index-out-of-bounds")
  assert_eq(report.issues[0].type_index, 1)
}

///|
test "gc type check: array.new_data rejects reference element storage" {
  let bytes = tcc_code_segments_module(
    b"\x02\x60\x00\x00\x5E\x63\x70\x01",
    b"\x00\x41\x00\x41\x00\xFB\x09\x01\x00\x1A\x0B",
    None,
    Some(b"\x01"),
    Some(b"\x01\x01\x00"),
  )
  let report = @gcprofile_legacy.gc_type_check_report(bytes)
  assert_eq(report.status, "invalid")
  assert_eq(report.issues.length(), 1)
  assert_eq(report.issues[0].code, "segment-storage-mismatch")
  assert_eq(report.issues[0].type_index, 1)
}

///|
test "gc type check: array.new_elem is valid with an element segment" {
  let bytes = tcc_code_segments_module(
    b"\x02\x60\x00\x00\x5E\x63\x70\x00",
    b"\x00\x41\x00\x41\x00\xFB\x0A\x01\x00\x1A\x0B",
    Some(b"\x01\x01\x00\x00"),
    None,
    None,
  )
  let report = @gcprofile_legacy.gc_type_check_report(bytes)
  assert_eq(report.status, "valid")
  assert_eq(report.runtime_type_uses, 1)
  assert_eq(report.issues.length(), 0)
}

///|
test "gc type check: array.new_elem rejects an out-of-bounds element segment" {
  let bytes = tcc_code_segments_module(
    b"\x02\x60\x00\x00\x5E\x63\x70\x00",
    b"\x00\x41\x00\x41\x00\xFB\x0A\x01\x00\x1A\x0B",
    None,
    None,
    None,
  )
  let report = @gcprofile_legacy.gc_type_check_report(bytes)
  assert_eq(report.status, "invalid")
  assert_eq(report.issues.length(), 1)
  assert_eq(report.issues[0].code, "element-index-out-of-bounds")
  assert_eq(report.issues[0].type_index, 1)
}

///|
test "gc type check: array.new_elem rejects numeric element storage" {
  let bytes = tcc_code_segments_module(
    b"\x02\x60\x00\x00\x5E\x7F\x01",
    b"\x00\x41\x00\x41\x00\xFB\x0A\x01\x00\x1A\x0B",
    Some(b"\x01\x01\x00\x00"),
    None,
    None,
  )
  let report = @gcprofile_legacy.gc_type_check_report(bytes)
  assert_eq(report.status, "invalid")
  assert_eq(report.issues.length(), 1)
  assert_eq(report.issues[0].code, "segment-storage-mismatch")
  assert_eq(report.issues[0].type_index, 1)
}

///|
test "gc type check: array.copy accepts structurally equal element types" {
  let bytes = tcc_code_module(
    b"\x05\x60\x00\x00\x5F\x01\x7F\x00\x5F\x01\x7F\x00\x5E\x63\x01\x01\x5E\x63\x02\x01",
    b"\x00\x00\xFB\x11\x03\x04\x0B",
  )
  let report = @gcprofile_legacy.gc_type_check_report(bytes)
  assert_eq(report.status, "valid")
  assert_eq(report.runtime_type_uses, 2)
  assert_eq(report.issues.length(), 0)
}

///|
test "gc type check: array.copy accepts a declared element subtype" {
  let bytes = tcc_code_module(
    b"\x05\x60\x00\x00\x50\x00\x5F\x01\x7F\x00\x50\x01\x01\x5F\x01\x7F\x00\x5E\x63\x01\x01\x5E\x63\x02\x01",
    b"\x00\x00\xFB\x11\x03\x04\x0B",
  )
  let report = @gcprofile_legacy.gc_type_check_report(bytes)
  assert_eq(report.status, "valid")
  assert_eq(report.runtime_type_uses, 2)
  assert_eq(report.issues.length(), 0)
}

///|
test "gc type check: array.copy rejects unrelated element types" {
  let bytes = tcc_code_module(
    b"\x05\x60\x00\x00\x5F\x01\x7F\x00\x5F\x01\x7E\x00\x5E\x63\x01\x01\x5E\x63\x02\x01",
    b"\x00\x00\xFB\x11\x03\x04\x0B",
  )
  let report = @gcprofile_legacy.gc_type_check_report(bytes)
  assert_eq(report.status, "invalid")
  assert_eq(report.runtime_type_uses, 2)
  assert_eq(report.issues.length(), 1)
  assert_eq(report.issues[0].code, "element-type-mismatch")
  assert_eq(report.issues[0].type_index, 4)
}

///|
test "gc type check: array.copy follows abstract heap subtyping" {
  let bytes = tcc_code_module(
    b"\x04\x60\x00\x00\x5F\x01\x7F\x00\x5E\x63\x6B\x01\x5E\x63\x6E\x01",
    b"\x00\x00\xFB\x11\x03\x02\x0B",
  )
  let report = @gcprofile_legacy.gc_type_check_report(bytes)
  assert_eq(report.status, "valid")
  assert_eq(report.issues.length(), 0)
  let reverse = tcc_code_module(
    b"\x04\x60\x00\x00\x5F\x01\x7F\x00\x5E\x63\x6B\x01\x5E\x63\x6E\x01",
    b"\x00\x00\xFB\x11\x02\x03\x0B",
  )
  let reverse_report = @gcprofile_legacy.gc_type_check_report(reverse)
  assert_eq(reverse_report.status, "invalid")
  assert_eq(reverse_report.issues[0].code, "element-type-mismatch")
}

///|
test "gc type check: array.copy follows reference nullability" {
  let bytes = tcc_code_module(
    b"\x04\x60\x00\x00\x5F\x01\x7F\x00\x5E\x64\x6B\x01\x5E\x63\x6B\x01",
    b"\x00\x00\xFB\x11\x03\x02\x0B",
  )
  let report = @gcprofile_legacy.gc_type_check_report(bytes)
  assert_eq(report.status, "valid")
  assert_eq(report.issues.length(), 0)
  let reverse = tcc_code_module(
    b"\x04\x60\x00\x00\x5F\x01\x7F\x00\x5E\x64\x6B\x01\x5E\x63\x6B\x01",
    b"\x00\x00\xFB\x11\x02\x03\x0B",
  )
  let reverse_report = @gcprofile_legacy.gc_type_check_report(reverse)
  assert_eq(reverse_report.status, "invalid")
  assert_eq(reverse_report.issues[0].code, "element-type-mismatch")
}

///|
test "gc type check: array.copy rejects different numeric element types" {
  let bytes = tcc_code_module(
    b"\x03\x60\x00\x00\x5E\x7F\x01\x5E\x7E\x01",
    b"\x00\x00\xFB\x11\x02\x01\x0B",
  )
  let report = @gcprofile_legacy.gc_type_check_report(bytes)
  assert_eq(report.status, "invalid")
  assert_eq(report.issues.length(), 1)
  assert_eq(report.issues[0].code, "element-type-mismatch")
  assert_eq(report.issues[0].type_index, 1)
}


///|
test "gc type check: array.new_elem rejects an incompatible element segment type" {
  let bytes = tcc_code_segments_module(
    b"\x02\x60\x00\x00\x5E\x63\x6E\x01",
    b"\x00\x41\x00\x41\x00\xFB\x0A\x01\x00\x1A\x0B",
    Some(b"\x01\x01\x00\x00"),
    None,
    None,
  )
  let report = @gcprofile_legacy.gc_type_check_report(bytes)
  assert_eq(report.status, "invalid")
  assert_eq(report.issues.length(), 1)
  assert_eq(report.issues[0].code, "element-type-mismatch")
  assert_eq(report.issues[0].type_index, 1)
}

///|
test "gc type check: array.new_elem accepts a declared segment subtype" {
  let bytes = tcc_code_segments_module(
    b"\x02\x60\x00\x00\x5E\x63\x6B\x01",
    b"\x00\x41\x00\x41\x00\xFB\x0A\x01\x00\x1A\x0B",
    Some(b"\x01\x05\x63\x6B\x01\xD0\x6B\x0B"),
    None,
    None,
  )
  let report = @gcprofile_legacy.gc_type_check_report(bytes)
  assert_eq(report.status, "valid")
  assert_eq(report.issues.length(), 0)
}

///|
test "gc type check: array.init_elem rejects an incompatible element segment type" {
  let bytes = tcc_code_segments_module(
    b"\x02\x60\x00\x00\x5E\x63\x6E\x01",
    b"\x00\x41\x00\x41\x00\xFB\x13\x01\x00\x1A\x0B",
    Some(b"\x01\x01\x00\x00"),
    None,
    None,
  )
  let report = @gcprofile_legacy.gc_type_check_report(bytes)
  assert_eq(report.status, "invalid")
  assert_eq(report.issues.length(), 1)
  assert_eq(report.issues[0].code, "element-type-mismatch")
  assert_eq(report.issues[0].type_index, 1)
}

///|
test "gc type check: br_on_cast accepts an abstract downcast" {
  let bytes = tcc_code_module(
    b"\x01\x60\x00\x00",
    b"\x00\xFB\x18\x03\x00\x6E\x6B\x0B",
  )
  let report = @gcprofile_legacy.gc_type_check_report(bytes)
  assert_eq(report.status, "valid")
  assert_eq(report.runtime_type_uses, 0)
  assert_eq(report.issues.length(), 0)
}

///|
test "gc type check: br_on_cast rejects an abstract upcast" {
  let bytes = tcc_code_module(
    b"\x01\x60\x00\x00",
    b"\x00\xFB\x18\x03\x00\x6B\x6E\x0B",
  )
  let report = @gcprofile_legacy.gc_type_check_report(bytes)
  assert_eq(report.status, "invalid")
  assert_eq(report.issues.length(), 1)
  assert_eq(report.issues[0].code, "cast-type-mismatch")
  assert_eq(report.issues[0].type_index, 0)
}

///|
test "gc type check: br_on_cast follows target nullability" {
  let valid = tcc_code_module(
    b"\x01\x60\x00\x00",
    b"\x00\xFB\x18\x01\x00\x70\x70\x0B",
  )
  let valid_report = @gcprofile_legacy.gc_type_check_report(valid)
  assert_eq(valid_report.status, "valid")
  assert_eq(valid_report.issues.length(), 0)
  let invalid = tcc_code_module(
    b"\x01\x60\x00\x00",
    b"\x00\xFB\x18\x02\x00\x70\x70\x0B",
  )
  let invalid_report = @gcprofile_legacy.gc_type_check_report(invalid)
  assert_eq(invalid_report.status, "invalid")
  assert_eq(invalid_report.issues.length(), 1)
  assert_eq(invalid_report.issues[0].code, "cast-type-mismatch")
}

///|
test "gc type check: br_on_cast_fail shares the cast compatibility rule" {
  let valid = tcc_code_module(
    b"\x01\x60\x00\x00",
    b"\x00\xFB\x19\x03\x00\x6E\x6B\x0B",
  )
  let valid_report = @gcprofile_legacy.gc_type_check_report(valid)
  assert_eq(valid_report.status, "valid")
  assert_eq(valid_report.issues.length(), 0)
  let invalid = tcc_code_module(
    b"\x01\x60\x00\x00",
    b"\x00\xFB\x19\x03\x00\x6B\x6E\x0B",
  )
  let invalid_report = @gcprofile_legacy.gc_type_check_report(invalid)
  assert_eq(invalid_report.status, "invalid")
  assert_eq(invalid_report.issues.length(), 1)
  assert_eq(invalid_report.issues[0].code, "cast-type-mismatch")
}

///|
test "gc type check: br_on_cast rejects unrelated struct types" {
  let bytes = tcc_code_module(
    b"\x03\x60\x00\x00\x5F\x01\x7F\x00\x5F\x01\x7E\x00",
    b"\x00\xFB\x18\x03\x00\x01\x02\x0B",
  )
  let report = @gcprofile_legacy.gc_type_check_report(bytes)
  assert_eq(report.status, "invalid")
  assert_eq(report.issues.length(), 1)
  assert_eq(report.issues[0].code, "cast-type-mismatch")
  assert_eq(report.issues[0].type_index, 1)
}

///|
test "gc type check: br_on_cast accepts structurally equal struct types" {
  let bytes = tcc_code_module(
    b"\x03\x60\x00\x00\x5F\x01\x7F\x00\x5F\x01\x7F\x00",
    b"\x00\xFB\x18\x03\x00\x01\x02\x0B",
  )
  let report = @gcprofile_legacy.gc_type_check_report(bytes)
  assert_eq(report.status, "valid")
  assert_eq(report.issues.length(), 0)
}

///|
test "gc type check: br_on_cast accepts a declared subtype target" {
  let bytes = tcc_code_module(
    b"\x03\x60\x00\x00\x50\x00\x5F\x01\x7F\x00\x50\x01\x01\x5F\x01\x7F\x00",
    b"\x00\xFB\x18\x03\x00\x01\x02\x0B",
  )
  let report = @gcprofile_legacy.gc_type_check_report(bytes)
  assert_eq(report.status, "valid")
  assert_eq(report.issues.length(), 0)
}

///|
test "gc type check: br_on_cast rejects a declared supertype target" {
  let bytes = tcc_code_module(
    b"\x03\x60\x00\x00\x50\x00\x5F\x01\x7F\x00\x50\x01\x01\x5F\x01\x7F\x00",
    b"\x00\xFB\x18\x03\x00\x02\x01\x0B",
  )
  let report = @gcprofile_legacy.gc_type_check_report(bytes)
  assert_eq(report.status, "invalid")
  assert_eq(report.issues.length(), 1)
  assert_eq(report.issues[0].code, "cast-type-mismatch")
  assert_eq(report.issues[0].type_index, 2)
}

///|
test "gc type check: br_on_cast accepts sibling subtypes" {
  let bytes = tcc_code_module(
    b"\x04\x60\x00\x00\x50\x00\x5F\x01\x7F\x00\x50\x01\x01\x5F\x01\x7F\x00\x50\x01\x01\x5F\x01\x7F\x00",
    b"\x00\xFB\x18\x03\x00\x02\x03\x0B",
  )
  let report = @gcprofile_legacy.gc_type_check_report(bytes)
  assert_eq(report.status, "valid")
  assert_eq(report.issues.length(), 0)
}

///|
test "gc type check: br_on_cast compares declared finality" {
  let bytes = tcc_code_module(
    b"\x03\x60\x00\x00\x5F\x01\x7F\x00\x50\x00\x5F\x01\x7F\x00",
    b"\x00\xFB\x18\x03\x00\x01\x02\x0B",
  )
  let report = @gcprofile_legacy.gc_type_check_report(bytes)
  assert_eq(report.status, "invalid")
  assert_eq(report.issues.length(), 1)
  assert_eq(report.issues[0].code, "cast-type-mismatch")
}

///|
test "gc type check: br_on_cast rejects invalid cast flags" {
  let bytes = tcc_code_module(
    b"\x01\x60\x00\x00",
    b"\x00\xFB\x18\x04\x00\x6E\x6B\x0B",
  )
  let ok = try @gcprofile_legacy.gc_type_check_report(bytes) catch {
    _ => false
  } noraise {
    _ => true
  }
  assert_false(ok)
}

///|
test "gc type check: br_on_cast requires a rec group of the same length" {
  let bytes = tcc_code_module(
    b"\x03\x60\x00\x00\x4E\x02\x5F\x01\x7F\x00\x5F\x00\x5F\x01\x7F\x00",
    b"\x00\xFB\x18\x03\x00\x01\x03\x0B",
  )
  let report = @gcprofile_legacy.gc_type_check_report(bytes)
  assert_eq(report.status, "invalid")
  assert_eq(report.issues.length(), 1)
  assert_eq(report.issues[0].code, "cast-type-mismatch")
  assert_eq(report.issues[0].type_index, 1)
}

///|
test "gc type check: br_on_cast compares every aligned rec-group member" {
  let aligned = tcc_code_module(
    b"\x03\x60\x00\x00\x4E\x02\x5F\x01\x7F\x00\x5F\x00\x4E\x02\x5F\x01\x7F\x00\x5F\x00",
    b"\x00\xFB\x18\x03\x00\x01\x03\x0B",
  )
  let aligned_report = @gcprofile_legacy.gc_type_check_report(aligned)
  assert_eq(aligned_report.status, "valid")
  assert_eq(aligned_report.issues.length(), 0)
  let sibling = tcc_code_module(
    b"\x03\x60\x00\x00\x4E\x02\x5F\x01\x7F\x00\x5F\x00\x4E\x02\x5F\x01\x7F\x00\x5F\x01\x7E\x00",
    b"\x00\xFB\x18\x03\x00\x01\x03\x0B",
  )
  let sibling_report = @gcprofile_legacy.gc_type_check_report(sibling)
  assert_eq(sibling_report.status, "invalid")
  assert_eq(sibling_report.issues.length(), 1)
  assert_eq(sibling_report.issues[0].code, "cast-type-mismatch")
}

///|
test "gc type check: br_on_cast requires the same rec-group member position" {
  let swapped = tcc_code_module(
    b"\x03\x60\x00\x00\x4E\x02\x5F\x01\x7F\x00\x5F\x01\x7F\x00\x4E\x02\x5F\x01\x7F\x00\x5F\x01\x7F\x00",
    b"\x00\xFB\x18\x03\x00\x01\x04\x0B",
  )
  let swapped_report = @gcprofile_legacy.gc_type_check_report(swapped)
  assert_eq(swapped_report.status, "invalid")
  assert_eq(swapped_report.issues.length(), 1)
  assert_eq(swapped_report.issues[0].code, "cast-type-mismatch")
  let aligned = tcc_code_module(
    b"\x03\x60\x00\x00\x4E\x02\x5F\x01\x7F\x00\x5F\x01\x7F\x00\x4E\x02\x5F\x01\x7F\x00\x5F\x01\x7F\x00",
    b"\x00\xFB\x18\x03\x00\x01\x03\x0B",
  )
  let aligned_report = @gcprofile_legacy.gc_type_check_report(aligned)
  assert_eq(aligned_report.status, "valid")
  assert_eq(aligned_report.issues.length(), 0)
}

///|
test "gc type check: br_on_cast keeps distinct rec-group members apart" {
  let bytes = tcc_code_module(
    b"\x02\x60\x00\x00\x4E\x02\x5F\x01\x7F\x00\x5F\x01\x7F\x00",
    b"\x00\xFB\x18\x03\x00\x01\x02\x0B",
  )
  let report = @gcprofile_legacy.gc_type_check_report(bytes)
  assert_eq(report.status, "invalid")
  assert_eq(report.issues.length(), 1)
  assert_eq(report.issues[0].code, "cast-type-mismatch")
}

///|
test "gc type check: br_on_cast accepts implicit singleton rec groups" {
  let plain = tcc_code_module(
    b"\x03\x60\x00\x00\x5F\x01\x7F\x00\x4E\x01\x5F\x01\x7F\x00",
    b"\x00\xFB\x18\x03\x00\x01\x02\x0B",
  )
  let plain_report = @gcprofile_legacy.gc_type_check_report(plain)
  assert_eq(plain_report.status, "valid")
  assert_eq(plain_report.issues.length(), 0)
  let recursive = tcc_code_module(
    b"\x03\x60\x00\x00\x4E\x01\x5F\x01\x63\x01\x00\x4E\x01\x5F\x01\x63\x02\x00",
    b"\x00\xFB\x18\x03\x00\x01\x02\x0B",
  )
  let recursive_report = @gcprofile_legacy.gc_type_check_report(recursive)
  assert_eq(recursive_report.status, "valid")
  assert_eq(recursive_report.issues.length(), 0)
  let mutual = tcc_code_module(
    b"\x03\x60\x00\x00\x4E\x02\x5F\x01\x63\x02\x00\x5F\x01\x63\x01\x00\x4E\x02\x5F\x01\x63\x04\x00\x5F\x01\x63\x03\x00",
    b"\x00\xFB\x18\x03\x00\x01\x03\x0B",
  )
  let mutual_report = @gcprofile_legacy.gc_type_check_report(mutual)
  assert_eq(mutual_report.status, "valid")
  assert_eq(mutual_report.issues.length(), 0)
}

///|
test "gc type check: forward type references leave the rec group scope" {
  let field = @gcprofile_legacy.gc_type_check_report(
    tcc_module(b"\x02\x5F\x01\x63\x01\x00\x5F\x00"),
  )
  assert_eq(field.status, "invalid")
  assert_eq(field.concrete_refs, 1)
  assert_eq(field.issues.length(), 1)
  assert_eq(field.issues[0].code, "forward-type-reference")
  assert_eq(field.issues[0].type_index, 0)
  let func = @gcprofile_legacy.gc_type_check_report(
    tcc_module(b"\x02\x60\x01\x63\x01\x00\x5F\x00"),
  )
  assert_eq(func.status, "invalid")
  assert_eq(func.issues.length(), 1)
  assert_eq(func.issues[0].code, "forward-type-reference")
  let rec_target = @gcprofile_legacy.gc_type_check_report(
    tcc_module(b"\x02\x5F\x01\x63\x01\x00\x4E\x01\x5F\x00"),
  )
  assert_eq(rec_target.status, "invalid")
  assert_eq(rec_target.issues.length(), 1)
  assert_eq(rec_target.issues[0].code, "forward-type-reference")
}

///|
test "gc type check: type references stay inside their rec group" {
  let inside_group = @gcprofile_legacy.gc_type_check_report(
    tcc_module(b"\x02\x4E\x01\x5F\x01\x63\x01\x00\x5F\x00"),
  )
  assert_eq(inside_group.status, "invalid")
  assert_eq(inside_group.issues.length(), 1)
  assert_eq(inside_group.issues[0].code, "forward-type-reference")
  let mutual = @gcprofile_legacy.gc_type_check_report(
    tcc_module(b"\x01\x4E\x02\x5F\x01\x63\x01\x00\x5F\x01\x63\x00\x00"),
  )
  assert_eq(mutual.status, "valid")
  assert_eq(mutual.concrete_refs, 2)
  let backward = @gcprofile_legacy.gc_type_check_report(
    tcc_module(b"\x02\x5F\x00\x5F\x01\x63\x00\x00"),
  )
  assert_eq(backward.status, "valid")
  assert_eq(backward.issues.length(), 0)
  let self_ref = @gcprofile_legacy.gc_type_check_report(
    tcc_module(b"\x01\x5F\x01\x63\x00\x00"),
  )
  assert_eq(self_ref.status, "valid")
  assert_eq(self_ref.issues.length(), 0)
}

///|
test "gc type check: indirect calls require a funcref-compatible table" {
  let type_payload = b"\x01\x60\x00\x00"
  let body = b"\x00\x41\x00\x11\x00\x00\x0B"
  let funcref = @gcprofile_legacy.gc_type_check_report(
    tcc_code_table_module(type_payload, b"\x01\x70\x00\x00", body),
  )
  assert_eq(funcref.status, "valid")
  assert_eq(funcref.issues.length(), 0)
  let externref = @gcprofile_legacy.gc_type_check_report(
    tcc_code_table_module(type_payload, b"\x01\x6F\x00\x00", body),
  )
  assert_eq(externref.status, "invalid")
  assert_eq(externref.issues.length(), 1)
  assert_eq(externref.issues[0].code, "table-type-mismatch")
  assert_eq(externref.issues[0].type_index, 0)
  let missing = @gcprofile_legacy.gc_type_check_report(
    tcc_code_module(type_payload, body),
  )
  assert_eq(missing.status, "invalid")
  assert_eq(missing.issues.length(), 1)
  assert_eq(missing.issues[0].code, "table-index-out-of-bounds")
  let out_of_range = @gcprofile_legacy.gc_type_check_report(
    tcc_code_table_module(
      type_payload,
      b"\x01\x70\x00\x00",
      b"\x00\x41\x00\x11\x00\x01\x0B",
    ),
  )
  assert_eq(out_of_range.status, "invalid")
  assert_eq(out_of_range.issues.length(), 1)
  assert_eq(out_of_range.issues[0].code, "table-index-out-of-bounds")
  assert_eq(out_of_range.issues[0].type_index, 1)
  let tail = @gcprofile_legacy.gc_type_check_report(
    tcc_code_table_module(
      type_payload,
      b"\x01\x6F\x00\x00",
      b"\x00\x41\x00\x13\x00\x00\x0B",
    ),
  )
  assert_eq(tail.status, "invalid")
  assert_eq(tail.issues.length(), 1)
  assert_eq(tail.issues[0].code, "table-type-mismatch")
}

///|
test "gc type check: concrete func tables and imported tables are in scope" {
  let type_payload = b"\x02\x60\x00\x00\x60\x00\x00"
  let body = b"\x00\x41\x00\x11\x00\x00\x0B"
  let concrete = @gcprofile_legacy.gc_type_check_report(
    tcc_code_table_module(type_payload, b"\x01\x63\x00\x00\x00", body),
  )
  assert_eq(concrete.status, "valid")
  assert_eq(concrete.issues.length(), 0)
  let imported = @gcprofile_legacy.gc_type_check_report(
    tcc_code_import_table_module(
      b"\x01\x60\x00\x00",
      b"\x00\x41\x00\x11\x00\x00\x0B",
      b"\x01\x01m\x01t\x01\x6F\x00\x00",
    ),
  )
  assert_eq(imported.status, "invalid")
  assert_eq(imported.issues.length(), 1)
  assert_eq(imported.issues[0].code, "table-type-mismatch")
  let imported_func = @gcprofile_legacy.gc_type_check_report(
    tcc_code_import_table_module(
      b"\x01\x60\x00\x00",
      b"\x00\x41\x00\x11\x00\x00\x0B",
      b"\x01\x01m\x01t\x01\x70\x00\x00",
    ),
  )
  assert_eq(imported_func.status, "valid")
  assert_eq(imported_func.issues.length(), 0)
}

///|
test "gc type check: defined tables need defaultable element types" {
  let type_payload = b"\x01\x60\x00\x00"
  let body = b"\x00\x0B"
  let nondefault = @gcprofile_legacy.gc_type_check_report(
    tcc_code_table_module(
      type_payload, b"\x01\x64\x70\x00\x00", body,
    ),
  )
  assert_eq(nondefault.status, "invalid")
  assert_eq(nondefault.issues.length(), 1)
  assert_eq(nondefault.issues[0].code, "non-defaultable-table")
  assert_eq(nondefault.issues[0].type_index, 0)
  let initialized = @gcprofile_legacy.gc_type_check_report(
    tcc_code_table_module(
      type_payload,
      b"\x01\x40\x00\x64\x70\x00\x00\xD2\x00\x0B",
      body,
    ),
  )
  assert_eq(initialized.status, "valid")
  assert_eq(initialized.issues.length(), 0)
  let nullable = @gcprofile_legacy.gc_type_check_report(
    tcc_code_table_module(type_payload, b"\x01\x70\x00\x00", body),
  )
  assert_eq(nullable.status, "valid")
  assert_eq(nullable.issues.length(), 0)
  let imported = @gcprofile_legacy.gc_type_check_report(
    tcc_code_import_table_module(
      type_payload, body, b"\x01\x01m\x01t\x01\x64\x70\x00\x00",
    ),
  )
  assert_eq(imported.status, "valid")
  assert_eq(imported.issues.length(), 0)
}

///|
/// 带一个函数、表节与元素节的模块；函数索引 0 使用类型 0。
fn tcc_code_table_elem_module(
  type_payload : Bytes,
  table_payload : Bytes,
  elem_payload : Bytes,
  body : Bytes,
) -> Bytes {
  let func_payload = b"\x01\x00"
  let body_payload = b"\x01" +
    @wasm.encode_uleb32(body.length().reinterpret_as_uint()) +
    body
  b"\x00\x61\x73\x6d\x01\x00\x00\x00" +
  b"\x01" +
  @wasm.encode_uleb32(type_payload.length().reinterpret_as_uint()) +
  type_payload +
  b"\x03" +
  @wasm.encode_uleb32(func_payload.length().reinterpret_as_uint()) +
  func_payload +
  b"\x04" +
  @wasm.encode_uleb32(table_payload.length().reinterpret_as_uint()) +
  table_payload +
  b"\x09" +
  @wasm.encode_uleb32(elem_payload.length().reinterpret_as_uint()) +
  elem_payload +
  b"\x0A" +
  @wasm.encode_uleb32(body_payload.length().reinterpret_as_uint()) +
  body_payload
}

///|
test "gc type check: element segments must match their target table" {
  let type_payload = b"\x02\x60\x00\x00\x60\x00\x00"
  let body = b"\x00\x0B"
  let funcref = @gcprofile_legacy.gc_type_check_report(
    tcc_code_table_elem_module(
      type_payload, b"\x01\x70\x00\x01", b"\x01\x00\x41\x00\x0B\x01\x00", body,
    ),
  )
  assert_eq(funcref.status, "valid")
  assert_eq(funcref.issues.length(), 0)
  // 索引式 funcref 段进入 externref 表：非空 (ref func) 不是表的子类型。
  let extern_table = @gcprofile_legacy.gc_type_check_report(
    tcc_code_table_elem_module(
      type_payload, b"\x01\x6F\x00\x01", b"\x01\x00\x41\x00\x0B\x01\x00", body,
    ),
  )
  assert_eq(extern_table.status, "invalid")
  assert_eq(extern_table.issues.length(), 1)
  assert_eq(extern_table.issues[0].code, "table-type-mismatch")
  assert_eq(extern_table.issues[0].type_index, 0)
  // 显式 reftype 段（flags 6）声明 externref，目标是 funcref 表。
  let explicit = @gcprofile_legacy.gc_type_check_report(
    tcc_code_table_elem_module(
      type_payload,
      b"\x01\x70\x00\x01",
      b"\x01\x06\x00\x41\x00\x0B\x6F\x01\xD0\x6F\x0B",
      body,
    ),
  )
  assert_eq(explicit.status, "invalid")
  assert_eq(explicit.issues.length(), 1)
  assert_eq(explicit.issues[0].code, "table-type-mismatch")
  // 表 1 的元素类型是具体 (ref null type#0)；索引式段 (ref func) 不是其子类型。
  let concrete = @gcprofile_legacy.gc_type_check_report(
    tcc_code_table_elem_module(
      type_payload,
      b"\x02\x70\x00\x01\x63\x00\x00\x01",
      b"\x01\x02\x01\x41\x00\x0B\x00\x01\x00",
      body,
    ),
  )
  assert_eq(concrete.status, "invalid")
  assert_eq(concrete.issues.length(), 1)
  assert_eq(concrete.issues[0].code, "table-type-mismatch")
  assert_eq(concrete.issues[0].type_index, 1)
  // 同表上声明 (ref null type#0) 的表达式段（flags 6）匹配。
  let matching = @gcprofile_legacy.gc_type_check_report(
    tcc_code_table_elem_module(
      type_payload,
      b"\x02\x70\x00\x01\x63\x00\x00\x01",
      b"\x01\x06\x01\x41\x00\x0B\x63\x00\x01\xD0\x00\x0B",
      body,
    ),
  )
  assert_eq(matching.status, "valid")
  assert_eq(matching.issues.length(), 0)
  // flags 2 指定越界表索引。
  let out_of_range = @gcprofile_legacy.gc_type_check_report(
    tcc_code_table_elem_module(
      type_payload,
      b"\x01\x70\x00\x01",
      b"\x01\x02\x05\x41\x00\x0B\x00\x01\x00",
      body,
    ),
  )
  assert_eq(out_of_range.status, "invalid")
  assert_eq(out_of_range.issues.length(), 1)
  assert_eq(out_of_range.issues[0].code, "table-index-out-of-bounds")
  assert_eq(out_of_range.issues[0].type_index, 5)
  // 被动段（flags 5）不初始化表，声明类型不参与表匹配。
  let passive = @gcprofile_legacy.gc_type_check_report(
    tcc_code_table_elem_module(
      type_payload,
      b"\x01\x70\x00\x01",
      b"\x01\x05\x6F\x01\xD0\x6F\x0B",
      body,
    ),
  )
  assert_eq(passive.status, "valid")
  assert_eq(passive.issues.length(), 0)
}

///|
test "gc type check: expression segments are nullable funcref" {
  let type_payload = b"\x01\x60\x00\x00"
  let body = b"\x00\x0B"
  let non_null_table = b"\x01\x40\x00\x64\x70\x00\x01\xD2\x00\x0B"
  let index_segment = @gcprofile_legacy.gc_type_check_report(
    tcc_code_table_elem_module(
      type_payload, non_null_table, b"\x01\x00\x41\x00\x0B\x01\x00", body,
    ),
  )
  assert_eq(index_segment.status, "valid")
  assert_eq(index_segment.issues.length(), 0)
  let expr_segment = @gcprofile_legacy.gc_type_check_report(
    tcc_code_table_elem_module(
      type_payload,
      non_null_table,
      b"\x01\x04\x41\x00\x0B\x01\xD2\x00\x0B",
      body,
    ),
  )
  assert_eq(expr_segment.status, "invalid")
  assert_eq(expr_segment.issues.length(), 1)
  assert_eq(expr_segment.issues[0].code, "table-type-mismatch")
  assert_eq(expr_segment.issues[0].type_index, 0)
}

///|
/// 带一个函数与导出节的模块；函数索引 0 使用类型 0。
fn tcc_code_export_module(
  type_payload : Bytes,
  body : Bytes,
  export_payload : Bytes,
) -> Bytes {
  let func_payload = b"\x01\x00"
  let body_payload = b"\x01" +
    @wasm.encode_uleb32(body.length().reinterpret_as_uint()) +
    body
  b"\x00\x61\x73\x6d\x01\x00\x00\x00" +
  b"\x01" +
  @wasm.encode_uleb32(type_payload.length().reinterpret_as_uint()) +
  type_payload +
  b"\x03" +
  @wasm.encode_uleb32(func_payload.length().reinterpret_as_uint()) +
  func_payload +
  b"\x07" +
  @wasm.encode_uleb32(export_payload.length().reinterpret_as_uint()) +
  export_payload +
  b"\x0A" +
  @wasm.encode_uleb32(body_payload.length().reinterpret_as_uint()) +
  body_payload
}

///|
/// 带一个函数与全局节的模块；函数索引 0 使用类型 0。
fn tcc_code_global_module(
  type_payload : Bytes,
  global_payload : Bytes,
  body : Bytes,
) -> Bytes {
  let func_payload = b"\x01\x00"
  let body_payload = b"\x01" +
    @wasm.encode_uleb32(body.length().reinterpret_as_uint()) +
    body
  b"\x00\x61\x73\x6d\x01\x00\x00\x00" +
  b"\x01" +
  @wasm.encode_uleb32(type_payload.length().reinterpret_as_uint()) +
  type_payload +
  b"\x03" +
  @wasm.encode_uleb32(func_payload.length().reinterpret_as_uint()) +
  func_payload +
  b"\x06" +
  @wasm.encode_uleb32(global_payload.length().reinterpret_as_uint()) +
  global_payload +
  b"\x0A" +
  @wasm.encode_uleb32(body_payload.length().reinterpret_as_uint()) +
  body_payload
}

///|
/// 带一个函数与 start 节的模块；函数索引 0 使用类型 0。
fn tcc_code_import_global_module(
  type_payload : Bytes,
  import_payload : Bytes,
  body : Bytes,
) -> Bytes {
  let func_payload = b"\x01\x00"
  let body_payload = b"\x01" +
    @wasm.encode_uleb32(body.length().reinterpret_as_uint()) +
    body
  b"\x00\x61\x73\x6d\x01\x00\x00\x00" +
  b"\x01" +
  @wasm.encode_uleb32(type_payload.length().reinterpret_as_uint()) +
  type_payload +
  b"\x02" +
  @wasm.encode_uleb32(import_payload.length().reinterpret_as_uint()) +
  import_payload +
  b"\x03" +
  @wasm.encode_uleb32(func_payload.length().reinterpret_as_uint()) +
  func_payload +
  b"\x0A" +
  @wasm.encode_uleb32(body_payload.length().reinterpret_as_uint()) +
  body_payload
}

///|
fn tcc_code_start_module(
  type_payload : Bytes,
  body : Bytes,
  start_payload : Bytes,
) -> Bytes {
  let func_payload = b"\x01\x00"
  let body_payload = b"\x01" +
    @wasm.encode_uleb32(body.length().reinterpret_as_uint()) +
    body
  b"\x00\x61\x73\x6d\x01\x00\x00\x00" +
  b"\x01" +
  @wasm.encode_uleb32(type_payload.length().reinterpret_as_uint()) +
  type_payload +
  b"\x03" +
  @wasm.encode_uleb32(func_payload.length().reinterpret_as_uint()) +
  func_payload +
  b"\x08" +
  @wasm.encode_uleb32(start_payload.length().reinterpret_as_uint()) +
  start_payload +
  b"\x0A" +
  @wasm.encode_uleb32(body_payload.length().reinterpret_as_uint()) +
  body_payload
}

///|
/// 带一个函数、一个内存、DataCount、数据节与函数体的模块；函数索引 0
/// 使用类型 0，内存索引 0，数据段索引 0。
fn tcc_code_bulk_module(
  type_payload : Bytes,
  body : Bytes,
  datacount_payload : Bytes,
  data_payload : Bytes,
) -> Bytes {
  let func_payload = b"\x01\x00"
  let memory_payload = b"\x01\x00\x01"
  let body_payload = b"\x01" +
    @wasm.encode_uleb32(body.length().reinterpret_as_uint()) +
    body
  b"\x00\x61\x73\x6d\x01\x00\x00\x00" +
  b"\x01" +
  @wasm.encode_uleb32(type_payload.length().reinterpret_as_uint()) +
  type_payload +
  b"\x03" +
  @wasm.encode_uleb32(func_payload.length().reinterpret_as_uint()) +
  func_payload +
  b"\x05" +
  @wasm.encode_uleb32(memory_payload.length().reinterpret_as_uint()) +
  memory_payload +
  b"\x0C" +
  @wasm.encode_uleb32(datacount_payload.length().reinterpret_as_uint()) +
  datacount_payload +
  b"\x0A" +
  @wasm.encode_uleb32(body_payload.length().reinterpret_as_uint()) +
  body_payload +
  b"\x0B" +
  @wasm.encode_uleb32(data_payload.length().reinterpret_as_uint()) +
  data_payload
}

///|
/// 带一个函数、可选导入节、可选表/内存/全局节与导出节的模块；函数索引 0
/// 使用类型 0，函数体为空。
fn tcc_code_export_sections_module(
  type_payload : Bytes,
  import_section : Bytes,
  space_sections : Bytes,
  export_payload : Bytes,
) -> Bytes {
  let func_payload = b"\x01\x00"
  let body_payload = b"\x01\x02\x00\x0B"
  b"\x00\x61\x73\x6d\x01\x00\x00\x00" +
  b"\x01" +
  @wasm.encode_uleb32(type_payload.length().reinterpret_as_uint()) +
  type_payload +
  import_section +
  b"\x03" +
  @wasm.encode_uleb32(func_payload.length().reinterpret_as_uint()) +
  func_payload +
  space_sections +
  b"\x07" +
  @wasm.encode_uleb32(export_payload.length().reinterpret_as_uint()) +
  export_payload +
  b"\x0A" +
  @wasm.encode_uleb32(body_payload.length().reinterpret_as_uint()) +
  body_payload
}

///|
test "gc type check: ref.func needs bounds and a declaration" {
  let type_payload = b"\x01\x60\x00\x00"
  let ref_body = b"\x00\xD2\x00\x1A\x0B"
  let undeclared = @gcprofile_legacy.gc_type_check_report(
    tcc_code_module(type_payload, ref_body),
  )
  assert_eq(undeclared.status, "invalid")
  assert_eq(undeclared.issues.length(), 1)
  assert_eq(undeclared.issues[0].code, "function-reference-undeclared")
  assert_eq(undeclared.issues[0].type_index, 0)
  let exported = @gcprofile_legacy.gc_type_check_report(
    tcc_code_export_module(type_payload, ref_body, b"\x01\x01f\x00\x00"),
  )
  assert_eq(exported.status, "valid")
  assert_eq(exported.issues.length(), 0)
  // 被动元素段（flags 1）的函数索引列表声明函数 0。
  let declared = @gcprofile_legacy.gc_type_check_report(
    tcc_code_segments_module(
      type_payload, ref_body, Some(b"\x01\x01\x00\x01\x00"), None, None,
    ),
  )
  assert_eq(declared.status, "valid")
  assert_eq(declared.issues.length(), 0)
  // 全局初始化与表初始化中的 ref.func 声明函数 0，代码节可直接使用。
  let global_declared = @gcprofile_legacy.gc_type_check_report(
    tcc_code_global_module(
      type_payload, b"\x01\x70\x00\xD2\x00\x0B", ref_body,
    ),
  )
  assert_eq(global_declared.status, "valid")
  assert_eq(global_declared.issues.length(), 0)
  let table_declared = @gcprofile_legacy.gc_type_check_report(
    tcc_code_table_module(
      type_payload, b"\x01\x40\x00\x64\x70\x00\x01\xD2\x00\x0B", ref_body,
    ),
  )
  assert_eq(table_declared.status, "valid")
  assert_eq(table_declared.issues.length(), 0)
  let out_of_range = @gcprofile_legacy.gc_type_check_report(
    tcc_code_module(type_payload, b"\x00\xD2\x05\x1A\x0B"),
  )
  assert_eq(out_of_range.status, "invalid")
  assert_eq(out_of_range.issues.length(), 1)
  assert_eq(out_of_range.issues[0].code, "function-index-out-of-bounds")
  assert_eq(out_of_range.issues[0].type_index, 5)
}

///|
test "gc type check: constant expression ref.func checks bounds only" {
  let type_payload = b"\x01\x60\x00\x00"
  let body = b"\x00\x0B"
  let valid = @gcprofile_legacy.gc_type_check_report(
    tcc_code_global_module(
      type_payload, b"\x01\x70\x00\xD2\x00\x0B", body,
    ),
  )
  assert_eq(valid.status, "valid")
  assert_eq(valid.issues.length(), 0)
  let out_of_range = @gcprofile_legacy.gc_type_check_report(
    tcc_code_global_module(
      type_payload, b"\x01\x70\x00\xD2\x05\x0B", body,
    ),
  )
  assert_eq(out_of_range.status, "invalid")
  assert_eq(out_of_range.issues.length(), 1)
  assert_eq(out_of_range.issues[0].code, "function-index-out-of-bounds")
  assert_eq(out_of_range.issues[0].type_index, 5)
  // 表达式元素段中的 ref.func 同时声明并在常量表达式中检查界内。
  let elem_expr = @gcprofile_legacy.gc_type_check_report(
    tcc_code_segments_module(
      type_payload, body, Some(b"\x01\x05\x70\x01\xD2\x05\x0B"), None, None,
    ),
  )
  assert_eq(elem_expr.status, "invalid")
  assert_eq(elem_expr.issues.length(), 1)
  assert_eq(elem_expr.issues[0].code, "function-index-out-of-bounds")
  assert_eq(elem_expr.issues[0].type_index, 5)
}

///|
test "gc type check: table instructions check indices and element types" {
  let type_payload = b"\x01\x60\x00\x00"
  let one_funcref = b"\x01\x70\x00\x01"
  let table_get_oob = @gcprofile_legacy.gc_type_check_report(
    tcc_code_table_module(type_payload, one_funcref, b"\x00\x25\x01\x1A\x0B"),
  )
  assert_eq(table_get_oob.status, "invalid")
  assert_eq(table_get_oob.issues.length(), 1)
  assert_eq(table_get_oob.issues[0].code, "table-index-out-of-bounds")
  assert_eq(table_get_oob.issues[0].type_index, 1)
  let table_set_oob = @gcprofile_legacy.gc_type_check_report(
    tcc_code_table_module(type_payload, one_funcref, b"\x00\x41\x00\x26\x01\x0B"),
  )
  assert_eq(table_set_oob.status, "invalid")
  assert_eq(table_set_oob.issues.length(), 1)
  assert_eq(table_set_oob.issues[0].code, "table-index-out-of-bounds")
  // 被动 externref 表达式段不能经 table.init 写入 funcref 表。
  let table_init_mismatch = @gcprofile_legacy.gc_type_check_report(
    tcc_code_table_elem_module(
      type_payload,
      one_funcref,
      b"\x01\x05\x6F\x01\xD0\x6F\x0B",
      b"\x00\x41\x00\x41\x00\x41\x00\xFC\x0C\x00\x00\x0B",
    ),
  )
  assert_eq(table_init_mismatch.status, "invalid")
  assert_eq(table_init_mismatch.issues.length(), 1)
  assert_eq(table_init_mismatch.issues[0].code, "table-type-mismatch")
  // 表达式段声明可空 funcref，可写入 funcref 表。
  let table_init_match = @gcprofile_legacy.gc_type_check_report(
    tcc_code_table_elem_module(
      type_payload,
      one_funcref,
      b"\x01\x04\x41\x00\x0B\x01\xD0\x70\x0B",
      b"\x00\x41\x00\x41\x00\x41\x00\xFC\x0C\x00\x00\x0B",
    ),
  )
  assert_eq(table_init_match.status, "valid")
  assert_eq(table_init_match.issues.length(), 0)
  // externref 源表不能复制进 funcref 目标表。
  let two_tables = b"\x02\x70\x00\x01\x6F\x00\x01"
  let table_copy_mismatch = @gcprofile_legacy.gc_type_check_report(
    tcc_code_table_module(
      type_payload,
      two_tables,
      b"\x00\x41\x00\x41\x00\x41\x00\xFC\x0E\x00\x01\x0B",
    ),
  )
  assert_eq(table_copy_mismatch.status, "invalid")
  assert_eq(table_copy_mismatch.issues.length(), 1)
  assert_eq(table_copy_mismatch.issues[0].code, "table-type-mismatch")
  assert_eq(table_copy_mismatch.issues[0].type_index, 0)
  let table_copy_same = @gcprofile_legacy.gc_type_check_report(
    tcc_code_table_module(
      type_payload,
      b"\x02\x70\x00\x01\x70\x00\x01",
      b"\x00\x41\x00\x41\x00\x41\x00\xFC\x0E\x00\x01\x0B",
    ),
  )
  assert_eq(table_copy_same.status, "valid")
  assert_eq(table_copy_same.issues.length(), 0)
  let elem_drop_oob = @gcprofile_legacy.gc_type_check_report(
    tcc_code_segments_module(
      type_payload,
      b"\x00\xFC\x0D\x01\x0B",
      Some(b"\x01\x01\x00\x01\x00"),
      None,
      None,
    ),
  )
  assert_eq(elem_drop_oob.status, "invalid")
  assert_eq(elem_drop_oob.issues.length(), 1)
  assert_eq(elem_drop_oob.issues[0].code, "element-index-out-of-bounds")
  assert_eq(elem_drop_oob.issues[0].type_index, 1)
}

///|
test "gc type check: direct calls check the function index space" {
  let type_payload = b"\x01\x60\x00\x00"
  let valid = @gcprofile_legacy.gc_type_check_report(
    tcc_code_module(type_payload, b"\x00\x10\x00\x0B"),
  )
  assert_eq(valid.status, "valid")
  assert_eq(valid.issues.length(), 0)
  let call_oob = @gcprofile_legacy.gc_type_check_report(
    tcc_code_module(type_payload, b"\x00\x10\x05\x0B"),
  )
  assert_eq(call_oob.status, "invalid")
  assert_eq(call_oob.issues.length(), 1)
  assert_eq(call_oob.issues[0].code, "function-index-out-of-bounds")
  assert_eq(call_oob.issues[0].type_index, 5)
  let return_call_oob = @gcprofile_legacy.gc_type_check_report(
    tcc_code_module(type_payload, b"\x00\x12\x05\x0B"),
  )
  assert_eq(return_call_oob.status, "invalid")
  assert_eq(return_call_oob.issues.length(), 1)
  assert_eq(return_call_oob.issues[0].code, "function-index-out-of-bounds")
  assert_eq(return_call_oob.issues[0].type_index, 5)
}

///|
test "gc type check: global access checks the global index space" {
  let type_payload = b"\x01\x60\x00\x00"
  let mutable_i32 = b"\x01\x7F\x01\x41\x00\x0B"
  let valid = @gcprofile_legacy.gc_type_check_report(
    tcc_code_global_module(
      type_payload, mutable_i32, b"\x00\x23\x00\x1A\x0B",
    ),
  )
  assert_eq(valid.status, "valid")
  assert_eq(valid.issues.length(), 0)
  let get_oob = @gcprofile_legacy.gc_type_check_report(
    tcc_code_global_module(
      type_payload, mutable_i32, b"\x00\x23\x01\x1A\x0B",
    ),
  )
  assert_eq(get_oob.status, "invalid")
  assert_eq(get_oob.issues.length(), 1)
  assert_eq(get_oob.issues[0].code, "global-index-out-of-bounds")
  assert_eq(get_oob.issues[0].type_index, 1)
  let set_oob = @gcprofile_legacy.gc_type_check_report(
    tcc_code_global_module(
      type_payload, mutable_i32, b"\x00\x41\x00\x24\x01\x0B",
    ),
  )
  assert_eq(set_oob.status, "invalid")
  assert_eq(set_oob.issues.length(), 1)
  assert_eq(set_oob.issues[0].code, "global-index-out-of-bounds")
  assert_eq(set_oob.issues[0].type_index, 1)
}

///|
test "gc type check: data operands check the data index space" {
  let type_payload = b"\x01\x60\x00\x00"
  let datacount = b"\x01"
  let one_data = b"\x01\x00\x41\x00\x0B\x00"
  let valid_init = @gcprofile_legacy.gc_type_check_report(
    tcc_code_bulk_module(
      type_payload,
      b"\x00\x41\x00\x41\x00\x41\x00\xFC\x08\x00\x00\x0B",
      datacount,
      one_data,
    ),
  )
  assert_eq(valid_init.status, "valid")
  assert_eq(valid_init.issues.length(), 0)
  let init_oob = @gcprofile_legacy.gc_type_check_report(
    tcc_code_bulk_module(
      type_payload,
      b"\x00\x41\x00\x41\x00\x41\x00\xFC\x08\x01\x00\x0B",
      datacount,
      one_data,
    ),
  )
  assert_eq(init_oob.status, "invalid")
  assert_eq(init_oob.issues.length(), 1)
  assert_eq(init_oob.issues[0].code, "data-index-out-of-bounds")
  assert_eq(init_oob.issues[0].type_index, 1)
  let valid_drop = @gcprofile_legacy.gc_type_check_report(
    tcc_code_bulk_module(
      type_payload, b"\x00\xFC\x09\x00\x0B", datacount, one_data,
    ),
  )
  assert_eq(valid_drop.status, "valid")
  assert_eq(valid_drop.issues.length(), 0)
  let drop_oob = @gcprofile_legacy.gc_type_check_report(
    tcc_code_bulk_module(
      type_payload, b"\x00\xFC\x09\x01\x0B", datacount, one_data,
    ),
  )
  assert_eq(drop_oob.status, "invalid")
  assert_eq(drop_oob.issues.length(), 1)
  assert_eq(drop_oob.issues[0].code, "data-index-out-of-bounds")
  assert_eq(drop_oob.issues[0].type_index, 1)
}

///|
test "gc type check: start requires an in-bounds [] -> [] function" {
  let no_params = b"\x01\x60\x00\x00"
  let valid = @gcprofile_legacy.gc_type_check_report(
    tcc_code_start_module(no_params, b"\x00\x0B", b"\x00"),
  )
  assert_eq(valid.status, "valid")
  assert_eq(valid.issues.length(), 0)
  let start_oob = @gcprofile_legacy.gc_type_check_report(
    tcc_code_start_module(no_params, b"\x00\x0B", b"\x05"),
  )
  assert_eq(start_oob.status, "invalid")
  assert_eq(start_oob.issues.length(), 1)
  assert_eq(start_oob.issues[0].code, "function-index-out-of-bounds")
  assert_eq(start_oob.issues[0].type_index, 5)
  let one_param = b"\x01\x60\x01\x7F\x00"
  let signature = @gcprofile_legacy.gc_type_check_report(
    tcc_code_start_module(one_param, b"\x00\x0B", b"\x00"),
  )
  assert_eq(signature.status, "invalid")
  assert_eq(signature.issues.length(), 1)
  assert_eq(signature.issues[0].code, "function-signature-mismatch")
  assert_eq(signature.issues[0].type_index, 0)
}

///|
test "gc type check: indexed element segment functions check bounds" {
  let type_payload = b"\x01\x60\x00\x00"
  let body = b"\x00\x0B"
  let passive_oob = @gcprofile_legacy.gc_type_check_report(
    tcc_code_segments_module(
      type_payload, body, Some(b"\x01\x01\x00\x01\x05"), None, None,
    ),
  )
  assert_eq(passive_oob.status, "invalid")
  assert_eq(passive_oob.issues.length(), 1)
  assert_eq(passive_oob.issues[0].code, "function-index-out-of-bounds")
  assert_eq(passive_oob.issues[0].type_index, 5)
  let declarative_oob = @gcprofile_legacy.gc_type_check_report(
    tcc_code_segments_module(
      type_payload, body, Some(b"\x01\x03\x00\x01\x05"), None, None,
    ),
  )
  assert_eq(declarative_oob.status, "invalid")
  assert_eq(declarative_oob.issues.length(), 1)
  assert_eq(declarative_oob.issues[0].code, "function-index-out-of-bounds")
  assert_eq(declarative_oob.issues[0].type_index, 5)
  let one_funcref = b"\x01\x70\x00\x01"
  let active_oob = @gcprofile_legacy.gc_type_check_report(
    tcc_code_table_elem_module(
      type_payload, one_funcref, b"\x01\x00\x41\x00\x0B\x01\x05", body,
    ),
  )
  assert_eq(active_oob.status, "invalid")
  assert_eq(active_oob.issues.length(), 1)
  assert_eq(active_oob.issues[0].code, "function-index-out-of-bounds")
  assert_eq(active_oob.issues[0].type_index, 5)
  let valid = @gcprofile_legacy.gc_type_check_report(
    tcc_code_segments_module(
      type_payload, body, Some(b"\x01\x01\x00\x01\x00"), None, None,
    ),
  )
  assert_eq(valid.status, "valid")
  assert_eq(valid.issues.length(), 0)
}

///|
test "gc type check: constant global.get checks availability and mutability" {
  let type_payload = b"\x01\x60\x00\x00"
  let body = b"\x00\x0B"
  let oob = @gcprofile_legacy.gc_type_check_report(
    tcc_code_global_module(
      type_payload, b"\x01\x7F\x00\x23\x05\x0B", body,
    ),
  )
  assert_eq(oob.status, "invalid")
  assert_eq(oob.issues.length(), 1)
  assert_eq(oob.issues[0].code, "global-index-out-of-bounds")
  assert_eq(oob.issues[0].type_index, 5)
  let self_reference = @gcprofile_legacy.gc_type_check_report(
    tcc_code_global_module(
      type_payload, b"\x01\x7F\x00\x23\x00\x0B", body,
    ),
  )
  assert_eq(self_reference.status, "invalid")
  assert_eq(self_reference.issues.length(), 1)
  assert_eq(self_reference.issues[0].code, "global-index-out-of-bounds")
  assert_eq(self_reference.issues[0].type_index, 0)
  let forward = @gcprofile_legacy.gc_type_check_report(
    tcc_code_global_module(
      type_payload,
      b"\x02\x7F\x00\x23\x01\x0B\x7F\x00\x41\x00\x0B",
      body,
    ),
  )
  assert_eq(forward.status, "invalid")
  assert_eq(forward.issues.length(), 1)
  assert_eq(forward.issues[0].code, "global-index-out-of-bounds")
  assert_eq(forward.issues[0].type_index, 1)
  let backward = @gcprofile_legacy.gc_type_check_report(
    tcc_code_global_module(
      type_payload,
      b"\x02\x7F\x00\x41\x00\x0B\x7F\x00\x23\x00\x0B",
      body,
    ),
  )
  assert_eq(backward.status, "valid")
  assert_eq(backward.issues.length(), 0)
  let mutable = @gcprofile_legacy.gc_type_check_report(
    tcc_code_global_module(
      type_payload,
      b"\x02\x7F\x01\x41\x00\x0B\x7F\x00\x23\x00\x0B",
      body,
    ),
  )
  assert_eq(mutable.status, "invalid")
  assert_eq(mutable.issues.length(), 1)
  assert_eq(mutable.issues[0].code, "mutable-global-reference")
  assert_eq(mutable.issues[0].type_index, 0)
}

///|
test "gc type check: constant expressions must match result types" {
  let type_payload = b"\x01\x60\x00\x00"
  let body = b"\x00\x0B"
  let global_mismatch = @gcprofile_legacy.gc_type_check_report(
    tcc_code_global_module(type_payload, b"\x01\x70\x00\x41\x00\x0B", body),
  )
  assert_eq(global_mismatch.status, "invalid")
  assert_eq(global_mismatch.issues.length(), 1)
  assert_eq(global_mismatch.issues[0].code, "constant-expression-type-mismatch")
  let global_valid = @gcprofile_legacy.gc_type_check_report(
    tcc_code_global_module(type_payload, b"\x01\x70\x00\xD0\x70\x0B", body),
  )
  assert_eq(global_valid.status, "valid")
  assert_eq(global_valid.issues.length(), 0)
  let non_nullable = @gcprofile_legacy.gc_type_check_report(
    tcc_code_global_module(
      type_payload, b"\x01\x64\x70\x00\xD0\x70\x0B", body,
    ),
  )
  assert_eq(non_nullable.status, "invalid")
  assert_eq(non_nullable.issues.length(), 1)
  assert_eq(non_nullable.issues[0].code, "constant-expression-type-mismatch")
  let non_nullable_valid = @gcprofile_legacy.gc_type_check_report(
    tcc_code_global_module(
      type_payload, b"\x01\x64\x70\x00\xD2\x00\x0B", body,
    ),
  )
  assert_eq(non_nullable_valid.status, "valid")
  assert_eq(non_nullable_valid.issues.length(), 0)
  let two_values = @gcprofile_legacy.gc_type_check_report(
    tcc_code_global_module(
      type_payload, b"\x01\x7F\x00\x41\x00\x41\x01\x0B", body,
    ),
  )
  assert_eq(two_values.status, "invalid")
  assert_eq(two_values.issues.length(), 1)
  assert_eq(two_values.issues[0].code, "constant-expression-type-mismatch")
  let wrong_global_type = @gcprofile_legacy.gc_type_check_report(
    tcc_code_global_module(
      type_payload, b"\x02\x7F\x00\x41\x00\x0B\x7E\x00\x23\x00\x0B", body,
    ),
  )
  assert_eq(wrong_global_type.status, "invalid")
  assert_eq(wrong_global_type.issues.length(), 1)
  assert_eq(wrong_global_type.issues[0].code, "constant-expression-type-mismatch")
}

///|
test "gc type check: table, data and element constant expression types" {
  let type_payload = b"\x01\x60\x00\x00"
  let body = b"\x00\x0B"
  let table_mismatch = @gcprofile_legacy.gc_type_check_report(
    tcc_code_table_module(
      type_payload, b"\x01\x40\x00\x70\x00\x01\x41\x00\x0B", body,
    ),
  )
  assert_eq(table_mismatch.status, "invalid")
  assert_eq(table_mismatch.issues.length(), 1)
  assert_eq(table_mismatch.issues[0].code, "constant-expression-type-mismatch")
  let table_valid = @gcprofile_legacy.gc_type_check_report(
    tcc_code_table_module(
      type_payload, b"\x01\x40\x00\x70\x00\x01\xD0\x70\x0B", body,
    ),
  )
  assert_eq(table_valid.status, "valid")
  assert_eq(table_valid.issues.length(), 0)
  let data_mismatch = @gcprofile_legacy.gc_type_check_report(
    tcc_code_bulk_module(
      type_payload, body, b"\x01", b"\x01\x00\x42\x00\x0B\x01\x00",
    ),
  )
  assert_eq(data_mismatch.status, "invalid")
  assert_eq(data_mismatch.issues.length(), 1)
  assert_eq(data_mismatch.issues[0].code, "constant-expression-type-mismatch")
  let data_valid = @gcprofile_legacy.gc_type_check_report(
    tcc_code_bulk_module(
      type_payload, body, b"\x01", b"\x01\x00\x41\x00\x0B\x01\x00",
    ),
  )
  assert_eq(data_valid.status, "valid")
  assert_eq(data_valid.issues.length(), 0)
  let element_mismatch = @gcprofile_legacy.gc_type_check_report(
    tcc_code_segments_module(
      type_payload, body, Some(b"\x01\x05\x70\x01\x41\x00\x0B"), None, None,
    ),
  )
  assert_eq(element_mismatch.status, "invalid")
  assert_eq(element_mismatch.issues.length(), 1)
  assert_eq(element_mismatch.issues[0].code, "constant-expression-type-mismatch")
  let element_valid = @gcprofile_legacy.gc_type_check_report(
    tcc_code_segments_module(
      type_payload, body, Some(b"\x01\x05\x70\x01\xD0\x70\x0B"), None, None,
    ),
  )
  assert_eq(element_valid.status, "valid")
  assert_eq(element_valid.issues.length(), 0)
}

///|
test "gc type check: global.set mutability and memory presence" {
  let type_payload = b"\x01\x60\x00\x00"
  let set_body = b"\x00\x41\x00\x24\x00\x0B"
  let immutable = @gcprofile_legacy.gc_type_check_report(
    tcc_code_global_module(
      type_payload, b"\x01\x7F\x00\x41\x00\x0B", set_body,
    ),
  )
  assert_eq(immutable.status, "invalid")
  assert_eq(immutable.issues.length(), 1)
  assert_eq(immutable.issues[0].code, "immutable-global")
  let mutable = @gcprofile_legacy.gc_type_check_report(
    tcc_code_global_module(
      type_payload, b"\x01\x7F\x01\x41\x00\x0B", set_body,
    ),
  )
  assert_eq(mutable.status, "valid")
  assert_eq(mutable.issues.length(), 0)
  let imported_immutable = @gcprofile_legacy.gc_type_check_report(
    tcc_code_import_global_module(
      type_payload, b"\x01\x01\x6D\x01\x67\x03\x7F\x00", set_body,
    ),
  )
  assert_eq(imported_immutable.status, "invalid")
  assert_eq(imported_immutable.issues.length(), 1)
  assert_eq(imported_immutable.issues[0].code, "immutable-global")
  let imported_mutable = @gcprofile_legacy.gc_type_check_report(
    tcc_code_import_global_module(
      type_payload, b"\x01\x01\x6D\x01\x67\x03\x7F\x01", set_body,
    ),
  )
  assert_eq(imported_mutable.status, "valid")
  assert_eq(imported_mutable.issues.length(), 0)
  let no_memory_load = @gcprofile_legacy.gc_type_check_report(
    tcc_code_module(type_payload, b"\x00\x41\x00\x28\x02\x00\x1A\x0B"),
  )
  assert_eq(no_memory_load.status, "invalid")
  assert_eq(no_memory_load.issues.length(), 1)
  assert_eq(no_memory_load.issues[0].code, "memory-index-out-of-bounds")
  let no_memory_size = @gcprofile_legacy.gc_type_check_report(
    tcc_code_module(type_payload, b"\x00\x3F\x00\x1A\x0B"),
  )
  assert_eq(no_memory_size.status, "invalid")
  assert_eq(no_memory_size.issues.length(), 1)
  assert_eq(no_memory_size.issues[0].code, "memory-index-out-of-bounds")
  let no_memory_copy = @gcprofile_legacy.gc_type_check_report(
    tcc_code_module(
      type_payload, b"\x00\x41\x00\x41\x00\x41\x00\xFC\x0A\x00\x00\x0B",
    ),
  )
  assert_eq(no_memory_copy.status, "invalid")
  assert_eq(no_memory_copy.issues.length(), 1)
  assert_eq(no_memory_copy.issues[0].code, "memory-index-out-of-bounds")
  let data_drop_without_memory = @gcprofile_legacy.gc_type_check_report(
    tcc_code_segments_module(
      type_payload, b"\x00\xFC\x09\x00\x0B", None,
      Some(b"\x01"), Some(b"\x01\x01\x00"),
    ),
  )
  assert_eq(data_drop_without_memory.status, "valid")
  assert_eq(data_drop_without_memory.issues.length(), 0)
  let active_data_without_memory = @gcprofile_legacy.gc_type_check_report(
    tcc_code_segments_module(
      type_payload, b"\x00\x0B", None,
      Some(b"\x01"), Some(b"\x01\x00\x41\x00\x0B\x00"),
    ),
  )
  assert_eq(active_data_without_memory.status, "invalid")
  assert_eq(active_data_without_memory.issues.length(), 1)
  assert_eq(
    active_data_without_memory.issues[0].code, "memory-index-out-of-bounds",
  )
  let active_data_with_memory = @gcprofile_legacy.gc_type_check_report(
    tcc_code_bulk_module(
      type_payload, b"\x00\x0B", b"\x01", b"\x01\x00\x41\x00\x0B\x00",
    ),
  )
  assert_eq(active_data_with_memory.status, "valid")
  assert_eq(active_data_with_memory.issues.length(), 0)
  let copy_with_memory = @gcprofile_legacy.gc_type_check_report(
    tcc_code_bulk_module(
      type_payload, b"\x00\x41\x00\x41\x00\x41\x00\xFC\x0A\x00\x00\x0B",
      b"\x01", b"\x01\x00\x41\x00\x0B\x00",
    ),
  )
  assert_eq(copy_with_memory.status, "valid")
  assert_eq(copy_with_memory.issues.length(), 0)
}

///|
test "gc type check: local index bounds" {
  let type_payload = b"\x01\x60\x00\x00"
  let get_oob = @gcprofile_legacy.gc_type_check_report(
    tcc_code_module(type_payload, b"\x00\x20\x00\x1A\x0B"),
  )
  assert_eq(get_oob.status, "invalid")
  assert_eq(get_oob.issues.length(), 1)
  assert_eq(get_oob.issues[0].code, "local-index-out-of-bounds")
  assert_eq(get_oob.issues[0].type_index, 0)
  let get_valid = @gcprofile_legacy.gc_type_check_report(
    tcc_code_module(type_payload, b"\x01\x01\x7F\x20\x00\x1A\x0B"),
  )
  assert_eq(get_valid.status, "valid")
  assert_eq(get_valid.issues.length(), 0)
  let set_oob = @gcprofile_legacy.gc_type_check_report(
    tcc_code_module(type_payload, b"\x00\x41\x01\x21\x00\x0B"),
  )
  assert_eq(set_oob.status, "invalid")
  assert_eq(set_oob.issues.length(), 1)
  assert_eq(set_oob.issues[0].code, "local-index-out-of-bounds")
  let tee_oob = @gcprofile_legacy.gc_type_check_report(
    tcc_code_module(type_payload, b"\x00\x41\x01\x22\x00\x1A\x0B"),
  )
  assert_eq(tee_oob.status, "invalid")
  assert_eq(tee_oob.issues.length(), 1)
  assert_eq(tee_oob.issues[0].code, "local-index-out-of-bounds")
  let one_param = b"\x01\x60\x01\x7F\x00"
  let param_valid = @gcprofile_legacy.gc_type_check_report(
    tcc_code_module(one_param, b"\x00\x20\x00\x1A\x0B"),
  )
  assert_eq(param_valid.status, "valid")
  assert_eq(param_valid.issues.length(), 0)
  let param_oob = @gcprofile_legacy.gc_type_check_report(
    tcc_code_module(one_param, b"\x00\x20\x01\x1A\x0B"),
  )
  assert_eq(param_oob.status, "invalid")
  assert_eq(param_oob.issues.length(), 1)
  assert_eq(param_oob.issues[0].code, "local-index-out-of-bounds")
  assert_eq(param_oob.issues[0].type_index, 1)
  let groups_valid = @gcprofile_legacy.gc_type_check_report(
    tcc_code_module(type_payload, b"\x02\x02\x7F\x01\x7E\x20\x02\x1A\x0B"),
  )
  assert_eq(groups_valid.status, "valid")
  assert_eq(groups_valid.issues.length(), 0)
  let groups_oob = @gcprofile_legacy.gc_type_check_report(
    tcc_code_module(type_payload, b"\x02\x02\x7F\x01\x7E\x20\x03\x1A\x0B"),
  )
  assert_eq(groups_oob.status, "invalid")
  assert_eq(groups_oob.issues.length(), 1)
  assert_eq(groups_oob.issues[0].code, "local-index-out-of-bounds")
  assert_eq(groups_oob.issues[0].type_index, 3)
}

///|
test "gc type check: function and code sections agree in length" {
  let type_payload = b"\x01\x60\x00\x00"
  let bad : Array[(Int?, Int?)] = [
    (None, Some(1)),
    (Some(1), None),
    (Some(2), Some(1)),
    (Some(1), Some(2)),
  ]
  for entry in bad {
    let (func_count, code_bodies) = entry
    let rejected = try @gcprofile_legacy.gc_type_check_report(
      tcc_code_length_module(type_payload, func_count, code_bodies),
    ) catch {
      _ => true
    } noraise {
      _ => false
    }
    assert_true(rejected)
  }
  let empty = @gcprofile_legacy.gc_type_check_report(
    tcc_code_length_module(type_payload, Some(0), Some(0)),
  )
  assert_eq(empty.status, "valid")
  let one = @gcprofile_legacy.gc_type_check_report(
    tcc_code_length_module(type_payload, Some(1), Some(1)),
  )
  assert_eq(one.status, "valid")
}

///|
test "gc type check: exports stay inside their index spaces" {
  let type_payload = b"\x01\x60\x00\x00"
  let table_section = b"\x04\x04\x01\x70\x00\x01"
  let memory_section = b"\x05\x03\x01\x00\x01"
  let global_section = b"\x06\x06\x01\x7F\x00\x41\x00\x0B"
  let func_oob = @gcprofile_legacy.gc_type_check_report(
    tcc_code_export_sections_module(
      type_payload, b"", b"", b"\x01\x01f\x00\x01",
    ),
  )
  assert_eq(func_oob.status, "invalid")
  assert_eq(func_oob.issues.length(), 1)
  assert_eq(func_oob.issues[0].code, "function-index-out-of-bounds")
  assert_eq(func_oob.issues[0].type_index, 1)
  let func_valid = @gcprofile_legacy.gc_type_check_report(
    tcc_code_export_sections_module(
      type_payload, b"", b"", b"\x01\x01f\x00\x00",
    ),
  )
  assert_eq(func_valid.status, "valid")
  assert_eq(func_valid.issues.length(), 0)
  let table_oob = @gcprofile_legacy.gc_type_check_report(
    tcc_code_export_sections_module(
      type_payload, b"", table_section, b"\x01\x01t\x01\x01",
    ),
  )
  assert_eq(table_oob.status, "invalid")
  assert_eq(table_oob.issues.length(), 1)
  assert_eq(table_oob.issues[0].code, "table-index-out-of-bounds")
  assert_eq(table_oob.issues[0].type_index, 1)
  let table_valid = @gcprofile_legacy.gc_type_check_report(
    tcc_code_export_sections_module(
      type_payload, b"", table_section, b"\x01\x01t\x01\x00",
    ),
  )
  assert_eq(table_valid.status, "valid")
  assert_eq(table_valid.issues.length(), 0)
  let imported_table = b"\x02\x09\x01\x01m\x01t\x01\x70\x00\x01"
  let imported_table_valid = @gcprofile_legacy.gc_type_check_report(
    tcc_code_export_sections_module(
      type_payload, imported_table, b"", b"\x01\x01t\x01\x00",
    ),
  )
  assert_eq(imported_table_valid.status, "valid")
  assert_eq(imported_table_valid.issues.length(), 0)
  let imported_table_oob = @gcprofile_legacy.gc_type_check_report(
    tcc_code_export_sections_module(
      type_payload, imported_table, b"", b"\x01\x01t\x01\x01",
    ),
  )
  assert_eq(imported_table_oob.status, "invalid")
  assert_eq(imported_table_oob.issues.length(), 1)
  assert_eq(imported_table_oob.issues[0].code, "table-index-out-of-bounds")
  let memory_oob = @gcprofile_legacy.gc_type_check_report(
    tcc_code_export_sections_module(
      type_payload, b"", memory_section, b"\x01\x01m\x02\x01",
    ),
  )
  assert_eq(memory_oob.status, "invalid")
  assert_eq(memory_oob.issues.length(), 1)
  assert_eq(memory_oob.issues[0].code, "memory-index-out-of-bounds")
  assert_eq(memory_oob.issues[0].type_index, 1)
  let memory_valid = @gcprofile_legacy.gc_type_check_report(
    tcc_code_export_sections_module(
      type_payload, b"", memory_section, b"\x01\x01m\x02\x00",
    ),
  )
  assert_eq(memory_valid.status, "valid")
  assert_eq(memory_valid.issues.length(), 0)
  let global_oob = @gcprofile_legacy.gc_type_check_report(
    tcc_code_export_sections_module(
      type_payload, b"", global_section, b"\x01\x01g\x03\x01",
    ),
  )
  assert_eq(global_oob.status, "invalid")
  assert_eq(global_oob.issues.length(), 1)
  assert_eq(global_oob.issues[0].code, "global-index-out-of-bounds")
  assert_eq(global_oob.issues[0].type_index, 1)
  let global_valid = @gcprofile_legacy.gc_type_check_report(
    tcc_code_export_sections_module(
      type_payload, b"", global_section, b"\x01\x01g\x03\x00",
    ),
  )
  assert_eq(global_valid.status, "valid")
  assert_eq(global_valid.issues.length(), 0)
  let all_valid = @gcprofile_legacy.gc_type_check_report(
    tcc_code_export_sections_module(
      type_payload, b"",
      table_section + memory_section + global_section,
      b"\x04\x01f\x00\x00\x01t\x01\x00\x01m\x02\x00\x01g\x03\x00",
    ),
  )
  assert_eq(all_valid.status, "valid")
  assert_eq(all_valid.issues.length(), 0)
  let duplicate = @gcprofile_legacy.gc_type_check_report(
    tcc_code_export_sections_module(
      type_payload, b"", b"", b"\x02\x01f\x00\x00\x01f\x00\x00",
    ),
  )
  assert_eq(duplicate.status, "invalid")
  assert_eq(duplicate.issues.length(), 1)
  assert_eq(duplicate.issues[0].code, "duplicate-export-name")
  assert_eq(duplicate.issues[0].type_index, 1)
  assert_eq(duplicate.issues[0].offset, 25)
  let duplicate_across_kinds = @gcprofile_legacy.gc_type_check_report(
    tcc_code_export_sections_module(
      type_payload, b"", table_section,
      b"\x02\x01x\x00\x00\x01x\x01\x00",
    ),
  )
  assert_eq(duplicate_across_kinds.status, "invalid")
  assert_eq(duplicate_across_kinds.issues.length(), 1)
  assert_eq(duplicate_across_kinds.issues[0].code, "duplicate-export-name")
  assert_eq(duplicate_across_kinds.issues[0].offset, 31)
  let duplicate_utf8 = @gcprofile_legacy.gc_type_check_report(
    tcc_code_export_sections_module(
      type_payload, b"", b"",
      b"\x02\x06\xE4\xBD\xA0\xE5\xA5\xBD\x00\x00" +
      b"\x06\xE4\xBD\xA0\xE5\xA5\xBD\x00\x00",
    ),
  )
  assert_eq(duplicate_utf8.status, "invalid")
  assert_eq(duplicate_utf8.issues.length(), 1)
  assert_eq(duplicate_utf8.issues[0].code, "duplicate-export-name")
  let bad_utf8 = try @gcprofile_legacy.gc_type_check_report(
    tcc_code_export_sections_module(
      type_payload, b"", b"", b"\x01\x01\xFF\x00\x00",
    ),
  ) catch {
    _ => true
  } noraise {
    _ => false
  }
  assert_true(bad_utf8)
}

///|
test "gc type check: section order and duplicate sections are rejected" {
  let late_func = try @gcprofile_legacy.gc_type_check_report(
    b"\x00\x61\x73\x6d\x01\x00\x00\x00" +
    b"\x01\x04\x01\x60\x00\x00" +
    b"\x0A\x04\x01\x02\x00\x0B" +
    b"\x03\x02\x01\x00",
  ) catch {
    err => err
  } noraise {
    _ => abort("expected out-of-order function rejection")
  }
  assert_eq(late_func.code(), "LF-E001")
  assert_eq(late_func.reason(), "section out of order: function")
  let dup_type = try @gcprofile_legacy.gc_type_check_report(
    b"\x00\x61\x73\x6d\x01\x00\x00\x00" +
    b"\x01\x04\x01\x60\x00\x00" +
    b"\x01\x04\x01\x60\x00\x00" +
    b"\x03\x02\x01\x00" +
    b"\x0A\x04\x01\x02\x00\x0B",
  ) catch {
    err => err
  } noraise {
    _ => abort("expected duplicate type rejection")
  }
  assert_eq(dup_type.code(), "LF-E001")
  assert_eq(dup_type.reason(), "section out of order: type")
}

///|
test "gc type check: data count must match the data section" {
  let mismatch = try @gcprofile_legacy.gc_type_check_report(
    b"\x00\x61\x73\x6d\x01\x00\x00\x00" +
    b"\x01\x04\x01\x60\x00\x00" +
    b"\x03\x02\x01\x00" +
    b"\x0C\x01\x02" +
    b"\x0A\x04\x01\x02\x00\x0B" +
    b"\x0B\x03\x01\x01\x00",
  ) catch {
    err => err
  } noraise {
    _ => abort("expected data count mismatch rejection")
  }
  assert_eq(mismatch.code(), "LF-E001")
  assert_eq(mismatch.reason(), "data count and data section length mismatch")
}
