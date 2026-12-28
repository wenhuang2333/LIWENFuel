///|
/// `BoundProofV2`：`bound-v2` 多维上界的可携带证明与独立检查器。
///
/// 本文件只依赖 TCB 白名单（`wasm`、`cost`、`cert`、`verify`、
/// `verify_v2`、`symbolic`），绝不依赖 `src/wcet`：检查器从原始字节独立
/// 重算模块摘要、导出存在性、循环指令位置、无回绕不等式与调用边无环性，
/// 不复跑分析器。

///|
/// 一个循环见证。
pub(all) struct LoopCertV2 {
  func_index : Int32
  loop_offset : Int32
  iv_local : Int32
  step : Int64
  is_increment : Bool
  cmp_op : String
  upper_bound : Int64
  iter_upper : Int64
  wrap_free_proved : Bool
}

///|
/// 一条调用替换边。
pub(all) struct CallSubstCertV2 {
  caller_func : Int32
  callee_func : Int32
  is_tail : Bool
}

///|
/// `bound-proof-v2` 证明对象。
pub(all) struct BoundProofV2 {
  schema_version : String
  export_name : String
  orig_sha256 : String
  fuel_upper : Int64
  max_depth : Int32
  max_mem_pages : Int64
  loops : Array[LoopCertV2]
  calls : Array[CallSubstCertV2]
}

///|
/// 独立检查结果。
pub(all) struct BoundProofV2Check {
  ok : Bool
  /// `verified` / `counterexample`
  result : String
  code : String
  message : String
  checks : Array[String]
}

///|
/// schema 版本。
pub const BOUND_PROOF_V2_SCHEMA : String = "bound-proof-v2"

// ---------------------------------------------------------------------------
// 编码
// ---------------------------------------------------------------------------

///|
fn b2_bool(v : Bool) -> String {
  if v {
    "true"
  } else {
    "false"
  }
}

///|
fn loop_cert_json(l : LoopCertV2) -> String {
  "{\"func_index\":" +
  l.func_index.to_string() +
  ",\"loop_offset\":" +
  l.loop_offset.to_string() +
  ",\"iv_local\":" +
  l.iv_local.to_string() +
  ",\"step\":" +
  l.step.to_string() +
  ",\"is_increment\":" +
  b2_bool(l.is_increment) +
  ",\"cmp_op\":" +
  json_q(l.cmp_op) +
  ",\"upper_bound\":" +
  l.upper_bound.to_string() +
  ",\"iter_upper\":" +
  l.iter_upper.to_string() +
  ",\"wrap_free_proved\":" +
  b2_bool(l.wrap_free_proved) +
  "}"
}

///|
fn call_cert_json(c : CallSubstCertV2) -> String {
  "{\"caller_func\":" +
  c.caller_func.to_string() +
  ",\"callee_func\":" +
  c.callee_func.to_string() +
  ",\"is_tail\":" +
  b2_bool(c.is_tail) +
  "}"
}

///|
/// 规范 JSON 编码。
pub fn encode_bound_proof_v2(p : BoundProofV2) -> String {
  let b = StringBuilder()
  b.write_string("{\n")
  b.write_string(
    "  \"schema_version\": " + json_q(BOUND_PROOF_V2_SCHEMA) + ",\n",
  )
  b.write_string("  \"export\": " + json_q(p.export_name) + ",\n")
  b.write_string("  \"orig_sha256\": " + json_q(p.orig_sha256) + ",\n")
  b.write_string("  \"fuel_upper\": " + p.fuel_upper.to_string() + ",\n")
  b.write_string("  \"max_depth\": " + p.max_depth.to_string() + ",\n")
  b.write_string("  \"max_mem_pages\": " + p.max_mem_pages.to_string() + ",\n")
  b.write_string("  \"loops\": [")
  let mut i = 0
  for l in p.loops {
    if i > 0 {
      b.write_string(",")
    }
    b.write_string("\n    " + loop_cert_json(l))
    i = i + 1
  }
  if i > 0 {
    b.write_string("\n  ")
  }
  b.write_string("],\n")
  b.write_string("  \"calls\": [")
  let mut j = 0
  for c in p.calls {
    if j > 0 {
      b.write_string(",")
    }
    b.write_string("\n    " + call_cert_json(c))
    j = j + 1
  }
  if j > 0 {
    b.write_string("\n  ")
  }
  b.write_string("]\n")
  b.write_string("}")
  b.to_string()
}

