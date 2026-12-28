///|
/// Bound Proof 检查器的第二表达式 / 约束 / 参数域实现。
///
/// 检查器不再调用 `src/symbolic` 的 `parse_expr`、`Expr::to_canonical`、
/// `Expr::sha256`、`constraints_canonical`、`constraints_sha256`、
/// `expr_params` 或 `prepare_bound_domain`。这里按公开的规范文法重新
/// 解析、重新规范化、重新求摘要并重新准备参数域；任何一处与生成器
/// 不一致都表现为检查失败，而不是沿用生成器的结果。
///
/// 规范文法与 `src/symbolic` 相同，但本文件的解析器、规范编码和摘要
/// 计算都是独立代码；共享的只剩 Wasm 解码器和 `cost-v1` 成本表。

///|
/// 一个参数区间，字段含义与 `@symbolic.ParamConstraint` 相同。
priv struct SecondConstraint {
  param_index : Int32
  lo : Int64
  hi : Int64
}

///|
/// 第二实现准备的参数域；`params` 升序，`max_args` 按参数下标存放
/// 域上界，供表达式在域最大值处求值。
priv struct SecondDomain {
  params : Array[Int32]
  lo : Array[Int64]
  hi : Array[Int64]
  max_args : Array[Int64]
}

///|
/// 表达式规范文本的 SHA-256。
fn second_expr_sha256(expr : SecondExpr) -> String {
  second_sha256_hex(@utf8.encode(second_canonical(expr)))
}

///|
/// 表达式用到的参数下标，按首次出现顺序去重（与生成器一致）。
fn second_expr_params(expr : SecondExpr) -> Array[Int32] {
  let out : Array[Int32] = []
  second_collect_params(expr, out)
  out
}

///|
fn second_collect_params(expr : SecondExpr, out : Array[Int32]) -> Unit {
  match expr {
    SecondExpr::Const(_) => ()
    SecondExpr::Param(i) => if !out.contains(i) { out.push(i) }
    SecondExpr::Add(a, b) | SecondExpr::Sub(a, b) => {
      second_collect_params(a, out)
      second_collect_params(b, out)
    }
    SecondExpr::MulConst(a, _) | SecondExpr::CeilDiv(a, _) =>
      second_collect_params(a, out)
  }
}

///|
/// 解析规范形式的表达式文本。
///
/// 只接受生成器 `to_canonical` 会产出的形态：全括号、单空格分隔运算符。
/// 解析成功后调用方仍会比较重新规范化后的文本，因此非规范但可解析的
/// 输入会在那一步被拒绝。
fn second_parse_expr(text : String) -> SecondExpr raise SecondShapeError {
  let (expr, pos) = second_parse_sum(text, 0)
  let end = second_skip_ws(text, pos)
  if end != text.length() {
    raise SecondShapeError::SecondUnsupported(
      "expression has trailing input at " + end.to_string(),
    )
  }
  expr
}

///|
fn second_parse_sum(
  s : String,
  start : Int32,
) -> (SecondExpr, Int32) raise SecondShapeError {
  let (left, p0) = second_parse_factor(s, start)
  let mut pos = second_skip_ws(s, p0)
  if pos < s.length() {
    let op = s[pos].to_int()
    if op == 0x2B || op == 0x2D {
      pos = second_skip_ws(s, pos + 1)
      let (right, p1) = second_parse_factor(s, pos)
      pos = p1
      let e = if op == 0x2B {
        SecondExpr::Add(left, right)
      } else {
        SecondExpr::Sub(left, right)
      }
      return (e, pos)
    }
  }
  (left, pos)
}

///|
fn second_parse_factor(
  s : String,
  start : Int32,
) -> (SecondExpr, Int32) raise SecondShapeError {
  let (left, p0) = second_parse_atom(s, start)
  let mut pos = second_skip_ws(s, p0)
  if pos < s.length() && s[pos].to_int() == 0x2A {
    pos = second_skip_ws(s, pos + 1)
    let (d, p1) = second_parse_digits(s, pos)
    return (SecondExpr::MulConst(left, d), p1)
  }
  (left, pos)
}

