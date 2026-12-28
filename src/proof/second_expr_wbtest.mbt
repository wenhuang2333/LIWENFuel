///|
/// 第二表达式 / 约束 / 参数域实现的白盒测试。
///
/// 这些测试把第二实现的输出与生成器侧 `src/symbolic` 的输出逐项比较：
/// 解析、规范文本、摘要、参数提取和参数域准备都必须一致；同时覆盖
/// 减法、负数求值拒绝和非规范文本拒绝。

///|
test "second expression parser matches symbolic canonical form and digest" {
  let text = "(100 + (ceil_div(n0, 8) * 20))"
  let second = try second_parse_expr(text) catch {
    _ => abort("second parser must accept the canonical expression")
  } noraise {
    e => e
  }
  let first = try @symbolic.parse_expr(text) catch {
    _ => abort("symbolic parser must accept the canonical expression")
  } noraise {
    e => e
  }
  assert_eq(second_canonical(second), text)
  assert_eq(second_canonical(second), first.to_canonical())
  assert_eq(second_expr_sha256(second), first.sha256())
  let params = second_expr_params(second)
  assert_eq(params.length(), 1)
  assert_eq(params[0], 0)
}

///|
test "second expression supports subtraction" {
  let text = "(10 - n0)"
  let second = try second_parse_expr(text) catch {
    _ => abort("second parser must accept subtraction")
  } noraise {
    e => e
  }
  assert_eq(second_canonical(second), text)
  assert_eq(second_expr_params(second)[0], 0)
  let value = try second_eval(second, [4L]) catch {
    _ => abort("4 is within 10 - n0")
  } noraise {
    v => v
  }
  assert_eq(value, 6L)
  let negative = try second_eval(second, [11L]) catch {
    _ => true
  } noraise {
    _ => false
  }
  assert_true(negative)
}

///|
test "second expression parser rejects a missing closing parenthesis" {
  let rejected = try second_parse_expr("(1 + 2") catch {
    _ => true
  } noraise {
    _ => false
  }
  assert_true(rejected)
}

///|
test "second constraints match symbolic canonical text and digest" {
  let text = "n0 in [0, 8]\nn1 in [3, 7]\n"
  let second = match second_parse_constraints(text) {
    Some(cs) => cs
    None => abort("second parser must accept canonical constraints")
  }
  let first : Array[@symbolic.ParamConstraint] = [
    { param_index: 0, lo: 0L, hi: 8L, },
    { param_index: 1, lo: 3L, hi: 7L, },
  ]
  assert_eq(second_constraints_canonical(second), text)
  assert_eq(
    second_constraints_canonical(second),
    @symbolic.constraints_canonical(first),
  )
  assert_eq(
    second_constraints_sha256(second),
    @symbolic.constraints_sha256(first),
  )
}

///|
test "second constraint canonicalization takes the tightest interval" {
  let cs : Array[SecondConstraint] = [
    { param_index: 0, lo: 0L, hi: 9L, },
    { param_index: 0, lo: 3L, hi: 5L, },
  ]
  assert_eq(second_constraints_canonical(cs), "n0 in [3, 5]\n")
}

///|
test "second domain preparation matches the generator" {
  let cs : Array[SecondConstraint] = [
    { param_index: 0, lo: 0L, hi: 8L, },
    { param_index: 1, lo: 2L, hi: 6L, },
  ]
  let types : Array[Byte] = [b'\x7F', b'\x7F']
  let second = try second_prepare_domain(types, cs, [0]) catch {
    _ => abort("second domain must be non-empty")
  } noraise {
    d => d
  }
  let first_cs : Array[@symbolic.ParamConstraint] = [
    { param_index: 0, lo: 0L, hi: 8L, },
    { param_index: 1, lo: 2L, hi: 6L, },
  ]
  let first = try prepare_bound_domain(types, first_cs, [0]) catch {
    _ => abort("generator domain must be non-empty")
  } noraise {
    d => d
  }
  assert_eq(second.params.length(), 2)
  assert_eq(second.params[0], first.params[0].to_int())
  assert_eq(second.params[1], first.params[1].to_int())
  assert_eq(second.lo[0], first.lo[0])
  assert_eq(second.hi[1], first.hi[1])
  assert_eq(second.max_args[1], first.max_args[1])
}

///|
test "second domain rejects an unconstrained cost parameter" {
  let cs : Array[SecondConstraint] = [{ param_index: 1, lo: 0L, hi: 8L, }]
  let rejected = try second_prepare_domain([b'\x7F', b'\x7F'], cs, [0]) catch {
    _ => true
  } noraise {
    _ => false
  }
  assert_true(rejected)
}
