///|
/// 已发布 GC 类型节结构图的严格读取与制品绑定（远期规划 §3.2 / §4.2）。
///
/// `gc-check-graph --graph FILE` 读取一份外部 `gc-type-graph-v1` 报告，
/// 从报告字段重建规范文本并重算 `graph_sha256`，再交给第二实现重建类型节
/// 并逐行比对。字段不可解释时为畸形输入；摘要、模块或结构不一致时返回
/// `mismatch`，不返回 `verified`。

///|
pub const GC_GRAPH_REPORT_MAX_TYPES : Int32 = 1048576

///|
fn graphr_nullable_int(
  fields : Map[String, Json],
  key : String,
  label : String,
) -> Int32? raise @wasm.LfError {
  match planr_field(fields, key, label) {
    Null => None
    Number(d, ..) =>
      if d < 0.0 || d > 2147483647.0 || d.to_int().to_double() != d {
        raise @wasm.LfError::Malformed(
          label + "." + key + " must be a non-negative integer or null",
          -1,
        )
      } else {
        Some(d.to_int())
      }
    _ =>
      raise @wasm.LfError::Malformed(
        label + "." + key + " must be an integer or null",
        -1,
      )
  }
}

///|
fn graphr_int_array(
  fields : Map[String, Json],
  key : String,
  label : String,
) -> Array[Int32] raise @wasm.LfError {
  let raw = match planr_field(fields, key, label) {
    Array(list) => list
    _ =>
      raise @wasm.LfError::Malformed(
        label + "." + key + " must be an array",
        -1,
      )
  }
  if raw.length() > GC_GRAPH_REPORT_MAX_TYPES {
    raise @wasm.LfError::LimitExceeded(
      label + "." + key + " has too many entries",
    )
  }
  let out : Array[Int32] = []
  for item in raw {
    match item {
      Number(d, ..) =>
        if d < 0.0 || d > 2147483647.0 || d.to_int().to_double() != d {
          raise @wasm.LfError::Malformed(
            label + "." + key + " must contain non-negative integers",
            -1,
          )
        } else {
          out.push(d.to_int())
        }
      _ =>
        raise @wasm.LfError::Malformed(
          label + "." + key + " must contain integers",
          -1,
        )
    }
  }
  out
}

///|
fn graphr_string_array(
  fields : Map[String, Json],
  key : String,
  label : String,
) -> Array[String] raise @wasm.LfError {
  let raw = match planr_field(fields, key, label) {
    Array(list) => list
    _ =>
      raise @wasm.LfError::Malformed(
        label + "." + key + " must be an array",
        -1,
      )
  }
  if raw.length() > GC_GRAPH_REPORT_MAX_TYPES {
    raise @wasm.LfError::LimitExceeded(
      label + "." + key + " has too many entries",
    )
  }
  let out : Array[String] = []
  for item in raw {
    match item {
      String(value) =>
        if value.length() == 0 {
          raise @wasm.LfError::Malformed(
            label + "." + key + " must not contain empty strings",
            -1,
          )
        } else if value.length() > 256 {
          raise @wasm.LfError::LimitExceeded(
            label + "." + key + " contains an overlong string",
          )
        } else {
          planr_reject_control(value, label + "." + key)
          out.push(value)
        }
      _ =>
        raise @wasm.LfError::Malformed(
          label + "." + key + " must contain strings",
          -1,
        )
    }
  }
  out
}

///|
fn graphr_field(
  item : Json,
  index : Int32,
  label : String,
) -> @wasm.GcFieldDef raise @wasm.LfError {
  let what = label + ".fields[" + index.to_string() + "]"
  let fields = match item {
    Object(inner) => inner
    _ => raise @wasm.LfError::Malformed(what + " is not an object", -1)
  }
  planr_require_keys(fields, ["storage", "mutable", "offset"], what)
  {
    storage: planr_string(fields, "storage", what),
    mutable: planr_bool(fields, "mutable", what),
    offset: planr_int(fields, "offset", what, 2147483647.0),
  }
}