// ---------------------------------------------------------------------------
// 解析
// ---------------------------------------------------------------------------

///|
/// 精确解析非负十进制整数，避免 JSON Double 在 2^53 以上丢精度。
fn b2_parse_u64(text : String, what : String) -> Int64 raise ProofError {
  if text.length() == 0 {
    raise ProofError::ProofMalformed(what + " must be a non-negative integer")
  }
  let mut acc = 0L
  let mut i = 0
  while i < text.length() {
    let c = text[i].to_int()
    if c < 0x30 || c > 0x39 {
      raise ProofError::ProofMalformed(what + " must be a non-negative integer")
    }
    let d = (c - 0x30).to_int64()
    if acc > (9223372036854775807L - d) / 10L {
      raise ProofError::ProofMalformed(what + " overflows i64")
    }
    acc = acc * 10L + d
    i = i + 1
  }
  acc
}

///|
fn b2_u64_field(
  fields : Map[String, Json],
  key : String,
  what : String,
) -> Int64 raise ProofError {
  match fields.get(key) {
    Some(Number(_, repr~)) =>
      match repr {
        Some(text) => b2_parse_u64(text, what + "." + key)
        None =>
          raise ProofError::ProofMalformed(
            what + "." + key + " must carry an exact integer representation",
          )
      }
    _ =>
      raise ProofError::ProofMalformed(what + "." + key + " must be an integer")
  }
}

///|
fn b2_bool_field(
  fields : Map[String, Json],
  key : String,
  what : String,
) -> Bool raise ProofError {
  match fields.get(key) {
    Some(True) => true
    Some(False) => false
    _ =>
      raise ProofError::ProofMalformed(what + "." + key + " must be a boolean")
  }
}

///|
fn parse_loop_cert(v : Json) -> LoopCertV2 raise ProofError {
  let f = match v {
    Object(m) => m
    _ => raise ProofError::ProofMalformed("loops entries must be objects")
  }
  require_keys(
    f,
    [
      "func_index", "loop_offset", "iv_local", "step", "is_increment", "cmp_op",
      "upper_bound", "iter_upper", "wrap_free_proved",
    ],
    "loops entry",
  )
  {
    func_index: require_int(f, "func_index", "loops entry"),
    loop_offset: require_int(f, "loop_offset", "loops entry"),
    iv_local: require_int(f, "iv_local", "loops entry"),
    step: b2_u64_field(f, "step", "loops entry"),
    is_increment: b2_bool_field(f, "is_increment", "loops entry"),
    cmp_op: require_string(f, "cmp_op", "loops entry"),
    upper_bound: b2_u64_field(f, "upper_bound", "loops entry"),
    iter_upper: b2_u64_field(f, "iter_upper", "loops entry"),
    wrap_free_proved: b2_bool_field(f, "wrap_free_proved", "loops entry"),
  }
}

///|
fn parse_call_cert(v : Json) -> CallSubstCertV2 raise ProofError {
  let f = match v {
    Object(m) => m
    _ => raise ProofError::ProofMalformed("calls entries must be objects")
  }
  require_keys(f, ["caller_func", "callee_func", "is_tail"], "calls entry")
  {
    caller_func: require_int(f, "caller_func", "calls entry"),
    callee_func: require_int(f, "callee_func", "calls entry"),
    is_tail: b2_bool_field(f, "is_tail", "calls entry"),
  }
}

