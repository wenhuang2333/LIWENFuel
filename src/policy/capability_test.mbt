///|
/// Pass 1 导入能力门禁测试。
///
/// 每条用例都对应一种 fail-closed 拒绝条件；最后一个用例验证摘要的
/// 确定性与敏感性。

///|
/// 默认确定性策略：只打开非确定性导入拒绝。
fn t_det_default() -> @cost.DeterminismPolicy {
  {
    canonicalize_nan: false,
    reject_nondet_imports: true,
    reject_mutable_imported_globals: false,
    forbid_floats: false,
  }
}

///|
/// 宽松能力策略。
fn t_cap_default() -> @cost.CapabilityPolicy {
  {
    allow_modules: [],
    deny_modules: [],
    deny_patterns: [],
    max_imported_functions: 1024,
    forbid_start_function: false,
    forbid_mutable_imported_globals: false,
  }
}

///|
/// 只含导入的模块。
fn t_import_module(
  imports : Array[@wasm.Import],
  start : Int32?,
) -> @wasm.Module {
  let types : Array[Bytes] = [t_func_type([], [])]
  t_module_full(types, imports, [], [], [], [], start)
}

///|
/// 审计失败时返回错误，成功返回 `None`。
fn t_audit_error(
  mod : @wasm.Module,
  cap : @cost.CapabilityPolicy,
  det : @cost.DeterminismPolicy,
) -> @policy.PolicyError? {
  try {
    let _ = @policy.audit_capability(mod, Some(cap), Some(det))
    None
  } catch {
    e => Some(e)
  } noraise {
    v => v
  }
}

///|
test "allowed import module passes" {
  let imports = [t_func_import("env", "foo", 0)]
  let mod = t_import_module(imports, None)
  let cap : @cost.CapabilityPolicy = {
    allow_modules: ["env"],
    deny_modules: [],
    deny_patterns: [],
    max_imported_functions: 8,
    forbid_start_function: true,
    forbid_mutable_imported_globals: true,
  }
  let result = @policy.audit_capability(mod, Some(cap), Some(t_det_default()))
  assert_eq(result.imported_functions, 1)
  assert_eq(result.capability_digest.length(), 64)
}

///|
test "allow list rejects other modules" {
  let imports = [t_func_import("other", "foo", 0)]
  let mod = t_import_module(imports, None)
  let cap : @cost.CapabilityPolicy = {
    allow_modules: ["env"],
    deny_modules: [],
    deny_patterns: [],
    max_imported_functions: 8,
    forbid_start_function: false,
    forbid_mutable_imported_globals: false,
  }
  let err = t_audit_error(mod, cap, t_det_default())
  match err {
    Some(@policy.PolicyError::CapabilityDenied(msg)) =>
      assert_true(msg.contains("allow_modules"))
    _ => abort("expected capability denial")
  }
}

///|
test "deny_modules rejects exact module" {
  let imports = [t_func_import("wasi_snapshot_preview1", "proc_exit", 0)]
  let mod = t_import_module(imports, None)
  let cap : @cost.CapabilityPolicy = {
    allow_modules: [],
    deny_modules: ["wasi_snapshot_preview1"],
    deny_patterns: [],
    max_imported_functions: 1024,
    forbid_start_function: false,
    forbid_mutable_imported_globals: false,
  }
  let err = t_audit_error(mod, cap, t_det_default())
  match err {
    Some(@policy.PolicyError::CapabilityDenied(msg)) =>
      assert_true(msg.contains("denied"))
    _ => abort("expected capability denial")
  }
}

///|
test "deny_patterns supports trailing star" {
  let imports = [t_func_import("env", "clock_time_get", 0)]
  let mod = t_import_module(imports, None)
  let cap : @cost.CapabilityPolicy = {
    allow_modules: [],
    deny_modules: [],
    deny_patterns: ["clock_*"],
    max_imported_functions: 1024,
    forbid_start_function: false,
    forbid_mutable_imported_globals: false,
  }
  let err = t_audit_error(mod, cap, t_det_default())
  match err {
    Some(@policy.PolicyError::CapabilityDenied(msg)) =>
      assert_true(msg.contains("deny_patterns"))
    _ => abort("expected capability denial")
  }
}

