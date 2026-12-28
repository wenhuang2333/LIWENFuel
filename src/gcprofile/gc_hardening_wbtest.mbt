///|
/// Whitebox hardening tests for `src/gcprofile`:
/// - `gccostssecond` 31-rule coverage (`0x00..=0x1E`) and fallback rule
/// - `gcinst2` fail-closed core cost helpers (`gc5_require_core_cost`, coalesced/rescan)
/// - `gc_run_v1_shape_*` split module helpers (common, env, eval, calls, entry)
/// - `gctypecheck` / `gctypescheck` positive and negative checks

///|
fn gch_section(id : Byte, payload : Bytes) -> Bytes {
  let out : Array[Byte] = [id, payload.length().to_byte()]
  for b in payload {
    out.push(b)
  }
  Bytes::from_array(out)
}

///|
fn gch_export_module(
  param_types : Bytes,
  locals : Bytes,
  body : Bytes,
) -> Bytes {
  let type_payload : Array[Byte] = [
    b'\x01',
    b'\x60',
    param_types.length().to_byte(),
  ]
  for b in param_types {
    type_payload.push(b)
  }
  type_payload.push(b'\x00')
  let func_payload = b"\x01\x00"
  let export_payload = b"\x01\x03\x72\x75\x6e\x00\x00"
  let full_body = locals + body
  let code_payload : Array[Byte] = [b'\x01', full_body.length().to_byte()]
  for b in full_body {
    code_payload.push(b)
  }
  b"\x00\x61\x73\x6d\x01\x00\x00\x00" +
  gch_section(b'\x01', Bytes::from_array(type_payload)) +
  gch_section(b'\x03', func_payload) +
  gch_section(b'\x07', export_payload) +
  gch_section(b'\x0a', Bytes::from_array(code_payload))
}

///|
fn gch_global_export_module() -> Bytes {
  b"\x00\x61\x73\x6d\x01\x00\x00\x00" +
  gch_section(b'\x01', b"\x01\x60\x00\x00") +
  gch_section(b'\x03', b"\x01\x00") +
  gch_section(b'\x06', b"\x01\x7f\x00\x41\x00\x0b") +
  gch_section(b'\x07', b"\x01\x03\x72\x75\x6e\x03\x00") +
  gch_section(b'\x0a', b"\x01\x02\x00\x0b")
}

///|
fn gch_mem_min_gt_max_module() -> Bytes {
  b"\x00\x61\x73\x6d\x01\x00\x00\x00" +
  gch_section(b'\x01', b"\x01\x60\x00\x00") +
  gch_section(b'\x03', b"\x01\x00") +
  gch_section(b'\x05', b"\x01\x01\x0a\x05") +
  gch_section(b'\x0a', b"\x01\x02\x00\x0b")
}

///|
fn gch_mem_over_limit_module() -> Bytes {
  b"\x00\x61\x73\x6d\x01\x00\x00\x00" +
  gch_section(b'\x01', b"\x01\x60\x00\x00") +
  gch_section(b'\x03', b"\x01\x00") +
  gch_section(b'\x05', b"\x01\x00\x81\x80\x04") +
  gch_section(b'\x0a', b"\x01\x02\x00\x0b")
}

///|
test "gccostssecond: covers all 31 gc-cost-v2 rules and fails closed outside 0x00..0x1E" {
  let rules = gc_cost_rules_v2()
  assert_eq(rules.length(), 31)
  let mut sub = 0
  while sub <= 0x1E {
    let found = second_rule(sub)
    assert_eq(found.subopcode, sub)
    assert_true(found.name != "unknown")
    assert_false(found.receipt_ready)
    sub = sub + 1
  }
  let missing = second_rule(0x1F)
  assert_eq(missing.name, "unknown")
  assert_eq(missing.base, 0)
  assert_eq(missing.per_unit, 0)
  assert_false(missing.receipt_ready)
  let orig = gc5_test_four_casts()
  let first = gc_cost_sites_v2(orig)
  let second = gc_cost_sites_second_v2(orig)
  let check = gc_cost_sites_compare(first, second)
  assert_eq(check.status, "verified")
  assert_eq(check.mismatches.length(), 0)
}

