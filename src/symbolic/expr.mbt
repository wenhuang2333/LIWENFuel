///|
/// 小型整数算术表达式语言（I-03，第二轮基线决策 §2）。
///
/// 决策要点：
/// - **不引入 SMT**。表达式必须是可确定性解析、规范化、重算的有限语言。
/// - 第一版只支持：常数、参数变量、加法、常数乘法、`ceil_div`。
///   减法在带非负性约束时支持；`min`/`max` 留到第二阶段。
/// - 表达式与约束都要有**规范化编码与摘要**，供收据绑定。
///
/// 用途：对于一个接收参数 `n` 的函数，`bound` 可以给出
/// `100 + 20 * ceil_div(n, 8)` 这样的**条件上界**，而不是一个脱离参数的常数。
/// 调用方（Host Adapter）在调用前用实际参数求值并校验约束，再决定是否放行。
///
/// 这里只做"表达式 ↔ 文本 ↔ 规范化字节 ↔ 求值"这一层，不做代码生成。

///|
/// 表达式节点。
pub(all) enum Expr {
  /// 整数字面量（非负）
  Const(Int64)
  /// 参数变量（第几个参数，0 起）
  Param(Int32)
  /// 加法
  Add(Expr, Expr)
  /// 减法（要求操作数非负时结果非负）
  Sub(Expr, Expr)
  /// 乘以一个常数
  MulConst(Expr, Int64)
  /// 向上取整除法：`ceil_div(x, c)`，`c >= 1`
  CeilDiv(Expr, Int64)
}

///|
/// 表达式解析/求值失败的原因。
pub(all) suberror ExprError {
  /// 语法错误
  ExprSyntax(String)
  /// 除以 0 或乘数 < 1
  ExprBadDivisor
  /// 参数下标越界（求值时提供的参数不足）
  ExprMissingParam(Int32)
  /// 算术溢出 i64（拒绝而不是回绕，避免得到一个偏小的上界）
  ExprOverflow
  /// 结果为负（在本语言里上界不允许为负）
  ExprNegative
}

///|
/// 把表达式规范化编码为文本（唯一写法，用于摘要与收据）。
///
/// 规范形式：全括号、运算符两侧留空格、常数用十进制。
/// 例如 `Add(Const(100), MulConst(CeilDiv(Param(0), 8), 20))`
/// 编码为 `(100 + (ceil_div(n0, 8) * 20))`。
pub fn Expr::to_canonical(self : Expr) -> String {
  match self {
    Expr::Const(v) => v.to_string()
    Expr::Param(i) => "n" + i.to_string()
    Expr::Add(a, b) => "(" + a.to_canonical() + " + " + b.to_canonical() + ")"
    Expr::Sub(a, b) => "(" + a.to_canonical() + " - " + b.to_canonical() + ")"
    Expr::MulConst(a, c) => "(" + a.to_canonical() + " * " + c.to_string() + ")"
    Expr::CeilDiv(a, c) =>
      "ceil_div(" + a.to_canonical() + ", " + c.to_string() + ")"
  }
}

///|
/// 表达式的摘要（绑定到收据的 `expression_hash`）。
pub fn Expr::sha256(self : Expr) -> String {
  @cert.sha256_hex(@utf8.encode(self.to_canonical()))
}

///|
/// 在给定参数下求值。
///
/// 溢出或负数都抛错：**失败必须显式**，不能回绕成一个偏小的上界去
/// 通过预算检查（决策 §2.4 明确要求"不能因为溢出而得到一个偏小的上界"）。
pub fn Expr::eval(self : Expr, params : Array[Int64]) -> Int64 raise ExprError {
  match self {
    Expr::Const(v) => v
    Expr::Param(i) => {
      if i < 0 || i >= params.length() {
        raise ExprError::ExprMissingParam(i)
      }
      params[i]
    }
    Expr::Add(a, b) => {
      let x = a.eval(params)
      let y = b.eval(params)
      add_checked(x, y)
    }
    Expr::Sub(a, b) => {
      let x = a.eval(params)
      let y = b.eval(params)
      let r = sub_checked(x, y)
      if r < 0L {
        raise ExprError::ExprNegative
      }
      r
    }
    Expr::MulConst(a, c) => {
      if c < 0L {
        raise ExprError::ExprNegative
      }
      let x = a.eval(params)
      mul_checked(x, c)
    }
    Expr::CeilDiv(a, c) => {
      if c < 1L {
        raise ExprError::ExprBadDivisor
      }
      let x = a.eval(params)
      if x < 0L {
        // 本语言的 ceil_div 只对非负被除数有定义。
        raise ExprError::ExprNegative
      }
      // ceil(x/c) = (x + c - 1) / c，在非负上与 (x-1)/c+1 等价且不溢出（x 已检查非负）
      let numer = add_checked(x, sub_checked(c, 1L))
      numer / c
    }
  }
}

