///|
/// 符号多项式成本代数（`bound-v2`，Doc 05 §2）。
///
/// 所有系数强制非负，因此表达式对其参数单调非减：全域精确上界只需把每个
/// 参数代入其域上界即可在 $O(|E|)$ 内求出。全部运算使用带溢出检查的
/// `Int64`，绝不使用浮点数，任何溢出立即 fail-closed。
///
/// 本文件只依赖 MoonBit 核心库。

///|
/// 符号原子：函数参数 `p_k`，或经验证非负的 `ceil(p_k / d)`（`d >= 1`）。
#derive(Eq)
pub(all) enum SymAtom {
  Param(Int32)
  CeilDiv(SymAtom, Int64)
}

///|
/// 单项式：`coeff * Π atom_i ^ exp_i`。
///
/// `coeff >= 0`，因子按规范序排序且同原子已合并，总次数 `<= 3`。
#derive(Eq)
pub(all) struct Monomial {
  coeff : Int64
  factors : Array[(SymAtom, Int32)]
}

///|
/// 符号非负上界表达式（单调递增）。
#derive(Eq)
pub(all) enum PolyExpr {
  Sum(Array[Monomial])
  Max(PolyExpr, PolyExpr)
}

///|
/// 多项式运算错误。任何算术溢出、次数超限、非法除数都 fail-closed。
pub(all) suberror PolyError {
  Overflow
  DegreeExceeded
  InvalidDivisor
  NegativeCoeff
  MissingParam(Int32)
  Syntax(String)
}

///|
/// 错误的可读描述。
pub fn PolyError::describe(self : PolyError) -> String {
  match self {
    PolyError::Overflow => "polynomial arithmetic overflow"
    PolyError::DegreeExceeded => "polynomial total degree exceeds 3"
    PolyError::InvalidDivisor => "ceil_div divisor must be >= 1"
    PolyError::NegativeCoeff => "negative coefficient is not representable"
    PolyError::MissingParam(i) => "missing parameter p" + i.to_string()
    PolyError::Syntax(m) => "polynomial syntax error: " + m
  }
}

///|
/// `i64` 最大值。
pub fn max_i64() -> Int64 {
  9223372036854775807L
}

///|
/// 带溢出检查的非负 `i64` 加法。
pub fn checked_add_i64(a : Int64, b : Int64) -> Int64 raise PolyError {
  if a < 0L || b < 0L {
    raise PolyError::NegativeCoeff
  }
  if a > max_i64() - b {
    raise PolyError::Overflow
  }
  a + b
}

///|
/// 带溢出检查的非负 `i64` 乘法。
pub fn checked_mul_i64(a : Int64, b : Int64) -> Int64 raise PolyError {
  if a < 0L || b < 0L {
    raise PolyError::NegativeCoeff
  }
  if a == 0L || b == 0L {
    return 0L
  }
  if a > max_i64() / b {
    raise PolyError::Overflow
  }
  a * b
}

///|
/// 非负 `ceil(v / d)`；`d >= 1`。
pub fn ceil_div_nonneg(v : Int64, d : Int64) -> Int64 raise PolyError {
  if d < 1L {
    raise PolyError::InvalidDivisor
  }
  if v < 0L {
    raise PolyError::NegativeCoeff
  }
  let numer = checked_add_i64(v, d - 1L)
  numer / d
}

///|
/// 原子规范序：先按种类，`Param` 按下标，`CeilDiv` 按内层原子再按除数。
pub fn sym_atom_compare(a : SymAtom, b : SymAtom) -> Int32 {
  match (a, b) {
    (SymAtom::Param(i), SymAtom::Param(j)) =>
      if i < j {
        -1
      } else if i > j {
        1
      } else {
        0
      }
    (SymAtom::Param(_), SymAtom::CeilDiv(_, _)) => -1
    (SymAtom::CeilDiv(_, _), SymAtom::Param(_)) => 1
    (SymAtom::CeilDiv(x, dx), SymAtom::CeilDiv(y, dy)) => {
      let c = sym_atom_compare(x, y)
      if c != 0 {
        c
      } else if dx < dy {
        -1
      } else if dx > dy {
        1
      } else {
        0
      }
    }
  }
}

///|
/// 原子相等。
pub fn sym_atom_eq(a : SymAtom, b : SymAtom) -> Bool {
  sym_atom_compare(a, b) == 0
}

