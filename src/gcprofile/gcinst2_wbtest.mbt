///|
/// `gc-metering-layout-v2` 插桩、擦除与复核的单元测试。

///|
fn gc5_test_size(n : Int32) -> Bytes {
  if n >= 128 {
    abort("gc5_test_size only supports small sections")
  }
  Bytes::from_array([n.to_byte()])
}

///|
fn gc5_test_module(body : Bytes) -> Bytes {
  let size = body.length()
  let payload = 2 + size
  b"\x00\x61\x73\x6d\x01\x00\x00\x00" +
  b"\x01\x04\x01\x60\x00\x00" +
  b"\x03\x02\x01\x00" +
  b"\x0a" +
  gc5_test_size(payload) +
  b"\x01" +
  gc5_test_size(size) +
  body
}

///|
fn gc5_test_one_cast() -> Bytes {
  gc5_test_module(b"\x00\xd0\x70\xfb\x14\x70\x1a\x0b")
}

///|
fn gc5_test_four_casts() -> Bytes {
  gc5_test_module(
    b"\x00\xd0\x70\xfb\x14\x70\x1a\xd0\x6f\xfb\x16\x6f\x1a" +
    b"\xd0\x70\xfb\x15\x70\x1a\xd0\x6f\xfb\x17\x6f\x1a\x0b",
  )
}

///|
fn gc5_test_find_pair(bytes : Bytes, first : Byte, second : Byte) -> Int32 {
  let mut i = 0
  while i + 1 < bytes.length() {
    if bytes[i] == first && bytes[i + 1] == second {
      return i
    }
    i = i + 1
  }
  -1
}

///|
test "gc c7: one cast instruments at v2 and erases" {
  let original = gc5_test_one_cast()
  let (metered, report) = gc_instrument_v2(original)
  assert_eq(report.schema_version, "gc-instrument-v2")
  assert_eq(report.profile_version, "gc-restricted-2")
  assert_eq(report.cost_model, "gc-cost-v2")
  assert_eq(report.layout_id, "gc-metering-layout-v2")
  assert_eq(report.status, "instrumented-static")
  assert_eq(report.site_count, 1)
  assert_eq(report.precharge_sites, 3)
  assert_eq(report.runtime_sites, 0)
  assert_eq(report.static_cost_total, Some(2L))
  assert_eq(report.core_charge_sites, 2)
  assert_eq(report.core_static_cost_total, 2L)
  assert_eq(report.sites[0].checkpoint, "precharge")
  assert_eq(report.sites[0].cost, Some(2L))
  assert_eq(report.sites[0].runtime_operand, None)
  assert_true(!report.receipt_ready)
  let erased = gc_erase_v2(metered)
  assert_eq(erased, original)
  let check = gc_instrument_check_v2(original, metered)
  assert_eq(check.status, "verified")
  assert_true(check.erased_bytes_equal)
  assert_eq(check.expected_sites, 1)
  assert_eq(check.checked_sites, 1)
  assert_eq(check.expected_core_sites, 2)
  assert_eq(check.checked_core_sites, 2)
  assert_eq(check.mismatches.length(), 0)
}

///|
test "gc c7: four casts bind at v2" {
  let original = gc5_test_four_casts()
  let (metered, report) = gc_instrument_v2(original)
  assert_eq(report.site_count, 4)
  assert_eq(report.static_cost_total, Some(8L))
  assert_eq(report.core_charge_sites, 5)
  assert_eq(report.core_static_cost_total, 8L)
  let erased = gc_erase_v2(metered)
  assert_eq(erased, original)
  let check = gc_instrument_check_v2(original, metered)
  assert_eq(check.status, "verified")
  assert_eq(check.expected_sites, 4)
  assert_eq(check.expected_core_sites, 5)
  assert_eq(check.checked_core_sites, 5)
}

///|
test "gc c7: a tampered metered module fails the check" {
  let original = gc5_test_one_cast()
  let (metered, _report) = gc_instrument_v2(original)
  let at = gc5_test_find_pair(metered, b'\x42', b'\x02')
  assert_true(at >= 0)
  let patched : Array[Byte] = []
  let mut i = 0
  while i < metered.length() {
    if i == at + 1 {
      patched.push(b'\x03')
    } else {
      patched.push(metered[i])
    }
    i = i + 1
  }
  let tampered = Bytes::from_array(patched)
  let check = try gc_instrument_check_v2(original, tampered) catch {
    _ => None
  } noraise {
    value => Some(value)
  }
  match check {
    Some(value) => {
      assert_eq(value.status, "mismatch")
      assert_true(!value.erased_bytes_equal)
      assert_true(value.mismatches.length() > 0)
    }
    None => fail("tampered metered module should produce a mismatch report")
  }
}