///|
fn second_parse_atom(
  s : String,
  start : Int32,
) -> (SecondExpr, Int32) raise SecondShapeError {
  let mut pos = second_skip_ws(s, start)
  if pos >= s.length() {
    raise SecondShapeError::SecondUnsupported("unexpected end of expression")
  }
  let c = s[pos].to_int()
  if c == 0x6E {
    // n<digits>
    pos = pos + 1
    let (idx, p1) = second_parse_index(s, pos)
    (SecondExpr::Param(idx), p1)
  } else if c == 0x63 &&
    s.length() >= pos + 8 &&
    s[pos:pos + 8].to_owned() == "ceil_div" {
    // ceil_div(sum, c)
    pos = pos + 8
    pos = second_skip_ws(s, pos)
    if pos >= s.length() || s[pos].to_int() != 0x28 {
      raise SecondShapeError::SecondUnsupported("expected '(' after ceil_div")
    }
    pos = pos + 1
    let (inner, p1) = second_parse_sum(s, pos)
    pos = second_skip_ws(s, p1)
    if pos >= s.length() || s[pos].to_int() != 0x2C {
      raise SecondShapeError::SecondUnsupported("expected ',' in ceil_div")
    }
    pos = second_skip_ws(s, pos + 1)
    let (d, p2) = second_parse_digits(s, pos)
    pos = second_skip_ws(s, p2)
    if pos >= s.length() || s[pos].to_int() != 0x29 {
      raise SecondShapeError::SecondUnsupported("expected ')' in ceil_div")
    }
    (SecondExpr::CeilDiv(inner, d), pos + 1)
  } else if c == 0x28 {
    // '(' sum ')'
    pos = second_skip_ws(s, pos + 1)
    let (inner, p1) = second_parse_sum(s, pos)
    pos = second_skip_ws(s, p1)
    if pos >= s.length() || s[pos].to_int() != 0x29 {
      raise SecondShapeError::SecondUnsupported("expected ')'")
    }
    (inner, pos + 1)
  } else if c >= 0x30 && c <= 0x39 {
    let (v, p1) = second_parse_digits(s, pos)
    (SecondExpr::Const(v), p1)
  } else {
    raise SecondShapeError::SecondUnsupported(
      "unexpected character in expression",
    )
  }
}

///|
fn second_parse_digits(
  s : String,
  start : Int32,
) -> (Int64, Int32) raise SecondShapeError {
  let mut pos = start
  let mut v : Int64 = 0L
  let mut any = false
  while pos < s.length() {
    let c = s[pos].to_int()
    if c < 0x30 || c > 0x39 {
      break
    }
    let d = (c - 0x30).to_int64()
    if v > (9223372036854775807L - d) / 10L {
      raise SecondShapeError::SecondUnsupported(
        "expression literal overflows i64",
      )
    }
    v = v * 10L + d
    pos = pos + 1
    any = true
  }
  if !any {
    raise SecondShapeError::SecondUnsupported("expected digits")
  }
  (v, pos)
}

///|
fn second_parse_index(
  s : String,
  start : Int32,
) -> (Int32, Int32) raise SecondShapeError {
  let (v, pos) = second_parse_digits(s, start)
  if v > 1073741824L {
    raise SecondShapeError::SecondUnsupported("parameter index is too large")
  }
  (v.to_int(), pos)
}

///|
fn second_skip_ws(s : String, start : Int32) -> Int32 {
  let mut pos = start
  while pos < s.length() {
    let c = s[pos].to_int()
    if c == 0x20 || c == 0x09 {
      pos = pos + 1
    } else {
      break
    }
  }
  pos
}

///|
/// 解析 `constraints_canonical` 产出的约束文本。
fn second_parse_constraints(text : String) -> Array[SecondConstraint]? {
  let out : Array[SecondConstraint] = []
  let mut start = 0
  let mut i = 0
  while i <= text.length() {
    let at_end = i == text.length()
    let is_nl = !at_end && text[i].to_int() == 0x0A
    if at_end || is_nl {
      let line = text[start:i].to_owned()
      if line.length() > 0 {
        match second_parse_constraint_line(line) {
          Some(c) => out.push(c)
          None => return None
        }
      }
      i = i + 1
      start = i
    } else {
      i = i + 1
    }
  }
  Some(out)
}

///|
fn second_parse_constraint_line(line : String) -> SecondConstraint? {
  if !line.has_prefix("n") {
    return None
  }
  let mut i = 1
  let mut idx = 0
  let mut any = false
  while i < line.length() {
    let c = line[i].to_int()
    if c < 0x30 || c > 0x39 {
      break
    }
    if idx > 107374182 {
      return None
    }
    idx = idx * 10 + (c - 0x30)
    i = i + 1
    any = true
  }
  if !any {
    return None
  }
  let rest = line[i:].to_owned()
  if !rest.has_prefix(" in [") {
    return None
  }
  let mut j = 5
  let mut lo : Int64 = 0L
  let mut lo_any = false
  while j < rest.length() {
    let c = rest[j].to_int()
    if c < 0x30 || c > 0x39 {
      break
    }
    lo = lo * 10L + (c - 0x30).to_int64()
    j = j + 1
    lo_any = true
  }
  if !lo_any ||
    j + 1 >= rest.length() ||
    rest[j].to_int() != 0x2C ||
    rest[j + 1].to_int() != 0x20 {
    return None
  }
  j = j + 2
  let mut hi : Int64 = 0L
  let mut hi_any = false
  while j < rest.length() {
    let c = rest[j].to_int()
    if c < 0x30 || c > 0x39 {
      break
    }
    hi = hi * 10L + (c - 0x30).to_int64()
    j = j + 1
    hi_any = true
  }
  if !hi_any || j + 1 != rest.length() || rest[j].to_int() != 0x5D {
    return None
  }
  Some({ param_index: idx, lo, hi, })
}

