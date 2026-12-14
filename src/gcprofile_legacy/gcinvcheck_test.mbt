///|
fn inventory_module(body : Bytes) -> Bytes {
  let size = body.length()
  let payload_size = 2 + size
  b"\x00\x61\x73\x6d\x01\x00\x00\x00" +
  b"\x01\x04\x01\x60\x00\x00" +
  b"\x03\x02\x01\x00" +
  b"\x0a" +
  Bytes::from_array([payload_size.to_byte()]) +
  b"\x01" +
  Bytes::from_array([size.to_byte()]) +
  body
}

///|
test "gc inventory check: second implementation agrees on all immediates" {
  let bytes = inventory_module(
    b"\x00" +
    b"\xfb\x00\x05" +
    b"\xfb\x02\x03\x02" +
    b"\xfb\x08\x01\x03" +
    b"\xfb\x14\x6d" +
    b"\xfb\x18\x00\x00\x70\x6a" +
    b"\x0b",
  )
  let report = @gcprofile_legacy.gc_instruction_inventory_report(bytes)
  let check = @gcprofile_legacy.gc_inventory_check(bytes, report)
  assert_eq(check.status, "verified")
  assert_eq(check.mismatches.length(), 0)
  assert_eq(check.expected_instructions, 5)
  assert_eq(check.actual_instructions, 5)
  assert_eq(check.expected_immediates, 10)
  assert_eq(check.actual_immediates, 10)
  assert_eq(check.expected_bodies, 1)
  assert_eq(check.second_sha256.length(), 64)
}

///|
test "gc inventory check: the analysis profile verifies a cast" {
  let bytes = inventory_module(b"\x00" + b"\xfb\x14\x70" + b"\x1a" + b"\x0b")
  let report = @gcprofile_legacy.gc_instruction_inventory_report_v1(bytes)
  let check = @gcprofile_legacy.gc_inventory_check_for(
    bytes, report, "gc-restricted-1",
  )
  assert_eq(check.status, "verified")
  assert_eq(check.profile_version, "gc-restricted-1")
  assert_eq(check.mismatches.length(), 0)
  assert_eq(check.expected_instructions, 1)
  assert_eq(check.actual_instructions, 1)
}

///|
test "gc inventory check: the analysis profile rejects an out-of-profile use" {
  let bytes = inventory_module(b"\x00" + b"\xfb\x00\x00" + b"\x0b")
  let report = @gcprofile_legacy.gc_instruction_inventory_report(bytes)
  let check = @gcprofile_legacy.gc_inventory_check_for(
    bytes, report, "gc-restricted-1",
  )
  assert_eq(check.status, "mismatch")
  assert_true(check.mismatches.length() >= 1 && check.mismatches[0].field == "profile_version")
}

///|
test "gc inventory check: a tampered immediate value is reported" {
  let bytes = inventory_module(b"\x00" + b"\xfb\x02\x03\x02" + b"\x0b")
  let report = @gcprofile_legacy.gc_instruction_inventory_report(bytes)
  let item = report.instructions[0]
  let imms : Array[@wasm.GcImmUse] = []
  for j in 0..<item.immediates.length() {
    let imm = item.immediates[j]
    if j == 1 {
      imms.push({ ..imm, value: "9" })
    } else {
      imms.push(imm)
    }
  }
  let instrs : Array[@wasm.GcInstrUse] = []
  for k in 0..<report.instructions.length() {
    if k == 0 {
      instrs.push({ ..item, immediates: imms })
    } else {
      instrs.push(report.instructions[k])
    }
  }
  let tampered = { ..report, instructions: instrs }
  let check = @gcprofile_legacy.gc_inventory_check(bytes, tampered)
  assert_eq(check.status, "mismatch")
  assert_true(check.mismatches.length() > 0)
  assert_true(check.mismatches[0].expected.contains("9"))
  assert_true(check.mismatches[0].actual.contains("2"))
}

///|
test "gc inventory check: a tampered instruction name is reported" {
  let bytes = inventory_module(b"\x00" + b"\xfb\x00\x05" + b"\x0b")
  let report = @gcprofile_legacy.gc_instruction_inventory_report(bytes)
  let item = report.instructions[0]
  let instrs : Array[@wasm.GcInstrUse] = [
    { ..item, name: "struct.get" },
  ]
  let tampered = { ..report, instructions: instrs }
  let check = @gcprofile_legacy.gc_inventory_check(bytes, tampered)
  assert_eq(check.status, "mismatch")
  assert_eq(check.mismatches[0].field, "inventory-line")
}

///|
test "gc inventory check: core modules verify with an empty inventory" {
  let bytes = inventory_module(b"\x00\x0b")
  let report = @gcprofile_legacy.gc_instruction_inventory_report(bytes)
  let check = @gcprofile_legacy.gc_inventory_check(bytes, report)
  assert_eq(check.status, "verified")
  assert_eq(check.actual_instructions, 0)
  assert_eq(check.actual_immediates, 0)
  assert_eq(report.status, "no-gc-instructions")
}

///|
test "gc inventory check: deterministic second digest" {
  let bytes = inventory_module(b"\x00" + b"\xfb\x08\x01\x03" + b"\x0b")
  let report = @gcprofile_legacy.gc_instruction_inventory_report(bytes)
  let first = @gcprofile_legacy.gc_inventory_check(bytes, report)
  let second = @gcprofile_legacy.gc_inventory_check(bytes, report)
  assert_eq(first.second_sha256, second.second_sha256)
  assert_eq(first.status, second.status)
}