///|
test "gcinst2: fail-closed core cost helpers reject dynamic and unknown opcodes" {
  let cm = @cost.default_cost_model()
  let add_cost = gc5_require_core_cost(cm, gc3_op(0x6A), 0)
  assert_true(add_cost > 0)
  let dyn_failed = try {
    let _ = gc5_require_core_cost(cm, gc3_op(0x40), 0)
    false
  } catch {
    @wasm.LfError::Unsupported(_, _) => true
    _ => false
  }
  assert_true(dyn_failed)
  let unk_failed = try {
    let _ = gc5_require_core_cost(cm, gc3_op(0xFFFF), 0)
    false
  } catch {
    @wasm.LfError::Unsupported(_, _) => true
    _ => false
  }
  assert_true(unk_failed)
  let bad_body : Array[@wasm.Instr] = [gc3_op(0x40), gc3_op(0x0B)]
  let coal_failed = try {
    let _ = gc5_core_runs_coalesced(bad_body, cm, 0, Map([]))
    false
  } catch {
    @wasm.LfError::Unsupported(_, _) => true
    _ => false
  }
  assert_true(coal_failed)
  let rescan_failed = try {
    let _ = gc5_rescan_core_runs(bad_body, cm, 0)
    false
  } catch {
    @wasm.LfError::Unsupported(_, _) => true
    _ => false
  }
  assert_true(rescan_failed)
}

///|
test "gcinst2: coalesced and rescan agree on straight-line, if/else, and dead code" {
  let cm = @cost.default_cost_model()
  let instrs : Array[@wasm.Instr] = [
    gc3_mk(0x41, @wasm.Imm::I32(1), 1),
    gc3_mk(0x04, @wasm.Imm::BlockType(b'\x40'), 2),
    gc3_mk(0x41, @wasm.Imm::I32(2), 3),
    gc3_op(0x1A),
    gc3_op(0x00), // unreachable
    gc3_mk(0x41, @wasm.Imm::I32(99), 5), // dead
    gc3_op(0x05), // else resumes live
    gc3_mk(0x41, @wasm.Imm::I32(3), 7),
    gc3_op(0x1A),
    gc3_op(0x0B),
    gc3_op(0x0B),
  ]
  let coalesced = gc5_core_runs_coalesced(instrs, cm, 0, Map([]))
  let v5_coal = @verify_v2.gc_core_runs_v2_mode(instrs, cm, 0, true)
  assert_eq(coalesced.length(), 2)
  assert_eq(coalesced.length(), v5_coal.length())
  let mut i = 0
  while i < coalesced.length() {
    assert_eq(coalesced[i].start, v5_coal[i].start)
    assert_eq(coalesced[i].amount, v5_coal[i].amount)
    i = i + 1
  }
  let rescanned = gc5_rescan_core_runs(instrs, cm, 0)
  let v5_base = @verify_v2.gc_core_runs_v2_mode(instrs, cm, 0, false)
  assert_eq(rescanned.length(), 3)
  assert_eq(rescanned.length(), v5_base.length())
  let mut j = 0
  while j < rescanned.length() {
    assert_eq(rescanned[j].start, v5_base[j].start)
    assert_eq(rescanned[j].amount, v5_base[j].amount)
    j = j + 1
  }
}

