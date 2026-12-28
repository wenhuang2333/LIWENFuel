///|
/// 可解释无界诊断（`UnboundedExplanation`）与 `bound-v2` 报告。
///
/// 报告是纯数据：`src/proof` 的 `BoundProofV2` 独立检查器不依赖本包，
/// 只按同一份 JSON 字段做几何与算术核对。

///|
/// 报告/分析错误。
pub(all) suberror WcetError {
  WcetDecode(String)
  WcetExportNotFound(String)
  WcetAnalysisFailed(String)
  WcetJson(String)
}

///|
/// 源位置。
pub(all) struct SourceLocation {
  func_index : Int32
  func_name : String
  instr_offset : Int32
  opcode : String
}

///|
/// 可解释无界诊断。
pub(all) struct UnboundedExplanation {
  reason_code : String
  location : SourceLocation
  call_chain : Array[String]
  detail : String
  suggestion : String
}

///|
/// `bound-v2` 报告（Doc 05 §5.1）。
pub(all) struct BoundV2Report {
  schema_version : String
  export_name : String
  orig_sha256 : String
  status : String
  fuel_poly : String?
  fuel_upper : Int64?
  max_depth : Int32?
  max_mem_pages : Int64?
  param_constraints : Array[ParamConstraint]
  loop_proofs : Array[AffineLoopProof]
  explanation : UnboundedExplanation?
}

///|
/// `bound-v2` schema 版本。
pub const BOUND_V2_SCHEMA : String = "bound-v2"

// ---------------------------------------------------------------------------
// 编码
// ---------------------------------------------------------------------------

///|
fn jq(s : String) -> String {
  "\"" + @cert.json_escape(s) + "\""
}

///|
fn jopt_num(v : Int64?) -> String {
  match v {
    Some(x) => x.to_string()
    None => "null"
  }
}

///|
fn jopt_int(v : Int32?) -> String {
  match v {
    Some(x) => x.to_string()
    None => "null"
  }
}

///|
fn atom_to_json(a : SymAtom) -> String {
  match a {
    SymAtom::Param(i) => "{\"kind\":\"param\",\"index\":" + i.to_string() + "}"
    SymAtom::CeilDiv(inner, d) =>
      "{\"kind\":\"ceil_div\",\"inner\":" +
      atom_to_json(inner) +
      ",\"divisor\":" +
      d.to_string() +
      "}"
  }
}

///|
fn poly_to_json(e : PolyExpr) -> String {
  match e {
    PolyExpr::Sum(ms) => {
      let b = StringBuilder()
      b.write_string("{\"kind\":\"sum\",\"terms\":[")
      let mut i = 0
      for m in ms {
        if i > 0 {
          b.write_string(",")
        }
        b.write_string("{\"coeff\":" + m.coeff.to_string() + ",\"factors\":[")
        let mut j = 0
        for pair in m.factors {
          if j > 0 {
            b.write_string(",")
          }
          b.write_string(
            "{\"atom\":" +
            atom_to_json(pair.0) +
            ",\"exp\":" +
            pair.1.to_string() +
            "}",
          )
          j = j + 1
        }
        b.write_string("]}")
        i = i + 1
      }
      b.write_string("]}")
      b.to_string()
    }
    PolyExpr::Max(a, c) =>
      "{\"kind\":\"max\",\"left\":" +
      poly_to_json(a) +
      ",\"right\":" +
      poly_to_json(c) +
      "}"
  }
}

///|
fn loop_proof_to_json(p : AffineLoopProof) -> String {
  "{\"func_index\":" +
  p.func_index.to_string() +
  ",\"loop_idx\":" +
  p.loop_idx.to_string() +
  ",\"loop_offset\":" +
  p.loop_offset.to_string() +
  ",\"iv_local\":" +
  p.iv_local.to_string() +
  ",\"init_expr\":" +
  jq(p.init_expr) +
  ",\"bound_expr\":" +
  jq(p.bound_expr) +
  ",\"step\":" +
  p.step.to_string() +
  ",\"is_increment\":" +
  (if p.is_increment { "true" } else { "false" }) +
  ",\"cmp_op\":" +
  jq(p.cmp_op) +
  ",\"wrap_free_proved\":" +
  (if p.wrap_free_proved { "true" } else { "false" }) +
  ",\"iter_poly\":" +
  poly_to_json(p.iter_poly) +
  "}"
}

///|
fn constraint_to_json(c : ParamConstraint) -> String {
  "{\"param\":" +
  c.param_idx.to_string() +
  ",\"min\":" +
  c.min.to_string() +
  ",\"max\":" +
  c.max.to_string() +
  "}"
}

