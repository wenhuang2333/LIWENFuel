///|
/// LIWENFuel Web ABI（Doc 08 §3.2）。
///
/// 这一层只做 `String -> String`：浏览器把 Wasm 与策略以 Base64/JSON
/// 传入，拿回同样可序列化的 JSON。它只依赖四个后端全绿的核心包，
/// 不导入 `engine`、文件系统或异步运行时，因此可以编译成 `js` ESM
/// 或 `wasm-gc` 模块，直接在 Web Worker 里零上传运行。
///
/// 五个导出：
/// - `web_govern`：治理插桩 + 自检，返回治理后字节、`cert-v2`、见证与统计；
/// - `web_verify_v2`：完整零信任验证（可带原模块与见证）；
/// - `web_bound_v2`：规范 `bound-v2` 报告；
/// - `web_tamper_mutate`：内置 6 种教学级字节篡改；
/// - `web_demo_samples`：4 个内置有效 Wasm 演示模块。

// ---------------------------------------------------------------------------
// JSON 编码
// ---------------------------------------------------------------------------

///|
/// 转义一个 JSON 字符串（保留 UTF-8 字节，控制字符转 `\u00XX`）。
fn json_quote(s : String) -> String {
  let raw = @utf8.encode(s).to_array()
  let out : Array[Byte] = [b'"']
  let mut i = 0
  while i < raw.length() {
    let c = raw[i].to_int()
    if c == 0x22 {
      out.push(b'\\')
      out.push(b'"')
    } else if c == 0x5C {
      out.push(b'\\')
      out.push(b'\\')
    } else if c == 0x0A {
      out.push(b'\\')
      out.push(b'n')
    } else if c == 0x0D {
      out.push(b'\\')
      out.push(b'r')
    } else if c == 0x09 {
      out.push(b'\\')
      out.push(b't')
    } else if c < 0x20 {
      out.push(b'\\')
      out.push(b'u')
      out.push(b'0')
      out.push(b'0')
      let hi = (c >> 4) & 0x0F
      let lo = c & 0x0F
      out.push(hex_digit(hi))
      out.push(hex_digit(lo))
    } else {
      out.push(raw[i])
    }
    i = i + 1
  }
  out.push(b'"')
  @utf8.decode_lossy(Bytes::from_array(out))
}

///|
/// 一个十六进制数字字符。
fn hex_digit(v : Int32) -> Byte {
  if v < 10 {
    (0x30 + v).to_byte()
  } else {
    (0x61 + v - 10).to_byte()
  }
}

///|
/// JSON 布尔。
fn j_bool(v : Bool) -> String {
  if v {
    "true"
  } else {
    "false"
  }
}

///|
/// JSON 整数（`Int`）。
fn j_int(v : Int32) -> String {
  v.to_string()
}

///|
/// JSON 整数（`Int64`）。
fn j_i64(v : Int64) -> String {
  v.to_string()
}

///|
/// 错误对象。
fn error_json(message : String) -> String {
  "{\"ok\":false,\"error\":" + json_quote(message) + "}"
}

///|
/// 一条 V2 违规。
fn violation_to_json(v : @verify_v2.ViolationV2) -> String {
  "{\"code\":" +
  json_quote(v.code) +
  ",\"name\":" +
  json_quote(@verify_v2.violation_v2_name(v.code)) +
  ",\"func_index\":" +
  j_int(v.func_index) +
  ",\"instr_offset\":" +
  j_int(v.instr_offset) +
  ",\"detail\":" +
  json_quote(v.detail) +
  "}"
}

///|
/// 违规数组。
fn violations_to_json(vs : Array[@verify_v2.ViolationV2]) -> String {
  let b = StringBuilder()
  b.write_string("[")
  let mut i = 0
  for v in vs {
    if i > 0 {
      b.write_string(",")
    }
    b.write_string(violation_to_json(v))
    i = i + 1
  }
  b.write_string("]")
  b.to_string()
}

///|
/// 验证报告 JSON。
fn verify_report_to_json(r : @verify_v2.VerifyV2Report) -> String {
  let b = StringBuilder()
  b.write_string("{")
  b.write_string("\"ok\":" + j_bool(r.ok))
  b.write_string(",\"level\":" + json_quote(r.level))
  b.write_string(",\"violations\":" + violations_to_json(r.violations))
  b.write_string(",\"functions_checked\":" + j_int(r.functions_checked))
  b.write_string(",\"charge_points\":" + j_i64(r.charge_points))
  b.write_string(",\"max_segment_cost\":" + j_i64(r.max_segment_cost))
  b.write_string(",\"erased_sha256\":" + json_quote(r.erased_sha256))
  b.write_string(",\"gc_checked\":" + j_bool(r.gc_checked))
  b.write_string("}")
  b.to_string()
}

