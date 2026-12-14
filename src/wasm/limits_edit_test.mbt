///|
/// LFS-2 limits 解码与收紧测试（Doc 03 §2.1）。
fn sample_module(memory_payload : Bytes?, table_payload : Bytes?) -> @wasm.Module {
  let imports : Array[@wasm.Import] = []
  let passthrough : Array[(Int, Bytes)] = []
  match memory_payload {
    Some(p) => passthrough.push((@wasm.SEC_MEMORY, p))
    None => ()
  }
  match table_payload {
    Some(p) => passthrough.push((@wasm.SEC_TABLE, p))
    None => ()
  }
  @wasm.Module::{
    types: [],
    imports,
    funcs: [],
    globals: [],
    exports: [],
    start: None,
    codes: [],
    passthrough,
    customs: [],
  }
}

///|
test "limits: decode defined and imported memory limits in index order" {
  let imp = @wasm.Import::{
    module_name: "env",
    field_name: "mem",
    kind: 0x02,
    desc: b"\x01\x02\x03",
  }
  let mem_payload = b"\x01\x00\x04"
  let mod = @wasm.Module::{
    types: [],
    imports: [imp],
    funcs: [],
    globals: [],
    exports: [],
    start: None,
    codes: [],
    passthrough: [(@wasm.SEC_MEMORY, mem_payload)],
    customs: [],
  }
  let ls = try @wasm.decode_memory_limits(mod) catch { _ => abort("decode failed") }
  assert_eq(ls.length(), 2)
  assert_eq(ls[0].min, 2)
  assert_eq(ls[0].max, Some(3))
  assert_false(ls[0].is_mem64)
  assert_eq(ls[1].min, 4)
  assert_true(ls[1].max is None)
}

///|
test "limits: decode defined table limits" {
  let table_payload = b"\x01\x70\x01\x02\x08"
  let mod = sample_module(None, Some(table_payload))
  let ls = try @wasm.decode_table_limits(mod) catch { _ => abort("decode failed") }
  assert_eq(ls.length(), 1)
  assert_eq(ls[0].min, 2)
  assert_eq(ls[0].max, Some(8))
  assert_false(ls[0].is_mem64)
}

///|
test "limits: tighten memory max preserves min and clamps max" {
  let input = b"\x01\x01\x02\x08"
  let out = try @wasm.tighten_memory_section_max(input, 4) catch {
    _ => abort("tighten failed")
  }
  assert_eq(out, b"\x01\x01\x02\x04")
}

///|
test "limits: tighten memory adds a max when absent" {
  let input = b"\x01\x00\x01"
  let out = try @wasm.tighten_memory_section_max(input, 6) catch {
    _ => abort("tighten failed")
  }
  assert_eq(out, b"\x01\x01\x01\x06")
}

///|
test "limits: tighten memory rejects initial min above quota" {
  let input = b"\x01\x00\x09"
  let err = try @wasm.tighten_memory_section_max(input, 4) catch {
    err => err
  } noraise {
    _ => abort("expected failure")
  }
  assert_eq(err.code(), "LF-E005")
}

///|
test "limits: tighten table max preserves reftype" {
  let input = b"\x01\x70\x01\x01\x08"
  let out = try @wasm.tighten_table_section_max(input, 3) catch {
    _ => abort("tighten failed")
  }
  assert_eq(out, b"\x01\x70\x01\x01\x03")
}

///|
test "func types: parse params and results; locals counted" {
  let ty = b"\x60\x01\x7f\x01\x7f"
  let funcs : Array[Int] = [0]
  let mod = @wasm.Module::{
    types: [ty],
    imports: [],
    funcs,
    globals: [],
    exports: [],
    start: None,
    codes: [],
    passthrough: [],
    customs: [],
  }
  let ts = try @wasm.module_all_func_types(mod) catch { _ => abort("decode failed") }
  assert_eq(ts.length(), 1)
  match ts[0] {
    Some(t) => {
      assert_eq(t.params.length(), 1)
      assert_eq(t.results.length(), 1)
    }
    None => abort("expected a function type")
  }
  let ft = try @wasm.func_type_of(mod, 0) catch { _ => abort("lookup failed") }
  assert_true(ft is Some(_))
  let body = @wasm.FuncBody::{
    locals: [@wasm.LocalDecl::{ count: 3, valtype: b"\x7f" }],
    instrs: [],
  }
  assert_eq(@wasm.func_local_count(body), 3)
}
