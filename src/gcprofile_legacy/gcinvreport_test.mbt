///|
/// 已发布 GC 指令清单的读取与制品绑定测试（远期规划 §3.2 / §4.2）。

///|
fn invr_module() -> Bytes {
  plan_module(
    b"\x00" + b"\xfb\x02\x00\x00" + b"\xfb\x08\x00\x03" + b"\x0b",
  )
}

///|
fn invr_reseal(
  report : @gcprofile_legacy.GcInstructionInventoryReport,
) -> @gcprofile_legacy.GcInstructionInventoryReport {
  {
    ..report,
    inventory_sha256: @cert.sha256_hex(@utf8.encode(report.canonical())),
  }
}

///|
test "gc inventory report: a published inventory round-trips and verifies" {
  let bytes = invr_module()
  let report = @gcprofile_legacy.gc_instruction_inventory_report(bytes)
  let text = report.to_json()
  let parsed = @gcprofile_legacy.parse_gc_instruction_inventory(text)
  assert_eq(parsed.inventory_sha256, report.inventory_sha256)
  assert_eq(parsed.instructions.length(), 2)
  assert_eq(parsed.instructions[1].immediates.length(), 2)
  assert_eq(parsed.instructions[1].immediates[1].kind, "u32")
  assert_eq(parsed.instructions[1].immediates[1].value, "3")
  let check = @gcprofile_legacy.gc_inventory_report_check(bytes, text)
  assert_eq(check.status, "verified")
  assert_eq(check.mismatches.length(), 0)
  assert_eq(check.inventory_sha256, report.inventory_sha256)
  assert_eq(check.expected_instructions, 2)
  assert_eq(check.expected_immediates, 4)
}

///|
test "gc inventory report: a stale digest is reported" {
  let bytes = invr_module()
  let report = @gcprofile_legacy.gc_instruction_inventory_report(bytes)
  let stale = { ..report, inventory_sha256: planr_zero() }
  let check = @gcprofile_legacy.gc_inventory_report_check(bytes, stale.to_json())
  assert_eq(check.status, "mismatch")
  assert_eq(check.mismatches[0].field, "inventory_sha256")
  assert_eq(check.inventory_sha256, report.inventory_sha256)
}

///|
test "gc inventory report: module and profile drift are reported" {
  let bytes = invr_module()
  let report = @gcprofile_legacy.gc_instruction_inventory_report(bytes)
  let moved = invr_reseal({ ..report, module_sha256: planr_zero() })
  let moved_check = @gcprofile_legacy.gc_inventory_report_check(bytes, moved.to_json())
  assert_eq(moved_check.status, "mismatch")
  let mut saw_module = false
  for item in moved_check.mismatches {
    if item.field == "module_sha256" {
      saw_module = true
    }
  }
  assert_true(saw_module)
  let profile = { ..report, profile_version: "gc-restricted-1" }
  let profile_check = @gcprofile_legacy.gc_inventory_report_check(
    bytes,
    profile.to_json(),
  )
  assert_eq(profile_check.status, "mismatch")
  let mut saw_profile = false
  for item in profile_check.mismatches {
    if item.field == "profile_version" {
      saw_profile = true
    }
  }
  assert_true(saw_profile)
}

///|
test "gc inventory report: malformed input is refused" {
  let err = try @gcprofile_legacy.parse_gc_instruction_inventory("{}") catch {
    e => e
  } noraise {
    _ => abort("expected a malformed-inventory error")
  }
  match err {
    @wasm.LfError::Malformed(_, _) => ()
    _ => abort("expected LfError::Malformed")
  }
  let bytes = invr_module()
  let report = @gcprofile_legacy.gc_instruction_inventory_report(bytes)
  let unsupported = report.to_json().replace(
    old="gc-instruction-inventory-v1",
    new="gc-instruction-inventory-v2",
  )
  let err2 = try @gcprofile_legacy.parse_gc_instruction_inventory(unsupported) catch {
    e => e
  } noraise {
    _ => abort("expected an unsupported-schema error")
  }
  match err2 {
    @wasm.LfError::Unsupported(_, _) => ()
    _ => abort("expected LfError::Unsupported")
  }
}