///|
/// 是否可能溢出（保守：只看加法/乘法是否有溢出风险）。
pub fn Expr::is_safe(self : Expr) -> Bool {
  let r = try self.eval([max_i64(), max_i64(), max_i64(), max_i64()]) catch {
    _ => false
  } noraise {
    _ => true
  }
  r
}

///|
/// i64 上界。
fn max_i64() -> Int64 {
  9223372036854775807L
}

///|
/// 加法带溢出检查。
fn add_checked(a : Int64, b : Int64) -> Int64 raise ExprError {
  // 上限检查：正 + 正不得超过 i64::MAX
  if a > 0L && b > 0L && a > max_i64() - b {
    raise ExprError::ExprOverflow
  }
  a + b
}

///|
/// 减法带溢出检查。
fn sub_checked(a : Int64, b : Int64) -> Int64 raise ExprError {
  if b > 0L && a < -9223372036854775807L + b {
    raise ExprError::ExprOverflow
  }
  a - b
}

///|
/// 乘法带溢出检查。
fn mul_checked(a : Int64, b : Int64) -> Int64 raise ExprError {
  if a == 0L || b == 0L {
    return 0L
  }
  if a < 0L || b < 0L {
    raise ExprError::ExprNegative
  }
  if a > max_i64() / b {
    raise ExprError::ExprOverflow
  }
  a * b
}

///|
/// 解析规范形式的表达式文本。
///
/// 只接受 `to_canonical` 产出的形态（全括号、单空格），因此
/// "能被解析"与"是规范写法"是同一件事——不给出多种等价文本。
///
/// 文法（与 `to_canonical` 的输出一一对应）：
///
///   sum  := factor (('+'|'-') factor)?
///   factor := atom ('*' number)?
///   atom := number | 'n' number | 'ceil_div' '(' sum ',' number ')'
///
/// 全括号保证每个二元运算恰好一层，因此每层最多一个运算符。
pub fn parse_expr(s : String) -> Expr raise ExprError {
  let mut pos = 0
  let e = parse_sum(s, pos)
  pos = e.1
  pos = skip_ws(s, pos)
  if pos != s.length() {
    raise ExprError::ExprSyntax("trailing input at " + pos.to_string())
  }
  e.0
}

///|
/// 解析 `sum`：一个 factor，或 `factor + factor` / `factor - factor`。
fn parse_sum(s : String, start : Int32) -> (Expr, Int32) raise ExprError {
  let left = parse_factor(s, start)
  let mut pos = skip_ws(s, left.1)
  if pos < s.length() {
    let op = s[pos].to_int()
    if op == 0x2B || op == 0x2D {
      pos = skip_ws(s, pos + 1)
      let right = parse_factor(s, pos)
      pos = right.1
      let e = if op == 0x2B {
        Expr::Add(left.0, right.0)
      } else {
        Expr::Sub(left.0, right.0)
      }
      return (e, pos)
    }
  }
  (left.0, pos)
}

///|
/// 解析 `factor`：一个原子，或 `atom * number`。
fn parse_factor(s : String, start : Int32) -> (Expr, Int32) raise ExprError {
  let left = parse_atom(s, start)
  let mut pos = skip_ws(s, left.1)
  if pos < s.length() && s[pos].to_int() == 0x2A {
    pos = skip_ws(s, pos + 1)
    let d = parse_digits(s, pos)
    return (Expr::MulConst(left.0, d.0), d.1)
  }
  (left.0, pos)
}

