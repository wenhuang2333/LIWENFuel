///|
/// `run --under-bound` 的调用前检查（决策 §3 / P1）。
///
/// 条件上界只有进入调用执行链才算“契约”。这里做四件事：
///
/// 1. 把 claim 绑定到**具体模块**：claim 的 `module_sha256` 必须等于被执行
///    模块证书里的 `orig_sha256`，避免拿 A 的 claim 去跑 B；
/// 2. 把 claim 绑定到**具体导出**：`--invoke` 必须与 claim 的 `export` 相同；
/// 3. 用实际参数校验约束并求值——违反前提就拒绝，而不是带着更贵的实参执行；
/// 4. 把求出的上界与本次预算比较——上界超过预算就在执行前拒绝（退出 20）。
///
/// 执行完成后 `run.mbt` 还会用实际用量复核一次：实际用量不得超过声明上界。
/// 这条复核是条件上界的运行时差分 oracle。

///|
/// 通过检查后交给执行阶段的信息。
priv struct UnderCheck {
  expression : String
  expression_hash : String
  constraint_hash : String
  args : Array[Int64]
  derived : Int64
  /// 本次实参下的条件上界
  bound : Int64
  /// 本次调用预算
  budget : Int64
}

///|
/// 读取并校验 claim；返回 `(0, Some(check))` 表示可以执行。
fn precheck_under_bound(
  m : @wasm.Module,
  original : @wasm.Module,
  invoke : String,
  opts : Opts,
) -> (Int32, UnderCheck?) {
  let budget = match opts.fuel {
    Some(v) => v
    None => {
      eprintln(
        "--under-bound requires --fuel N: a conditional bound is checked against an invocation budget",
      )
      return (1, None)
    }
  }
  if budget < 0L {
    eprintln("--fuel must be non-negative")
    return (1, None)
  }
  let path = match opts.under_bound {
    Some(p) => p
    None => return (0, None)
  }
  let text = match read_input(path) {
    Some(b) => @utf8.decode_lossy(b)
    None => return (2, None)
  }
  let fields = try @json.parse(text, reject_duplicate_keys=true) catch {
    _ => {
      eprintln("bad --under-bound claim: expected an unambiguous JSON object")
      return (2, None)
    }
  } noraise {
    Object(fields) => fields
    _ => {
      eprintln("bad --under-bound claim: expected a JSON object")
      return (2, None)
    }
  }
  let claim_export = claim_string(fields, "export")
  let claim_sha = claim_string(fields, "module_sha256")
  let expr_text = claim_string(fields, "expression")
  let cons_text = claim_string(fields, "constraints")
  let expr_hash = claim_string(fields, "expression_hash")
  let cons_hash = claim_string(fields, "constraint_hash")
  let bound_type = claim_string(fields, "bound_type")
  if fields.contains("rule_sha256") &&
    claim_string(fields, "rule_sha256") != @cost.COST_V1_RULE_SHA256 {
    eprintln("bad --under-bound claim: cost rule identity differs")
    return (2, None)
  }
  if fields.contains("analysis_rule") &&
    claim_string(fields, "analysis_rule") != SYMBOLIC_ANALYSIS_RULE {
    eprintln("bad --under-bound claim: unsupported symbolic analysis rule")
    return (2, None)
  }
  if claim_export == "" || claim_sha == "" || expr_text == "" || expr_hash == "" {
    eprintln(
      "bad --under-bound claim: need export, module_sha256, expression and expression_hash",
    )
    return (2, None)
  }
  // R-08：claim 的内容完整性必须进入执行链。只解析 expression / constraints
  // 而不核对摘要，等于允许调用方把表达式换成任意文本后继续执行。
  // 摘要按 `bound` 生成时的规范编码重算，且要求表达式文本本身就是规范形。
  if bound_type != "" &&
    bound_type != "conditional" &&
    bound_type != "unconditional" {
    eprintln("bad --under-bound claim: unknown bound_type '" + bound_type + "'")
    return (2, None)
  }
  if claim_export != invoke {
    eprintln("claim is for export '" + claim_export + "', not '" + invoke + "'")
    return (2, None)
  }
  match cert_orig_sha(m) {
    Some(h) =>
      if h != claim_sha {
        eprintln(
          "claim is bound to a different module: claim " +
          claim_sha +
          ", module " +
          h,
        )
        return (2, None)
      }
    None => {
      eprintln("--under-bound needs a module with a liwenfuel.cert receipt")
      return (2, None)
    }
  }
  let expr = try @symbolic.parse_expr(expr_text) catch {
    _ => {
      eprintln("bad claim expression: " + expr_text)
      return (2, None)
    }
  } noraise {
    x => x
  }
  // 解析器接受的是规范写法；再显式比较一次，防止“解析成功但文本不同”。
  if expr.to_canonical() != expr_text {
    eprintln("bad claim expression: not in canonical form")
    return (2, None)
  }
  if expr.sha256() != expr_hash {
    eprintln(
      "claim expression_hash does not match the expression (claim was modified?)",
    )
    return (2, None)
  }
  let constraints = match parse_claim_constraints(cons_text) {
    Some(cs) => cs
    None => {
      eprintln("bad claim constraints: " + cons_text)
      return (2, None)
    }
  }
  if @symbolic.constraints_canonical(constraints) != cons_text {
    eprintln("bad claim constraints: not in canonical form")
    return (2, None)
  }
  // 空约束也有确定的摘要（空串的 SHA-256）；缺摘要同样视为不可信。
  if cons_hash == "" || @symbolic.constraints_sha256(constraints) != cons_hash {
    eprintln(
      "claim constraint_hash does not match the constraints (claim was modified?)",
    )
    return (2, None)
  }
  // claim 的参数语义必须与模块签名一致：下标存在、类型为 i32、区间在 u32 域内。
  let fi = match exported_func_local_index(original, invoke) {
    Some(x) => x
    None => {
      eprintln("export not found: " + invoke)
      return (2, None)
    }
  }
  let ptypes = func_param_types(original, fi)
  if opts.args.length() != ptypes.length() {
    eprintln("argument count does not match the verified export")
    return (2, None)
  }
  if ptypes.any(ty => ty != b'\x7F') {
    eprintln("--under-bound currently accepts only i32 parameters")
    return (2, None)
  }
  for c in constraints {
    if c.param_index < 0 ||
      c.param_index >= ptypes.length() ||
      ptypes[c.param_index].to_int() != 0x7F ||
      c.lo < 0L ||
      c.hi > 4294967295L {
      eprintln(
        "claim constraint n" +
        c.param_index.to_string() +
        " does not match an i32 parameter of " +
        invoke,
      )
      return (2, None)
    }
  }
  // 实参按 i32 的无符号域解释；负值或超出 u32 的值不是合法 i32 实参。
  let args : Array[Int64] = []
  for a in opts.args {
    match parse_i64_text(a) {
      Some(v) => {
        if v < 0L || v > 4294967295L {
          eprintln("argument " + a + " is outside the i32 parameter domain")
          return (2, None)
        }
        args.push(v)
      }
      None => {
        eprintln("bad --arg '" + a + "'")
        return (2, None)
      }
    }
  }
  let bound : @symbolic.ConditionalBound = { expr, constraints, }
  let value = try bound.evaluate_for_call(args) catch {
    e => {
      match e {
        @symbolic.ConstraintError::ConstraintMissingArg(i) =>
          eprintln("claim needs argument n" + i.to_string())
        @symbolic.ConstraintError::ConstraintViolated(i, v, lo, hi) =>
          eprintln(
            "argument n" +
            i.to_string() +
            "=" +
            v.to_string() +
            " violates the claim precondition [" +
            lo.to_string() +
            ", " +
            hi.to_string() +
            "]",
          )
        @symbolic.ConstraintError::ConstraintEval(msg) =>
          eprintln("cannot evaluate the claim: " + msg)
      }
      return (2, None)
    }
  } noraise {
    x => x
  }
  let derived = match
    derive_invocation_bound(original, fi, invoke, bound_type, constraints, args) {
    Some(v) => v
    None => return (2, None)
  }
  if derived > value {
    eprintln(
      "refused: independent Bound recomputation exceeds the claim before execution",
    )
    return (3, None)
  }
  let check = {
    expression: expr_text,
    expression_hash: expr_hash,
    constraint_hash: cons_hash,
    args,
    derived,
    bound: value,
    budget,
  }
  if value > budget {
    eprintln(
      "refused: conditional bound " +
      value.to_string() +
      " exceeds the invocation budget " +
      budget.to_string(),
    )
    return (20, Some(check))
  }
  (0, Some(check))
}

