///|
/// `src/web_abi` 的黑盒测试：Base64、治理、验证、bound-v2 与六种攻击。

///|
/// 测试专用错误。
pub(all) suberror WaTestError {
  WaTestError(String)
}

///|
/// 解析 JSON 对象。
fn wa_obj(text : String) -> Map[String, @json.Json] raise {
  match @json.parse(text, reject_duplicate_keys=true) {
    @json.Object(m) => m
    _ => raise WaTestError("not an object")
  }
}

///|
/// 取字符串字段。
fn wa_str(m : Map[String, @json.Json], key : String) -> String raise {
  match m.get(key) {
    Some(@json.String(s)) => s
    _ => raise WaTestError("missing string field: " + key)
  }
}

///|
/// 取布尔字段。
fn wa_bool(m : Map[String, @json.Json], key : String) -> Bool raise {
  match m.get(key) {
    Some(@json.True) => true
    Some(@json.False) => false
    _ => raise WaTestError("missing bool field: " + key)
  }
}

///|
/// 取对象字段。
fn wa_obj_field(
  m : Map[String, @json.Json],
  key : String,
) -> Map[String, @json.Json] raise {
  match m.get(key) {
    Some(@json.Object(v)) => v
    _ => raise WaTestError("missing object field: " + key)
  }
}

///|
/// 解析顶层 JSON 数组。
fn wa_json_array(text : String) -> Array[@json.Json] raise {
  match @json.parse(text, reject_duplicate_keys=true) {
    @json.Array(a) => a
    _ => raise WaTestError("not an array")
  }
}

///|
/// 取数组字段。
fn wa_arr(m : Map[String, @json.Json], key : String) -> Array[@json.Json] raise {
  match m.get(key) {
    Some(@json.Array(v)) => v
    _ => raise WaTestError("missing array field: " + key)
  }
}

///|
test "web_abi base64 round-trips arbitrary bytes" {
  let bytes = Bytes::from_array([
    0x00, 0x01, 0x02, 0x7F, 0x80, 0xFF, 0x61, 0x73, 0x6D, 0x2F, 0x2B, 0x3D,
  ])
  let text = @web_abi.base64_encode(bytes)
  let back = match @web_abi.base64_decode(text) {
    Some(b) => b
    None => abort("base64 decode failed")
  }
  assert_eq(back, bytes)
  assert_eq(@web_abi.base64_encode(b""), "")
}

///|
test "web_demo_samples exposes four decodable modules" {
  let samples = wa_json_array(@web_abi.web_demo_samples()) catch {
    _ => abort("samples are not a JSON array")
  }
  assert_eq(samples.length(), 4)
  for sample in samples {
    let m = match sample {
      @json.Object(m) => m
      _ => abort("sample is not an object")
    }
    let b64 = wa_str(m, "wasm_base64") catch { _ => abort("missing base64") }
    assert_true(@web_abi.base64_decode(b64) is Some(_))
    let _ = wa_str(m, "policy_json") catch { _ => abort("missing policy") }
  }
}

///|
test "web_govern then web_verify_v2 is green on sandbox_all" {
  let samples = wa_json_array(@web_abi.web_demo_samples()) catch {
    _ => abort("samples are not a JSON array")
  }
  let sandbox = match samples[0] {
    @json.Object(m) => m
    _ => abort("sample is not an object")
  }
  let orig_b64 = wa_str(sandbox, "wasm_base64") catch { _ => abort("no b64") }
  let policy = wa_str(sandbox, "policy_json") catch { _ => abort("no policy") }
  let gtext = @web_abi.web_govern(orig_b64, policy)
  let governed = wa_obj(gtext) catch {
    _ => abort("govern output is not an object")
  }
  assert_true(wa_bool(governed, "ok") catch { _ => false })
  let initial = wa_obj_field(governed, "verify_initial") catch {
    _ => abort("no verify_initial")
  }
  assert_true(wa_bool(initial, "ok") catch { _ => false })
  let governed_b64 = wa_str(governed, "governed_base64") catch {
    _ => abort("no governed bytes")
  }
  let witness = wa_str(governed, "opt_witness") catch {
    _ => abort("no witness")
  }
  let verified = wa_obj(
    @web_abi.web_verify_v2(governed_b64, orig_b64, policy, witness),
  ) catch {
    _ => abort("verify output is not an object")
  }
  assert_true(wa_bool(verified, "ok") catch { _ => false })
  assert_eq(wa_str(verified, "level") catch { _ => "" }, "original-bound")
}