///|
/// 解析并严格校验 `bound-proof-v2`。
pub fn parse_bound_proof_v2(text : String) -> BoundProofV2 raise ProofError {
  if @utf8.encode(text).length() > PROOF_MAX_BYTES {
    raise ProofError::ProofResourceLimit(
      "proof exceeds " + PROOF_MAX_BYTES.to_string() + " bytes",
    )
  }
  let value = try
    @json.parse(text, reject_duplicate_keys=true, preserve_number_repr=true)
  catch {
    _ => raise ProofError::ProofMalformed("proof is not valid JSON")
  } noraise {
    v => v
  }
  let top = match value {
    Object(fields) => fields
    _ => raise ProofError::ProofMalformed("proof must be a JSON object")
  }
  require_keys(
    top,
    [
      "schema_version", "export", "orig_sha256", "fuel_upper", "max_depth", "max_mem_pages",
      "loops", "calls",
    ],
    "proof",
  )
  let schema = require_string(top, "schema_version", "proof")
  if schema != BOUND_PROOF_V2_SCHEMA {
    raise ProofError::ProofUnsupported("unsupported proof schema: " + schema)
  }
  let loops_json = require_array(top, "loops", "proof")
  if loops_json.length() > BOUND_MAX_LOOPS {
    raise ProofError::ProofResourceLimit("too many loop certificates")
  }
  let loops : Array[LoopCertV2] = []
  for item in loops_json {
    loops.push(parse_loop_cert(item))
  }
  let calls_json = require_array(top, "calls", "proof")
  if calls_json.length() > BOUND_MAX_CALLS {
    raise ProofError::ProofResourceLimit("too many call certificates")
  }
  let calls : Array[CallSubstCertV2] = []
  for item in calls_json {
    calls.push(parse_call_cert(item))
  }
  {
    schema_version: schema,
    export_name: require_string(top, "export", "proof"),
    orig_sha256: require_hex64(top, "orig_sha256", "proof"),
    fuel_upper: b2_u64_field(top, "fuel_upper", "proof"),
    max_depth: require_int(top, "max_depth", "proof"),
    max_mem_pages: b2_u64_field(top, "max_mem_pages", "proof"),
    loops,
    calls,
  }
}

// ---------------------------------------------------------------------------
// 独立检查
// ---------------------------------------------------------------------------

///|
fn b2_ok(checks : Array[String]) -> BoundProofV2Check {
  { ok: true, result: "verified", code: "verified", message: "", checks, }
}

///|
fn b2_fail(
  code : String,
  message : String,
  checks : Array[String],
) -> BoundProofV2Check {
  { ok: false, result: "counterexample", code, message, checks, }
}

///|
/// 解析十进制小整数（比较操作码里的位宽）。
fn parse_width_digits(s : StringView) -> Int32? {
  if s.length() == 0 {
    return None
  }
  let mut acc = 0
  let mut i = 0
  while i < s.length() {
    let c = s[i].to_int()
    if c < 0x30 || c > 0x39 {
      return None
    }
    acc = acc * 10 + (c - 0x30)
    if acc > 1000 {
      return None
    }
    i = i + 1
  }
  Some(acc)
}

///|
/// 解析比较操作码：返回 `(width, signed, op)`。
fn parse_cmp_op(s : String) -> (Int32, Bool, String)? {
  if s.length() >= 3 && s[0:2].to_owned() == "ne" {
    // ne_i32 / ne_i64
    let width = match parse_width_digits(s[3:]) {
      Some(w) => w
      None => return None
    }
    if width == 32 || width == 64 {
      return Some((width, false, "ne"))
    }
    return None
  }
  if s.length() < 5 {
    return None
  }
  let op = s[0:2].to_owned()
  if !(op == "lt" || op == "le" || op == "gt" || op == "ge") {
    return None
  }
  if s[2].to_int() != 0x5F {
    return None
  }
  let sign = s[3].to_int()
  let signed = if sign == 0x73 {
    true
  } else if sign == 0x75 {
    false
  } else {
    return None
  }
  let width = match parse_width_digits(s[4:]) {
    Some(w) => w
    None => return None
  }
  if width == 32 || width == 64 {
    Some((width, signed, op))
  } else {
    None
  }
}