///|
fn claim_string(fields : Map[String, Json], key : String) -> String {
  match fields.get(key) {
    Some(String(value)) => value
    _ => ""
  }
}

///|
fn derive_invocation_bound(
  m : @wasm.Module,
  fi : Int32,
  invoke : String,
  bound_type : String,
  constraints : Array[@symbolic.ParamConstraint],
  args : Array[Int64],
) -> Int64? {
  let cm = @cost.default_cost_model()
  if bound_type == "unconditional" {
    let report = @plan.bound_module(m, cm, Some(invoke))
    match report.exports.get(0) {
      Some((_, Bounded(cost))) => return Some(cost)
      _ => {
        eprintln("refused: the verified export has no constant bound")
        return None
      }
    }
  }
  try {
    let memo : Array[@symbolic.SymShape?] = Array::make(m.codes.length(), None)
    let visiting = Array::make(m.codes.length(), false)
    let derived = analyse_sym_shape(m, cm, fi, memo, visiting).expression()
    for param in expr_params(derived) {
      if !constraints.any(c => c.param_index == param) {
        eprintln(
          "refused: missing domain for independently derived parameter n" +
          param.to_string(),
        )
        return None
      }
    }
    Some(derived.eval(args))
  } catch {
    _ => {
      eprintln(
        "refused: cannot independently rederive the claim for the verified invocation",
      )
      None
    }
  }
}