///|
/// 原子的规范文本。
pub fn sym_atom_to_string(a : SymAtom) -> String {
  match a {
    SymAtom::Param(i) => "p" + i.to_string()
    SymAtom::CeilDiv(inner, d) =>
      "ceil_div(" + sym_atom_to_string(inner) + ", " + d.to_string() + ")"
  }
}

///|
/// 规范化单项式：合并同原子、排序、校验次数。
fn normalize_monomial(
  coeff : Int64,
  raw : Array[(SymAtom, Int32)],
) -> Monomial raise PolyError {
  if coeff < 0L {
    raise PolyError::NegativeCoeff
  }
  let fs : Array[(SymAtom, Int32)] = []
  for pair in raw {
    let atom = pair.0
    let e = pair.1
    if e < 0 {
      raise PolyError::NegativeCoeff
    }
    if e > 0 {
      let mut found = -1
      let mut i = 0
      while i < fs.length() {
        if sym_atom_eq(fs[i].0, atom) {
          found = i
          break
        }
        i = i + 1
      }
      if found >= 0 {
        fs[found] = (atom, fs[found].1 + e)
      } else {
        fs.push((atom, e))
      }
    }
  }
  // 插入排序：因子数量很小。
  let mut i = 1
  while i < fs.length() {
    let cur = fs[i]
    let mut j = i - 1
    while j >= 0 && sym_atom_compare(fs[j].0, cur.0) > 0 {
      fs[j + 1] = fs[j]
      j = j - 1
    }
    fs[j + 1] = cur
    i = i + 1
  }
  let mut degree = 0
  for pair in fs {
    degree = degree + pair.1
    if degree > 3 {
      raise PolyError::DegreeExceeded
    }
  }
  { coeff, factors: fs, }
}

///|
/// 两个单项式是否具有相同因子部分。
fn monomial_same_factors(a : Monomial, b : Monomial) -> Bool {
  if a.factors.length() != b.factors.length() {
    return false
  }
  let mut i = 0
  while i < a.factors.length() {
    if !sym_atom_eq(a.factors[i].0, b.factors[i].0) ||
      a.factors[i].1 != b.factors[i].1 {
      return false
    }
    i = i + 1
  }
  true
}

///|
/// 单项式规范序：总次数、因子、系数。
pub fn monomial_compare(a : Monomial, b : Monomial) -> Int32 {
  let da = monomial_degree(a)
  let db = monomial_degree(b)
  if da < db {
    return -1
  } else if da > db {
    return 1
  }
  let n = if a.factors.length() < b.factors.length() {
    a.factors.length()
  } else {
    b.factors.length()
  }
  let mut i = 0
  while i < n {
    let c = sym_atom_compare(a.factors[i].0, b.factors[i].0)
    if c != 0 {
      return c
    }
    if a.factors[i].1 < b.factors[i].1 {
      return -1
    } else if a.factors[i].1 > b.factors[i].1 {
      return 1
    }
    i = i + 1
  }
  if a.factors.length() < b.factors.length() {
    return -1
  } else if a.factors.length() > b.factors.length() {
    return 1
  }
  if a.coeff < b.coeff {
    -1
  } else if a.coeff > b.coeff {
    1
  } else {
    0
  }
}

///|
/// 单项式总次数。
pub fn monomial_degree(m : Monomial) -> Int32 {
  let mut d = 0
  for pair in m.factors {
    d = d + pair.1
  }
  d
}

///|
/// 单项式乘法。
pub fn monomial_mul(a : Monomial, b : Monomial) -> Monomial raise PolyError {
  let coeff = checked_mul_i64(a.coeff, b.coeff)
  let raw : Array[(SymAtom, Int32)] = []
  for pair in a.factors {
    raw.push(pair)
  }
  for pair in b.factors {
    raw.push(pair)
  }
  normalize_monomial(coeff, raw)
}