///|
fn location_to_json(l : SourceLocation) -> String {
  "{\"func_index\":" +
  l.func_index.to_string() +
  ",\"func_name\":" +
  jq(l.func_name) +
  ",\"instr_offset\":" +
  l.instr_offset.to_string() +
  ",\"opcode\":" +
  jq(l.opcode) +
  "}"
}

///|
fn explanation_to_json(e : UnboundedExplanation) -> String {
  let b = StringBuilder()
  b.write_string("{\"reason_code\":" + jq(e.reason_code))
  b.write_string(",\"location\":" + location_to_json(e.location))
  b.write_string(",\"call_chain\":[")
  let mut i = 0
  for c in e.call_chain {
    if i > 0 {
      b.write_string(",")
    }
    b.write_string(jq(c))
    i = i + 1
  }
  b.write_string("]")
  b.write_string(",\"detail\":" + jq(e.detail))
  b.write_string(",\"suggestion\":" + jq(e.suggestion))
  b.write_string("}")
  b.to_string()
}

///|
/// 规范 JSON 编码。
pub fn encode_bound_v2_json(r : BoundV2Report) -> String {
  let b = StringBuilder()
  b.write_string("{\n")
  b.write_string("  \"schema_version\": " + jq(r.schema_version) + ",\n")
  b.write_string("  \"export\": " + jq(r.export_name) + ",\n")
  b.write_string("  \"orig_sha256\": " + jq(r.orig_sha256) + ",\n")
  b.write_string("  \"status\": " + jq(r.status) + ",\n")
  b.write_string("  \"host_work\": \"excluded\",\n")
  b.write_string("  \"fuel_poly\": ")
  match r.fuel_poly {
    Some(p) => b.write_string(jq(p))
    None => b.write_string("null")
  }
  b.write_string(",\n")
  b.write_string("  \"fuel_upper\": " + jopt_num(r.fuel_upper) + ",\n")
  b.write_string("  \"max_depth\": " + jopt_int(r.max_depth) + ",\n")
  b.write_string("  \"max_mem_pages\": " + jopt_num(r.max_mem_pages) + ",\n")
  b.write_string("  \"param_constraints\": [")
  let mut i = 0
  for c in r.param_constraints {
    if i > 0 {
      b.write_string(",")
    }
    b.write_string("\n    " + constraint_to_json(c))
    i = i + 1
  }
  if i > 0 {
    b.write_string("\n  ")
  }
  b.write_string("],\n")
  b.write_string("  \"loop_proofs\": [")
  let mut j = 0
  for p in r.loop_proofs {
    if j > 0 {
      b.write_string(",")
    }
    b.write_string("\n    " + loop_proof_to_json(p))
    j = j + 1
  }
  if j > 0 {
    b.write_string("\n  ")
  }
  b.write_string("],\n")
  b.write_string("  \"explanation\": ")
  match r.explanation {
    Some(e) => b.write_string(explanation_to_json(e))
    None => b.write_string("null")
  }
  b.write_string("\n}")
  b.to_string()
}

// ---------------------------------------------------------------------------
// 解析
// ---------------------------------------------------------------------------

///|
fn parse_i64_text(text : String, what : String) -> Int64 raise WcetError {
  if text.length() == 0 {
    raise WcetError::WcetJson(what + " is empty")
  }
  let mut pos = 0
  let mut neg = false
  if text[0].to_int() == 0x2D {
    neg = true
    pos = 1
  }
  let mut v : Int64 = 0L
  while pos < text.length() {
    let c = text[pos].to_int()
    if c < 0x30 || c > 0x39 {
      raise WcetError::WcetJson(what + " is not a decimal integer")
    }
    let d = (c - 0x30).to_int64()
    if v > (9223372036854775807L - d) / 10L {
      raise WcetError::WcetJson(what + " overflows i64")
    }
    v = v * 10L + d
    pos = pos + 1
  }
  if neg {
    -v
  } else {
    v
  }
}

///|
fn json_i64(v : Json, what : String) -> Int64 raise WcetError {
  match v {
    Number(d, repr~) =>
      match repr {
        Some(s) => parse_i64_text(s, what)
        None => d.to_int64()
      }
    _ => raise WcetError::WcetJson(what + " must be a number")
  }
}

///|
fn json_int(v : Json, what : String) -> Int32 raise WcetError {
  let n = json_i64(v, what)
  if n < -2147483648L || n > 2147483647L {
    raise WcetError::WcetJson(what + " overflows i32")
  }
  n.to_int()
}