///|
/// 从模块的 `liwenfuel.cert` 自定义节读取 `orig_sha256`。
fn cert_orig_sha(m : @wasm.Module) -> String? {
  for c in m.customs {
    if c.name == @cert.CERT_SECTION_NAME {
      match @cert.parse_certificate(c.payload) {
        Some(cert) => return Some(cert.orig_sha256)
        None => return None
      }
    }
  }
  None
}

///|
/// 解析 claim 的约束文本。格式由 `constraints_canonical` 固定：
/// 每行 `n<idx> in [<lo>, <hi>]`。
fn parse_claim_constraints(text : String) -> Array[@symbolic.ParamConstraint]? {
  let out : Array[@symbolic.ParamConstraint] = []
  let mut start = 0
  let mut i = 0
  while i <= text.length() {
    let at_end = i == text.length()
    let is_nl = !at_end && text[i].to_int() == 0x0A
    let is_escaped_nl = !at_end &&
      text[i].to_int() == 0x5C &&
      i + 1 < text.length() &&
      text[i + 1].to_int() == 0x6E
    if at_end || is_nl || is_escaped_nl {
      let line = text[start:i].to_owned()
      if line.length() > 0 {
        match parse_claim_constraint_line(line) {
          Some(c) => out.push(c)
          None => return None
        }
      }
      if is_escaped_nl {
        i = i + 2
      } else {
        i = i + 1
      }
      start = i
    } else {
      i = i + 1
    }
  }
  Some(out)
}

///|
/// 单行 `n<idx> in [<lo>, <hi>]`。
fn parse_claim_constraint_line(line : String) -> @symbolic.ParamConstraint? {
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