///|
test "gc_run_v1_shape common: predicates, dedup sort, checked i64 math, and dfs" {
  assert_true(gc_run_control_flow_opcode(0x03))
  assert_true(gc_run_control_flow_opcode(0x10))
  assert_true(gc_run_control_flow_opcode(0xD5))
  assert_false(gc_run_control_flow_opcode(0x41))
  assert_false(gc_run_local_state_barrier(0x10))
  assert_true(gc_run_local_state_barrier(0x11))
  assert_true(gc_run_branch_opcode(0x04))
  assert_false(gc_run_branch_opcode(0x0B))
  assert_true(gc_run_indirect_opcode(0x14))
  assert_false(gc_run_indirect_opcode(0x10))
  assert_true(gc_run_unsupported_control_opcode(0xD6))
  assert_false(gc_run_unsupported_control_opcode(0x0C))

  let ops : Array[Int32] = []
  gc_run_add_opcode(ops, 0x10)
  gc_run_add_opcode(ops, 0x04)
  gc_run_add_opcode(ops, 0x10)
  gc_run_add_opcode(ops, 0x02)
  assert_eq(ops, [0x02, 0x04, 0x10])

  assert_eq(gc_run_i64_add(10L, 32L), 42L)
  assert_eq(gc_run_i64_mul(6L, 7L), 42L)
  assert_eq(gc_run_i64_mul(0L, 9223372036854775807L), 0L)
  let add_ovf = try {
    let _ = gc_run_i64_add(9223372036854775807L, 1L)
    false
  } catch {
    @wasm.LfError::Unsupported(_, _) => true
    _ => false
  }
  assert_true(add_ovf)
  let add_neg = try {
    let _ = gc_run_i64_add(-1L, 1L)
    false
  } catch {
    @wasm.LfError::Unsupported(_, _) => true
    _ => false
  }
  assert_true(add_neg)
  let mul_ovf = try {
    let _ = gc_run_i64_mul(9223372036854775807L, 2L)
    false
  } catch {
    @wasm.LfError::Unsupported(_, _) => true
    _ => false
  }
  assert_true(mul_ovf)

  assert_eq(
    gc_run_call_failure_reason("loop back edge"),
    GC_RUN_REASON_LOOP_CYCLE,
  )
  assert_eq(
    gc_run_call_failure_reason("indirect call"),
    GC_RUN_REASON_INDIRECT_CALL,
  )
  assert_eq(gc_run_call_failure_reason("has a cycle"), GC_RUN_REASON_CALL_CYCLE)
  assert_eq(
    gc_run_call_failure_reason("calls an imported"),
    GC_RUN_REASON_IMPORT_CALL,
  )
  assert_eq(gc_run_call_failure_reason("other"), GC_RUN_REASON_CONTROL_OPCODE)

  let edges : Array[Array[Int32]] = [[1], []]
  let weights : Array[Array[Int64]] = [[3L], []]
  let colors : Array[Int32] = [0, 0]
  let order : Array[Int32] = []
  gc_run_reach_dfs(
    0,
    edges,
    [false, false],
    [false, false],
    [false, false],
    colors,
    order,
  )
  assert_eq(order, [1, 0])
  assert_eq(gc_run_call_counts(2, edges, weights, order, 0), [1L, 3L])

  let cyc_edges : Array[Array[Int32]] = [[1], [0]]
  let cyc_failed = try {
    gc_run_reach_dfs(
      0,
      cyc_edges,
      [false, false],
      [false, false],
      [false, false],
      [0, 0],
      [],
    )
    false
  } catch {
    @wasm.LfError::Unsupported(_, _) => true
    _ => false
  }
  assert_true(cyc_failed)
}

