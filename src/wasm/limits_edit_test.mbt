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
/// CM-04 回归：min >= 0x80000000 不得因有符号 Int 重解释绕过配额；orig_max >= 0x80000000 须收紧到配额。
test "limits: unsigned u32 quota checks prevent signed wraparound bypass" {
  // min = 0x80000000 (u32: 80 80 80 80 08)
  let huge_min = b"\x01\x00\x80\x80\x80\x80\x08"
  let e1 = try @wasm.tighten_memory_section_max(huge_min, 4) catch {
    err => err
  } noraise {
    _ => abort("expected LF-E005 for huge u32 min")
  }
  assert_eq(e1.code(), "LF-E005")
  // min = 1, max = 0x80000000 -> tightened max must be 4
  let huge_max = b"\x01\x01\x01\x80\x80\x80\x80\x08"
  let out = try @wasm.tighten_memory_section_max(huge_max, 4) catch {
    _ => abort("tighten failed")
  }
  assert_eq(out, b"\x01\x01\x01\x04")
}

///|
/// CM-02 回归：read_bytes / skip 不得在 pos + n 处发生 Int32 溢出。
test "reader: huge length with nonzero pos fails cleanly without overflow" {
  let r = @wasm.Reader::new(b"\x00\x01\x02")
  let _ = r.read_byte()
  let e1 = try r.read_bytes(2147483647) catch {
    err => err
  } noraise {
    _ => abort("expected LF-E001")
  }
  assert_eq(e1.code(), "LF-E001")
  let e2 = try r.skip(2147483647) catch {
    err => err
  } noraise {
    _ => abort("expected LF-E001")
  }
  assert_eq(e2.code(), "LF-E001")
}

///|
/// CM-13 回归：sleb64 拒绝第 10 字节 0x01；uleb64 接受合法填充 0x80 0x00。
test "leb128: sleb64 rejects 0x01 10th byte and uleb64 accepts padding" {
  let bad_s64 = @wasm.Reader::new(b"\x80\x80\x80\x80\x80\x80\x80\x80\x80\x01")
  let err = try @wasm.read_sleb64(bad_s64) catch {
    e => e
  } noraise {
    _ => abort("expected LF-E001 for sleb64 0x01 10th byte")
  }
  assert_eq(err.code(), "LF-E001")
  let padded_u64 = @wasm.Reader::new(b"\x80\x00")
  assert_eq(@wasm.read_uleb64(padded_u64), 0UL)
}

///|
/// CM-09 / CM-24 回归：常量表达式拒绝 0xCC；内存 limits 校验 shared-no-max 与 min > max，并允许 shared-with-max 供 GC 检查器解析（插桩入口单独 fail-closed）。
test "decode: rejects bogus 0xCC const expr and invalid memory limits" {
  let r = @wasm.Reader::new(b"\xcc\x00\x0b")
  let e1 = try @wasm.skip_const_expr(r) catch {
    e => e
  } noraise {
    _ => abort("expected LF-E002 for 0xCC in const expr")
  }
  assert_eq(e1.code(), "LF-E002")
  let rm_no_max = @wasm.Reader::new(b"\x02\x01")
  let e2 = try @wasm.read_limits(rm_no_max) catch {
    e => e
  } noraise {
    _ => abort("expected LF-E001 for shared memory without max")
  }
  assert_eq(e2.code(), "LF-E001")
  let rm_order = @wasm.Reader::new(b"\x01\x02\x01")
  let e3 = try @wasm.read_limits(rm_order) catch {
    e => e
  } noraise {
    _ => abort("expected LF-E001 for min > max")
  }
  assert_eq(e3.code(), "LF-E001")
  let rm_shared_ok = @wasm.Reader::new(b"\x03\x01\x02")
  @wasm.read_limits(rm_shared_ok)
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