///|
fn json_opt_i64(v : Json, what : String) -> Int64? raise WcetError {
  match v {
    Null => None
    _ => Some(json_i64(v, what))
  }
}

///|
fn json_opt_int(v : Json, what : String) -> Int32? raise WcetError {
  match v {
    Null => None
    _ => Some(json_int(v, what))
  }
}

///|
fn require_obj(v : Json, what : String) -> Map[String, Json] raise WcetError {
  match v {
    Object(m) => m
    _ => raise WcetError::WcetJson(what + " must be an object")
  }
}

///|
fn require_arr(v : Json, what : String) -> Array[Json] raise WcetError {
  match v {
    Array(a) => a
    _ => raise WcetError::WcetJson(what + " must be an array")
  }
}

///|
fn require_str(
  m : Map[String, Json],
  key : String,
  what : String,
) -> String raise WcetError {
  match m.get(key) {
    Some(String(s)) => s
    Some(_) => raise WcetError::WcetJson(what + "." + key + " must be a string")
    None => raise WcetError::WcetJson(what + "." + key + " is missing")
  }
}

///|
fn require_bool(
  m : Map[String, Json],
  key : String,
  what : String,
) -> Bool raise WcetError {
  match m.get(key) {
    Some(True) => true
    Some(False) => false
    Some(_) =>
      raise WcetError::WcetJson(what + "." + key + " must be a boolean")
    None => raise WcetError::WcetJson(what + "." + key + " is missing")
  }
}

///|
fn require_field(
  m : Map[String, Json],
  key : String,
  what : String,
) -> Json raise WcetError {
  match m.get(key) {
    Some(v) => v
    None => raise WcetError::WcetJson(what + "." + key + " is missing")
  }
}

///|
fn atom_from_json(v : Json) -> SymAtom raise WcetError {
  let m = require_obj(v, "atom")
  let kind = require_str(m, "kind", "atom")
  if kind == "param" {
    SymAtom::Param(json_int(require_field(m, "index", "atom"), "atom.index"))
  } else if kind == "ceil_div" {
    let inner = atom_from_json(require_field(m, "inner", "atom"))
    let d = json_i64(require_field(m, "divisor", "atom"), "atom.divisor")
    SymAtom::CeilDiv(inner, d)
  } else {
    raise WcetError::WcetJson("unknown atom kind: " + kind)
  }
}

///|
fn poly_from_json(v : Json) -> PolyExpr raise WcetError {
  let m = require_obj(v, "poly")
  let kind = require_str(m, "kind", "poly")
  if kind == "sum" {
    let terms = require_arr(require_field(m, "terms", "poly"), "poly.terms")
    let ms : Array[Monomial] = []
    for t in terms {
      let tm = require_obj(t, "monomial")
      let coeff = json_i64(
        require_field(tm, "coeff", "monomial"),
        "monomial.coeff",
      )
      let fs = require_arr(
        require_field(tm, "factors", "monomial"),
        "monomial.factors",
      )
      let factors : Array[(SymAtom, Int32)] = []
      for f in fs {
        let fm = require_obj(f, "factor")
        let atom = atom_from_json(require_field(fm, "atom", "factor"))
        let e = json_int(require_field(fm, "exp", "factor"), "factor.exp")
        factors.push((atom, e))
      }
      ms.push({ coeff, factors, })
    }
    PolyExpr::Sum(ms)
  } else if kind == "max" {
    let left = poly_from_json(require_field(m, "left", "poly"))
    let right = poly_from_json(require_field(m, "right", "poly"))
    PolyExpr::Max(left, right)
  } else {
    raise WcetError::WcetJson("unknown poly kind: " + kind)
  }
}

///|
fn loop_proof_from_json(v : Json) -> AffineLoopProof raise WcetError {
  let m = require_obj(v, "loop_proof")
  {
    func_index: json_int(
      require_field(m, "func_index", "loop_proof"),
      "func_index",
    ),
    loop_idx: json_int(require_field(m, "loop_idx", "loop_proof"), "loop_idx"),
    loop_offset: json_int(
      require_field(m, "loop_offset", "loop_proof"),
      "loop_offset",
    ),
    iv_local: json_int(require_field(m, "iv_local", "loop_proof"), "iv_local"),
    init_expr: require_str(m, "init_expr", "loop_proof"),
    bound_expr: require_str(m, "bound_expr", "loop_proof"),
    step: json_i64(require_field(m, "step", "loop_proof"), "step"),
    is_increment: require_bool(m, "is_increment", "loop_proof"),
    cmp_op: require_str(m, "cmp_op", "loop_proof"),
    wrap_free_proved: require_bool(m, "wrap_free_proved", "loop_proof"),
    iter_poly: poly_from_json(require_field(m, "iter_poly", "loop_proof")),
  }
}