///|
/// 插桩统计 JSON。
fn stats_to_json(s : @instrument.InstrumentV2Stats) -> String {
  "{\"orig_charge_points\":" +
  j_int(s.orig_charge_points) +
  ",\"opt_charge_points\":" +
  j_int(s.opt_charge_points) +
  ",\"coalesced_regions\":" +
  j_int(s.coalesced_regions) +
  ",\"elided_leaf_funcs\":" +
  j_int(s.elided_leaf_funcs) +
  ",\"elided_nan_sites\":" +
  j_int(s.elided_nan_sites) +
  ",\"nan_inserts\":" +
  j_int(s.nan_inserts) +
  ",\"mem_rewrites\":" +
  j_int(s.mem_rewrites) +
  ",\"tbl_rewrites\":" +
  j_int(s.tbl_rewrites) +
  ",\"stack_guarded\":" +
  j_int(s.stack_guarded) +
  ",\"trace_sites\":" +
  j_int(s.trace_sites) +
  ",\"input_bytes\":" +
  j_int(s.input_bytes) +
  ",\"output_bytes\":" +
  j_int(s.output_bytes) +
  "}"
}

///|
/// 能力审计 JSON（Pass 1 摘要与逐条导入事实）。
fn capability_to_json(c : @policy.CapabilityAuditResult) -> String {
  let b = StringBuilder()
  b.write_string("{\"imported_functions\":" + j_int(c.imported_functions))
  b.write_string(",\"imported_globals\":" + j_int(c.imported_globals))
  b.write_string(",\"imported_memories\":" + j_int(c.imported_memories))
  b.write_string(",\"imported_tables\":" + j_int(c.imported_tables))
  b.write_string(",\"has_start\":" + j_bool(c.has_start))
  b.write_string(",\"has_floats\":" + j_bool(c.has_floats))
  b.write_string(",\"capability_digest\":" + json_quote(c.capability_digest))
  b.write_string(",\"imports\":[")
  let mut i = 0
  for line in c.imports {
    if i > 0 {
      b.write_string(",")
    }
    b.write_string(json_quote(line))
    i = i + 1
  }
  b.write_string("]}")
  b.to_string()
}

///|
/// 一个计费点 JSON。
fn fuel_point_to_json(p : @opt.FuelPoint) -> String {
  "{\"instr_idx\":" +
  j_int(p.instr_idx) +
  ",\"cost\":" +
  j_i64(p.cost) +
  ",\"is_check_only\":" +
  j_bool(p.is_check_only) +
  ",\"is_charge_only\":" +
  j_bool(p.is_charge_only) +
  "}"
}

///|
/// 逐函数明细 JSON。
fn functions_to_json(fs : Array[@instrument.FunctionV2Stats]) -> String {
  let b = StringBuilder()
  b.write_string("[")
  let mut i = 0
  for f in fs {
    if i > 0 {
      b.write_string(",")
    }
    b.write_string("{\"func_index\":" + j_int(f.func_index))
    b.write_string(",\"base_charge_points\":" + j_int(f.base_charge_points))
    b.write_string(",\"opt_charge_points\":" + j_int(f.opt_charge_points))
    b.write_string(",\"max_segment_cost\":" + j_i64(f.max_segment_cost))
    b.write_string(",\"coalesced_regions\":" + j_int(f.coalesced_regions))
    b.write_string(",\"elided_nan_sites\":" + j_int(f.elided_nan_sites))
    b.write_string(",\"elided_leaf\":" + j_bool(f.elided_leaf))
    b.write_string(",\"points\":[")
    let mut k = 0
    for p in f.points {
      if k > 0 {
        b.write_string(",")
      }
      b.write_string(fuel_point_to_json(p))
      k = k + 1
    }
    b.write_string("]}")
    i = i + 1
  }
  b.write_string("]")
  b.to_string()
}