///|
fn wrap_ok(l : LoopCertV2) -> Bool {
  let parsed = match parse_cmp_op(l.cmp_op) {
    Some(p) => p
    None => return false
  }
  let width = parsed.0
  let signed = parsed.1
  let op = parsed.2
  if l.step <= 0L {
    return false
  }
  if l.is_increment {
    let limit : Int64 = if width == 32 {
      if signed {
        2147483647L
      } else {
        4294967295L
      }
    } else if signed {
      9223372036854775807L
    } else {
      // Unsigned 64-bit upper bound does not fit in non-negative signed Int64 without wrap check.
      return false
    }
    let slack : Int64 = if op == "lt" {
      l.step - 1L
    } else if op == "le" {
      l.step
    } else {
      return false
    }
    if slack < 0L || slack > limit {
      return false
    }
    l.upper_bound <= limit - slack
  } else {
    let min_limit : Int64 = if width == 32 {
      if signed {
        -2147483648L
      } else {
        0L
      }
    } else if signed {
      -9223372036854775807L
    } else {
      0L
    }
    if op == "ne" {
      // ne 0 countdown 只允许单位步长与零下界。
      return l.upper_bound == 0L && l.step == 1L
    }
    let slack : Int64 = if op == "gt" {
      l.step - 1L
    } else if op == "ge" {
      l.step
    } else {
      return false
    }
    if slack < 0L {
      return false
    }
    if min_limit > 9223372036854775807L - slack {
      return false
    }
    l.upper_bound >= min_limit + slack
  }
}

///|
/// 声明的调用边是否真的对应模块中的 call/return_call。
fn call_edge_exists(
  instrs : Array[@wasm.Instr],
  callee : Int32,
  is_tail : Bool,
) -> Bool {
  let want = if is_tail { 0x12 } else { 0x10 }
  for ins in instrs {
    if ins.opcode == want {
      match ins.imm {
        @wasm.Imm::Idx(t) => if t == callee { return true }
        _ => ()
      }
    }
  }
  false
}

///|
/// 深度优先检测声明的调用边是否有环。
fn dfs_cycle(
  u : Int32,
  adj : Array[Array[Int32]],
  color : Array[Int32],
) -> Bool {
  color[u] = 1
  for v in adj[u] {
    if color[v] == 1 {
      return true
    }
    if color[v] == 0 && dfs_cycle(v, adj, color) {
      return true
    }
  }
  color[u] = 2
  false
}

///|
fn calls_acyclic(calls : Array[CallSubstCertV2], n : Int32) -> Bool {
  let adj : Array[Array[Int32]] = []
  let mut i = 0
  while i < n {
    adj.push([])
    i = i + 1
  }
  for c in calls {
    adj[c.caller_func].push(c.callee_func)
  }
  let color = Array::make(n, 0)
  let mut u = 0
  while u < n {
    if color[u] == 0 && dfs_cycle(u, adj, color) {
      return false
    }
    u = u + 1
  }
  true
}

///|
/// 计算调用 DAG 的最长深度（单函数深度为 1）。
fn dag_max_depth(
  calls : Array[CallSubstCertV2],
  n : Int32,
  root : Int32,
) -> Int32 {
  let memo : Array[Int32] = Array::make(n, 0)
  let adj : Array[Array[Int32]] = Array::makei(n, fn(_) { [] })
  for c in calls {
    if c.caller_func >= 0 &&
      c.caller_func < n &&
      c.callee_func >= 0 &&
      c.callee_func < n {
      adj[c.caller_func].push(c.callee_func)
    }
  }
  fn go(u : Int32, depth_rem : Int32) -> Int32 {
    if u < 0 || u >= n || depth_rem <= 0 {
      return 1
    }
    if memo[u] > 0 {
      return memo[u]
    }
    let mut best = 1
    for v in adj[u] {
      let cand = 1 + go(v, depth_rem - 1)
      if cand > best {
        best = cand
      }
    }
    memo[u] = best
    best
  }
  go(root, n + 1)
}