///|
test "all six tamper attacks are caught with their expected codes" {
  let samples = wa_json_array(@web_abi.web_demo_samples()) catch {
    _ => abort("samples are not a JSON array")
  }
  let sandbox = match samples[0] {
    @json.Object(m) => m
    _ => abort("sample is not an object")
  }
  let orig_b64 = wa_str(sandbox, "wasm_base64") catch { _ => abort("no b64") }
  let policy = wa_str(sandbox, "policy_json") catch { _ => abort("no policy") }
  let governed = wa_obj(@web_abi.web_govern(orig_b64, policy)) catch {
    _ => abort("govern output is not an object")
  }
  let governed_b64 = wa_str(governed, "governed_base64") catch {
    _ => abort("no governed bytes")
  }
  let witness = wa_str(governed, "opt_witness") catch {
    _ => abort("no witness")
  }
  let attacks = [
    ("delete_charge", "VF-202"),
    ("forge_witness", "VF-402"),
    ("inflate_mem_cap", "VF-101"),
    ("delete_nan_canon", "VF-701"),
    ("delete_stack_epilogue", "VF-504"),
    ("tamper_guest_instr", "VF-301"),
  ]
  for (attack, expected) in attacks {
    let tampered = wa_obj(
      @web_abi.web_tamper_mutate(governed_b64, witness, attack),
    ) catch {
      _ => abort("tamper output is not an object for " + attack)
    }
    assert_true(wa_bool(tampered, "ok") catch { _ => false })
    let tampered_b64 = wa_str(tampered, "tampered_base64") catch {
      _ => abort("no tampered bytes for " + attack)
    }
    let tampered_witness = wa_str(tampered, "tampered_witness_json") catch {
      _ => ""
    }
    let report_text = @web_abi.web_verify_v2(
      tampered_b64, orig_b64, policy, tampered_witness,
    )
    let report = wa_obj(report_text) catch {
      _ => abort("verify output is not an object for " + attack)
    }
    assert_true(!(wa_bool(report, "ok") catch { _ => false }))
    let violations = wa_arr(report, "violations") catch {
      _ => abort("no violations for " + attack)
    }
    let mut hit = false
    for v in violations {
      match v {
        @json.Object(vm) =>
          match vm.get("code") {
            Some(@json.String(code)) => if code == expected { hit = true }
            _ => ()
          }
        _ => ()
      }
    }
    if !hit {
      abort(attack + " did not produce " + expected + ": " + report_text)
    }
  }
}

///|
test "web_bound_v2 reports a bounded affine loop" {
  let samples = wa_json_array(@web_abi.web_demo_samples()) catch {
    _ => abort("samples are not a JSON array")
  }
  let affine = match samples[1] {
    @json.Object(m) => m
    _ => abort("sample is not an object")
  }
  let b64 = wa_str(affine, "wasm_base64") catch { _ => abort("no b64") }
  let report = wa_obj(
    @web_abi.web_bound_v2(
      b64, "process", "[{\"param_idx\":0,\"min\":0,\"max\":1024}]",
    ),
  ) catch {
    _ => abort("bound output is not an object")
  }
  assert_eq(wa_str(report, "schema_version") catch { _ => "" }, "bound-v2")
  assert_eq(wa_str(report, "status") catch { _ => "" }, "bounded")
}

///|
/// `branch_loop_opt` 必须产生真实的优化收益，而不是只出现在样例列表里：
/// 计费点至少下降 35%、登记循环体合并区域、叶栈与 NaN 各至少消除 1 处。
test "branch_loop_opt demonstrates real opt-v1 savings" {
  let samples = wa_json_array(@web_abi.web_demo_samples()) catch {
    _ => abort("samples are not a JSON array")
  }
  let opt = match samples[3] {
    @json.Object(m) => m
    _ => abort("sample is not an object")
  }
  let orig_b64 = wa_str(opt, "wasm_base64") catch { _ => abort("no b64") }
  let policy = wa_str(opt, "policy_json") catch { _ => abort("no policy") }
  let governed = wa_obj(@web_abi.web_govern(orig_b64, policy)) catch {
    _ => abort("govern output is not an object")
  }
  let initial = wa_obj_field(governed, "verify_initial") catch {
    _ => abort("no verify_initial")
  }
  assert_true(wa_bool(initial, "ok") catch { _ => false })
  let stats = wa_obj_field(governed, "stats") catch { _ => abort("no stats") }
  let before = match stats.get("orig_charge_points") {
    Some(@json.Number(before, ..)) => before
    _ => abort("no orig_charge_points")
  }
  let after = match stats.get("opt_charge_points") {
    Some(@json.Number(after, ..)) => after
    _ => abort("no opt_charge_points")
  }
  assert_true(after < before)
  // 严格检查 >= 35% 的下降（整数运算避免浮点误差）。
  assert_true((before - after) * 100 >= before * 35)
  let regions = match stats.get("coalesced_regions") {
    Some(@json.Number(n, ..)) => n
    _ => abort("no coalesced_regions")
  }
  assert_true(regions >= 1)
  let elided_leaf = match stats.get("elided_leaf_funcs") {
    Some(@json.Number(n, ..)) => n
    _ => abort("no elided_leaf_funcs")
  }
  assert_true(elided_leaf >= 1)
  let elided_nan = match stats.get("elided_nan_sites") {
    Some(@json.Number(n, ..)) => n
    _ => abort("no elided_nan_sites")
  }
  assert_true(elided_nan >= 1)
}

///|
test "CM-29 base64_decode enforces RFC 4648 padding and zero pad bits" {
  assert_eq(@web_abi.base64_decode("YQ=="), Some(b"a"))
  assert_eq(@web_abi.base64_decode("AA"), None)
  assert_eq(@web_abi.base64_decode("===="), None)
  assert_eq(@web_abi.base64_decode("AB=="), None)
}

///|
test "CM-29 web_bound_v2 rejects unknown and duplicate alias param keys" {
  let samples = wa_json_array(@web_abi.web_demo_samples()) catch {
    _ => abort("samples are not a JSON array")
  }
  let affine = match samples[1] {
    @json.Object(m) => m
    _ => abort("sample is not an object")
  }
  let b64 = wa_str(affine, "wasm_base64") catch { _ => abort("no b64") }
  let unk = wa_obj(
    @web_abi.web_bound_v2(
      b64, "process", "[{\"param_idx\":0,\"min\":0,\"max\":1,\"extra\":1}]",
    ),
  ) catch {
    _ => abort("bound output is not an object")
  }
  assert_false(wa_bool(unk, "ok") catch { _ => true })
  let dup = wa_obj(
    @web_abi.web_bound_v2(
      b64, "process", "[{\"param_idx\":0,\"idx\":0,\"min\":0,\"max\":1}]",
    ),
  ) catch {
    _ => abort("bound output is not an object")
  }
  assert_false(wa_bool(dup, "ok") catch { _ => true })
}