///|
/// 追踪边元数据 JSON。
fn trace_edges_to_json(edges : Array[@trace.TraceEdgeMeta]) -> String {
  let b = StringBuilder()
  b.write_string("[")
  let mut i = 0
  for e in edges {
    if i > 0 {
      b.write_string(",")
    }
    b.write_string("{\"func_index\":" + j_int(e.func_index))
    b.write_string(",\"block_ordinal\":" + j_int(e.block_ordinal))
    b.write_string(",\"instr_index\":" + j_int(e.instr_index))
    b.write_string(",\"edge_id\":" + j_i64(e.edge_id) + "}")
    i = i + 1
  }
  b.write_string("]")
  b.to_string()
}

///|
/// 解码原始模块并给出 CFG 结构摘要；模块不可解码时返回零值。
fn cfg_summary_json(orig : Bytes) -> String {
  let mut functions = 0
  let mut regions = 0
  let mut loops = 0
  let mut recursive_sccs = 0
  let decoded = try @wasm.decode_module(orig) catch {
    _ => None
  } noraise {
    m => Some(m)
  }
  match decoded {
    Some(m) => {
      functions = m.codes.length()
      let cg = @cfg.build_call_graph(m.imported_func_count(), m.codes)
      for flag in cg.is_recursive_scc {
        if flag {
          recursive_sccs = recursive_sccs + 1
        }
      }
      for body in m.codes {
        let tree = @cfg.build_region_tree(body.instrs)
        for node in tree.nodes {
          regions = regions + 1
          if node.kind == @cfg.RegionKind::Loop {
            loops = loops + 1
          }
        }
      }
    }
    None => ()
  }
  "{\"functions\":" +
  j_int(functions) +
  ",\"regions\":" +
  j_int(regions) +
  ",\"loops\":" +
  j_int(loops) +
  ",\"recursive_sccs\":" +
  j_int(recursive_sccs) +
  "}"
}

// ---------------------------------------------------------------------------
// 输入解析
// ---------------------------------------------------------------------------

///|
/// 字符串是否只含空白。
fn is_blank(s : String) -> Bool {
  let mut i = 0
  while i < s.length() {
    let c = s[i].to_int()
    if c != 0x20 && c != 0x09 && c != 0x0A && c != 0x0D {
      return false
    }
    i = i + 1
  }
  true
}

///|
/// 解析策略：空串或 `{}` 使用 LFS-2 默认策略，否则严格解析 `policy-v1`。
fn parse_policy_or_default(
  text : String,
) -> @cost.PolicyIdentity raise @policy.PolicyError {
  if is_blank(text) || text.trim() == "{}" {
    @liwenfuel.default_policy()
  } else {
    @liwenfuel.policy_from_json(text)
  }
}

///|
/// 解析十进制 i64（带溢出检查）。
fn parse_i64_text(text : String) -> Int64? {
  let t = text.trim()
  if t.length() == 0 || t.length() > 21 {
    return None
  }
  let mut i = 0
  let mut neg = false
  if t[0].to_int() == 0x2D {
    neg = true
    i = 1
  }
  if i >= t.length() {
    return None
  }
  let limit : Int64 = if neg {
    -9223372036854775808L
  } else {
    9223372036854775807L
  }
  let cutoff = limit / 10L
  let cutlim = if neg { -(limit % 10L) } else { limit % 10L }
  let mut v : Int64 = 0L
  while i < t.length() {
    let c = t[i].to_int()
    if c < 0x30 || c > 0x39 {
      return None
    }
    let d = (c - 0x30).to_int64()
    if neg {
      if v < cutoff || (v == cutoff && d > cutlim) {
        return None
      }
      v = v * 10L - d
    } else {
      if v > cutoff || (v == cutoff && d > cutlim) {
        return None
      }
      v = v * 10L + d
    }
    i = i + 1
  }
  Some(v)
}

///|
/// JSON 数字或字符串转 i64（拒绝非精确浮点与溢出）。
fn json_i64_value(v : @json.Json) -> Int64? {
  match v {
    @json.Number(d, repr~) =>
      match repr {
        Some(s) => parse_i64_text(s)
        None =>
          if d.is_nan() ||
            d.is_inf() ||
            d.floor() != d ||
            d < -9007199254740991.0 ||
            d > 9007199254740991.0 {
            None
          } else {
            Some(d.to_int64())
          }
      }
    @json.String(s) => parse_i64_text(s)
    _ => None
  }
}