///|
fn constraint_from_json(v : Json) -> ParamConstraint raise WcetError {
  let m = require_obj(v, "param_constraint")
  {
    param_idx: json_int(require_field(m, "param", "param_constraint"), "param"),
    min: json_i64(require_field(m, "min", "param_constraint"), "min"),
    max: json_i64(require_field(m, "max", "param_constraint"), "max"),
  }
}

///|
fn location_from_json(v : Json) -> SourceLocation raise WcetError {
  let m = require_obj(v, "location")
  {
    func_index: json_int(
      require_field(m, "func_index", "location"),
      "func_index",
    ),
    func_name: require_str(m, "func_name", "location"),
    instr_offset: json_int(
      require_field(m, "instr_offset", "location"),
      "instr_offset",
    ),
    opcode: require_str(m, "opcode", "location"),
  }
}

///|
fn explanation_from_json(v : Json) -> UnboundedExplanation raise WcetError {
  let m = require_obj(v, "explanation")
  let chain_json = require_arr(
    require_field(m, "call_chain", "explanation"),
    "call_chain",
  )
  let chain : Array[String] = []
  for c in chain_json {
    match c {
      String(s) => chain.push(s)
      _ => raise WcetError::WcetJson("call_chain entries must be strings")
    }
  }
  {
    reason_code: require_str(m, "reason_code", "explanation"),
    location: location_from_json(require_field(m, "location", "explanation")),
    call_chain: chain,
    detail: require_str(m, "detail", "explanation"),
    suggestion: require_str(m, "suggestion", "explanation"),
  }
}

///|
/// 解析 `bound-v2` JSON。
pub fn parse_bound_v2_json(text : String) -> BoundV2Report raise WcetError {
  if text.length() > 1048576 {
    raise WcetError::WcetJson("bound-v2 JSON exceeds 1 MiB limit")
  }
  let value = try
    @json.parse(text, reject_duplicate_keys=true, preserve_number_repr=true)
  catch {
    _ => raise WcetError::WcetJson("not valid JSON")
  } noraise {
    v => v
  }
  let m = require_obj(value, "report")
  let allowed = [
    "schema_version", "export", "orig_sha256", "status", "host_work", "fuel_poly",
    "fuel_upper", "max_depth", "max_mem_pages", "param_constraints", "loop_proofs",
    "explanation",
  ]
  for k in m.keys() {
    if !allowed.contains(k) {
      raise WcetError::WcetJson("unknown field in bound-v2 report: " + k)
    }
  }
  match m.get("host_work") {
    Some(String("excluded")) => ()
    Some(_) => raise WcetError::WcetJson("host_work must be \"excluded\"")
    None => ()
  }
  let schema = require_str(m, "schema_version", "report")
  if schema != BOUND_V2_SCHEMA {
    raise WcetError::WcetJson("unsupported schema_version: " + schema)
  }
  let constraints_json = require_arr(
    require_field(m, "param_constraints", "report"),
    "param_constraints",
  )
  let constraints : Array[ParamConstraint] = []
  for c in constraints_json {
    constraints.push(constraint_from_json(c))
  }
  let loops_json = require_arr(
    require_field(m, "loop_proofs", "report"),
    "loop_proofs",
  )
  let loops : Array[AffineLoopProof] = []
  for p in loops_json {
    loops.push(loop_proof_from_json(p))
  }
  let explanation = match require_field(m, "explanation", "report") {
    Null => None
    v => Some(explanation_from_json(v))
  }
  let fuel_poly = match require_field(m, "fuel_poly", "report") {
    Null => None
    String(s) => Some(s)
    _ => raise WcetError::WcetJson("fuel_poly must be a string or null")
  }
  {
    schema_version: schema,
    export_name: require_str(m, "export", "report"),
    orig_sha256: require_str(m, "orig_sha256", "report"),
    status: require_str(m, "status", "report"),
    fuel_poly,
    fuel_upper: json_opt_i64(
      require_field(m, "fuel_upper", "report"),
      "fuel_upper",
    ),
    max_depth: json_opt_int(
      require_field(m, "max_depth", "report"),
      "max_depth",
    ),
    max_mem_pages: json_opt_i64(
      require_field(m, "max_mem_pages", "report"),
      "max_mem_pages",
    ),
    param_constraints: constraints,
    loop_proofs: loops,
    explanation,
  }
}