///|
test "gc_run_v1_shape env/eval/calls: open ends, integer ops, and slot helpers" {
  let nested : Array[@wasm.Instr] = [
    gc3_mk(0x02, @wasm.Imm::BlockType(b'\x40'), 0),
    gc3_mk(0x04, @wasm.Imm::BlockType(b'\x40'), 1),
    gc3_op(0x0B),
    gc3_op(0x0B),
    gc3_op(0x0B),
  ]
  let ends = gc_run_open_ends(nested)
  assert_eq(ends[0], 3)
  assert_eq(ends[1], 2)

  assert_eq(gc_run_i32_binop(0x6A, 10L, 5L), 15L)
  assert_eq(gc_run_i32_binop(0x6D, 10L, 0L), -1L)
  assert_eq(gc_run_i32_binop(0x6A, -1L, 5L), -1L)
  assert_eq(gc_run_i32_binop(0x74, 1L, 4L), 16L)
  assert_eq(gc_run_rotl_i32(1L, 0L), 1L)
  assert_eq(gc_run_rotr_i32(16L, 2L), 4L)
  assert_eq(gc_run_i32_compare(0x46, 5L, 5L), 1L)
  assert_eq(gc_run_i32_compare(0x48, 5L, 3L), 0L)
  assert_eq(gc_run_i32_compare(0x48, -1L, 3L), -1L)

  assert_eq(gc_run_i64_binop(0x7C, 20L, 22L), 42L)
  assert_eq(gc_run_i64_binop(0x7F, 10L, 0L), -1L)
  assert_eq(gc_run_rotl_i64(1L, 63L), -1L)
  assert_eq(gc_run_rotr_i64(8L, 2L), 2L)
  assert_eq(gc_run_i64_sign_extend(0xC2, 127L), 127L)
  assert_eq(gc_run_i64_sign_extend(0xC2, 128L), -1L)
  assert_eq(gc_run_i64_compare(0x51, 9L, 9L), 1L)
  assert_eq(gc_run_i64_compare(0x53, 9L, 2L), 0L)

  let stack : Array[Int64] = []
  let kinds : Array[Int32] = []
  let sp = gc_run_slot_push(stack, kinds, 0, 1, 77L)
  assert_eq(sp, 1)
  assert_eq(stack[0], 77L)
  assert_eq(kinds[0], 1)
  assert_true(gc_run_param_tuple_equal([1L, 2L], [1L, 2L]))
  assert_false(gc_run_param_tuple_equal([1L, 2L], [1L, 3L]))
  let copied = gc_run_copy_values([4L, 5L])
  copied[0] = 9L
  assert_eq(copied[0], 9L)
  assert_eq(copied[1], 5L)
}

///|
test "gc_run_v1_shape entry: br_table selector, param kinds, and export shape checks" {
  let br_instrs : Array[@wasm.Instr] = [
    gc3_mk(0x41, @wasm.Imm::I32(1), 0),
    gc3_op(0x0E),
  ]
  assert_eq(gc_run_literal_br_table_depth(br_instrs, 1, [2, 3], 9), 3)
  let oob_instrs : Array[@wasm.Instr] = [
    gc3_mk(0x41, @wasm.Imm::I32(5), 0),
    gc3_op(0x0E),
  ]
  assert_eq(gc_run_literal_br_table_depth(oob_instrs, 1, [2, 3], 9), 9)
  let neg_instrs : Array[@wasm.Instr] = [
    gc3_mk(0x41, @wasm.Imm::I32(-1), 0),
    gc3_op(0x0E),
  ]
  assert_eq(gc_run_literal_br_table_depth(neg_instrs, 1, [2, 3], 9), -1)

  let param_mod = gch_export_module(b"\x7f\x7e", b"\x00", b"\x0b")
  assert_eq(gc_run_export_param_kinds(param_mod, "run"), [0x7F, 0x7E])

  let flat_mod = gch_export_module(
    b"", b"\x00", b"\xd0\x70\xfb\x14\x70\x1a\x0b",
  )
  let flat = gc_run_shape(flat_mod, "run")
  assert_eq(flat.shape, GC_RUN_SHAPE_FLAT)
  assert_eq(flat.shape_reason, GC_RUN_REASON_STRAIGHT_LINE)
  assert_eq(flat.site_count, 1)
  assert_eq(flat.static_cost_total, 2L)
  assert_eq(flat.bound, 2L)

  let missing_export = try {
    let _ = gc_run_shape(flat_mod, "nope")
    false
  } catch {
    @wasm.LfError::Unsupported(_, _) => true
    _ => false
  }
  assert_true(missing_export)

  let non_func_export = try {
    let _ = gc_run_shape(gch_global_export_module(), "run")
    false
  } catch {
    @wasm.LfError::Unsupported(_, _) => true
    _ => false
  }
  assert_true(non_func_export)

  let bounded_loop_mod = gch_export_module(
    b"", b"\x01\x01\x7f", b"\x41\x03\x21\x00\x03\x40\x20\x00\x41\x01\x6b\x22\x00\x0d\x00\x0b\x0b",
  )
  let bounded = gc_run_shape(bounded_loop_mod, "run")
  assert_eq(bounded.shape, GC_RUN_SHAPE_BRANCH_GRAPH)
  assert_eq(bounded.shape_reason, GC_RUN_REASON_BOUNDED_LOOP)

  let unbounded_loop_mod = gch_export_module(
    b"", b"\x00", b"\x03\x40\x0c\x00\x0b\x0b",
  )
  let unbounded = gc_run_shape(unbounded_loop_mod, "run")
  assert_eq(unbounded.shape, GC_RUN_SHAPE_CONTROL_FLOW)
  assert_eq(unbounded.shape_reason, GC_RUN_REASON_LOOP_CYCLE)
  assert_eq(unbounded.bound_kind, GC_RUN_BOUND_NONE)
}

