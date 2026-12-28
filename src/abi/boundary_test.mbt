///|
/// 三函数直接调用链：run -> lower -> alloc。导出 `run` 索引 0。
fn boundary_module() -> Bytes {
  let out : Array[Byte] = []
  for b in b"\x00asm\x01\x00\x00\x00".to_array() {
    out.push(b)
  }
  for
    part in [
      b"\x01\x04\x01\x60\x00\x00", b"\x03\x04\x03\x00\x00\x00", b"\x07\x07\x01\x03\x72\x75\x6e\x00\x00",
      b"\x0a\x11\x03\x04\x00\x10\x01\x0b\x04\x00\x10\x02\x0b\x05\x00\x41\x2a\x1a\x0b",
    ] {
    for b in part.to_array() {
      out.push(b)
    }
  }
  Bytes::from_array(out)
}

///|
fn boundary_map(contract_sha : String, module_sha : String) -> String {
  map_json(contract_sha, module_sha, [
    "{\"index\":0,\"role\":\"guest-business\",\"label\":\"run\"}", "{\"index\":1,\"role\":\"guest-lower\",\"label\":\"lower\"}",
    "{\"index\":2,\"role\":\"guest-alloc\",\"label\":\"alloc\"}",
  ])
}

///|
fn boundary_fixture() -> (Bytes, Bytes, String, String) raise {
  let original = boundary_module()
  let metered = @instrument.instrument(original, @instrument.Config::default())
  let contract = contract_json()
  let contract_sha = @contract.parse_contract(contract).identity()
  let map = boundary_map(contract_sha, @cert.sha256_hex(original))
  (original, metered.bytes, contract, map)
}

///|
test "admits a fully attributed direct call graph" {
  let (original, metered, contract, map) = boundary_fixture()
  let report = @abi.analyse_boundary(
    original, metered, contract, map, "run", 100L,
  )
  assert_eq(report.result, "admitted")
  assert_eq(report.totals.reachable_functions, 3)
  assert_eq(report.totals.attributed_functions, 3)
  assert_eq(report.totals.conversion_functions, 2)
  assert_eq(report.functions.length(), 3)
  assert_eq(report.conversions.length(), 2)
  assert_eq(report.invocation_id.length(), 64)
  assert_true(report.totals.precharged_fuel > 0L)
  assert_true(report.budget >= report.totals.precharged_fuel)
  for check in report.checks {
    assert_eq(check.status, "pass")
  }
}

///|
test "invocation id binds the report, export and budget" {
  let (original, metered, contract, map) = boundary_fixture()
  let first = @abi.analyse_boundary(
    original, metered, contract, map, "run", 100L,
  )
  let again = @abi.analyse_boundary(
    original, metered, contract, map, "run", 100L,
  )
  let lower = @abi.analyse_boundary(
    original, metered, contract, map, "run", 99L,
  )
  assert_eq(first.invocation_id, again.invocation_id)
  assert_true(first.invocation_id != lower.invocation_id)
}

///|
test "rejects reachable functions outside the C1 map" {
  let (original, metered, contract, _) = boundary_fixture()
  let contract_sha = @contract.parse_contract(contract).identity()
  let partial = map_json(contract_sha, @cert.sha256_hex(original), [
    "{\"index\":0,\"role\":\"guest-business\",\"label\":\"run\"}", "{\"index\":2,\"role\":\"guest-alloc\",\"label\":\"alloc\"}",
  ])
  let report = @abi.analyse_boundary(
    original, metered, contract, partial, "run", 100L,
  )
  assert_eq(report.result, "rejected")
  assert_eq(report.totals.unattributed_functions, 1)
  assert_eq(report.totals.attributed_functions, 2)
  assert_true(has_failed(report, "BC-202"))
}

///|
test "rejects a budget below the reachable static pre-charge" {
  let (original, metered, contract, map) = boundary_fixture()
  let report = @abi.analyse_boundary(
    original, metered, contract, map, "run", 1L,
  )
  assert_eq(report.result, "rejected")
  assert_true(report.totals.precharged_fuel > report.budget)
  assert_true(has_failed(report, "BC-204"))
}

///|
test "rejects a missing export and a negative budget" {
  let (original, metered, contract, map) = boundary_fixture()
  let missing = @abi.analyse_boundary(
    original, metered, contract, map, "absent", 100L,
  )
  assert_eq(missing.result, "rejected")
  assert_true(has_failed(missing, "BC-201"))
  let err = try
    @abi.analyse_boundary(original, metered, contract, map, "run", -1L)
  catch {
    e => e
  } noraise {
    _ => @abi.AbiError::AbiMalformed("")
  }
  assert_true(
    match err {
      @abi.AbiError::AbiMalformed(msg) => msg.contains("non-negative")
      _ => false
    },
  )
}

///|
test "propagates a rejected C1 report" {
  let (original, _, contract, map) = boundary_fixture()
  let report = @abi.analyse_boundary(
    original, original, contract, map, "run", 100L,
  )
  assert_eq(report.result, "rejected")
  assert_true(has_failed(report, "BC-200"))
}

///|
fn has_failed(report : @abi.AbiBoundaryReport, id : String) -> Bool {
  for check in report.checks {
    if check.id == id && check.status == "fail" {
      return true
    }
  }
  false
}

///|
test "boundary seeds BFS from module start function (MS-15)" {
  // func 0 = run (empty), func 1 = start (empty). Both defined; only func 0 attributed.
  let out : Array[Byte] = []
  for b in b"\x00asm\x01\x00\x00\x00".to_array() {
    out.push(b)
  }
  for
    part in [
      b"\x01\x04\x01\x60\x00\x00", b"\x03\x03\x02\x00\x00", b"\x07\x07\x01\x03\x72\x75\x6e\x00\x00",
      b"\x08\x01\x01", b"\x0a\x0a\x02\x02\x00\x0b\x05\x00\x41\x01\x1a\x0b",
    ] {
    for b in part.to_array() {
      out.push(b)
    }
  }
  let original = Bytes::from_array(out)
  let metered = @instrument.instrument(original, @instrument.Config::default())
  let contract = contract_json()
  let contract_sha = @contract.parse_contract(contract).identity()
  let partial = map_json(contract_sha, @cert.sha256_hex(original), [
    "{\"index\":0,\"role\":\"guest-business\",\"label\":\"run\"}",
  ])
  let report = @abi.analyse_boundary(
    original,
    metered.bytes,
    contract,
    partial,
    "run",
    100L,
  )
  assert_eq(report.result, "rejected")
  assert_eq(report.totals.reachable_functions, 2)
  assert_eq(report.totals.unattributed_functions, 1)
  assert_true(has_failed(report, "BC-202"))
}