///|
/// 规范化一组单项式：合并同类项、丢弃零项、排序。
fn normalize_sum(terms : Array[Monomial]) -> Array[Monomial] raise PolyError {
  let out : Array[Monomial] = []
  for term in terms {
    if term.coeff != 0L {
      let mut found = -1
      let mut i = 0
      while i < out.length() {
        if monomial_same_factors(out[i], term) {
          found = i
          break
        }
        i = i + 1
      }
      if found >= 0 {
        let c = checked_add_i64(out[found].coeff, term.coeff)
        out[found] = { coeff: c, factors: out[found].factors, }
      } else {
        out.push(term)
      }
    }
  }
  let mut i = 1
  while i < out.length() {
    let cur = out[i]
    let mut j = i - 1
    while j >= 0 && monomial_compare(out[j], cur) > 0 {
      out[j + 1] = out[j]
      j = j - 1
    }
    out[j + 1] = cur
    i = i + 1
  }
  out
}

///|
/// 零多项式。
pub fn poly_zero() -> PolyExpr {
  PolyExpr::Sum([])
}

///|
/// 常数多项式；`c` 必须非负。
pub fn poly_const(c : Int64) -> PolyExpr raise PolyError {
  if c < 0L {
    raise PolyError::NegativeCoeff
  }
  if c == 0L {
    PolyExpr::Sum([])
  } else {
    PolyExpr::Sum([{ coeff: c, factors: [], }])
  }
}

///|
/// 参数 `p_k`。
pub fn poly_param(k : Int32) -> PolyExpr {
  PolyExpr::Sum([{ coeff: 1L, factors: [(SymAtom::Param(k), 1)], }])
}

///|
/// `ceil_div(atom, d)` 作为单项式；`d >= 1`。
pub fn poly_ceil_div(atom : SymAtom, d : Int64) -> PolyExpr raise PolyError {
  if d < 1L {
    raise PolyError::InvalidDivisor
  }
  PolyExpr::Sum([{ coeff: 1L, factors: [(SymAtom::CeilDiv(atom, d), 1)], }])
}

///|
/// 多项式的结构序，用于 `Max` 的确定性排序。
pub fn poly_compare(a : PolyExpr, b : PolyExpr) -> Int32 {
  match (a, b) {
    (PolyExpr::Sum(xs), PolyExpr::Sum(ys)) => {
      let n = if xs.length() < ys.length() { xs.length() } else { ys.length() }
      let mut i = 0
      while i < n {
        let c = monomial_compare(xs[i], ys[i])
        if c != 0 {
          return c
        }
        i = i + 1
      }
      if xs.length() < ys.length() {
        -1
      } else if xs.length() > ys.length() {
        1
      } else {
        0
      }
    }
    (PolyExpr::Sum(_), PolyExpr::Max(_, _)) => -1
    (PolyExpr::Max(_, _), PolyExpr::Sum(_)) => 1
    (PolyExpr::Max(a1, a2), PolyExpr::Max(b1, b2)) => {
      let c = poly_compare(a1, b1)
      if c != 0 {
        c
      } else {
        poly_compare(a2, b2)
      }
    }
  }
}

///|
/// 加法。`Max` 通过分配律展开，保持结果仍是 `Sum` / `Max`。
pub fn poly_add(a : PolyExpr, b : PolyExpr) -> PolyExpr raise PolyError {
  match (a, b) {
    (PolyExpr::Sum(xs), PolyExpr::Sum(ys)) => {
      let terms : Array[Monomial] = []
      for m in xs {
        terms.push(m)
      }
      for m in ys {
        terms.push(m)
      }
      PolyExpr::Sum(normalize_sum(terms))
    }
    (PolyExpr::Max(x, y), other) =>
      PolyExpr::Max(poly_add(x, other), poly_add(y, other))
    (other, PolyExpr::Max(x, y)) =>
      PolyExpr::Max(poly_add(other, x), poly_add(other, y))
  }
}

///|
/// 乘法。`Max` 通过分配律展开。
pub fn poly_mul(a : PolyExpr, b : PolyExpr) -> PolyExpr raise PolyError {
  match (a, b) {
    (PolyExpr::Sum(xs), PolyExpr::Sum(ys)) => {
      let terms : Array[Monomial] = []
      for x in xs {
        for y in ys {
          terms.push(monomial_mul(x, y))
        }
      }
      PolyExpr::Sum(normalize_sum(terms))
    }
    (PolyExpr::Max(x, y), _) => PolyExpr::Max(poly_mul(x, b), poly_mul(y, b))
    (_, PolyExpr::Max(x, y)) => PolyExpr::Max(poly_mul(a, x), poly_mul(a, y))
  }
}

