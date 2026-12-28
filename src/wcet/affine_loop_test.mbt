///|
/// 仿射循环四条件证明测试：形状、精确/符号迭代次数、回绕攻击与 fail-closed。

///|
fn affine_report(
  bytes : Bytes,
  params : Array[@wcet.ParamConstraint],
) -> @wcet.BoundV2Report raise @wcet.WcetError {
  @wcet.analyze_bound_v2(bytes, "run", params)
}

///|
fn must_fuel(r : @wcet.BoundV2Report) -> Int64 {
  match r.fuel_upper {
    Some(v) => v
    None => abort("expected a numeric fuel upper bound")
  }
}

///|
fn must_explanation(r : @wcet.BoundV2Report) -> @wcet.UnboundedExplanation {
  match r.explanation {
    Some(e) => e
    None => abort("expected an unbounded explanation")
  }
}

///|
fn single_loop_report(
  body : Array[Byte],
) -> @wcet.BoundV2Report raise @wcet.WcetError {
  affine_report(wc_single_function([], body), [])
}

///|
test "affine increment lt_u unit step has exact constant trip count" {
  let body = wc_inc_loop_body(i32c(1), 0, i32c(10), 0x49)
  let r = single_loop_report(body)
  assert_eq(r.status, "bounded")
  assert_eq(r.loop_proofs.length(), 1)
  let p = r.loop_proofs[0]
  assert_eq(p.step, 1L)
  assert_true(p.is_increment)
  assert_eq(p.cmp_op, "lt_u32")
  assert_eq(@wcet.format_poly(p.iter_poly), "10")
  assert_eq(must_fuel(r), wc_expected_loop_fuel(body, 10L, false))
  assert_eq(r.max_depth, Some(1))
  assert_eq(r.max_mem_pages, Some(0L))
}

///|
test "affine increment supports non-unit step and le_u" {
  let body4 = wc_inc_loop_body(i32c(4), 0, i32c(10), 0x49)
  let r4 = single_loop_report(body4)
  assert_eq(r4.status, "bounded")
  assert_eq(@wcet.format_poly(r4.loop_proofs[0].iter_poly), "3")
  assert_eq(must_fuel(r4), wc_expected_loop_fuel(body4, 3L, false))
  let body_le = wc_inc_loop_body(i32c(4), 0, i32c(9), 0x4D)
  let r_le = single_loop_report(body_le)
  assert_eq(r_le.status, "bounded")
  assert_eq(r_le.loop_proofs[0].cmp_op, "le_u32")
  assert_eq(@wcet.format_poly(r_le.loop_proofs[0].iter_poly), "3")
  assert_eq(must_fuel(r_le), wc_expected_loop_fuel(body_le, 3L, false))
}

///|
test "affine increment supports signed comparison" {
  let body = wc_inc_loop_body(i32c(1), 0, i32c(10), 0x48)
  let r = single_loop_report(body)
  assert_eq(r.status, "bounded")
  assert_eq(r.loop_proofs[0].cmp_op, "lt_s32")
  assert_eq(must_fuel(r), wc_expected_loop_fuel(body, 10L, false))
}

///|
test "affine countdown to zero with br_if has exact trip count" {
  let body = wc_body_one_i32(
    wc_cat([
      i32c(10),
      lset(0),
      [0x03, 0x40],
      lget(0),
      i32c(1),
      op(0x6B),
      lset(0),
      lget(0),
      brif(0),
      [0x0B, 0x0B],
    ]),
  )
  let r = single_loop_report(body)
  assert_eq(r.status, "bounded")
  let p = r.loop_proofs[0]
  assert_false(p.is_increment)
  assert_eq(p.cmp_op, "ne_i32")
  assert_eq(@wcet.format_poly(p.iter_poly), "10")
  assert_eq(must_fuel(r), wc_expected_loop_fuel(body, 10L, false))
}

///|
test "affine countdown with gt_u and step two" {
  let body = wc_body_one_i32(
    wc_cat([
      i32c(10),
      lset(0),
      [0x03, 0x40],
      lget(0),
      i32c(2),
      op(0x6B),
      lset(0),
      lget(0),
      i32c(0),
      op(0x4B),
      brif(0),
      [0x0B, 0x0B],
    ]),
  )
  let r = single_loop_report(body)
  assert_eq(r.status, "bounded")
  assert_eq(r.loop_proofs[0].cmp_op, "gt_u32")
  assert_eq(@wcet.format_poly(r.loop_proofs[0].iter_poly), "5")
  assert_eq(must_fuel(r), wc_expected_loop_fuel(body, 5L, false))
}

///|
test "affine i64 loop reports 64-bit comparison" {
  let body = wc_body_locals(
    [(1, 0x7E)],
    wc_cat([
      i64c(0L),
      lset(0),
      [0x03, 0x40],
      lget(0),
      i64c(1L),
      op(0x7C),
      lset(0),
      lget(0),
      i64c(10L),
      op(0x54),
      brif(0),
      [0x0B, 0x0B],
    ]),
  )
  let bytes = wc_module(
    [wc_func_type([], [])],
    [0],
    -1,
    [{ name: "run", kind: 0, index: 0, }],
    [body],
  )
  let r = affine_report(bytes, [])
  assert_eq(r.status, "bounded")
  assert_eq(r.loop_proofs[0].cmp_op, "lt_u64")
  assert_eq(@wcet.format_poly(r.loop_proofs[0].iter_poly), "10")
}

