///|
/// `@wcet.PolyExpr` 代数、规范化、求值与溢出测试。

///|
fn poly_of(text : String) -> @wcet.PolyExpr {
  try @wcet.parse_poly(text) catch {
    e => abort("parse failed: " + @wcet.PolyError::describe(e))
  } noraise {
    x => x
  }
}

///|
test "poly canonical format and parse round-trip" {
  let p0 = @wcet.poly_param(0)
  let p1 = @wcet.poly_param(1)
  let e = @wcet.poly_add(
    @wcet.poly_mul(p0, p1),
    @wcet.poly_add(
      @wcet.poly_mul(@wcet.poly_const(2L), p0),
      @wcet.poly_const(3L),
    ),
  )
  assert_eq(@wcet.format_poly(e), "3 + 2*p0 + p0*p1")
  let back = poly_of(@wcet.format_poly(e))
  assert_eq(@wcet.format_poly(back), @wcet.format_poly(e))
  let mm : Map[Int32, Int64] = Map([])
  mm.set(0, 5L)
  mm.set(1, 7L)
  assert_eq(@wcet.eval_upper(back, mm), 3L + 2L * 5L + 5L * 7L)
}

///|
test "poly max is structural and evaluates pointwise" {
  let e = @wcet.poly_max(
    @wcet.poly_param(0),
    @wcet.poly_add(@wcet.poly_param(1), @wcet.poly_const(1L)),
  )
  assert_eq(@wcet.format_poly(e), "max(1 + p1, p0)")
  let mm : Map[Int32, Int64] = Map([])
  mm.set(0, 2L)
  mm.set(1, 9L)
  assert_eq(@wcet.eval_upper(e, mm), 10L)
  mm.set(0, 20L)
  assert_eq(@wcet.eval_upper(e, mm), 20L)
}

///|
test "poly overflow fails closed on add and mul" {
  let big = @wcet.poly_const(9223372036854775807L)
  let add_kind = try {
    let _ = @wcet.poly_add(big, big)
    "none"
  } catch {
    @wcet.PolyError::Overflow => "Overflow"
    _ => "other"
  } noraise {
    x => x
  }
  assert_eq(add_kind, "Overflow")
  let mul_kind = try {
    let _ = @wcet.poly_mul(
      @wcet.poly_const(3037000500L),
      @wcet.poly_const(3037000500L),
    )
    "none"
  } catch {
    @wcet.PolyError::Overflow => "Overflow"
    _ => "other"
  } noraise {
    x => x
  }
  assert_eq(mul_kind, "Overflow")
}

///|
test "poly rejects degree above three" {
  let p0 = @wcet.poly_param(0)
  let cube = @wcet.poly_mul(p0, @wcet.poly_mul(p0, p0))
  assert_eq(@wcet.format_poly(cube), "p0^3")
  let kind = try {
    let _ = @wcet.poly_mul(cube, p0)
    "none"
  } catch {
    @wcet.PolyError::DegreeExceeded => "DegreeExceeded"
    _ => "other"
  } noraise {
    x => x
  }
  assert_eq(kind, "DegreeExceeded")
}

///|
test "poly ceil_div and substitution" {
  let e = @wcet.poly_ceil_div(@wcet.SymAtom::Param(0), 4L)
  assert_eq(@wcet.format_poly(e), "ceil_div(p0, 4)")
  let mm : Map[Int32, Int64] = Map([])
  mm.set(0, 10L)
  assert_eq(@wcet.eval_upper(e, mm), 3L)
  let p0 = @wcet.poly_param(0)
  let p1 = @wcet.poly_param(1)
  let product = @wcet.poly_mul(p0, p1)
  let substituted = @wcet.poly_subst(product, [
    @wcet.poly_const(3L),
    @wcet.poly_param(0),
  ])
  assert_eq(@wcet.format_poly(substituted), "3*p0")
}

///|
test "poly evaluation is monotone in each parameter" {
  let e = @wcet.poly_add(
    @wcet.poly_mul(@wcet.poly_param(0), @wcet.poly_param(0)),
    @wcet.poly_add(
      @wcet.poly_const(7L),
      @wcet.poly_mul(@wcet.poly_const(3L), @wcet.poly_param(1)),
    ),
  )
  let mut prev = -1L
  let mut v = 0L
  while v <= 12L {
    let mm : Map[Int32, Int64] = Map([])
    mm.set(0, v)
    mm.set(1, v)
    let got = @wcet.eval_upper(e, mm)
    assert_true(got > prev)
    prev = got
    v = v + 1L
  }
}

///|
test "poly missing parameter is reported, not defaulted" {
  let e = @wcet.poly_add(@wcet.poly_param(0), @wcet.poly_param(1))
  let mm : Map[Int32, Int64] = Map([])
  mm.set(0, 1L)
  let kind = try {
    let _ = @wcet.eval_upper(e, mm)
    "none"
  } catch {
    @wcet.PolyError::MissingParam(k) => "missing:" + k.to_string()
    _ => "other"
  } noraise {
    x => x
  }
  assert_eq(kind, "missing:1")
}

///|
/// CV-18 回归：parse_poly 必须能解析 format_poly 输出的 ^ 幂次（p0^2、p0^3）。
test "cv18: parse_poly round-trips exponents" {
  let p0 = @wcet.poly_param(0)
  let sq = @wcet.poly_mul(p0, p0)
  let cube = @wcet.poly_mul(sq, p0)
  let s2 = @wcet.format_poly(sq)
  let s3 = @wcet.format_poly(cube)
  assert_eq(@wcet.format_poly(poly_of(s2)), s2)
  assert_eq(@wcet.format_poly(poly_of(s3)), s3)
  let mm : Map[Int32, Int64] = Map([])
  mm.set(0, 4L)
  assert_eq(@wcet.eval_upper(poly_of(s2), mm), 16L)
  assert_eq(@wcet.eval_upper(poly_of(s3), mm), 64L)
}