///|
/// 解析 `"idx:min:max"`。
fn parse_param_spec(text : String) -> @wcet.ParamConstraint? {
  let parts : Array[String] = []
  for p in text.split(":") {
    parts.push(p.to_owned())
  }
  if parts.length() != 3 {
    return None
  }
  match
    (
      parse_i64_text(parts[0]),
      parse_i64_text(parts[1]),
      parse_i64_text(parts[2]),
    ) {
    (Some(idx), Some(min), Some(max)) =>
      if idx < 0L || idx > 2147483647L {
        None
      } else {
        Some({ param_idx: idx.to_int(), min, max, })
      }
    _ => None
  }
}

///|
/// 解析参数约束 JSON。接受三种等价写法：
/// - `["0:0:1024"]`
/// - `[[0, 0, 1024]]`
/// - `[{"param_idx":0,"min":0,"max":1024}]`
fn parse_params_json(text : String) -> Array[@wcet.ParamConstraint]? {
  if is_blank(text) {
    return Some([])
  }
  let value = try @json.parse(text, reject_duplicate_keys=true) catch {
    _ => return None
  } noraise {
    v => v
  }
  let items = match value {
    @json.Array(items) => items
    _ => return None
  }
  let out : Array[@wcet.ParamConstraint] = []
  for item in items {
    match item {
      @json.String(s) =>
        match parse_param_spec(s) {
          Some(c) => out.push(c)
          None => return None
        }
      @json.Array(triple) =>
        if triple.length() != 3 {
          return None
        } else {
          match
            (
              json_i64_value(triple[0]),
              json_i64_value(triple[1]),
              json_i64_value(triple[2]),
            ) {
            (Some(idx), Some(min), Some(max)) =>
              if idx < 0L || idx > 2147483647L {
                return None
              } else {
                out.push({ param_idx: idx.to_int(), min, max, })
              }
            _ => return None
          }
        }
      @json.Object(m) => {
        // 拒绝未知键与重复别名键（param_idx/idx/index 只能出现一个）。
        let mut idx_key : String? = None
        for k, _ in m {
          if k == "param_idx" || k == "idx" || k == "index" {
            match idx_key {
              Some(_) => return None
              None => idx_key = Some(k)
            }
          } else if k != "min" && k != "max" {
            return None
          }
        }
        let idx = match idx_key {
          Some(k) => m.get(k).bind(json_i64_value)
          None => None
        }
        let min = m.get("min").bind(json_i64_value)
        let max = m.get("max").bind(json_i64_value)
        match (idx, min, max) {
          (Some(idx), Some(min), Some(max)) =>
            if idx < 0L || idx > 2147483647L {
              return None
            } else {
              out.push({ param_idx: idx.to_int(), min, max, })
            }
          _ => return None
        }
      }
      _ => return None
    }
  }
  Some(out)
}

// ---------------------------------------------------------------------------
// 导出 1：治理
// ---------------------------------------------------------------------------

///|
/// 治理一个 Base64 Wasm 模块并立即自检。
///
/// 返回 `{ ok, governed_base64, cert_v2, opt_witness, stats,
/// policy_summary, cfg_summary, verify_initial }`；失败时返回
/// `{ ok: false, error }`。自检不过时 `ok` 仍为 `true`（插桩本身完成），
/// 但 `verify_initial.ok` 为 `false`，调用方必须 fail-closed。
#export_name("web_govern")
pub fn web_govern(wasm_base64 : String, policy_json : String) -> String {
  let bytes = match base64_decode(wasm_base64) {
    Some(b) => b
    None => return error_json("invalid base64 Wasm")
  }
  let policy = try parse_policy_or_default(policy_json) catch {
    e => return error_json("policy: " + e.describe())
  } noraise {
    p => p
  }
  let governed = try @liwenfuel.govern(bytes, policy) catch {
    e => return error_json("govern: " + e.describe())
  } noraise {
    r => r
  }
  let verify = @liwenfuel.verify_v2(
    governed.bytes,
    policy,
    original=bytes,
    witness=governed.witness,
  )
  let b = StringBuilder()
  b.write_string("{")
  b.write_string("\"ok\":true")
  b.write_string(
    ",\"governed_base64\":" + json_quote(base64_encode(governed.bytes)),
  )
  b.write_string(",\"cert_v2\":" + @cert.encode_certificate_v2(governed.cert))
  // 以 JSON 字符串给出，浏览器可以把该字段原样回传给 web_verify_v2。
  b.write_string(
    ",\"opt_witness\":" + json_quote(@cert.encode_opt_witness(governed.witness)),
  )
  b.write_string(",\"stats\":" + stats_to_json(governed.stats))
  b.write_string(",\"functions\":" + functions_to_json(governed.functions))
  b.write_string(
    ",\"capability_audit\":" + capability_to_json(governed.capability_audit),
  )
  b.write_string(
    ",\"trace_edges\":" + trace_edges_to_json(governed.trace_edges),
  )
  b.write_string(",\"policy_summary\":" + @policy.encode_policy_json(policy))
  b.write_string(",\"cfg_summary\":" + cfg_summary_json(bytes))
  b.write_string(",\"verify_initial\":" + verify_report_to_json(verify))
  b.write_string("}")
  b.to_string()
}