///|
/// 构造一个含循环与正成本 Core 指令的函数体，供 v2 擦除状态机回归。
fn gc5_test_loop_module() -> Bytes {
  // locals=0; ref.null any; ref.test any; drop; loop; i32.const 42;
  // drop; br 0; end; end
  gc5_test_module(
    b"\x00\xd0\x6e\xfb\x14\x6e\x1a\x03\x40\x41\x2a\x1a\x0c\x00\x0b\x0b",
  )
}

///|
fn gc5_test_metered_indices(
  metered : Bytes,
) -> (Array[@wasm.FuncBody], Gc5Indices) raise {
  let m = @wasm.decode_module_gc_v2(metered)
  let idx = gc5_indices(
    m.imported_func_count(),
    m.funcs.length() - 5,
    m.imported_global_count(),
    m.globals.length() - 3,
  )
  (m.codes, idx)
}

///|
fn gc5_test_first_fragment(
  instrs : Array[@wasm.Instr],
  idx : Gc5Indices,
) -> Int32 {
  let mut i = 0
  while i < instrs.length() {
    if gc3_match_fragment(instrs, i, idx.fuel_global, idx.exhaust_func) != None {
      return i
    }
    i = i + 1
  }
  -1
}

///|
/// 变异体：0 = 堆叠片段；1 = 删除片段；2 = 篡改片段金额；3 = 零成本指令
/// 前插入游离片段。
fn gc5_test_mutate(metered : Bytes, kind : Int32) -> Bytes raise {
  let (codes, idx) = gc5_test_metered_indices(metered)
  let body = codes[0]
  let instrs = body.instrs
  let at = gc5_test_first_fragment(instrs, idx)
  assert_true(at >= 0)
  let out : Array[@wasm.Instr] = []
  match kind {
    0 => {
      // 在第一个片段前再复制一个相同片段：擦除后字节不变但片段被堆叠。
      let mut i = 0
      while i < at {
        out.push(instrs[i])
        i = i + 1
      }
      let mut j = 0
      while j < 10 {
        out.push(instrs[at + j])
        j = j + 1
      }
      while i < instrs.length() {
        out.push(instrs[i])
        i = i + 1
      }
    }
    1 => {
      // 删除片段本身，其后的正成本指令失去预扣。
      let mut i = 0
      while i < instrs.length() {
        if i < at || i >= at + 10 {
          out.push(instrs[i])
        }
        i = i + 1
      }
    }
    2 => {
      // 金额 +1，不再等于 cost-v1 静态成本。
      let mut i = 0
      while i < instrs.length() {
        if i == at + 1 {
          match instrs[i].imm {
            @wasm.Imm::I64(value) =>
              out.push({ ..instrs[i], imm: @wasm.Imm::I64(value + 1L), })
            _ => abort("expected an i64 fragment amount")
          }
        } else {
          out.push(instrs[i])
        }
        i = i + 1
      }
    }
    _ => {
      // 在函数末尾的零成本 `end` 前插入片段。
      let last = instrs.length() - 1
      let mut i = 0
      while i < last {
        out.push(instrs[i])
        i = i + 1
      }
      let mut j = 0
      while j < 10 {
        out.push(instrs[at + j])
        j = j + 1
      }
      out.push(instrs[last])
    }
  }
  let new_codes : Array[@wasm.FuncBody] = [
    { locals: body.locals, instrs: out, },
  ]
  let mut k = 1
  while k < codes.length() {
    new_codes.push(codes[k])
    k = k + 1
  }
  @wasm.encode_module({
    ..@wasm.decode_module_gc_v2(metered),
    codes: new_codes,
  })
}

///|
test "gc c7: stacked, deleted, retuned and stray fragments all fail the check" {
  let original = gc5_test_loop_module()
  let (metered, report) = gc_instrument_v2(original)
  assert_true(report.core_charge_sites > 0)
  let clean = gc_instrument_check_v2(original, metered)
  assert_eq(clean.status, "verified")
  let kinds = [0, 1, 2, 3]
  for kind in kinds {
    let tampered = gc5_test_mutate(metered, kind)
    let check = try gc_instrument_check_v2(original, tampered) catch {
      _ => abort("tampered module should decode")
    } noraise {
      value => value
    }
    assert_eq(check.status, "mismatch")
    assert_true(check.mismatches.length() > 0)
  }
}

///|
test "gc c7: abstract anyref blocktype instruments, erases and verifies" {
  let original = gc5_test_module(
    b"\x00\x02\x6e\xd0\x6e\x0b\x1a\xd0\x6e\xfb\x14\x6e\x1a\x0b",
  )
  let (metered, _report) = gc_instrument_v2(original)
  assert_eq(gc_erase_v2(metered), original)
  let check = gc_instrument_check_v2(original, metered)
  assert_eq(check.status, "verified")
}

///|
test "gc c7: select with anyref survives instrument, erase and check" {
  let original = gc5_test_module(
    b"\x00\xd0\x6e\xd0\x6e\x41\x01\x1c\x01\x6e\x1a" +
    b"\xd0\x6e\xfb\x14\x6e\x1a\x0b",
  )
  let (metered, _report) = gc_instrument_v2(original)
  assert_eq(gc_erase_v2(metered), original)
  let check = gc_instrument_check_v2(original, metered)
  assert_eq(check.status, "verified")
}