///|
/// `max(a, b)`，按结构序规范化。
pub fn poly_max(a : PolyExpr, b : PolyExpr) -> PolyExpr {
  if poly_compare(a, b) <= 0 {
    PolyExpr::Max(a, b)
  } else {
    PolyExpr::Max(b, a)
  }
}

///|
/// 把原子代换为多项式。`CeilDiv` 只接受能保持原子形态的替换，否则
/// fail-closed（`DegreeExceeded`）。
fn subst_atom(
  atom : SymAtom,
  env : Array[PolyExpr],
) -> PolyExpr raise PolyError {
  match atom {
    SymAtom::Param(i) => {
      if i < 0 || i >= env.length() {
        raise PolyError::MissingParam(i)
      }
      env[i]
    }
    SymAtom::CeilDiv(inner, d) => {
      if d < 1L {
        raise PolyError::InvalidDivisor
      }
      let sub = subst_atom(inner, env)
      match sub {
        PolyExpr::Sum(ms) =>
          if ms.length() == 0 {
            poly_const(0L)
          } else if ms.length() == 1 {
            let m = ms[0]
            if m.factors.length() == 0 {
              poly_const(ceil_div_nonneg(m.coeff, d))
            } else if m.coeff == 1L &&
              m.factors.length() == 1 &&
              m.factors[0].1 == 1 {
              poly_ceil_div(m.factors[0].0, d)
            } else {
              raise PolyError::DegreeExceeded
            }
          } else {
            raise PolyError::DegreeExceeded
          }
        PolyExpr::Max(_, _) => raise PolyError::DegreeExceeded
      }
    }
  }
}

///|
/// 参数代换：`Param(i)` 替换为 `env[i]`。
pub fn poly_subst(
  expr : PolyExpr,
  env : Array[PolyExpr],
) -> PolyExpr raise PolyError {
  match expr {
    PolyExpr::Sum(ms) => {
      let mut out = poly_zero()
      for m in ms {
        let mut term = poly_const(m.coeff)
        for pair in m.factors {
          let sub = subst_atom(pair.0, env)
          let mut k = 0
          while k < pair.1 {
            term = poly_mul(term, sub)
            k = k + 1
          }
        }
        out = poly_add(out, term)
      }
      out
    }
    PolyExpr::Max(a, b) => PolyExpr::Max(poly_subst(a, env), poly_subst(b, env))
  }
}

///|
/// 原子在给定参数上界下的取值。
fn atom_value(
  atom : SymAtom,
  param_max : Map[Int32, Int64],
) -> Int64 raise PolyError {
  match atom {
    SymAtom::Param(i) =>
      match param_max.get(i) {
        Some(v) => if v < 0L { raise PolyError::NegativeCoeff } else { v }
        None => raise PolyError::MissingParam(i)
      }
    SymAtom::CeilDiv(inner, d) => {
      let v = atom_value(inner, param_max)
      ceil_div_nonneg(v, d)
    }
  }
}

///|
/// 单调求值：把每个参数代入其上界得到全局精确上界。
pub fn eval_upper(
  expr : PolyExpr,
  param_max : Map[Int32, Int64],
) -> Int64 raise PolyError {
  match expr {
    PolyExpr::Sum(ms) => {
      let mut acc = 0L
      for m in ms {
        let mut term = m.coeff
        for pair in m.factors {
          let v = atom_value(pair.0, param_max)
          let mut k = 0
          while k < pair.1 {
            term = checked_mul_i64(term, v)
            k = k + 1
          }
        }
        acc = checked_add_i64(acc, term)
      }
      acc
    }
    PolyExpr::Max(a, b) => {
      let x = eval_upper(a, param_max)
      let y = eval_upper(b, param_max)
      if x >= y {
        x
      } else {
        y
      }
    }
  }
}

///|
/// 表达式用到的参数下标（去重升序）。
pub fn poly_params(expr : PolyExpr) -> Array[Int32] {
  let out : Array[Int32] = []
  collect_poly_params(expr, out)
  let mut i = 1
  while i < out.length() {
    let cur = out[i]
    let mut j = i - 1
    while j >= 0 && out[j] > cur {
      out[j + 1] = out[j]
      j = j - 1
    }
    out[j + 1] = cur
    i = i + 1
  }
  out
}

