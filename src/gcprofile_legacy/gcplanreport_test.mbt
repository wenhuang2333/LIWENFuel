///|
/// 已发布 GC 计量计划的读取与制品绑定测试（远期规划 §3.2 / §4.2）。

///|
fn planr_zero() -> String {
  "0000000000000000000000000000000000000000000000000000000000000000"
}

///|
/// 用计划自身的规范文本重算摘要，构造一份“内部自洽”的篡改计划。
fn planr_reseal(plan : @gcprofile_legacy.GcMeteringPlan) -> @gcprofile_legacy.GcMeteringPlan {
  {
    ..plan,
    plan_sha256: @cert.sha256_hex(@utf8.encode(plan.canonical())),
  }
}

///|
/// 一份含静态、立即数与运行期站点的三站点计划。
fn planr_mixed_module() -> Bytes {
  plan_module(
    b"\x00" + b"\xfb\x02\x00\x00" + b"\xfb\x08\x00\x03" + b"\xfb\x06\x00" + b"\x0b",
  )
}

///|
test "gc plan report: a published plan round-trips and verifies" {
  let bytes = planr_mixed_module()
  let plan = @gcprofile_legacy.gc_metering_plan(bytes)
  let text = plan.to_json()
  let parsed = @gcprofile_legacy.parse_gc_metering_plan(text)
  assert_eq(parsed.plan_sha256, plan.plan_sha256)
  assert_eq(parsed.module_sha256, plan.module_sha256)
  assert_eq(parsed.sites.length(), 3)
  assert_eq(parsed.sites[1].units, Some(3L))
  assert_eq(parsed.sites[2].runtime_operand, Some("length"))
  let check = @gcprofile_legacy.gc_plan_report_check(bytes, text)
  assert_eq(check.status, "verified")
  assert_eq(check.mismatches.length(), 0)
  assert_eq(check.plan_sha256, plan.plan_sha256)
  assert_eq(check.expected_sites, 3)
  assert_eq(check.actual_sites, 3)
}

///|
test "gc plan report: a stale plan digest is reported" {
  let bytes = planr_mixed_module()
  let plan = @gcprofile_legacy.gc_metering_plan(bytes)
  let tampered = { ..plan, plan_sha256: planr_zero() }
  let check = @gcprofile_legacy.gc_plan_report_check(bytes, tampered.to_json())
  assert_eq(check.status, "mismatch")
  assert_eq(check.mismatches[0].field, "plan_sha256")
  assert_eq(check.mismatches[0].expected, planr_zero())
  assert_eq(check.plan_sha256, plan.plan_sha256)
}

///|
test "gc plan report: a plan bound to another module is reported" {
  let bytes = planr_mixed_module()
  let plan = @gcprofile_legacy.gc_metering_plan(bytes)
  let resealed = planr_reseal({ ..plan, module_sha256: planr_zero() })
  let check = @gcprofile_legacy.gc_plan_report_check(bytes, resealed.to_json())
  assert_eq(check.status, "mismatch")
  assert_eq(check.mismatches[0].field, "module_sha256")
  assert_eq(check.mismatches[0].expected, planr_zero())
  assert_eq(check.mismatches[0].actual, plan.module_sha256)
}

///|
test "gc plan report: cost model and profile drift are reported" {
  let bytes = planr_mixed_module()
  let plan = @gcprofile_legacy.gc_metering_plan(bytes)
  let cost_sha = planr_reseal({ ..plan, cost_model_sha256: planr_zero() })
  let cost_sha_check = @gcprofile_legacy.gc_plan_report_check(bytes, cost_sha.to_json())
  assert_eq(cost_sha_check.status, "mismatch")
  assert_eq(cost_sha_check.mismatches[0].field, "cost_model_sha256")
  let cost_id = planr_reseal({ ..plan, cost_model: "gc-cost-v1" })
  let cost_id_check = @gcprofile_legacy.gc_plan_report_check(bytes, cost_id.to_json())
  assert_eq(cost_id_check.status, "mismatch")
  assert_eq(cost_id_check.mismatches[0].field, "cost_model")
  let profile = planr_reseal({ ..plan, profile_version: "gc-restricted-1" })
  let profile_check = @gcprofile_legacy.gc_plan_report_check(bytes, profile.to_json())
  assert_eq(profile_check.status, "mismatch")
  assert_eq(profile_check.mismatches[0].field, "profile_version")
}

///|
test "gc plan report: instruction count and receipt flag are reported" {
  let bytes = planr_mixed_module()
  let plan = @gcprofile_legacy.gc_metering_plan(bytes)
  let count = { ..plan, instruction_count: plan.instruction_count + 1 }
  let count_check = @gcprofile_legacy.gc_plan_report_check(bytes, count.to_json())
  assert_eq(count_check.status, "mismatch")
  assert_eq(count_check.mismatches[0].field, "instruction_count")
  let receipt = { ..plan, receipt_ready: true }
  let receipt_check = @gcprofile_legacy.gc_plan_report_check(bytes, receipt.to_json())
  assert_eq(receipt_check.status, "mismatch")
  assert_eq(receipt_check.mismatches[0].field, "receipt_ready")
}

///|
test "gc plan report: malformed reports are refused" {
  let err = try @gcprofile_legacy.parse_gc_metering_plan("{}") catch {
    e => e
  } noraise {
    _ => abort("expected a malformed-plan error")
  }
  match err {
    @wasm.LfError::Malformed(_, _) => ()
    _ => abort("expected LfError::Malformed")
  }
  let bytes = planr_mixed_module()
  let plan = @gcprofile_legacy.gc_metering_plan(bytes)
  let extra = plan.to_json().replace(
    old="{\n",
    new="{\n  \"extra\": 1,\n",
  )
  let err2 = try @gcprofile_legacy.parse_gc_metering_plan(extra) catch {
    e => e
  } noraise {
    _ => abort("expected an unknown-field error")
  }
  match err2 {
    @wasm.LfError::Malformed(_, _) => ()
    _ => abort("expected LfError::Malformed")
  }
}

///|
test "gc plan report: an unsupported schema is refused" {
  let bytes = planr_mixed_module()
  let plan = @gcprofile_legacy.gc_metering_plan(bytes)
  let text = plan.to_json().replace(
    old="gc-metering-plan-v1",
    new="gc-metering-plan-v2",
  )
  let err = try @gcprofile_legacy.parse_gc_metering_plan(text) catch {
    e => e
  } noraise {
    _ => abort("expected an unsupported-schema error")
  }
  match err {
    @wasm.LfError::Unsupported(_, _) => ()
    _ => abort("expected LfError::Unsupported")
  }
}