///|
test "affine top-tested loop counts the extra header iteration" {
  let body = wc_body_one_i32(
    wc_cat([
      i32c(0),
      lset(0),
      [0x02, 0x40, 0x03, 0x40],
      lget(0),
      i32c(10),
      op(0x4F),
      brif(1),
      lget(0),
      i32c(1),
      op(0x6A),
      lset(0),
      br(0),
      [0x0B, 0x0B, 0x0B],
    ]),
  )
  let r = single_loop_report(body)
  assert_eq(r.status, "bounded")
  assert_eq(r.loop_proofs[0].cmp_op, "ge_u32")
  assert_eq(must_fuel(r), wc_expected_loop_fuel(body, 10L, true))
}

///|
test "affine parameter bound requires a domain and suggests --param" {
  let body = wc_param_inc_loop_body(0, i32c(1), 0x49)
  let bytes = wc_module(
    [wc_func_type([0x7F], [])],
    [0],
    -1,
    [{ name: "run", kind: 0, index: 0, }],
    [body],
  )
  let denied = affine_report(bytes, [])
  assert_eq(denied.status, "unbounded")
  let e = must_explanation(denied)
  assert_eq(e.reason_code, "LOOP_WRAPAROUND_UNPROVEN")
  assert_true(e.suggestion.contains("--param"))
  let allowed = affine_report(bytes, [{ param_idx: 0, min: 0L, max: 1000L, }])
  assert_eq(allowed.status, "bounded")
  assert_eq(
    @wcet.format_poly(allowed.loop_proofs[0].iter_poly),
    "ceil_div(p0, 1)",
  )
  assert_eq(must_fuel(allowed), wc_expected_loop_fuel(body, 1000L, false))
}

///|
test "affine le_u at u32 max is rejected even with a domain" {
  let body = wc_param_inc_loop_body(0, i32c(1), 0x4D)
  let bytes = wc_module(
    [wc_func_type([0x7F], [])],
    [0],
    -1,
    [{ name: "run", kind: 0, index: 0, }],
    [body],
  )
  let r = affine_report(bytes, [{ param_idx: 0, min: 0L, max: 4294967295L, }])
  assert_eq(r.status, "unbounded")
  assert_eq(must_explanation(r).reason_code, "LOOP_WRAPAROUND_UNPROVEN")
}

///|
test "affine free backedge is rejected" {
  let body = wc_body_one_i32(
    wc_cat([
      i32c(0),
      lset(0),
      [0x03, 0x40],
      lget(0),
      i32c(1),
      op(0x6A),
      lset(0),
      lget(0),
      i32c(10),
      op(0x49),
      brif(0),
      br(0),
      [0x0B, 0x0B],
    ]),
  )
  let r = single_loop_report(body)
  let e = must_explanation(r)
  assert_eq(r.status, "unbounded")
  assert_eq(e.reason_code, "LOOP_FREE_BACKEDGE")
}

///|
test "affine multi definition of the induction variable is rejected" {
  let body = wc_body_one_i32(
    wc_cat([
      i32c(0),
      lset(0),
      [0x03, 0x40],
      lget(0),
      i32c(1),
      op(0x6A),
      lset(0),
      lget(0),
      i32c(1),
      op(0x6A),
      lset(0),
      lget(0),
      i32c(10),
      op(0x49),
      brif(0),
      [0x0B, 0x0B],
    ]),
  )
  let r = single_loop_report(body)
  assert_eq(r.status, "unbounded")
  assert_eq(must_explanation(r).reason_code, "LOOP_MULTI_DEF")
}

///|
test "affine nested loops produce a bilinear bound" {
  let body = wc_body_locals(
    [(2, 0x7F)],
    wc_cat([
      i32c(0),
      lset(2),
      [0x03, 0x40],
      i32c(0),
      lset(3),
      [0x03, 0x40],
      lget(3),
      i32c(1),
      op(0x6A),
      lset(3),
      lget(3),
      lget(1),
      op(0x49),
      brif(0),
      [0x0B],
      lget(2),
      i32c(1),
      op(0x6A),
      lset(2),
      lget(2),
      lget(0),
      op(0x49),
      brif(0),
      [0x0B, 0x0B],
    ]),
  )
  let bytes = wc_module(
    [wc_func_type([0x7F, 0x7F], [])],
    [0],
    -1,
    [{ name: "run", kind: 0, index: 0, }],
    [body],
  )
  let r = affine_report(bytes, [
    { param_idx: 0, min: 0L, max: 5L, },
    { param_idx: 1, min: 0L, max: 4L, },
  ])
  assert_eq(r.status, "bounded")
  assert_eq(r.loop_proofs.length(), 2)
  let text = match r.fuel_poly {
    Some(s) => s
    None => abort("missing fuel poly")
  }
  assert_true(text.contains("ceil_div(p0, 1)*ceil_div(p1, 1)"))
  assert_true(must_fuel(r) > 0L)
}

///|
test "negative parameter domains are rejected before evaluation" {
  let body = wc_param_inc_loop_body(0, i32c(1), 0x49)
  let bytes = wc_module(
    [wc_func_type([0x7F], [])],
    [0],
    -1,
    [{ name: "run", kind: 0, index: 0, }],
    [body],
  )
  let r = affine_report(bytes, [{ param_idx: 0, min: -1L, max: 10L, }])
  assert_eq(r.status, "unbounded")
  assert_eq(must_explanation(r).reason_code, "INVALID_PARAM_DOMAIN")
}
