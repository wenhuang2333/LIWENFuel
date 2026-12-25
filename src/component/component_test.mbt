///|
fn hex_repeat(ch : String) -> String {
  let b = StringBuilder()
  for _ in 0..<64 {
    b.write_string(ch)
  }
  b.to_string()
}

///|
fn valid_job_text() -> String {
  "{\"schema_version\":\"component-receipt-job-v1\"," +
  "\"component\":\"component.bin\"," +
  "\"contract\":\"contract.json\"," +
  "\"canonical_abi_version\":\"canonical-abi-v1\"," +
  "\"outer\":{\"name\":\"a\",\"module\":\"a.m.wasm\"," +
  "\"original\":\"a.wasm\",\"export\":\"run\"}," +
  "\"inner\":{\"name\":\"b\",\"module\":\"b.m.wasm\"," +
  "\"original\":\"b.wasm\",\"export\":\"run\"}," +
  "\"wiring\":{\"import_module\":\"env\",\"import_field\":\"call_b\"}}"
}

///|
fn job_error(text : String) -> @component.ComponentError? {
  try @component.parse_component_job(text) catch {
    e => Some(e)
  } noraise {
    _ => None
  }
}

///|
fn checks_list() -> Array[@component.ComponentCheck] {
  let ids = ["CR-401", "CR-402", "CR-403", "CR-404", "CR-405", "CR-406"]
  let checks : Array[@component.ComponentCheck] = []
  for id in ids {
    checks.push({ id, status: "pass", detail: "", })
  }
  checks
}

///|
fn core_receipt(label : String, ch : String) -> @component.ComponentCoreReceipt {
  let h = hex_repeat(ch)
  {
    name: label,
    export_name: "run",
    original_sha256: h,
    metered_sha256: h,
    erased_sha256: h,
    verification_level: "original-bound",
    certificate_sha256: h,
    cost_model_id: "cost-v1",
    rule_id: "0123456789abcdef",
    rule_sha256: h,
    ruleset_sha256: h,
    support_profile: "core-mvp.1",
    support_profile_sha256: h,
    lfs_abi_version: "LFS-1.abi.1",
    lfs_abi_sha256: h,
    start_fuel: 100000L,
    max_segment_cost: 20L,
    max_overrun_fuel: 0L,
  }
}

///|
fn sample_receipt() -> @component.ComponentReceipt {
  let receipt : @component.ComponentReceipt = {
    result: "complete",
    contract_sha256: hex_repeat("a"),
    canonical_abi_version: "canonical-abi-v1",
    component: { sha256: hex_repeat("b"), size_bytes: 10L, },
    outer: core_receipt("a", "c"),
    inner: core_receipt("b", "d"),
    wiring: { import_module: "env", import_field: "call_b", },
    checks: checks_list(),
    receipt_sha256: "",
  }
  receipt.seal()
}

///|
test "parses a component receipt job" {
  let job = try @component.parse_component_job(valid_job_text()) catch {
    _ => abort("job should parse")
  } noraise {
    value => value
  }
  assert_eq(job.component_path, "component.bin")
  assert_eq(job.outer.name, "a")
  assert_eq(job.inner.original_path, "b.wasm")
  assert_eq(job.import_module, "env")
  assert_eq(job.canonical_abi_version, "canonical-abi-v1")
}

///|
test "rejects malformed jobs" {
  let unknown = "{\"schema_version\":\"component-receipt-job-v1\"," +
    "\"component\":\"c.bin\",\"contract\":\"k.json\"," +
    "\"canonical_abi_version\":\"canonical-abi-v1\"," +
    "\"outer\":{\"name\":\"a\",\"module\":\"a.wasm\",\"original\":\"a.o.wasm\"," +
    "\"export\":\"run\"},\"inner\":{\"name\":\"b\",\"module\":\"b.wasm\"," +
    "\"original\":\"b.o.wasm\",\"export\":\"run\"}," +
    "\"wiring\":{\"import_module\":\"env\",\"import_field\":\"call_b\"}," +
    "\"extra\":1}"
  assert_true(
    job_error(unknown) is Some(@component.ComponentError::ComponentMalformed(_)),
  )
  let no_original = "{\"schema_version\":\"component-receipt-job-v1\"," +
    "\"component\":\"c.bin\",\"contract\":\"k.json\"," +
    "\"canonical_abi_version\":\"canonical-abi-v1\"," +
    "\"outer\":{\"name\":\"a\",\"module\":\"a.wasm\",\"export\":\"run\"}," +
    "\"inner\":{\"name\":\"b\",\"module\":\"b.wasm\"," +
    "\"original\":\"b.o.wasm\",\"export\":\"run\"}," +
    "\"wiring\":{\"import_module\":\"env\",\"import_field\":\"call_b\"}}"
  assert_true(
    job_error(no_original)
    is Some(@component.ComponentError::ComponentMalformed(_)),
  )
}

