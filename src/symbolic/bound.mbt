///|
/// 条件 Bound 与约束（I-03，决策 §2.2–§2.4）。
///
/// 决策的核心逻辑链：
///
/// 1. 调用方提供约束（例如 `n >= 0`、`n <= 1024`）；
/// 2. 分析器在该约束下算出**条件上界**（表达式，而不是一个数）；
/// 3. 收据标明该上界依赖哪些前置条件；
/// 4. Host Adapter 在调用前用**实际参数**验证约束；
/// 5. 参数违反约束就拒绝调用。
///
/// 关键边界（决策 §2.2 明确）：LIWENFuel 无法仅凭函数签名证明调用方永远
/// 传入合法参数。因此"约束成立"**不是**分析器能断言的事实，而是调用方必须
/// 在调用点验证的前提。收据把这一点写成 `bound_type: conditional` 与
/// `verification_level: conditional-bound`，绝不冒充无条件上界。

///|
/// 一个参数约束：`param_index` 与 `[lo, hi]` 闭区间。
///
/// 第一版只支持区间形式（决策 §2.1：`min`/`max` 与任意公式留到第二阶段）。
pub(all) struct ParamConstraint {
  /// 参数下标（0 起）
  param_index : Int32
  /// 下界（含）
  lo : Int64
  /// 上界（含）
  hi : Int64
}