///|
/// 约束的规范文本：按参数下标升序，同一参数取最紧区间。
fn second_constraints_canonical(cs : Array[SecondConstraint]) -> String {
  let idxs : Array[Int32] = []
  for c in cs {
    if !idxs.contains(c.param_index) {
      idxs.push(c.param_index)
    }
  }
  idxs.sort()
  let b = StringBuilder()
  for i in idxs {
    let mut lo : Int64 = 0L
    let mut hi : Int64 = 0L
    let mut first = true
    for c in cs {
      if c.param_index == i {
        if first {
          lo = c.lo
          hi = c.hi
          first = false
        } else {
          if c.lo > lo {
            lo = c.lo
          }
          if c.hi < hi {
            hi = c.hi
          }
        }
      }
    }
    b.write_string(
      "n" +
      i.to_string() +
      " in [" +
      lo.to_string() +
      ", " +
      hi.to_string() +
      "]\n",
    )
  }
  b.to_string()
}

///|
fn second_constraints_sha256(cs : Array[SecondConstraint]) -> String {
  second_sha256_hex(@utf8.encode(second_constraints_canonical(cs)))
}

///|
/// 校验约束并准备参数域。
///
/// 规则与生成器侧相同：下标必须存在且为 i32，区间落在 u32 内；表达式
/// 用到的每个参数都必须有约束；同一参数的多条约束取交集，交集为空即
/// 拒绝。检查器独立重算这份域，而不是复用生成器的结果。
fn second_prepare_domain(
  param_types : Array[Byte],
  constraints : Array[SecondConstraint],
  required : Array[Int32],
) -> SecondDomain raise SecondShapeError {
  for c in constraints {
    if c.param_index < 0 || c.param_index >= param_types.length() {
      raise SecondShapeError::SecondUnsupported(
        "constraint n" + c.param_index.to_string() + " is not a parameter",
      )
    }
    if param_types[c.param_index].to_int() != 0x7F {
      raise SecondShapeError::SecondUnsupported(
        "constraint n" + c.param_index.to_string() + " is not an i32 parameter",
      )
    }
    if c.lo < 0L || c.hi > 4294967295L || c.lo > c.hi {
      raise SecondShapeError::SecondUnsupported(
        "constraint n" +
        c.param_index.to_string() +
        " is outside the u32 domain",
      )
    }
  }
  let params : Array[Int32] = []
  for p in required {
    if !params.contains(p) {
      params.push(p)
    }
  }
  for c in constraints {
    if !params.contains(c.param_index) {
      params.push(c.param_index)
    }
  }
  params.sort()
  for p in params {
    if p < 0 || p >= param_types.length() || param_types[p].to_int() != 0x7F {
      raise SecondShapeError::SecondUnsupported(
        "n" + p.to_string() + " is not an i32 parameter",
      )
    }
    if !constraints.any(c => c.param_index == p) {
      raise SecondShapeError::SecondUnsupported(
        "n" + p.to_string() + " drives the cost but has no constraint",
      )
    }
  }
  let lo : Array[Int64] = []
  let hi : Array[Int64] = []
  let max_args : Array[Int64] = Array::make(param_types.length(), 0L)
  for p in params {
    let mut plo : Int64 = 0L
    let mut phi : Int64 = 4294967295L
    let mut first = true
    for c in constraints {
      if c.param_index == p {
        if first {
          plo = c.lo
          phi = c.hi
          first = false
        } else {
          if c.lo > plo {
            plo = c.lo
          }
          if c.hi < phi {
            phi = c.hi
          }
        }
      }
    }
    if first || plo > phi {
      raise SecondShapeError::SecondUnsupported(
        "n" + p.to_string() + " has an empty domain",
      )
    }
    lo.push(plo)
    hi.push(phi)
    max_args[p] = phi
  }
  { params, lo, hi, max_args, }
}