///|
test "rejects unsupported job schemas and ABI versions" {
  let bad_schema = "{\"schema_version\":\"component-receipt-job-v2\"," +
    "\"component\":\"c.bin\",\"contract\":\"k.json\"," +
    "\"canonical_abi_version\":\"canonical-abi-v1\"," +
    "\"outer\":{\"name\":\"a\",\"module\":\"a.wasm\",\"original\":\"a.o.wasm\"," +
    "\"export\":\"run\"},\"inner\":{\"name\":\"b\",\"module\":\"b.wasm\"," +
    "\"original\":\"b.o.wasm\",\"export\":\"run\"}," +
    "\"wiring\":{\"import_module\":\"env\",\"import_field\":\"call_b\"}}"
  assert_true(
    job_error(bad_schema)
    is Some(@component.ComponentError::ComponentUnsupported(_)),
  )
  let bad_abi = "{\"schema_version\":\"component-receipt-job-v1\"," +
    "\"component\":\"c.bin\",\"contract\":\"k.json\"," +
    "\"canonical_abi_version\":\"canonical-abi-v2\"," +
    "\"outer\":{\"name\":\"a\",\"module\":\"a.wasm\",\"original\":\"a.o.wasm\"," +
    "\"export\":\"run\"},\"inner\":{\"name\":\"b\",\"module\":\"b.wasm\"," +
    "\"original\":\"b.o.wasm\",\"export\":\"run\"}," +
    "\"wiring\":{\"import_module\":\"env\",\"import_field\":\"call_b\"}}"
  assert_true(
    job_error(bad_abi)
    is Some(@component.ComponentError::ComponentUnsupported(_)),
  )
}

///|
test "rejects duplicate job keys and equal instance names" {
  let duplicate = "{\"schema_version\":\"component-receipt-job-v1\"," +
    "\"schema_version\":\"component-receipt-job-v1\"," +
    "\"component\":\"c.bin\",\"contract\":\"k.json\"," +
    "\"canonical_abi_version\":\"canonical-abi-v1\"}"
  assert_true(
    job_error(duplicate)
    is Some(@component.ComponentError::ComponentMalformed(_)),
  )
  let same_names = "{\"schema_version\":\"component-receipt-job-v1\"," +
    "\"component\":\"c.bin\",\"contract\":\"k.json\"," +
    "\"canonical_abi_version\":\"canonical-abi-v1\"," +
    "\"outer\":{\"name\":\"a\",\"module\":\"a.wasm\",\"original\":\"a.o.wasm\"," +
    "\"export\":\"run\"},\"inner\":{\"name\":\"a\",\"module\":\"b.wasm\"," +
    "\"original\":\"b.o.wasm\",\"export\":\"run\"}," +
    "\"wiring\":{\"import_module\":\"env\",\"import_field\":\"call_b\"}}"
  assert_true(
    job_error(same_names)
    is Some(@component.ComponentError::ComponentMalformed(_)),
  )
}

///|
test "receipt json round trips and seals" {
  let receipt = sample_receipt()
  let text = receipt.to_json()
  let parsed = try @component.parse_component_receipt(text) catch {
    _ => abort("receipt should parse")
  } noraise {
    value => value
  }
  assert_eq(parsed.result, "complete")
  assert_eq(parsed.outer.name, "a")
  assert_eq(parsed.component.size_bytes, 10L)
  assert_eq(parsed.checks.length(), 6)
  assert_eq(parsed.receipt_sha256, receipt.receipt_sha256)
  assert_true(text.contains(", \"detail\": \"\" }"))
}

///|
test "receipt digest binds the canonical body" {
  let receipt = sample_receipt()
  let digest = @cert.sha256_hex(@utf8.encode(receipt.canonical_body()))
  assert_eq(receipt.receipt_sha256, digest)
  let changed : @component.ComponentReceipt = {
    ..receipt,
    outer: { ..receipt.outer, start_fuel: 99999L, },
    receipt_sha256: "",
  }
  let changed = changed.seal()
  assert_true(changed.receipt_sha256 != receipt.receipt_sha256)
}

///|
test "checker verifies an identical receipt and rejects a tampered field" {
  let receipt = sample_receipt()
  let report = @component.check_component_receipt(receipt, receipt)
  assert_eq(report.result, "verified")
  assert_eq(report.digest_status, "pass")
  assert_eq(report.binding_status, "pass")
  assert_eq(report.mismatches.length(), 0)
  let tampered = sample_receipt()
  let broken : @component.ComponentReceipt = {
    ..tampered,
    outer: { ..tampered.outer, start_fuel: 1L, },
    receipt_sha256: "",
  }
  let broken = broken.seal()
  let report2 = @component.check_component_receipt(broken, receipt)
  assert_eq(report2.result, "rejected")
  assert_eq(report2.digest_status, "pass")
  assert_eq(report2.binding_status, "fail")
  assert_eq(report2.mismatches.length(), 1)
  assert_eq(report2.mismatches[0].field, "outer.start_fuel")
}