///|
fn collect_poly_params(expr : PolyExpr, out : Array[Int32]) -> Unit {
  match expr {
    PolyExpr::Sum(ms) =>
      for m in ms {
        for pair in m.factors {
          collect_atom_params(pair.0, out)
        }
      }
    PolyExpr::Max(a, b) => {
      collect_poly_params(a, out)
      collect_poly_params(b, out)
    }
  }
}

///|
fn collect_atom_params(atom : SymAtom, out : Array[Int32]) -> Unit {
  match atom {
    SymAtom::Param(i) => if !out.contains(i) { out.push(i) }
    SymAtom::CeilDiv(inner, _) => collect_atom_params(inner, out)
  }
}

///|
/// 若表达式是常数，返回其值。
pub fn poly_const_value(expr : PolyExpr) -> Int64? {
  match expr {
    PolyExpr::Sum(ms) =>
      if ms.length() == 0 {
        Some(0L)
      } else if ms.length() == 1 && ms[0].factors.length() == 0 {
        Some(ms[0].coeff)
      } else {
        None
      }
    PolyExpr::Max(a, b) =>
      match (poly_const_value(a), poly_const_value(b)) {
        (Some(x), Some(y)) => Some(if x >= y { x } else { y })
        _ => None
      }
  }
}

///|
/// 单项式的规范文本。
fn monomial_text(m : Monomial) -> String {
  let parts : Array[String] = []
  for pair in m.factors {
    let base = sym_atom_to_string(pair.0)
    if pair.1 == 1 {
      parts.push(base)
    } else {
      parts.push(base + "^" + pair.1.to_string())
    }
  }
  if parts.length() == 0 {
    m.coeff.to_string()
  } else {
    let mut body = ""
    let mut i = 0
    while i < parts.length() {
      if i > 0 {
        body = body + "*"
      }
      body = body + parts[i]
      i = i + 1
    }
    if m.coeff == 1L {
      body
    } else {
      m.coeff.to_string() + "*" + body
    }
  }
}

///|
/// 规范、人类可读且可重新解析的文本形式。
pub fn format_poly(expr : PolyExpr) -> String {
  match expr {
    PolyExpr::Sum(ms) =>
      if ms.length() == 0 {
        "0"
      } else {
        let mut out = ""
        let mut i = 0
        while i < ms.length() {
          if i > 0 {
            out = out + " + "
          }
          out = out + monomial_text(ms[i])
          i = i + 1
        }
        out
      }
    PolyExpr::Max(a, b) => "max(" + format_poly(a) + ", " + format_poly(b) + ")"
  }
}

// ---------------------------------------------------------------------------
// 解析（供 `admit-v2` 从 `bound-v2` 报告的 `fuel_poly` 字段恢复表达式）
// ---------------------------------------------------------------------------

///|
/// 解析规范文本。只接受 `format_poly` 的产出形态。
pub fn parse_poly(text : String) -> PolyExpr raise PolyError {
  let mut pos = 0
  let e = parse_poly_expr(text, pos)
  pos = skip_space(text, e.1)
  if pos != text.length() {
    raise PolyError::Syntax("trailing input at " + pos.to_string())
  }
  e.0
}

