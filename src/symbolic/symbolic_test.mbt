///|
/// I-03 表达式语言与条件 Bound 的测试。
///
/// 重点不是"能算对"，而是三类安全性质：
/// 1. 规范化是唯一的（同一表达式的不同构造得到同一文本、同一摘要）；
/// 2. 溢出必须报错，绝不回绕成偏小的上界；
/// 3. 约束不满足时**拒绝**，而不是带着更大的实参继续。

///|
test "I-03 canonical form is unique and round-trips" {
  // 100 + 20 * ceil_div(n0, 8)
  let e = @symbolic.Expr::Add(
    @symbolic.Expr::Const(100L),
    @symbolic.Expr::MulConst(
      @symbolic.Expr::CeilDiv(@symbolic.Expr::Param(0), 8L),
      20L,
    ),
  )
  let text = e.to_canonical()
  assert_eq(text, "(100 + (ceil_div(n0, 8) * 20))")
  // 解析回同一表达式，再编码一致
  let back = try @symbolic.parse_expr(text) catch {
    _ => abort("parse failed")
  } noraise {
    x => x
  }
  assert_eq(back.to_canonical(), text)
  assert_eq(back.sha256(), e.sha256())
}

///|
test "I-03 evaluation matches the hand-computed formula" {
  let e = @symbolic.Expr::Add(
    @symbolic.Expr::Const(100L),
    @symbolic.Expr::MulConst(
      @symbolic.Expr::CeilDiv(@symbolic.Expr::Param(0), 8L),
      20L,
    ),
  )
  // n=0 → 100；n=1 → 120；n=8 → 120；n=1024 → 2660
  for (n, want) in [(0L, 100L), (1L, 120L), (8L, 120L), (1024L, 2660L)] {
    let got = try e.eval([n]) catch {
      _ => abort("eval failed")
    } noraise {
      x => x
    }
    assert_eq(got, want)
  }
}

///|
test "I-03 overflow raises instead of wrapping" {
  // 2^62 * 4 必然溢出 i64
  let big = @symbolic.Expr::MulConst(
    @symbolic.Expr::Const(4611686018427387904L),
    4L,
  )
  let ok = try big.eval([]) catch {
    @symbolic.ExprError::ExprOverflow => false
    _ => abort("expected overflow")
  } noraise {
    _ => true
  }
  assert_false(ok)
}

///|
test "I-03 negative result is rejected" {
  let e = @symbolic.Expr::Sub(
    @symbolic.Expr::Const(5L),
    @symbolic.Expr::Const(9L),
  )
  let ok = try e.eval([]) catch {
    @symbolic.ExprError::ExprNegative => false
    _ => abort("expected negative error")
  } noraise {
    _ => true
  }
  assert_false(ok)
}

///|
test "I-03 ceil_div rejects zero divisor" {
  let e = @symbolic.Expr::CeilDiv(@symbolic.Expr::Param(0), 0L)
  let ok = try e.eval([10L]) catch {
    @symbolic.ExprError::ExprBadDivisor => false
    _ => abort("expected bad divisor")
  } noraise {
    _ => true
  }
  assert_false(ok)
}

///|
test "I-03 constraint canonical form is order-independent" {
  let a : Array[@symbolic.ParamConstraint] = [
    { param_index: 1, lo: 0L, hi: 64L, },
    { param_index: 0, lo: 0L, hi: 1024L, },
  ]
  let b : Array[@symbolic.ParamConstraint] = [
    { param_index: 0, lo: 0L, hi: 1024L, },
    { param_index: 1, lo: 0L, hi: 64L, },
  ]
  assert_eq(
    @symbolic.constraints_canonical(a),
    @symbolic.constraints_canonical(b),
  )
  assert_eq(@symbolic.constraints_sha256(a), @symbolic.constraints_sha256(b))
}

///|
test "I-03 constraint check rejects out-of-range arguments" {
  let cs : Array[@symbolic.ParamConstraint] = [
    { param_index: 0, lo: 0L, hi: 1024L, },
  ]
  assert_true(@symbolic.check_constraints(cs, [0L]))
  assert_true(@symbolic.check_constraints(cs, [1024L]))
  assert_false(@symbolic.check_constraints(cs, [1025L]))
  assert_false(@symbolic.check_constraints(cs, [-1L]))
  // 参数个数不足也算违反
  assert_false(@symbolic.check_constraints(cs, []))
}