///|
test "checker rejects a stale digest even when fields match" {
  let receipt = sample_receipt()
  let stale : @component.ComponentReceipt = {
    ..receipt,
    receipt_sha256: hex_repeat("e"),
  }
  let report = @component.check_component_receipt(stale, receipt)
  assert_eq(report.result, "rejected")
  assert_eq(report.digest_status, "fail")
  assert_eq(report.binding_status, "pass")
}

///|
test "checker rejects a complete-declared but rejected recomputation" {
  let declared = sample_receipt()
  let failed_checks : Array[@component.ComponentCheck] = checks_list()
  failed_checks[2] = {
    id: "CR-403",
    status: "fail",
    detail: "verification failed",
  }
  let recomputed : @component.ComponentReceipt = {
    ..declared,
    result: "rejected",
    checks: failed_checks,
    receipt_sha256: "",
  }
  let recomputed = recomputed.seal()
  let report = @component.check_component_receipt(declared, recomputed)
  assert_eq(report.result, "rejected")
  assert_true(report.mismatches.length() > 0)
}

///|
test "receipt parser rejects malformed documents" {
  let missing = "{\"schema_version\":\"component-receipt-v1\",\"result\":\"complete\"}"
  let bad = try @component.parse_component_receipt(missing) catch {
    e => Some(e)
  } noraise {
    _ => None
  }
  assert_true(bad is Some(@component.ComponentError::ComponentMalformed(_)))
  let unknown = sample_receipt()
    .to_json()
    .replace(old="component-receipt-v1", new="component-receipt-v2")
  let unsupported = try @component.parse_component_receipt(unknown) catch {
    e => Some(e)
  } noraise {
    _ => None
  }
  assert_true(
    unsupported is Some(@component.ComponentError::ComponentUnsupported(_)),
  )
}

///|
test "receipt parser rejects a reordered check list" {
  let receipt = sample_receipt()
  let reordered = receipt.to_json().replace(old="CR-405", new="CR-999")
  let result = try @component.parse_component_receipt(reordered) catch {
    e => Some(e)
  } noraise {
    _ => None
  }
  assert_true(result is Some(@component.ComponentError::ComponentMalformed(_)))
}

///|
test "component header accepts a component binary" {
  assert_eq(
    @component.component_header_error(b"\x00\x61\x73\x6d\x0d\x00\x01\x00"),
    "",
  )
  assert_eq(
    @component.component_header_error(
      b"\x00\x61\x73\x6d\x0d\x00\x01\x00payload",
    ),
    "",
  )
}

///|
test "component header rejects empty, truncated, core and wrong-layer bytes" {
  assert_eq(
    @component.component_header_error(b""),
    "component artifact is empty",
  )
  assert_eq(
    @component.component_header_error(b"\x00\x61\x73\x6d"),
    "component artifact is shorter than the component header",
  )
  assert_eq(
    @component.component_header_error(b"\x00\x61\x73\x6d\x01\x00\x00\x00"),
    "component artifact is a core module or an unsupported component version",
  )
  assert_eq(
    @component.component_header_error(b"\x00\x61\x73\x6d\x0d\x00\x02\x00"),
    "component artifact has an unsupported component layer",
  )
}

///|
test "CR-401 rejects dummy header component and accepts matching core modules (MS-05)" {
  let job = try @component.parse_component_job(valid_job_text()) catch {
    _ => abort("job")
  } noraise {
    v => v
  }
  let contract = "{\"schema_version\":\"contract-description-v1\"," +
    "\"canonicalization\":\"wit-canonical-v1\"," +
    "\"package\":{\"namespace\":\"test\",\"name\":\"cmp\",\"version\":\"0.1.0\"}," +
    "\"types\":[],\"dependencies\":[]," +
    "\"worlds\":[{\"name\":\"w\",\"imports\":[],\"exports\":[{\"name\":\"run\",\"signature\":\"func()\"}]}]}"
  let core_a = b"\x00\x61\x73\x6d\x01\x00\x00\x00"
  let core_b = b"\x00\x61\x73\x6d\x01\x00\x00\x00"
  let dummy = b"\x00\x61\x73\x6d\x0d\x00\x01\x00payload"
  let bad = @component.make_component_receipt(
    job, dummy, contract, core_a, core_a, core_b, core_b,
  )
  assert_eq(bad.checks[0].id, "CR-401")
  assert_eq(bad.checks[0].status, "fail")
  let good_comp = b"\x00\x61\x73\x6d\x0d\x00\x01\x00\x01\x08\x00\x61\x73\x6d\x01\x00\x00\x00"
  let good = @component.make_component_receipt(
    job, good_comp, contract, core_a, core_a, core_b, core_b,
  )
  assert_eq(good.checks[0].id, "CR-401")
  assert_eq(good.checks[0].status, "pass")
}