///|
test "default non-deterministic import patterns reject random_get" {
  let imports = [t_func_import("wasi_snapshot_preview1", "random_get", 0)]
  let mod = t_import_module(imports, None)
  let err = t_audit_error(mod, t_cap_default(), t_det_default())
  match err {
    Some(@policy.PolicyError::CapabilityDenied(msg)) =>
      assert_true(msg.contains("non-deterministic"))
    _ => abort("expected capability denial")
  }
}

///|
test "mutable imported global is rejected" {
  let imports = [t_mut_global_import("env", "state")]
  let mod = t_import_module(imports, None)
  let cap : @cost.CapabilityPolicy = {
    allow_modules: [],
    deny_modules: [],
    deny_patterns: [],
    max_imported_functions: 1024,
    forbid_start_function: false,
    forbid_mutable_imported_globals: true,
  }
  let err = t_audit_error(mod, cap, t_det_default())
  match err {
    Some(@policy.PolicyError::CapabilityDenied(msg)) =>
      assert_true(msg.contains("mutable imported global"))
    _ => abort("expected capability denial")
  }
}

///|
test "start function is rejected when forbidden" {
  let imports : Array[@wasm.Import] = []
  let mod = t_import_module(imports, Some(0))
  let cap : @cost.CapabilityPolicy = {
    allow_modules: [],
    deny_modules: [],
    deny_patterns: [],
    max_imported_functions: 1024,
    forbid_start_function: true,
    forbid_mutable_imported_globals: false,
  }
  let err = t_audit_error(mod, cap, t_det_default())
  match err {
    Some(@policy.PolicyError::CapabilityDenied(msg)) =>
      assert_true(msg.contains("start"))
    _ => abort("expected capability denial")
  }
}

///|
test "imported function count limit is enforced" {
  let imports = [t_func_import("env", "a", 0), t_func_import("env", "b", 0)]
  let mod = t_import_module(imports, None)
  let cap : @cost.CapabilityPolicy = {
    allow_modules: [],
    deny_modules: [],
    deny_patterns: [],
    max_imported_functions: 1,
    forbid_start_function: false,
    forbid_mutable_imported_globals: false,
  }
  let err = t_audit_error(mod, cap, t_det_default())
  match err {
    Some(@policy.PolicyError::CapabilityDenied(msg)) =>
      assert_true(msg.contains("max_imported_functions"))
    _ => abort("expected capability denial")
  }
}

///|
test "forbid_floats rejects any float opcode" {
  let body = t_body([t_i32(1), t_op(0x92), t_op(0x0B)])
  let types : Array[Bytes] = [t_func_type([], [])]
  let mod = t_module(types, [0], [body])
  let det : @cost.DeterminismPolicy = {
    canonicalize_nan: false,
    reject_nondet_imports: false,
    reject_mutable_imported_globals: false,
    forbid_floats: true,
  }
  let err = t_audit_error(mod, t_cap_default(), det)
  match err {
    Some(@policy.PolicyError::FloatForbidden(msg)) =>
      assert_true(msg.contains("f32.add"))
    _ => abort("expected float rejection")
  }
}

///|
test "capability digest is deterministic and import-sensitive" {
  let mod_a = t_import_module([t_func_import("env", "foo", 0)], None)
  let mod_b = t_import_module([t_func_import("env", "bar", 0)], None)
  let ra = @policy.audit_capability(
    mod_a,
    Some(t_cap_default()),
    Some(t_det_default()),
  )
  let rb = @policy.audit_capability(
    mod_a,
    Some(t_cap_default()),
    Some(t_det_default()),
  )
  let rc = @policy.audit_capability(
    mod_b,
    Some(t_cap_default()),
    Some(t_det_default()),
  )
  assert_eq(ra.capability_digest, rb.capability_digest)
  assert_true(ra.capability_digest != rc.capability_digest)
  assert_eq(ra.imports.length(), 1)
  assert_true(ra.imports[0].contains("env::foo"))
}

///|
test "no policy means no capability restrictions" {
  let imports = [t_func_import("anything", "goes", 0)]
  let mod = t_import_module(imports, Some(0))
  let result = @policy.audit_capability(mod, None, None)
  assert_eq(result.imported_functions, 1)
  assert_true(result.has_start)
}
