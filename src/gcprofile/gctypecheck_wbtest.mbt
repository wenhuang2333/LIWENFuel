///|
/// GC 类型完整性检查内部等价关系的单元测试（远期规划 §3.2）。

///|
fn tcc_equiv_field(storage : String) -> @wasm.GcFieldDef {
  @wasm.GcFieldDef::{ storage: storage, mutable: false, offset: 0 }
}

///|
fn tcc_equiv_type(
  index : Int,
  kind : String,
  params : Array[String],
  results : Array[String],
  fields : Array[@wasm.GcFieldDef],
) -> @wasm.GcTypeDef {
  @wasm.GcTypeDef::{
    index: index,
    rec_group: None,
    kind: kind,
    is_final: true,
    supertypes: [],
    params: params,
    results: results,
    fields: fields,
    offset: 0,
  }
}

///|
test "gc type check: structural equivalence has no key collision at large indices" {
  let types : Array[@wasm.GcTypeDef] = []
  let mut i = 0
  while i < 4097 {
    types.push(tcc_equiv_type(i, "func", [], [], []))
    i = i + 1
  }
  let fields_a = [
    tcc_equiv_field("(ref null type#0)"),
    tcc_equiv_field("(ref null type#4096)"),
  ]
  let fields_b = [
    tcc_equiv_field("(ref null type#5)"),
    tcc_equiv_field("(ref null type#5)"),
  ]
  types[0] = tcc_equiv_type(0, "struct", [], [], fields_a)
  types[5] = tcc_equiv_type(5, "struct", [], [], fields_a)
  types[6] = tcc_equiv_type(6, "struct", [], [], fields_b)
  assert_false(gct_concrete_equiv(types, 0, 6, []))
}

///|
fn tcc_equiv_grouped_type(
  index : Int,
  group : Int?,
  kind : String,
  fields : Array[@wasm.GcFieldDef],
) -> @wasm.GcTypeDef {
  @wasm.GcTypeDef::{
    index: index,
    rec_group: group,
    kind: kind,
    is_final: true,
    supertypes: [],
    params: [],
    results: [],
    fields: fields,
    offset: 0,
  }
}

///|
test "gc type check: rec-group bounds cover explicit and implicit groups" {
  let types : Array[@wasm.GcTypeDef] = [
    tcc_equiv_grouped_type(0, None, "func", []),
    tcc_equiv_grouped_type(1, Some(0), "struct", []),
    tcc_equiv_grouped_type(2, Some(0), "struct", []),
    tcc_equiv_grouped_type(3, Some(0), "struct", []),
    tcc_equiv_grouped_type(4, None, "struct", []),
  ]
  let (group_start, group_length) = gct_group_bounds(types, 2)
  assert_eq(group_start, 1)
  assert_eq(group_length, 3)
  let (plain_start, plain_length) = gct_group_bounds(types, 4)
  assert_eq(plain_start, 4)
  assert_eq(plain_length, 1)
  let (func_start, func_length) = gct_group_bounds(types, 0)
  assert_eq(func_start, 0)
  assert_eq(func_length, 1)
}

///|
test "gc type check: rec-group equivalence compares aligned siblings" {
  let fields = [tcc_equiv_field("i32")]
  let first : Array[@wasm.GcTypeDef] = [
    tcc_equiv_grouped_type(0, Some(0), "struct", fields),
    tcc_equiv_grouped_type(1, Some(0), "struct", []),
    tcc_equiv_grouped_type(2, Some(1), "struct", fields),
    tcc_equiv_grouped_type(3, Some(1), "struct", []),
  ]
  assert_true(gct_concrete_equiv(first, 0, 2, []))
  assert_false(gct_concrete_equiv(first, 0, 3, []))
  let differing : Array[@wasm.GcTypeDef] = [
    tcc_equiv_grouped_type(0, Some(0), "struct", fields),
    tcc_equiv_grouped_type(1, Some(0), "struct", []),
    tcc_equiv_grouped_type(2, Some(1), "struct", fields),
    tcc_equiv_grouped_type(3, Some(1), "array", []),
  ]
  assert_false(gct_concrete_equiv(differing, 0, 2, []))
  let plain : Array[@wasm.GcTypeDef] = [
    tcc_equiv_grouped_type(0, None, "struct", fields),
    tcc_equiv_grouped_type(1, Some(0), "struct", fields),
    tcc_equiv_grouped_type(2, Some(0), "struct", []),
  ]
  assert_false(gct_concrete_equiv(plain, 0, 1, []))
}

///|
test "gc type check: rec-group equivalence unfolds singleton cycles" {
  let types : Array[@wasm.GcTypeDef] = [
    tcc_equiv_grouped_type(
      0, Some(0), "struct", [tcc_equiv_field("(ref null type#0)")],
    ),
    tcc_equiv_grouped_type(
      1, Some(1), "struct", [tcc_equiv_field("(ref null type#1)")],
    ),
  ]
  assert_true(gct_concrete_equiv(types, 0, 1, []))
  let broken : Array[@wasm.GcTypeDef] = [
    tcc_equiv_grouped_type(
      0, Some(0), "struct", [tcc_equiv_field("(ref null type#0)")],
    ),
    tcc_equiv_grouped_type(
      1, Some(1), "struct", [tcc_equiv_field("(ref null type#1)"), tcc_equiv_field("i32")],
    ),
  ]
  assert_false(gct_concrete_equiv(broken, 0, 1, []))
}
