///|
/// `bound-v2` 报告序列化、解析与无损大整数测试。

///|
fn bounded_sample() -> @wcet.BoundV2Report raise @wcet.WcetError {
  let body = wc_inc_loop_body(i32c(1), 0, i32c(10), 0x49)
  @wcet.analyze_bound_v2(wc_single_function([], body), "run", [])
}

///|
test "bound-v2 JSON round-trips a bounded report" {
  let r = bounded_sample()
  let text = @wcet.encode_bound_v2_json(r)
  assert_true(text.contains("\"schema_version\": \"bound-v2\""))
  assert_true(text.contains("\"export\": \"run\""))
  assert_true(text.contains("\"status\": \"bounded\""))
  assert_true(text.contains("\"host_work\": \"excluded\""))
  let back = @wcet.parse_bound_v2_json(text)
  assert_eq(back.status, "bounded")
  assert_eq(back.export_name, "run")
  assert_eq(back.orig_sha256, r.orig_sha256)
  assert_eq(back.fuel_poly, r.fuel_poly)
  assert_eq(back.fuel_upper, r.fuel_upper)
  assert_eq(back.max_depth, r.max_depth)
  assert_eq(back.max_mem_pages, r.max_mem_pages)
  assert_eq(back.loop_proofs.length(), 1)
  assert_eq(
    @wcet.format_poly(back.loop_proofs[0].iter_poly),
    @wcet.format_poly(r.loop_proofs[0].iter_poly),
  )
  assert_eq(@wcet.encode_bound_v2_json(back), text)
}

///|
test "bound-v2 JSON round-trips an unbounded explanation" {
  let body = wc_param_inc_loop_body(0, i32c(1), 0x49)
  let bytes = wc_module(
    [wc_func_type([0x7F], [])],
    [0],
    -1,
    [{ name: "run", kind: 0, index: 0, }],
    [body],
  )
  let r = @wcet.analyze_bound_v2(bytes, "run", [])
  assert_eq(r.status, "unbounded")
  let text = @wcet.encode_bound_v2_json(r)
  let back = @wcet.parse_bound_v2_json(text)
  assert_eq(back.status, "unbounded")
  assert_eq(back.fuel_poly, None)
  let orig = must_explanation(r)
  let parsed = match back.explanation {
    Some(e) => e
    None => abort("expected explanation after round-trip")
  }
  assert_eq(parsed.reason_code, "LOOP_WRAPAROUND_UNPROVEN")
  assert_eq(parsed.detail, orig.detail)
  assert_eq(parsed.suggestion, orig.suggestion)
  assert_eq(parsed.location.func_index, orig.location.func_index)
  assert_eq(@wcet.encode_bound_v2_json(back), text)
}

///|
test "bound-v2 JSON preserves integers above 2^53" {
  let big = 9007199254740993L
  let r : @wcet.BoundV2Report = {
    schema_version: @wcet.BOUND_V2_SCHEMA,
    export_name: "run",
    orig_sha256: "0000000000000000000000000000000000000000000000000000000000000000",
    status: "bounded",
    fuel_poly: Some("0"),
    fuel_upper: Some(big),
    max_depth: Some(1),
    max_mem_pages: Some(big),
    param_constraints: [],
    loop_proofs: [],
    explanation: None,
  }
  let text = @wcet.encode_bound_v2_json(r)
  let back = @wcet.parse_bound_v2_json(text)
  assert_eq(back.fuel_upper, Some(big))
  assert_eq(back.max_mem_pages, Some(big))
}

///|
test "bound-v2 parser rejects unknown schema" {
  let kind = try {
    let _ = @wcet.parse_bound_v2_json("{\"schema_version\": \"nope\"}")
    "none"
  } catch {
    @wcet.WcetError::WcetJson(_) => "WcetJson"
    _ => "other"
  } noraise {
    x => x
  }
  assert_eq(kind, "WcetJson")
}

///|
test "d7: bound-v2 parser rejects non-excluded host_work" {
  let bad = "{\"schema_version\":\"bound-v2\",\"export\":\"run\",\"orig_sha256\":\"0000000000000000000000000000000000000000000000000000000000000000\",\"status\":\"bounded\",\"host_work\":\"included\",\"fuel_poly\":\"0\",\"fuel_upper\":0,\"max_depth\":0,\"max_mem_pages\":0,\"param_constraints\":[],\"loop_proofs\":[],\"explanation\":null}"
  let rejected = try {
    let _ = @wcet.parse_bound_v2_json(bad)
    false
  } catch {
    @wcet.WcetError::WcetJson(_) => true
    _ => false
  } noraise {
    x => x
  }
  assert_true(rejected)
}