///|
/// 约束的规范化编码：`n<idx> in [lo, hi]`，按 idx 升序、同 idx 取最紧区间。
///
/// 规范化是为了让 `constraint_hash` 稳定：同一组约束无论以何顺序书写，
/// 摘要相同。
pub fn constraints_canonical(cs : Array[ParamConstraint]) -> String {
  // 按参数下标排序，并对同一参数取交集（最紧区间）。
  let idxs : Array[Int32] = []
  for c in cs {
    if !idxs.contains(c.param_index) {
      idxs.push(c.param_index)
    }
  }
  idxs.sort()
  let b = StringBuilder()
  for i in idxs {
    let mut lo = (-9223372036854775807L.to_int()).to_int64()
    let mut hi : Int64 = 9223372036854775807L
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
/// 约束摘要（收据的 `constraint_hash`）。
pub fn constraints_sha256(cs : Array[ParamConstraint]) -> String {
  @cert.sha256_hex(@utf8.encode(constraints_canonical(cs)))
}

///|
/// 用实际参数校验约束。
///
/// 返回 `false` 表示参数违反约束——Host Adapter 必须拒绝调用，而不是
/// 带着"可能更贵"的实参继续执行（决策 §2.4 的 `reject_call()`）。
pub fn check_constraints(
  cs : Array[ParamConstraint],
  args : Array[Int64],
) -> Bool {
  for c in cs {
    if c.param_index < 0 || c.param_index >= args.length() {
      return false
    }
    let v = args[c.param_index]
    if v < c.lo || v > c.hi {
      return false
    }
  }
  true
}

///|
/// 约束校验失败的原因（便于 Host 给出可动作的错误）。
pub(all) suberror ConstraintError {
  /// 参数个数不足
  ConstraintMissingArg(Int32)
  /// 参数越界：下标、实际值、允许区间
  ConstraintViolated(Int32, Int64, Int64, Int64)
  /// 表达式求值失败
  ConstraintEval(String)
}

///|
/// 严格校验：与 `check_constraints` 语义相同，但失败时说明原因。
pub fn validate_constraints(
  cs : Array[ParamConstraint],
  args : Array[Int64],
) -> Unit raise ConstraintError {
  for c in cs {
    if c.param_index < 0 || c.param_index >= args.length() {
      raise ConstraintError::ConstraintMissingArg(c.param_index)
    }
    let v = args[c.param_index]
    if v < c.lo || v > c.hi {
      raise ConstraintError::ConstraintViolated(c.param_index, v, c.lo, c.hi)
    }
  }
}

///|
/// 条件上界：表达式 + 约束。
pub(all) struct ConditionalBound {
  /// 成本表达式
  expr : Expr
  /// 前置约束
  constraints : Array[ParamConstraint]
}

///|
/// 收据中的条件上界字段（决策 §2.3）。
///
/// 这些字段写进 `liwenfuel.bound` 或收据的扩展部分。`verification_level`
/// 为 `conditional-bound` 表明"这不是无条件上界"。
pub(all) struct BoundClaim {
  /// `unconditional` / `conditional`
  bound_type : String
  /// 表达式规范文本
  expression : String
  /// 表达式摘要
  expression_hash : String
  /// 约束文本
  constraints : String
  /// 约束摘要
  constraint_hash : String
  /// `conditional-bound` 或 `unconditional-bound`
  verification_level : String
}

///|
/// 把条件上界转成收据声明。
pub fn ConditionalBound::claim(self : ConditionalBound) -> BoundClaim {
  {
    bound_type: "conditional",
    expression: self.expr.to_canonical(),
    expression_hash: self.expr.sha256(),
    constraints: constraints_canonical(self.constraints),
    constraint_hash: constraints_sha256(self.constraints),
    verification_level: "conditional-bound",
  }
}

///|
/// 把无条件上界转成收据声明（`bound_type: unconditional`）。
pub fn unconditional_claim(value : Int64) -> BoundClaim {
  {
    bound_type: "unconditional",
    expression: value.to_string(),
    expression_hash: Expr::Const(value).sha256(),
    constraints: "",
    // 空约束也有确定的摘要（空串的 SHA-256）。留空会让
    // `run --under-bound` 无法把 claim 绑定到内容，只能拒绝执行。
    constraint_hash: constraints_sha256([]),
    verification_level: "unconditional-bound",
  }
}

///|
/// Host 侧的完整判定：给定实参，返回"该次调用最多消耗多少燃料"，
/// 或拒绝。
///
/// 顺序严格按决策 §2.4：
/// 1. 校验约束；违反即拒绝；
/// 2. 在合法实参下求值表达式；
/// 3. 由调用方把结果与剩余预算比较。
///
/// 求值失败（溢出等）同样拒绝——绝不允许溢出后得到一个偏小的上界。
pub fn ConditionalBound::evaluate_for_call(
  self : ConditionalBound,
  args : Array[Int64],
) -> Int64 raise ConstraintError {
  validate_constraints(self.constraints, args)
  let v = try self.expr.eval(args) catch {
    e => raise ConstraintError::ConstraintEval(describe_expr_error(e))
  } noraise {
    x => x
  }
  v
}

///|
/// 表达式错误的可读描述。
fn describe_expr_error(e : ExprError) -> String {
  match e {
    ExprError::ExprSyntax(m) => "syntax: " + m
    ExprError::ExprBadDivisor => "divisor must be >= 1"
    ExprError::ExprMissingParam(i) => "missing argument " + i.to_string()
    ExprError::ExprOverflow => "arithmetic overflow"
    ExprError::ExprNegative => "negative result"
  }
}

///|
/// 收据声明的 JSON 片段（供 `bound --json` 输出）。
pub fn BoundClaim::to_json(self : BoundClaim, indent : String) -> String {
  let b = StringBuilder()
  b.write_string(indent + "\"bound_type\": " + q(self.bound_type) + ",\n")
  b.write_string(indent + "\"expression\": " + q(self.expression) + ",\n")
  b.write_string(
    indent + "\"expression_hash\": " + q(self.expression_hash) + ",\n",
  )
  b.write_string(
    indent + "\"verification_level\": " + q(self.verification_level),
  )
  if self.bound_type == "conditional" {
    b.write_string(",\n")
    b.write_string(indent + "\"constraints\": " + q(self.constraints) + ",\n")
    b.write_string(indent + "\"constraint_hash\": " + q(self.constraint_hash))
  }
  b.to_string()
}

///|
/// 最小 JSON 字符串转义。
fn q(s : String) -> String {
  let b = StringBuilder()
  b.write_char('"')
  for i in 0..<s.length() {
    let cu = s[i]
    match cu.to_int() {
      0x22 => b.write_string("\\\"")
      0x5C => b.write_string("\\\\")
      0x0A => b.write_string("\\n")
      _ => b.write_char(cu.to_int().unsafe_to_char())
    }
  }
  b.write_char('"')
  b.to_string()
}