///|
test "I-03 conditional claim records conditional-bound, not unconditional" {
  let e = @symbolic.Expr::Add(
    @symbolic.Expr::Const(100L),
    @symbolic.Expr::MulConst(
      @symbolic.Expr::CeilDiv(@symbolic.Expr::Param(0), 8L),
      20L,
    ),
  )
  let bound : @symbolic.ConditionalBound = {
    expr: e,
    constraints: [{ param_index: 0, lo: 0L, hi: 1024L, }],
  }
  let claim = bound.claim()
  assert_eq(claim.bound_type, "conditional")
  assert_eq(claim.verification_level, "conditional-bound")
  assert_eq(claim.expression_hash.length(), 64)
  assert_eq(claim.constraint_hash.length(), 64)
  assert_true(claim.constraints.contains("n0 in [0, 1024]"))
}

///|
test "I-03 evaluate_for_call refuses a violating argument" {
  let e = @symbolic.Expr::MulConst(@symbolic.Expr::Param(0), 2L)
  let bound : @symbolic.ConditionalBound = {
    expr: e,
    constraints: [{ param_index: 0, lo: 0L, hi: 100L, }],
  }
  // 合法实参：求值
  let v = try bound.evaluate_for_call([50L]) catch {
    _ => abort("should evaluate")
  } noraise {
    x => x
  }
  assert_eq(v, 100L)
  // 违约实参：必须抛 ConstraintViolated，而不是算出一个更大的上界
  let refused = try bound.evaluate_for_call([101L]) catch {
    @symbolic.ConstraintError::ConstraintViolated(_, _, _, _) => false
    _ => abort("expected violation")
  } noraise {
    _ => true
  }
  assert_false(refused)
}

///|
test "I-03 unconditional claim has no constraints" {
  let claim = @symbolic.unconditional_claim(42L)
  assert_eq(claim.bound_type, "unconditional")
  assert_eq(claim.verification_level, "unconditional-bound")
  assert_eq(claim.constraints, "")
  // 空约束的规范编码是空串，但它的 SHA-256 是确定的 e3b0c442…；
  // `run --under-bound` 要求摘要非空且重算一致。
  assert_eq(claim.constraint_hash.length(), 64)
}

///|
/// 单函数模块，函数类型为 `(param funcref) (result i32)`。
fn sym_module_with_funcref_param(body : Bytes) -> Bytes {
  let res : Array[Byte] = []
  for b in b"\x00\x61\x73\x6d\x01\x00\x00\x00".to_array() {
    res.push(b)
  }
  for b in b"\x01\x06\x01\x60\x01\x70\x01\x7f".to_array() {
    res.push(b)
  }
  for b in b"\x03\x02\x01\x00".to_array() {
    res.push(b)
  }
  let fb : Array[Byte] = [b'\x00']
  for b in body.to_array() {
    fb.push(b)
  }
  let payload : Array[Byte] = [b'\x01']
  for b in @wasm.encode_uleb32(fb.length().reinterpret_as_uint()).to_array() {
    payload.push(b)
  }
  for b in fb {
    payload.push(b)
  }
  res.push(b'\x0a')
  for
    b in @wasm.encode_uleb32(payload.length().reinterpret_as_uint()).to_array() {
    res.push(b)
  }
  for b in payload {
    res.push(b)
  }
  Bytes::from_array(res)
}

///|
/// `br_on_null` 不是间接调用：条件上界形态拒绝它时，原因必须准确，
/// 不能让诊断把引用值的空值分支说成“目标不在代码内”。
test "bound: br_on_null reports a conditional branch reason" {
  let m = @wasm.decode_module(
    sym_module_with_funcref_param(
      b"\x02\x7f\x41\x00\x20\x00\xd5\x00\x1a\x41\x01\x0b\x0b",
    ),
  )
  let memo : Array[@symbolic.SymShape?] = Array::make(m.codes.length(), None)
  let visiting : Array[Bool] = Array::make(m.codes.length(), false)
  let err = try
    @symbolic.analyse_sym_shape(
      m,
      @cost.default_cost_model(),
      0,
      memo,
      visiting,
    )
  catch {
    e => e
  } noraise {
    _ => abort("expected a conditional-branch rejection")
  }
  match err {
    @symbolic.SymShapeError::SymConditionalBranch(off) => assert_true(off > 0)
    _ =>
      abort("expected SymConditionalBranch, got " + @symbolic.describe_sym(err))
  }
}