///|
test "gctypecheck and gctypescheck: valid module and invalid memory limits agree" {
  let valid = gc5_test_four_casts()
  let report = gc_type_check_report(valid)
  assert_eq(report.status, "valid")
  assert_eq(report.issues.length(), 0)
  let recheck = gc_type_recheck(valid, report)
  assert_eq(recheck.status, "verified")
  assert_eq(recheck.mismatches.length(), 0)

  let bad_order = gch_mem_min_gt_max_module()
  let r_order = gc_type_check_report(bad_order)
  assert_eq(r_order.status, "invalid")
  assert_true(r_order.issues.length() > 0)
  let c_order = gc_type_recheck(bad_order, r_order)
  assert_eq(c_order.status, "verified")
  assert_eq(c_order.mismatches.length(), 0)

  let bad_limit = gch_mem_over_limit_module()
  let r_limit = gc_type_check_report(bad_limit)
  assert_eq(r_limit.status, "invalid")
  assert_true(r_limit.issues.length() > 0)
  let c_limit = gc_type_recheck(bad_limit, r_limit)
  assert_eq(c_limit.status, "verified")
  assert_eq(c_limit.mismatches.length(), 0)
}

///|
test "gcinst2 and verify_v2: if/else min-cost hoist agrees across eq, lt, gt, no-else, and nested" {
  let cm = @cost.default_cost_model()
  // Case 1: equal branches (pre + if/else with identical cost) -> both branch runs eliminated
  let eq_instrs : Array[@wasm.Instr] = [
    gc3_mk(0x41, @wasm.Imm::I32(1), 0), // 0: cost 1
    gc3_mk(0x04, @wasm.Imm::BlockType(b'\x40'), 1), // 1: cost 1 (pre=0, amt=2)
    gc3_mk(0x41, @wasm.Imm::I32(2), 2), // 2: cost 1
    gc3_op(0x1A), // 3: cost 1 (then=2)
    gc3_op(0x05), // 4: cost 1
    gc3_mk(0x41, @wasm.Imm::I32(3), 5), // 5: cost 1
    gc3_op(0x1A), // 6: cost 1 (else=2)
    gc3_op(0x0B), // 7
    gc3_op(0x0B), // 8
  ]
  let eq_coal = gc5_core_runs_coalesced(eq_instrs, cm, 0, Map([]))
  let eq_v5 = @verify_v2.gc_core_runs_v2_mode(eq_instrs, cm, 0, true)
  let eq_base = gc5_core_runs_coalesced(
    [
      gc3_mk(0x41, @wasm.Imm::I32(1), 0),
      gc3_mk(0x04, @wasm.Imm::BlockType(b'\x40'), 1),
      gc3_mk(0x41, @wasm.Imm::I32(2), 2),
      gc3_op(0x1A),
      gc3_op(0x0B),
      gc3_op(0x0B),
    ],
    cm,
    0,
    Map([]),
  )
  assert_eq(eq_base.length(), 2) // no-else does not hoist
  assert_eq(eq_coal.length(), 1)
  assert_eq(eq_coal[0].start, 0)
  assert_eq(eq_coal[0].amount, eq_v5[0].amount)
  assert_eq(eq_v5.length(), 1)
  assert_eq(eq_coal[0].amount, 5L)

  // Case 2: asymmetric branches (lt: then=1, else=3) -> hoist 1, keep else=2
  let lt_instrs : Array[@wasm.Instr] = [
    gc3_mk(0x41, @wasm.Imm::I32(1), 0),
    gc3_mk(0x04, @wasm.Imm::BlockType(b'\x40'), 1),
    gc3_op(0x1A), // 2: cost 1
    gc3_op(0x05), // 3
    gc3_mk(0x41, @wasm.Imm::I32(2), 4), // 4: cost 1
    gc3_mk(0x41, @wasm.Imm::I32(3), 5), // 5: cost 1
    gc3_op(0x6A), // 6: cost 1 (else=3)
    gc3_op(0x0B), // 7
    gc3_op(0x0B), // 8
  ]
  let lt_coal = gc5_core_runs_coalesced(lt_instrs, cm, 0, Map([]))
  let lt_v5 = @verify_v2.gc_core_runs_v2_mode(lt_instrs, cm, 0, true)
  assert_eq(lt_coal.length(), 2)
  assert_eq(lt_v5.length(), 2)
  assert_eq(lt_coal[0].start, 0)
  assert_eq(lt_coal[0].amount, 4L)
  assert_eq(lt_coal[1].start, 4)
  assert_eq(lt_coal[1].amount, 2L)
  assert_eq(lt_coal[0].amount, lt_v5[0].amount)
  assert_eq(lt_coal[1].start, lt_v5[1].start)
  assert_eq(lt_coal[1].amount, lt_v5[1].amount)

  // Case 3: asymmetric branches (gt: then=3, else=1) -> hoist 1, keep then=2
  let gt_instrs : Array[@wasm.Instr] = [
    gc3_mk(0x41, @wasm.Imm::I32(1), 0),
    gc3_mk(0x04, @wasm.Imm::BlockType(b'\x40'), 1),
    gc3_mk(0x41, @wasm.Imm::I32(2), 2),
    gc3_mk(0x41, @wasm.Imm::I32(3), 3),
    gc3_op(0x6A),
    gc3_op(0x05),
    gc3_op(0x1A),
    gc3_op(0x0B),
    gc3_op(0x0B),
  ]
  let gt_coal = gc5_core_runs_coalesced(gt_instrs, cm, 0, Map([]))
  let gt_v5 = @verify_v2.gc_core_runs_v2_mode(gt_instrs, cm, 0, true)
  assert_eq(gt_coal.length(), 2)
  assert_eq(gt_v5.length(), 2)
  assert_eq(gt_coal[0].amount, 4L)
  assert_eq(gt_coal[1].start, 2)
  assert_eq(gt_coal[1].amount, 2L)
  assert_eq(gt_coal[1].amount, gt_v5[1].amount)

  // Case 4: nested if/else hoists bottom-up and matches V5
  let nested_instrs : Array[@wasm.Instr] = [
    gc3_mk(0x41, @wasm.Imm::I32(1), 0), // 0: cost 1
    gc3_mk(0x04, @wasm.Imm::BlockType(b'\x40'), 1), // 1: outer if cost 2 (pre=0, amt=3)
    gc3_mk(0x41, @wasm.Imm::I32(1), 2), // 2: cost 1
    gc3_mk(0x04, @wasm.Imm::BlockType(b'\x40'), 3), // 3: inner if cost 2 (pre=2, amt=3)
    gc3_op(0x1A), // 4: cost 1
    gc3_op(0x05), // 5: cost 0
    gc3_op(0x1A), // 6: cost 1
    gc3_op(0x0B), // 7: inner end -> pre=2 becomes 4, inner arms become 0
    gc3_op(0x05), // 8: outer else cost 0
    gc3_mk(0x41, @wasm.Imm::I32(2), 9), // 9: cost 1
    gc3_mk(0x41, @wasm.Imm::I32(3), 10), // 10: cost 1
    gc3_op(0x6A), // 11: cost 1 (outer else=3)
    gc3_op(0x0B), // 12: outer end -> m=min(4,3)=3 -> pre=0 becomes 6, run@2 becomes 1, run@9 becomes 0
    gc3_op(0x0B), // 13
  ]
  let n_coal = gc5_core_runs_coalesced(nested_instrs, cm, 0, Map([]))
  let n_v5 = @verify_v2.gc_core_runs_v2_mode(nested_instrs, cm, 0, true)
  assert_eq(n_coal.length(), 2)
  assert_eq(n_v5.length(), 2)
  assert_eq(n_coal[0].start, 0)
  assert_eq(n_coal[0].amount, 6L)
  assert_eq(n_coal[1].start, 2)
  assert_eq(n_coal[1].amount, 1L)
  assert_eq(n_v5[0].amount, 6L)
  assert_eq(n_v5[1].start, 2)
  assert_eq(n_v5[1].amount, 1L)

  // Case 5: end-to-end instrument + V5 verify with GC site inside if/else
  let gc_if_mod = gch_export_module(
    b"\x7f", b"\x00", b"\x20\x00\x04\x40\xd0\x70\xfb\x14\x70\x1a\x05\xd0\x70\xfb\x14\x70\x1a\x0b\x0b",
  )
  let (exact, rep) = gc_instrument_v2_opts(gc_if_mod, true)
  let v5 = verify_gc_restricted_2_coalesced(gc_if_mod, exact)
  assert_true(v5.ok)
  assert_eq(v5.violations.length(), 0)
  assert_eq(rep.core_charge_sites, 1)
}