///|
fn graphr_type(
  item : Json,
  index : Int32,
) -> @wasm.GcTypeDef raise @wasm.LfError {
  let what = "types[" + index.to_string() + "]"
  let fields = match item {
    Object(inner) => inner
    _ => raise @wasm.LfError::Malformed(what + " is not an object", -1)
  }
  planr_require_keys(
    fields,
    [
      "index", "rec_group", "kind", "is_final", "supertypes", "params", "results",
      "fields", "offset",
    ],
    what,
  )
  let raw_fields = match planr_field(fields, "fields", what) {
    Array(list) => list
    _ => raise @wasm.LfError::Malformed(what + ".fields must be an array", -1)
  }
  if raw_fields.length() > GC_GRAPH_REPORT_MAX_TYPES {
    raise @wasm.LfError::LimitExceeded(what + " has too many fields")
  }
  let parsed_fields : Array[@wasm.GcFieldDef] = []
  let mut j = 0
  for field in raw_fields {
    parsed_fields.push(graphr_field(field, j, what))
    j = j + 1
  }
  {
    index: planr_int(fields, "index", what, 2147483647.0),
    rec_group: graphr_nullable_int(fields, "rec_group", what),
    kind: planr_string(fields, "kind", what),
    is_final: planr_bool(fields, "is_final", what),
    supertypes: graphr_int_array(fields, "supertypes", what),
    params: graphr_string_array(fields, "params", what),
    results: graphr_string_array(fields, "results", what),
    fields: parsed_fields,
    offset: planr_int(fields, "offset", what, 2147483647.0),
  }
}

///|
/// 严格读取一份 `gc-type-graph-v1` JSON。
pub fn parse_gc_type_graph_report(
  text : String,
) -> GcTypeGraphReport raise @wasm.LfError {
  if @utf8.encode(text).length() > GC_PLAN_REPORT_MAX_BYTES {
    raise @wasm.LfError::LimitExceeded(
      "GC type graph exceeds " + GC_PLAN_REPORT_MAX_BYTES.to_string() + " bytes",
    )
  }
  let value = try @json.parse(text, reject_duplicate_keys=true) catch {
    _ => raise @wasm.LfError::Malformed("GC type graph is not valid JSON", -1)
  } noraise {
    v => v
  }
  let top = match value {
    Object(fields) => fields
    _ =>
      raise @wasm.LfError::Malformed("GC type graph must be a JSON object", -1)
  }
  planr_require_keys(
    top,
    [
      "schema_version", "profile_version", "status", "module_sha256", "first_gc_offset",
      "types", "graph_sha256",
    ],
    "GC type graph",
  )
  let schema = planr_string(top, "schema_version", "GC type graph")
  if schema != GC_TYPE_GRAPH_SCHEMA_VERSION {
    raise @wasm.LfError::Unsupported(
      "unsupported GC type graph schema: " + schema,
      -1,
    )
  }
  let raw = match planr_field(top, "types", "GC type graph") {
    Array(list) => list
    _ =>
      raise @wasm.LfError::Malformed("GC type graph.types must be an array", -1)
  }
  if raw.length() > GC_GRAPH_REPORT_MAX_TYPES {
    raise @wasm.LfError::LimitExceeded(
      "GC type graph has too many types: " + raw.length().to_string(),
    )
  }
  let types : Array[@wasm.GcTypeDef] = []
  let mut i = 0
  for item in raw {
    types.push(graphr_type(item, i))
    i = i + 1
  }
  {
    schema_version: schema,
    profile_version: planr_string(top, "profile_version", "GC type graph"),
    status: planr_string(top, "status", "GC type graph"),
    module_sha256: planr_hex64(top, "module_sha256", "GC type graph"),
    first_gc_offset: graphr_nullable_int(
      top, "first_gc_offset", "GC type graph",
    ),
    types,
    graph_sha256: planr_hex64(top, "graph_sha256", "GC type graph"),
  }
}

///|
/// 用第二实现核对一份已发布结构图，并检查摘要与模块绑定。
pub fn gc_graph_report_check(
  bytes : Bytes,
  text : String,
) -> GcGraphCheck raise @wasm.LfError {
  let report = parse_gc_type_graph_report(text)
  let digest = @cert.sha256_hex(@utf8.encode(report.canonical()))
  let binding : Array[GcPlanMismatch] = []
  if report.graph_sha256 != digest {
    binding.push({
      index: -1,
      field: "graph_sha256",
      expected: report.graph_sha256,
      actual: digest,
    })
  }
  let rebuilt = gc_graph_check(bytes, report)
  let mismatches : Array[GcPlanMismatch] = []
  for item in binding {
    mismatches.push(item)
  }
  for item in rebuilt.mismatches {
    mismatches.push(item)
  }
  {
    ..rebuilt,
    graph_sha256: digest,
    status: if mismatches.length() == 0 {
      "verified"
    } else {
      "mismatch"
    },
    mismatches,
  }
}