///|
/// 检查循环体内是否实际包含对 `iv_local` 的 `step` 步长更新、比较边界及仅一次 `iv_local` 写入。
fn verify_loop_body_v2(
  body : @wasm.FuncBody,
  loop_offset : Int32,
  l : LoopCertV2,
) -> Bool {
  let instrs = body.instrs
  let mut start = -1
  let mut idx = 0
  while idx < instrs.length() {
    if instrs[idx].offset == loop_offset && instrs[idx].opcode == 0x03 {
      start = idx
      break
    }
    idx = idx + 1
  }
  if start < 0 {
    return false
  }
  // 找到匹配的 end
  let mut depth = 1
  let mut end_idx = -1
  let mut k = start + 1
  while k < instrs.length() {
    let op = instrs[k].opcode
    if op == 0x02 || op == 0x03 || op == 0x04 {
      depth = depth + 1
    } else if op == 0x0B {
      depth = depth - 1
      if depth == 0 {
        end_idx = k
        break
      }
    }
    k = k + 1
  }
  if end_idx < 0 {
    return false
  }
  let mut iv_writes = 0
  let mut saw_step_update = false
  let mut saw_cmp = false
  let want_update_op = if l.is_increment {
    if l.cmp_op.has_suffix("64") {
      0x7C
    } else {
      0x6A
    }
  } else if l.cmp_op.has_suffix("64") {
    0x7D
  } else {
    0x6B
  }
  let want_cmp_op = match l.cmp_op {
    "lt_u32" => 0x49
    "lt_s32" => 0x48
    "le_u32" => 0x4D
    "le_s32" => 0x4C
    "gt_u32" => 0x4B
    "gt_s32" => 0x4A
    "ge_u32" => 0x4F
    "ge_s32" => 0x4E
    "ne_u32" | "ne_s32" => 0x47
    "lt_u64" => 0x54
    "lt_s64" => 0x53
    "le_u64" => 0x58
    "le_s64" => 0x57
    "gt_u64" => 0x56
    "gt_s64" => 0x55
    "ge_u64" => 0x5A
    "ge_s64" => 0x59
    "ne_u64" | "ne_s64" => 0x52
    _ => -1
  }
  if want_cmp_op < 0 {
    return false
  }
  let mut i = start + 1
  while i < end_idx {
    let op = instrs[i].opcode
    if op == 0x21 || op == 0x22 {
      match instrs[i].imm {
        @wasm.Imm::Idx(loc) =>
          if loc == l.iv_local {
            iv_writes = iv_writes + 1
          }
        _ => ()
      }
    }
    if i + 3 < end_idx &&
      instrs[i].opcode == 0x20 &&
      (match instrs[i].imm {
        @wasm.Imm::Idx(loc) => loc == l.iv_local
        _ => false
      }) &&
      (
        (
          instrs[i + 1].opcode == 0x41 &&
          (match instrs[i + 1].imm {
            @wasm.Imm::I32(v) => v.to_int64() == l.step
            _ => false
          })
        ) ||
        (
          instrs[i + 1].opcode == 0x42 &&
          (match instrs[i + 1].imm {
            @wasm.Imm::I64(v) => v == l.step
            _ => false
          })
        )
      ) &&
      instrs[i + 2].opcode == want_update_op &&
      (instrs[i + 3].opcode == 0x21 || instrs[i + 3].opcode == 0x22) &&
      (match instrs[i + 3].imm {
        @wasm.Imm::Idx(loc) => loc == l.iv_local
        _ => false
      }) {
      saw_step_update = true
    }
    if i + 2 < end_idx &&
      instrs[i].opcode == 0x20 &&
      (match instrs[i].imm {
        @wasm.Imm::Idx(loc) => loc == l.iv_local
        _ => false
      }) &&
      (
        (
          instrs[i + 1].opcode == 0x41 &&
          (match instrs[i + 1].imm {
            @wasm.Imm::I32(v) => v.to_int64() == l.upper_bound
            _ => false
          })
        ) ||
        (
          instrs[i + 1].opcode == 0x42 &&
          (match instrs[i + 1].imm {
            @wasm.Imm::I64(v) => v == l.upper_bound
            _ => false
          })
        )
      ) &&
      instrs[i + 2].opcode == want_cmp_op {
      saw_cmp = true
    }
    i = i + 1
  }
  iv_writes == 1 && saw_step_update && saw_cmp
}

