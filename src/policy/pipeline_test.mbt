///|
/// 端到端策略流水线测试：Pass 1–4 组合、ABI 追加、索引前缀不变。

///|
/// 统计导出名是否存在。
fn t_has_export(mod : @wasm.Module, name : String) -> Bool {
  for e in mod.exports {
    if e.name == name {
      return true
    }
  }
  false
}

///|
/// 构造带导入、内存、表与多种站点的测试模块。
fn t_pipeline_module() -> @wasm.Module {
  let types : Array[Bytes] = [t_func_type([], [])]
  let imports = [t_func_import("env", "foo", 0)]
  let body = t_body([
    t_ins(0x43, @wasm.Imm::F32Bits(0x3F800000)),
    t_ins(0x43, @wasm.Imm::F32Bits(0x40000000)),
    t_op(0x92), // f32.add
    t_op(0x1A), // drop
    t_i32(1),
    t_ins(0x40, @wasm.Imm::U32(0)), // memory.grow 0
    t_op(0x1A), // drop
    t_ins(0xD0, @wasm.Imm::RefType(0x70)), // ref.null funcref
    t_i32(1),
    t_ins(0xFC0F, @wasm.Imm::Idx(0)), // table.grow 0
    t_op(0x1A), // drop
    t_op(0x0F), // return
    t_op(0x0B),
  ])
  let passthrough : Array[(Int32, Bytes)] = [
    (@wasm.SEC_TABLE, b"\x01\x70\x00\x01"),
    (@wasm.SEC_MEMORY, b"\x01\x00\x01"),
  ]
  t_module_full(types, imports, [0], [body], passthrough, [], None)
}

///|
test "default pipeline appends ABI v2 and preserves original indices" {
  let mod = t_pipeline_module()
  let spec = @policy.PolicySpec::default_lfs2()
  let result = @policy.apply_policy_passes(
    mod,
    spec,
    @policy.PolicyBases::from_module(mod),
  )
  assert_eq(result.audit.imported_functions, 1)
  assert_eq(result.nan_inserts, 1)
  assert_eq(result.mem_rewrites, 1)
  assert_eq(result.tbl_rewrites, 1)
  assert_eq(result.stack_guarded, 1)
  assert_eq(result.appended_globals, 5)
  assert_eq(result.appended_functions, 9)
  assert_eq(result.appended_types, 9)
  assert_eq(result.enabled_passes.length(), 7)
  // 原函数索引与导出前缀不变
  assert_eq(result.rewritten.funcs.length(), 10)
  assert_eq(result.rewritten.funcs[0], 0)
  assert_eq(result.rewritten.exports.length(), 5)
  assert_true(t_has_export(result.rewritten, "__lf_status_reset"))
  assert_true(t_has_export(result.rewritten, "__lf_depth_get"))
  assert_true(t_has_export(result.rewritten, "__lf_depth_limit_set"))
  assert_true(t_has_export(result.rewritten, "__lf_mem_cap_set"))
  assert_true(t_has_export(result.rewritten, "__lf_tbl_cap_set"))
  assert_eq(result.rewritten.globals.length(), 5)
  let decoded = try t_roundtrip(result.rewritten) catch {
    e => abort("roundtrip failed: " + e.describe())
  } noraise {
    v => v
  }
  assert_eq(decoded.codes.length(), 10)
}

///|
test "existing export name collision is rejected" {
  let types : Array[Bytes] = [t_func_type([], [])]
  let body = t_body([t_op(0x0B)])
  let exports : Array[@wasm.Export] = [
    { name: "__lf_status_reset", kind: 0x00, index: 0, },
  ]
  let mod = t_module_full(types, [], [0], [body], [], exports, None)
  let err = try {
    let _ = @policy.apply_policy_passes(
      mod,
      @policy.PolicySpec::default_lfs2(),
      @policy.PolicyBases::from_module(mod),
    )
    abort("expected collision")
  } catch {
    e => e
  } noraise {
    v => v
  }
  match err {
    @policy.PolicyError::InvalidPolicy(msg) =>
      assert_true(msg.contains("__lf_status_reset"))
    _ => abort("wrong error variant")
  }
}

///|
test "strict sandbox rejects float modules before rewriting" {
  let mod = t_pipeline_module()
  let err = try {
    let _ = @policy.apply_policy_passes(
      mod,
      @policy.PolicySpec::strict_sandbox(),
      @policy.PolicyBases::from_module(mod),
    )
    abort("expected float rejection")
  } catch {
    e => e
  } noraise {
    v => v
  }
  match err {
    @policy.PolicyError::FloatForbidden(_) => ()
    _ => abort("wrong error variant")
  }
}

///|
test "leaf margins use the callee weight for direct pure-leaf calls" {
  let caller = t_body([t_ins(0x10, @wasm.Imm::Idx(1)), t_op(0x0B)])
  let callee = t_body([t_op(0x0B)])
  let bodies = [caller, callee]
  let weights = [1, 7]
  let margins = @policy.compute_leaf_margins(0, bodies, weights)
  assert_eq(margins[0], 7)
  assert_eq(margins[1], 0)
}

///|
test "apply_policy_bytes decodes, rewrites, and returns a module" {
  let mod = t_pipeline_module()
  let bytes = @wasm.encode_module(mod)
  let result = @policy.apply_policy_bytes(
    bytes,
    @policy.PolicySpec::default_lfs2(),
  )
  assert_eq(result.appended_functions, 9)
  let decoded = try t_roundtrip(result.rewritten) catch {
    e => abort("roundtrip failed: " + e.describe())
  } noraise {
    v => v
  }
  assert_eq(decoded.funcs.length(), 10)
}

///|
/// CV-09 回归：返回 GC 引用的函数在启用 stack_depth 时必须 fail-closed，不得静默跳过。
test "cv09: stack_depth fails closed on GC ref result functions" {
  let types : Array[Bytes] = [b"\x60\x00\x01\x63\x6e"]
  let body = t_body([t_ins(0xD0, @wasm.Imm::RefType(0x6E)), t_op(0x0B)])
  let mod = t_module_full(types, [], [0], [body], [], [], None)
  let spec : @policy.PolicySpec = {
    identity: {
      ..@policy.PolicySpec::disabled().identity,
      stack_depth: Some(@cost.StackDepthPolicy::{
        mode: @cost.StackLimitMode::UnitDepth,
        max_limit: 16,
        elide_leaf: false,
      }),
    },
  }
  let rejected = try {
    let _ = @policy.apply_policy_passes(
      mod,
      spec,
      @policy.PolicyBases::from_module(mod),
    )
    false
  } catch {
    @policy.PolicyError::UnsupportedFeature(_) => true
    _ => false
  } noraise {
    x => x
  }
  assert_true(rejected)
}