///|
fn skip_space(s : String, start : Int32) -> Int32 {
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
fn parse_poly_expr(
  s : String,
  start : Int32,
) -> (PolyExpr, Int32) raise PolyError {
  let pos = skip_space(s, start)
  if pos + 4 <= s.length() && s[pos:pos + 4].to_owned() == "max(" {
    let left = parse_poly_expr(s, pos + 4)
    let p = skip_space(s, left.1)
    if p >= s.length() || s[p].to_int() != 0x2C {
      raise PolyError::Syntax("expected ',' in max")
    }
    let right = parse_poly_expr(s, p + 1)
    let q = skip_space(s, right.1)
    if q >= s.length() || s[q].to_int() != 0x29 {
      raise PolyError::Syntax("expected ')' in max")
    }
    (poly_max(left.0, right.0), q + 1)
  } else {
    parse_poly_sum(s, pos)
  }
}

///|
fn parse_poly_sum(
  s : String,
  start : Int32,
) -> (PolyExpr, Int32) raise PolyError {
  let first = parse_poly_term(s, start)
  let mut acc = first.0
  let mut pos = first.1
  let mut done = false
  while !done {
    let p = skip_space(s, pos)
    if p < s.length() && s[p].to_int() == 0x2B {
      let next = parse_poly_term(s, p + 1)
      acc = poly_add(acc, next.0)
      pos = next.1
    } else {
      done = true
    }
  }
  (acc, pos)
}

///|
fn parse_poly_term(
  s : String,
  start : Int32,
) -> (PolyExpr, Int32) raise PolyError {
  let first = parse_poly_factor(s, start)
  let mut acc = first.0
  let mut pos = first.1
  let mut done = false
  while !done {
    let p = skip_space(s, pos)
    if p < s.length() && s[p].to_int() == 0x2A {
      let next = parse_poly_factor(s, p + 1)
      acc = poly_mul(acc, next.0)
      pos = next.1
    } else {
      done = true
    }
  }
  (acc, pos)
}

///|
fn parse_poly_factor(
  s : String,
  start : Int32,
) -> (PolyExpr, Int32) raise PolyError {
  let pos = skip_space(s, start)
  if pos >= s.length() {
    raise PolyError::Syntax("unexpected end of factor")
  }
  let c = s[pos].to_int()
  let (base, next) = if c >= 0x30 && c <= 0x39 {
    let d = parse_digits(s, pos)
    (poly_const(d.0), d.1)
  } else if c == 0x70 {
    // p<k>
    let d = parse_digits(s, pos + 1)
    (poly_param(d.0.to_int()), d.1)
  } else if pos + 9 <= s.length() && s[pos:pos + 9].to_owned() == "ceil_div(" {
    let inner = parse_atom(s, pos + 9)
    let p = skip_space(s, inner.1)
    if p >= s.length() || s[p].to_int() != 0x2C {
      raise PolyError::Syntax("expected ',' in ceil_div")
    }
    let d = parse_digits(s, skip_space(s, p + 1))
    let q = skip_space(s, d.1)
    if q >= s.length() || s[q].to_int() != 0x29 {
      raise PolyError::Syntax("expected ')' in ceil_div")
    }
    (poly_ceil_div(inner.0, d.0), q + 1)
  } else {
    raise PolyError::Syntax("unexpected character in factor")
  }
  let p_exp = skip_space(s, next)
  if p_exp < s.length() && s[p_exp].to_int() == 0x5E {
    let exp_d = parse_digits(s, skip_space(s, p_exp + 1))
    if exp_d.0 < 1L || exp_d.0 > 8L {
      raise PolyError::DegreeExceeded
    }
    let mut acc = base
    let mut k = 1L
    while k < exp_d.0 {
      acc = poly_mul(acc, base)
      k = k + 1L
    }
    (acc, exp_d.1)
  } else {
    (base, next)
  }
}

///|
fn parse_atom(s : String, start : Int32) -> (SymAtom, Int32) raise PolyError {
  let pos = skip_space(s, start)
  if pos >= s.length() {
    raise PolyError::Syntax("unexpected end of atom")
  }
  if s[pos].to_int() == 0x70 {
    let d = parse_digits(s, pos + 1)
    (SymAtom::Param(d.0.to_int()), d.1)
  } else if pos + 9 <= s.length() && s[pos:pos + 9].to_owned() == "ceil_div(" {
    let inner = parse_atom(s, pos + 9)
    let p = skip_space(s, inner.1)
    if p >= s.length() || s[p].to_int() != 0x2C {
      raise PolyError::Syntax("expected ',' in ceil_div atom")
    }
    let d = parse_digits(s, skip_space(s, p + 1))
    let q = skip_space(s, d.1)
    if q >= s.length() || s[q].to_int() != 0x29 {
      raise PolyError::Syntax("expected ')' in ceil_div atom")
    }
    (SymAtom::CeilDiv(inner.0, d.0), q + 1)
  } else {
    raise PolyError::Syntax("expected atom")
  }
}

///|
fn parse_digits(s : String, start : Int32) -> (Int64, Int32) raise PolyError {
  let mut pos = start
  let mut v : Int64 = 0L
  let mut any = false
  while pos < s.length() {
    let c = s[pos].to_int()
    if c < 0x30 || c > 0x39 {
      break
    }
    let d = (c - 0x30).to_int64()
    if v > (max_i64() - d) / 10L {
      raise PolyError::Overflow
    }
    v = v * 10L + d
    pos = pos + 1
    any = true
  }
  if !any {
    raise PolyError::Syntax("expected digits")
  }
  (v, pos)
}