// ---------------------------------------------------------------------------
// 导出 2：零信任验证
// ---------------------------------------------------------------------------

///|
/// 零信任验证一个 Base64 计量模块。
///
/// `orig_base64` 非空时做原模块绑定；`witness_json` 非空时复核优化见证。
#export_name("web_verify_v2")
pub fn web_verify_v2(
  metered_base64 : String,
  orig_base64 : String,
  policy_json : String,
  witness_json : String,
) -> String {
  let metered = match base64_decode(metered_base64) {
    Some(b) => b
    None => return error_json("invalid base64 metered module")
  }
  let original = if is_blank(orig_base64) {
    None
  } else {
    match base64_decode(orig_base64) {
      Some(b) => Some(b)
      None => return error_json("invalid base64 original module")
    }
  }
  let policy = try parse_policy_or_default(policy_json) catch {
    e => return error_json("policy: " + e.describe())
  } noraise {
    p => p
  }
  let witness = if is_blank(witness_json) {
    None
  } else {
    let w = try @cert.parse_opt_witness_strict(witness_json) catch {
      _ => return error_json("witness: invalid opt-witness JSON")
    } noraise {
      w => w
    }
    Some(w)
  }
  let report = match original {
    Some(orig) =>
      match witness {
        Some(w) =>
          @liwenfuel.verify_v2(metered, policy, original=orig, witness=w)
        None => @liwenfuel.verify_v2(metered, policy, original=orig)
      }
    None =>
      match witness {
        Some(w) => @liwenfuel.verify_v2(metered, policy, witness=w)
        None => @liwenfuel.verify_v2(metered, policy)
      }
  }
  let b = StringBuilder()
  b.write_string("{")
  b.write_string("\"ok\":" + j_bool(report.ok))
  b.write_string(",\"level\":" + json_quote(report.level))
  b.write_string(",\"violations\":" + violations_to_json(report.violations))
  b.write_string(",\"functions_checked\":" + j_int(report.functions_checked))
  b.write_string(",\"charge_points\":" + j_i64(report.charge_points))
  b.write_string(",\"max_segment_cost\":" + j_i64(report.max_segment_cost))
  b.write_string(",\"erased_sha256\":" + json_quote(report.erased_sha256))
  b.write_string(",\"gc_checked\":" + j_bool(report.gc_checked))
  b.write_string(",\"cert_v2\":")
  match report.cert {
    Some(c) => b.write_string(@cert.encode_certificate_v2(c))
    None => b.write_string("null")
  }
  b.write_string("}")
  b.to_string()
}

// ---------------------------------------------------------------------------
// 导出 3：静态上界
// ---------------------------------------------------------------------------

///|
/// 对 Base64 模块的指定导出做 `bound-v2` 分析，返回规范 `bound-v2` JSON。
#export_name("web_bound_v2")
pub fn web_bound_v2(
  wasm_base64 : String,
  export_name : String,
  params_json : String,
) -> String {
  let bytes = match base64_decode(wasm_base64) {
    Some(b) => b
    None => return error_json("invalid base64 Wasm")
  }
  let params = match parse_params_json(params_json) {
    Some(p) => p
    None => return error_json("invalid params_json")
  }
  let report = try @liwenfuel.bound_v2(bytes, export_name, params) catch {
    WcetDecode(m) => return error_json("bound: " + m)
    WcetExportNotFound(m) => return error_json("bound: " + m)
    WcetAnalysisFailed(m) => return error_json("bound: " + m)
    WcetJson(m) => return error_json("bound: " + m)
  } noraise {
    r => r
  }
  @wcet.encode_bound_v2_json(report)
}
