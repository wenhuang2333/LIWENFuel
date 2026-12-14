///|
/// GC 计量计划的单元测试（远期规划 §3.2）。

///|
/// 包装一个函数体：类型节一个空函数类型、一个函数、一个代码体。
fn plan_module(body : Bytes) -> Bytes {
  let size = body.length()
  // code section payload: vector count + body size + body
  let payload_size = 2 + size
  b"\x00\x61\x73\x6d\x01\x00\x00\x00" +
  b"\x01\x04\x01\x60\x00\x00" +
  b"\x03\x02\x01\x00" +
  b"\x0a" +
  byte_size(payload_size) +
  b"\x01" +
  byte_size(size) +
  body
}

///|
/// 单字节（<128）长度编码；测试体都很小。
fn byte_size(size : Int) -> Bytes {
  if size >= 128 {
    abort("plan_module only supports small bodies")
  }
  Bytes::from_array([size.to_byte()])
}

///|
test "gc metering: a Core module has an empty static plan" {
  let plan = @gcprofile_legacy.gc_metering_plan(
    b"\x00\x61\x73\x6d\x01\x00\x00\x00" +
    b"\x01\x04\x01\x60\x00\x00" +
    b"\x03\x02\x01\x00" +
    b"\x0a\x06\x01\x04\x00\x41\x00\x0b",
  )
  assert_eq(plan.status, "no-gc-instructions")
  assert_eq(plan.instruction_count, 0)
  assert_eq(plan.static_precharge_total, 0L)
  assert_true(plan.static_complete)
  assert_false(plan.receipt_ready)
}

///|
test "gc metering: static, immediate and runtime sites are separated" {
  // struct.get (static 1); array.new_fixed typeidx=0 count=3 (3 + 3);
  // array.new typeidx=0 (runtime length).
  let plan = @gcprofile_legacy.gc_metering_plan(
    plan_module(b"\x00" + b"\xfb\x02\x00\x00" + b"\xfb\x08\x00\x03" + b"\xfb\x06\x00" + b"\x0b"),
  )
  assert_eq(plan.status, "planned-incomplete")
  assert_eq(plan.instruction_count, 3)
  assert_eq(plan.static_sites, 1)
  assert_eq(plan.immediate_sites, 1)
  assert_eq(plan.dynamic_sites, 1)
  assert_eq(plan.static_precharge_total, 7L)
  assert_false(plan.static_complete)
  assert_false(plan.receipt_ready)
  let get = plan.sites[0]
  assert_eq(get.checkpoint, "precharge")
  assert_eq(get.static_cost, Some(1L))
  let fixed = plan.sites[1]
  assert_eq(fixed.checkpoint, "precharge")
  assert_eq(fixed.units, Some(3L))
  assert_eq(fixed.static_cost, Some(6L))
  let dynamic = plan.sites[2]
  assert_eq(dynamic.checkpoint, "runtime-charge")
  assert_eq(dynamic.static_cost, None)
  assert_eq(dynamic.runtime_operand, Some("length"))
}

///|
test "gc metering: a static-only plan is complete but not a receipt" {
  let plan = @gcprofile_legacy.gc_metering_plan(
    plan_module(b"\x00" + b"\xfb\x02\x00\x00" + b"\xfb\x14\x6a" + b"\x0b"),
  )
  assert_eq(plan.status, "planned-static-complete")
  assert_eq(plan.dynamic_sites, 0)
  assert_true(plan.static_complete)
  assert_false(plan.receipt_ready)
  assert_eq(plan.static_precharge_total, 3L)
}

///|
test "gc metering: the analysis profile binds gc-cost-v1" {
  let plan = @gcprofile_legacy.gc_metering_plan_v1(
    plan_module(b"\x00" + b"\xfb\x14\x70" + b"\x1a" + b"\x0b"),
  )
  assert_eq(plan.profile_version, "gc-restricted-1")
  assert_eq(plan.cost_model, "gc-cost-v1")
  assert_eq(
    plan.cost_model_sha256,
    @gcprofile_legacy.gc_cost_model_report_v1().model_sha256,
  )
  assert_eq(plan.status, "planned-static-complete")
  assert_eq(plan.instruction_count, 1)
  assert_eq(plan.static_sites, 1)
  assert_eq(plan.static_precharge_total, 2L)
  assert_true(plan.static_complete)
  assert_false(plan.receipt_ready)
  assert_eq(plan.sites[0].name, "ref.test")
  assert_eq(plan.sites[0].source, "static")
  assert_eq(plan.sites[0].checkpoint, "precharge")
  assert_eq(
    plan.plan_sha256,
    @cert.sha256_hex(@utf8.encode(plan.canonical())),
  )
}

///|
test "gc metering: the analysis profile rejects other GC instructions" {
  let err = try
    @gcprofile_legacy.gc_metering_plan_v1(
      plan_module(b"\x00" + b"\xfb\x00\x00" + b"\x1a" + b"\x0b"),
    )
  catch {
    e => e
  } noraise {
    _ => abort("expected struct.new to be rejected")
  }
  match err {
    @wasm.LfError::Unsupported(message, _) => {
      assert_true(message.contains("struct.new"))
    }
    _ => abort("expected LfError::Unsupported")
  }
}

///|
test "gc metering: the plan digest is canonical and deterministic" {
  let plan = @gcprofile_legacy.gc_metering_plan(
    plan_module(b"\x00" + b"\xfb\x02\x00\x00" + b"\x0b"),
  )
  assert_eq(
    plan.plan_sha256,
    @cert.sha256_hex(@utf8.encode(plan.canonical())),
  )
  let again = @gcprofile_legacy.gc_metering_plan(
    plan_module(b"\x00" + b"\xfb\x02\x00\x00" + b"\x0b"),
  )
  assert_eq(again.plan_sha256, plan.plan_sha256)
  assert_eq(again.to_json(), plan.to_json())
}