///|
/// 独立验证一份 `BoundProofV2`。
pub fn verify_bound_proof_v2(
  orig_bytes : Bytes,
  proof : BoundProofV2,
) -> BoundProofV2Check {
  let checks : Array[String] = []
  let sha = @cert.sha256_hex(orig_bytes)
  if sha != proof.orig_sha256 {
    return b2_fail(
      "BP2-101", "orig_sha256 does not match the supplied bytes", checks,
    )
  }
  checks.push("BP2-101")
  let m = try @wasm.decode_module(orig_bytes) catch {
    _ => return b2_fail("BP2-102", "cannot decode the original module", checks)
  } noraise {
    x => x
  }
  checks.push("BP2-102")
  let imported = m.imported_func_count()
  let total = imported + m.codes.length()
  let mut export_idx = -1
  for e in m.exports {
    if e.kind == 0x00 && e.name == proof.export_name {
      export_idx = e.index
    }
  }
  if export_idx < imported || export_idx >= total {
    return b2_fail(
      "BP2-103",
      "defined export not found: " + proof.export_name,
      checks,
    )
  }
  checks.push("BP2-103")
  if proof.fuel_upper < 0L ||
    (
      proof.fuel_upper == 0L &&
      m.codes[export_idx - imported].instrs.length() > 1
    ) {
    return b2_fail(
      "BP2-104", "fuel_upper must be non-negative and positive for non-empty bodies",
      checks,
    )
  }
  checks.push("BP2-104")
  if proof.max_depth < 1 {
    return b2_fail("BP2-105", "max_depth must be at least 1", checks)
  }
  checks.push("BP2-105")
  let limits = try @wasm.decode_memory_limits(m) catch {
    _ => return b2_fail("BP2-106", "cannot decode memory limits", checks)
  } noraise {
    x => x
  }
  let mut has_mem_grow = false
  for body in m.codes {
    for ins in body.instrs {
      if ins.opcode == 0x40 {
        has_mem_grow = true
      }
    }
  }
  let mut initial = 0L
  for l in limits {
    initial = initial + l.min.to_int64()
    if has_mem_grow {
      match l.max {
        Some(mx) =>
          if proof.max_mem_pages < mx.to_int64() {
            return b2_fail(
              "BP2-106", "max_mem_pages is below declared memory maximum while memory.grow is present",
              checks,
            )
          }
        None =>
          return b2_fail(
            "BP2-106", "unbounded memory with memory.grow cannot be bounded by max_mem_pages",
            checks,
          )
      }
    }
  }
  if proof.max_mem_pages < initial {
    return b2_fail(
      "BP2-106", "max_mem_pages is below the module's initial page count", checks,
    )
  }
  checks.push("BP2-106")
  // 循环见证：必须覆盖模块中的全部 0x03 循环，且循环体满足归纳更新与比较条件。
  let covered_loops : Map[String, Bool] = Map([])
  for l in proof.loops {
    if l.func_index < imported || l.func_index >= total {
      return b2_fail("BP2-201", "loop func_index is out of range", checks)
    }
    let body = m.codes[l.func_index - imported]
    let mut found = false
    for ins in body.instrs {
      if ins.offset == l.loop_offset && ins.opcode == 0x03 {
        found = true
      }
    }
    if !found {
      return b2_fail(
        "BP2-202", "loop certificate does not point to a 0x03 loop instruction",
        checks,
      )
    }
    if l.step <= 0L {
      return b2_fail("BP2-203", "loop step must be positive", checks)
    }
    if !l.wrap_free_proved {
      return b2_fail(
        "BP2-204", "loop certificate does not prove wrap-around freedom", checks,
      )
    }
    if !wrap_ok(l) {
      return b2_fail(
        "BP2-205", "loop wrap-around inequality does not hold", checks,
      )
    }
    if l.iter_upper < 0L {
      return b2_fail(
        "BP2-206", "iteration upper bound must be non-negative", checks,
      )
    }
    if l.iv_local < 0 {
      return b2_fail(
        "BP2-207", "induction variable local index must be non-negative", checks,
      )
    }
    if !verify_loop_body_v2(body, l.loop_offset, l) {
      return b2_fail(
        "BP2-208", "loop body does not match declared induction variable, step, or comparison",
        checks,
      )
    }
    covered_loops.set(
      l.func_index.to_string() + ":" + l.loop_offset.to_string(),
      true,
    )
    checks.push("BP2-201")
    checks.push("BP2-202")
    checks.push("BP2-203")
    checks.push("BP2-204")
    checks.push("BP2-205")
    checks.push("BP2-206")
    checks.push("BP2-207")
    checks.push("BP2-208")
  }
  let mut fi = 0
  while fi < m.codes.length() {
    let abs = imported + fi
    for ins in m.codes[fi].instrs {
      if ins.opcode == 0x03 {
        let key = abs.to_string() + ":" + ins.offset.to_string()
        if !covered_loops.contains(key) {
          return b2_fail(
            "BP2-202",
            "module contains a loop not covered by any loop certificate: " + key,
            checks,
          )
        }
      }
    }
    fi = fi + 1
  }
  // 调用边：拒绝间接/引用调用，并要求覆盖全部直接调用边。
  let covered_calls : Map[String, Bool] = Map([])
  for c in proof.calls {
    if c.caller_func < imported ||
      c.caller_func >= total ||
      c.callee_func < 0 ||
      c.callee_func >= total {
      return b2_fail(
        "BP2-301", "call certificate index is out of range", checks,
      )
    }
    let body = m.codes[c.caller_func - imported]
    if !call_edge_exists(body.instrs, c.callee_func, c.is_tail) {
      return b2_fail(
        "BP2-302", "call certificate does not match a call instruction", checks,
      )
    }
    let key = c.caller_func.to_string() +
      ":" +
      c.callee_func.to_string() +
      ":" +
      b2_bool(c.is_tail)
    covered_calls.set(key, true)
    checks.push("BP2-301")
    checks.push("BP2-302")
  }
  let mut ci = 0
  while ci < m.codes.length() {
    let abs = imported + ci
    for ins in m.codes[ci].instrs {
      if ins.opcode == 0x11 ||
        ins.opcode == 0x13 ||
        ins.opcode == 0x14 ||
        ins.opcode == 0x15 {
        return b2_fail(
          "BP2-304", "indirect or reference call is not covered by BoundProofV2",
          checks,
        )
      }
      if ins.opcode == 0x10 || ins.opcode == 0x12 {
        match ins.imm {
          @wasm.Imm::Idx(t) => {
            let key = abs.to_string() +
              ":" +
              t.to_string() +
              ":" +
              b2_bool(ins.opcode == 0x12)
            if !covered_calls.contains(key) {
              return b2_fail(
                "BP2-302",
                "module contains a direct call not covered by call certificates: " +
                key,
                checks,
              )
            }
          }
          _ =>
            return b2_fail("BP2-302", "malformed direct call immediate", checks)
        }
      }
    }
    ci = ci + 1
  }
  if !calls_acyclic(proof.calls, total) {
    return b2_fail("BP2-303", "declared call edges contain a cycle", checks)
  }
  let min_depth = dag_max_depth(proof.calls, total, export_idx)
  if proof.max_depth < min_depth {
    return b2_fail(
      "BP2-105", "max_depth is below call DAG longest path depth", checks,
    )
  }
  checks.push("BP2-303")
  b2_ok(checks)
}