///|
test "gcinst2 and verify_v2: if/else hoist does not cross runtime GC or block boundaries" {
  let cm = @cost.default_cost_model()
  // No pre-if run (block immediately before if) -> no hoist
  let no_pre_instrs : Array[@wasm.Instr] = [
    gc3_mk(0x02, @wasm.Imm::BlockType(b'\x40'), 0),
    gc3_mk(0x04, @wasm.Imm::BlockType(b'\x40'), 1), // starts own run at 1 (cost 1 -> pre=1!)
    gc3_op(0x1A), // 2: cost 1
    gc3_op(0x05), // 3
    gc3_op(0x1A), // 4: cost 1
    gc3_op(0x0B), // 5
    gc3_op(0x0B), // 6
    gc3_op(0x0B), // 7
  ]
  let np_coal = gc5_core_runs_coalesced(no_pre_instrs, cm, 0, Map([]))
  let np_v5 = @verify_v2.gc_core_runs_v2_mode(no_pre_instrs, cm, 0, true)
  assert_eq(np_coal.length(), np_v5.length())
  assert_eq(np_coal[0].start, np_v5[0].start)
  assert_eq(np_coal[0].amount, np_v5[0].amount)

  // Runtime GC site between pre and if (array.new with local.get length -> runtime!) -> never hoisted across runtime site
  let rt_instrs : Array[@wasm.Instr] = [
    gc3_mk(0x20, @wasm.Imm::Idx(0), 0), // 0: local.get 0 (non-literal length -> runtime!)
    gc3_mk(0xFB06, @wasm.Imm::Idx(0), 1), // 1: array.new (non-literal -> runtime!)
    gc3_op(0x1A), // 2: cost 1 -> fresh run before if
    gc3_mk(0x04, @wasm.Imm::BlockType(b'\x40'), 3), // 3: if (pre=2, NOT 0!)
    gc3_op(0x1A), // 4: cost 1
    gc3_op(0x05), // 5
    gc3_op(0x1A), // 6: cost 1
    gc3_op(0x0B), // 7
    gc3_op(0x0B), // 8
  ]
  let rt_coal = gc5_core_runs_coalesced(rt_instrs, cm, 0, Map([]))
  let rt_v5 = @verify_v2.gc_core_runs_v2_mode(rt_instrs, cm, 0, true)
  assert_eq(rt_coal.length(), 2)
  assert_eq(rt_v5.length(), 2)
  assert_eq(rt_coal[0].start, 0)
  assert_eq(rt_coal[0].amount, 1L) // untouched by hoist!
  assert_eq(rt_coal[1].start, 2)
  assert_eq(rt_coal[1].amount, 4L) // drop(1) + if(2) + hoisted min(1,1) = 4!
  assert_eq(rt_coal[0].amount, rt_v5[0].amount)
  assert_eq(rt_coal[1].start, rt_v5[1].start)
  assert_eq(rt_coal[1].amount, rt_v5[1].amount)
}