///|
/// 原子：十进制常数、`n<k>` 参数、`ceil_div(sum, c)`、或带括号的 sum。
fn parse_atom(s : String, start : Int32) -> (Expr, Int32) raise ExprError {
  let mut pos = skip_ws(s, start)
  if pos >= s.length() {
    raise ExprError::ExprSyntax("unexpected end of atom")
  }
  let c = s[pos].to_int()
  if c == 0x6E {
    // n<digits>
    pos = pos + 1
    let d = parse_digits(s, pos)
    (Expr::Param(d.0.to_int()), d.1)
  } else if c == 0x63 &&
    s.length() >= pos + 8 &&
    s[pos:pos + 8].to_owned() == "ceil_div" {
    // ceil_div(sum, c)
    pos = pos + 8
    pos = skip_ws(s, pos)
    if pos >= s.length() || s[pos].to_int() != 0x28 {
      raise ExprError::ExprSyntax("expected '(' after ceil_div")
    }
    pos = pos + 1
    let inner = parse_sum(s, pos)
    pos = skip_ws(s, inner.1)
    if pos >= s.length() || s[pos].to_int() != 0x2C {
      raise ExprError::ExprSyntax("expected ',' in ceil_div")
    }
    pos = skip_ws(s, pos + 1)
    let d = parse_digits(s, pos)
    pos = skip_ws(s, d.1)
    if pos >= s.length() || s[pos].to_int() != 0x29 {
      raise ExprError::ExprSyntax("expected ')' in ceil_div")
    }
    (Expr::CeilDiv(inner.0, d.0), pos + 1)
  } else if c == 0x28 {
    // '(' sum ')'
    pos = skip_ws(s, pos + 1)
    let inner = parse_sum(s, pos)
    pos = skip_ws(s, inner.1)
    if pos >= s.length() || s[pos].to_int() != 0x29 {
      raise ExprError::ExprSyntax("expected ')'")
    }
    (inner.0, pos + 1)
  } else if c >= 0x30 && c <= 0x39 {
    let d = parse_digits(s, pos)
    (Expr::Const(d.0), d.1)
  } else {
    raise ExprError::ExprSyntax("unexpected character")
  }
}

///|
/// 解析十进制数字串，返回 (值, 新位置)。
fn parse_digits(s : String, start : Int32) -> (Int64, Int32) raise ExprError {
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
      raise ExprError::ExprOverflow
    }
    v = v * 10L + d
    pos = pos + 1
    any = true
  }
  if !any {
    raise ExprError::ExprSyntax("expected digits")
  }
  (v, pos)
}

///|
/// 跳过空白。
fn skip_ws(s : String, start : Int32) -> Int32 {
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
/// 参数代换：把 `Param(i)` 换成 `args[i]`，其余结构不变（R-07）。
///
/// 用于**跨函数**的条件上界：callee 的成本表达式写在它自己的参数上，
/// 合并到 caller 时必须按调用点的实参表达式重写，否则会把 callee 的
/// `n0` 当成 caller 的 `n0`，得到一个看似有界、实际错误的公式。
///
/// 任一参数没有可表示的实参（`args[i]` 为 `None`）时返回 `None`，
/// 调用方必须 fail-closed，而不是沿用 callee 自己的参数名。
pub fn Expr::substitute(self : Expr, args : Array[Expr?]) -> Expr? {
  match self {
    Expr::Const(v) => Some(Expr::Const(v))
    Expr::Param(i) => if i < 0 || i >= args.length() { None } else { args[i] }
    Expr::Add(a, b) =>
      match (a.substitute(args), b.substitute(args)) {
        (Some(x), Some(y)) => Some(Expr::Add(x, y))
        _ => None
      }
    Expr::Sub(a, b) =>
      match (a.substitute(args), b.substitute(args)) {
        (Some(x), Some(y)) => Some(Expr::Sub(x, y))
        _ => None
      }
    Expr::MulConst(a, c) =>
      match a.substitute(args) {
        Some(x) => Some(Expr::MulConst(x, c))
        None => None
      }
    Expr::CeilDiv(a, c) =>
      match a.substitute(args) {
        Some(x) => Some(Expr::CeilDiv(x, c))
        None => None
      }
  }
}