///|
/// N-01 回归：位于零成本分段（block 内仅含 memory.grow）中的动态 Core 指令
/// 不得绕过 gc-restricted-2 准入，插桩与独立复核均须 fail-closed。
test "gc c7: dynamic Core opcode in zero-cost segment fails closed" {
  // type 0: (i32)->(i32), type 1: ()->(i32); memory 0 (min=1)
  // body: i32.const 10; block (type 0) memory.grow 0 end; drop; ref.null any; ref.test any; end
  let mod_bytes = b"\x00\x61\x73\x6d\x01\x00\x00\x00" +
    b"\x01\x0a\x02\x60\x01\x7f\x01\x7f\x60\x00\x01\x7f" +
    b"\x03\x02\x01\x01" +
    b"\x05\x03\x01\x00\x01" +
    b"\x0a\x11\x01\x0f\x00\x41\x0a\x02\x00\x40\x00\x0b\x1a\xd0\x6e\xfb\x14\x6e\x0b"
  let inst_res = try gc_instrument_v2(mod_bytes) catch {
    error => Err(error.describe())
  } noraise {
    _ => Ok(())
  }
  match inst_res {
    Err(msg) => assert_true(msg.contains("memory.grow"))
    Ok(_) =>
      fail(
        "expected gc_instrument_v2 to reject memory.grow in zero-cost segment",
      )
  }
  let check_res = try gc_instrument_check_v2(mod_bytes, mod_bytes) catch {
    error => Err(error.describe())
  } noraise {
    _ => Ok(())
  }
  match check_res {
    Err(msg) => assert_true(msg.contains("memory.grow"))
    Ok(_) =>
      fail(
        "expected gc_instrument_check_v2 to reject memory.grow in zero-cost segment",
      )
  }
}

///|
/// N-01 / B-02 回归：嵌套死区与独立平铺线扫在 gc-restricted-2 上与树规划一致。
test "gc c7: nested dead zone instruments and verifies cleanly" {
  let original = gc5_test_module(
    b"\x00\x02\x40\x00\x02\x40\x01\x0b\x41\x01\x1a\x0b\xd0\x6e\xfb\x14\x6e\x1a\x0b",
  )
  let (metered, _report) = gc_instrument_v2(original)
  assert_eq(gc_erase_v2(metered), original)
  let check = gc_instrument_check_v2(original, metered)
  assert_eq(check.status, "verified")
  assert_eq(check.checked_core_sites, check.expected_core_sites)
}

///|
/// CV-01 回归：运行期 GC 预扣片段 base 减去 2^32 后，gc_instrument_check_v2 与 V5 必须均拒绝。
test "cv01: runtime fragment base minus 2^32 is rejected by checker and V5" {
  // type 0: (array (mut i32)); type 1: (i32) -> ()
  let original = b"\x00\x61\x73\x6d\x01\x00\x00\x00" +
    b"\x01\x08\x02\x5e\x7f\x01\x60\x01\x7f\x00" +
    b"\x03\x02\x01\x01" +
    b"\x0a\x0c\x01\x0a\x00\x41\x00\x20\x00\xfb\x06\x00\x1a\x0b"
  let (metered, report) = gc_instrument_v2(original)
  assert_eq(report.runtime_sites, 1)
  assert_eq(gc_instrument_check_v2(original, metered).status, "verified")
  let m = @wasm.decode_module_gc_v2(metered)
  let body = m.codes[0]
  let idx = gc5_indices(
    m.imported_func_count(),
    m.func_count() - 5,
    m.imported_global_count(),
    m.global_count() - 3,
  )
  let instrs : Array[@wasm.Instr] = []
  let mut patched = false
  let mut i = 0
  while i < body.instrs.length() {
    match gc5_match_runtime(body.instrs, i, idx) {
      Some((base, _per_unit, _threshold)) => {
        let mut j = 0
        while j < 24 {
          if j == 13 {
            instrs.push({
              ..body.instrs[i + j],
              imm: @wasm.Imm::I64(base - 4294967296L),
            })
            patched = true
          } else {
            instrs.push(body.instrs[i + j])
          }
          j = j + 1
        }
        i = i + 24
      }
      None => {
        instrs.push(body.instrs[i])
        i = i + 1
      }
    }
  }
  assert_true(patched)
  let new_codes = m.codes.copy()
  new_codes[0] = { locals: body.locals, instrs, }
  let tampered = @wasm.encode_module({ ..m, codes: new_codes, })
  let check = gc_instrument_check_v2(original, tampered)
  assert_eq(check.status, "mismatch")
  let v5 = check_gc_instrument_v2_independent(original, tampered)
  assert_false(v5.ok)
}
