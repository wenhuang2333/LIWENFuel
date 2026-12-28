///|
/// 身份兼容性检查（远期规划 §4.1 / §6.2）。
///
/// `check-identity` 读取一份已发布的 `identity-manifest-v1` 参考向量，先从
/// 其规范文本重算摘要，再与当前构建的身份逐项比较。摘要变化、ID 变化、
/// 状态变化和身份删除都判为不兼容；新增身份单独计数，不阻断旧消费者。
///
/// 参考向量必须自洽：声明的 `manifest_sha256` 与由 JSON 重建的规范文本
/// 不一致时按畸形输入拒绝，不拿一个不可复算的清单做兼容基线。
///
/// 除身份表外，还比较公开格式的存续与运行时适配器的能力位：格式消失、
/// 适配器消失或任一能力位变化都判为不兼容；新增格式或适配器不阻断旧
/// 消费者。格式的 `purpose` 只是说明文本，不参与判定。

///|
pub const IDENTITY_COMPAT_SCHEMA_VERSION : String = "identity-compat-v1"

///|
pub const IDENTITY_VECTOR_MAX_BYTES : Int32 = 1048576

///|
pub(all) suberror IdentityCompatError {
  IdentityCompatMalformed(String)
  IdentityCompatUnsupported(String)
  IdentityCompatResourceLimit(String)
}

///|
pub fn IdentityCompatError::message(self : IdentityCompatError) -> String {
  match self {
    IdentityCompatMalformed(msg) => msg
    IdentityCompatUnsupported(msg) => msg
    IdentityCompatResourceLimit(msg) => msg
  }
}

///|
/// 一个身份种类的比较结果。
pub(all) struct IdentityCompatEntry {
  kind : String
  reference_id : String?
  current_id : String?
  reference_status : String?
  current_status : String?
  reference_sha256 : String?
  current_sha256 : String?
  /// 空数组表示未变化；否则为 `added`、`removed`、`id-changed`、
  /// `status-changed`、`digest-changed` 的子集。
  changes : Array[String]
}

///|
/// 一个公开格式的兼容结果。格式的身份是 `id`，其中包含版本。
pub(all) struct FormatCompatEntry {
  id : String
  /// 空数组表示未变化；否则为 `added` 或 `removed`。
  changes : Array[String]
}

///|
/// 一个运行时适配器的兼容结果。
pub(all) struct AdapterCompatEntry {
  id : String
  /// 空数组表示未变化；否则为 `added`、`removed`、
  /// `capability-changed` 的子集。
  changes : Array[String]
  /// 能力位变化，形如 `memory_limit=true->false`；未变化时为空。
  changed_capabilities : Array[String]
}

///|
/// 兼容性报告。
pub(all) struct IdentityCompatReport {
  schema_version : String
  reference_manifest_sha256 : String
  current_manifest_sha256 : String
  status : String
  entries : Array[IdentityCompatEntry]
  /// 公开格式的存续变化，按当前清单顺序，参考清单独有的格式追加在末尾
  formats : Array[FormatCompatEntry]
  /// 运行时适配器的存续与能力位变化，顺序同上
  adapters : Array[AdapterCompatEntry]
  unchanged_entries : Int32
  added_entries : Int32
  incompatible_entries : Int32
  /// 参考清单中存在、当前构建已不再发布的格式数
  incompatible_formats : Int32
  /// 消失或能力位变化的适配器数
  incompatible_adapters : Int32
}

///|
/// 比较两份清单的身份表。当前清单的顺序决定输出顺序，参考清单中缺少的
/// 身份追加在末尾。新增身份不判为不兼容；其余差异都判为不兼容。
pub fn compare_identity_manifests(
  reference : IdentityManifest,
  current : IdentityManifest,
) -> Array[IdentityCompatEntry] {
  let entries : Array[IdentityCompatEntry] = []
  for item in current.identities {
    let mut matched : IdentityEntry? = None
    for r in reference.identities {
      if r.kind == item.kind {
        matched = Some(r)
      }
    }
    match matched {
      Some(r) => {
        let changes : Array[String] = []
        if r.id != item.id {
          changes.push("id-changed")
        }
        if r.status != item.status {
          changes.push("status-changed")
        }
        if r.sha256 != item.sha256 {
          changes.push("digest-changed")
        }
        entries.push({
          kind: item.kind,
          reference_id: Some(r.id),
          current_id: Some(item.id),
          reference_status: Some(r.status),
          current_status: Some(item.status),
          reference_sha256: Some(r.sha256),
          current_sha256: Some(item.sha256),
          changes,
        })
      }
      None =>
        entries.push({
          kind: item.kind,
          reference_id: None,
          current_id: Some(item.id),
          reference_status: None,
          current_status: Some(item.status),
          reference_sha256: None,
          current_sha256: Some(item.sha256),
          changes: ["added"],
        })
    }
  }
  for r in reference.identities {
    let mut found = false
    for item in current.identities {
      if item.kind == r.kind {
        found = true
      }
    }
    if !found {
      entries.push({
        kind: r.kind,
        reference_id: Some(r.id),
        current_id: None,
        reference_status: Some(r.status),
        current_status: None,
        reference_sha256: Some(r.sha256),
        current_sha256: None,
        changes: ["removed"],
      })
    }
  }
  entries
}

///|
/// 比较两份清单的公开格式。`purpose` 不参与判定：格式的身份是随版本
/// 变化的 `id`。
pub fn compare_identity_formats(
  reference : Array[FormatEntry],
  current : Array[FormatEntry],
) -> Array[FormatCompatEntry] {
  let entries : Array[FormatCompatEntry] = []
  for item in current {
    let mut found = false
    for r in reference {
      if r.id == item.id {
        found = true
      }
    }
    let changes : Array[String] = []
    if !found {
      changes.push("added")
    }
    entries.push({ id: item.id, changes, })
  }
  for r in reference {
    let mut found = false
    for item in current {
      if item.id == r.id {
        found = true
      }
    }
    if !found {
      entries.push({ id: r.id, changes: ["removed"], })
    }
  }
  entries
}

///|
fn adapter_capability_changes(
  reference : AdapterEntry,
  current : AdapterEntry,
) -> Array[String] {
  let out : Array[String] = []
  if reference.same_instance_execution != current.same_instance_execution {
    out.push(
      "same_instance_execution=" +
      bool_text(reference.same_instance_execution) +
      "->" +
      bool_text(current.same_instance_execution),
    )
  }
  if reference.pre_execution_budget != current.pre_execution_budget {
    out.push(
      "pre_execution_budget=" +
      bool_text(reference.pre_execution_budget) +
      "->" +
      bool_text(current.pre_execution_budget),
    )
  }
  if reference.post_execution_ledger != current.post_execution_ledger {
    out.push(
      "post_execution_ledger=" +
      bool_text(reference.post_execution_ledger) +
      "->" +
      bool_text(current.post_execution_ledger),
    )
  }
  if reference.trap_classification != current.trap_classification {
    out.push(
      "trap_classification=" +
      bool_text(reference.trap_classification) +
      "->" +
      bool_text(current.trap_classification),
    )
  }
  if reference.memory_limit != current.memory_limit {
    out.push(
      "memory_limit=" +
      bool_text(reference.memory_limit) +
      "->" +
      bool_text(current.memory_limit),
    )
  }
  if reference.wall_clock_limit != current.wall_clock_limit {
    out.push(
      "wall_clock_limit=" +
      bool_text(reference.wall_clock_limit) +
      "->" +
      bool_text(current.wall_clock_limit),
    )
  }
  out
}

///|
/// 比较两份清单的运行时适配器。任一能力位变化都判为不兼容，方向记录在
/// `changed_capabilities` 中，由报告读者判断是能力损失还是扩展。
pub fn compare_identity_adapters(
  reference : Array[AdapterEntry],
  current : Array[AdapterEntry],
) -> Array[AdapterCompatEntry] {
  let entries : Array[AdapterCompatEntry] = []
  for item in current {
    let mut matched : AdapterEntry? = None
    for r in reference {
      if r.id == item.id {
        matched = Some(r)
      }
    }
    match matched {
      Some(r) => {
        let changes : Array[String] = []
        let capabilities = adapter_capability_changes(r, item)
        if capabilities.length() > 0 {
          changes.push("capability-changed")
        }
        entries.push({
          id: item.id,
          changes,
          changed_capabilities: capabilities,
        })
      }
      None =>
        entries.push({
          id: item.id,
          changes: ["added"],
          changed_capabilities: [],
        })
    }
  }
  for r in reference {
    let mut found = false
    for item in current {
      if item.id == r.id {
        found = true
      }
    }
    if !found {
      entries.push({ id: r.id, changes: ["removed"], changed_capabilities: [], })
    }
  }
  entries
}

///|
/// 由身份表生成兼容性报告。
pub fn identity_compat_report(
  reference : IdentityManifest,
  current : IdentityManifest,
) -> IdentityCompatReport {
  let entries = compare_identity_manifests(reference, current)
  let formats = compare_identity_formats(reference.formats, current.formats)
  let adapters = compare_identity_adapters(reference.adapters, current.adapters)
  let mut unchanged = 0
  let mut added = 0
  let mut incompatible = 0
  for entry in entries {
    if entry.changes.length() == 0 {
      unchanged = unchanged + 1
    } else if entry.changes.length() == 1 && entry.changes[0] == "added" {
      added = added + 1
    } else {
      incompatible = incompatible + 1
    }
  }
  let mut incompatible_formats = 0
  for entry in formats {
    if entry.changes.contains("removed") {
      incompatible_formats = incompatible_formats + 1
    }
  }
  let mut incompatible_adapters = 0
  for entry in adapters {
    if entry.changes.contains("removed") ||
      entry.changes.contains("capability-changed") {
      incompatible_adapters = incompatible_adapters + 1
    }
  }
  {
    schema_version: IDENTITY_COMPAT_SCHEMA_VERSION,
    reference_manifest_sha256: reference.manifest_sha256,
    current_manifest_sha256: current.manifest_sha256,
    status: if incompatible == 0 &&
      incompatible_formats == 0 &&
      incompatible_adapters == 0 {
      "compatible"
    } else {
      "incompatible"
    },
    entries,
    formats,
    adapters,
    unchanged_entries: unchanged,
    added_entries: added,
    incompatible_entries: incompatible,
    incompatible_formats,
    incompatible_adapters,
  }
}

///|
/// 解析参考清单并检查当前构建。
pub fn check_identity_manifest(
  text : String,
) -> IdentityCompatReport raise IdentityCompatError {
  let reference = parse_identity_manifest(text)
  identity_compat_report(reference, identity_manifest())
}

///|
fn compat_require_keys(
  fields : Map[String, Json],
  keys : Array[String],
  what : String,
) -> Unit raise IdentityCompatError {
  if fields.length() != keys.length() {
    raise IdentityCompatMalformed(
      what +
      " has " +
      fields.length().to_string() +
      " fields, expected " +
      keys.length().to_string(),
    )
  }
  for key in keys {
    if !fields.contains(key) {
      raise IdentityCompatMalformed(what + " is missing " + key)
    }
  }
}

///|
fn compat_array(
  fields : Map[String, Json],
  key : String,
  what : String,
) -> Array[Json] raise IdentityCompatError {
  match fields.get(key) {
    Some(Array(items)) => items
    _ => raise IdentityCompatMalformed(what + "." + key + " must be an array")
  }
}

///|
fn compat_string(
  fields : Map[String, Json],
  key : String,
  what : String,
) -> String raise IdentityCompatError {
  match fields.get(key) {
    Some(String(value)) => {
      if value.length() == 0 {
        raise IdentityCompatMalformed(what + "." + key + " must not be empty")
      }
      if value.length() > 256 {
        raise IdentityCompatResourceLimit(what + "." + key + " is too long")
      }
      reject_compat_control(value, what + "." + key)
      value
    }
    _ => raise IdentityCompatMalformed(what + "." + key + " must be a string")
  }
}

///|
fn reject_compat_control(
  value : String,
  what : String,
) -> Unit raise IdentityCompatError {
  for i in 0..<value.length() {
    let c = value[i].to_int()
    if c < 0x20 || c == 0x7F {
      raise IdentityCompatMalformed(what + " contains a control character")
    }
    if c == 0x7C {
      raise IdentityCompatMalformed(what + " contains delimiter '|'")
    }
  }
}

///|
fn compat_hex64(
  fields : Map[String, Json],
  key : String,
  what : String,
) -> String raise IdentityCompatError {
  let value = compat_string(fields, key, what)
  if value.length() != 64 {
    raise IdentityCompatMalformed(
      what + "." + key + " must be 64 lowercase hex",
    )
  }
  for i in 0..<64 {
    let c = value[i].to_int()
    let ok = (c >= 0x30 && c <= 0x39) || (c >= 0x61 && c <= 0x66)
    if !ok {
      raise IdentityCompatMalformed(
        what + "." + key + " must be 64 lowercase hex",
      )
    }
  }
  value
}

///|
fn compat_bool(
  fields : Map[String, Json],
  key : String,
  what : String,
) -> Bool raise IdentityCompatError {
  match fields.get(key) {
    Some(True) => true
    Some(False) => false
    _ => raise IdentityCompatMalformed(what + "." + key + " must be a boolean")
  }
}

///|
fn compat_parse_identities(
  items : Array[Json],
) -> Array[IdentityEntry] raise IdentityCompatError {
  if items.length() > 64 {
    raise IdentityCompatResourceLimit(
      "identity manifest has too many identities",
    )
  }
  let out : Array[IdentityEntry] = []
  let kinds : Array[String] = []
  for item in items {
    let f = match item {
      Object(inner) => inner
      _ => raise IdentityCompatMalformed("identities entry is not an object")
    }
    compat_require_keys(
      f,
      ["kind", "id", "status", "sha256"],
      "identities entry",
    )
    let kind = compat_string(f, "kind", "identities entry")
    for seen in kinds {
      if seen == kind {
        raise IdentityCompatMalformed("duplicate identity kind: " + kind)
      }
    }
    kinds.push(kind)
    out.push({
      kind,
      id: compat_string(f, "id", "identities entry"),
      status: compat_string(f, "status", "identities entry"),
      sha256: compat_hex64(f, "sha256", "identities entry"),
    })
  }
  out
}

///|
fn compat_parse_formats(
  items : Array[Json],
) -> Array[FormatEntry] raise IdentityCompatError {
  if items.length() > 64 {
    raise IdentityCompatResourceLimit("identity manifest has too many formats")
  }
  let out : Array[FormatEntry] = []
  let ids : Array[String] = []
  for item in items {
    let f = match item {
      Object(inner) => inner
      _ => raise IdentityCompatMalformed("formats entry is not an object")
    }
    compat_require_keys(f, ["id", "purpose"], "formats entry")
    let id = compat_string(f, "id", "formats entry")
    for seen in ids {
      if seen == id {
        raise IdentityCompatMalformed("duplicate format id: " + id)
      }
    }
    ids.push(id)
    out.push({ id, purpose: compat_string(f, "purpose", "formats entry"), })
  }
  out
}

///|
fn compat_parse_levels(
  items : Array[Json],
) -> Array[VerificationLevel] raise IdentityCompatError {
  if items.length() > 16 {
    raise IdentityCompatResourceLimit("identity manifest has too many levels")
  }
  let out : Array[VerificationLevel] = []
  let ids : Array[String] = []
  for item in items {
    let f = match item {
      Object(inner) => inner
      _ =>
        raise IdentityCompatMalformed(
          "verification_levels entry is not an object",
        )
    }
    compat_require_keys(f, ["id", "scope"], "verification_levels entry")
    let id = compat_string(f, "id", "verification_levels entry")
    for seen in ids {
      if seen == id {
        raise IdentityCompatMalformed("duplicate verification level id: " + id)
      }
    }
    ids.push(id)
    out.push({
      id,
      scope: compat_string(f, "scope", "verification_levels entry"),
    })
  }
  out
}

///|
fn compat_parse_evidence(
  items : Array[Json],
) -> Array[EvidenceCapability] raise IdentityCompatError {
  if items.length() > 16 {
    raise IdentityCompatResourceLimit(
      "identity manifest has too many evidence capabilities",
    )
  }
  let out : Array[EvidenceCapability] = []
  let ids : Array[String] = []
  for item in items {
    let f = match item {
      Object(inner) => inner
      _ =>
        raise IdentityCompatMalformed(
          "evidence_capabilities entry is not an object",
        )
    }
    compat_require_keys(f, ["id", "format"], "evidence_capabilities entry")
    let id = compat_string(f, "id", "evidence_capabilities entry")
    for seen in ids {
      if seen == id {
        raise IdentityCompatMalformed("duplicate evidence capability id: " + id)
      }
    }
    ids.push(id)
    out.push({
      id,
      format: compat_string(f, "format", "evidence_capabilities entry"),
    })
  }
  out
}

///|
fn compat_parse_adapters(
  items : Array[Json],
) -> Array[AdapterEntry] raise IdentityCompatError {
  if items.length() > 16 {
    raise IdentityCompatResourceLimit("identity manifest has too many adapters")
  }
  let out : Array[AdapterEntry] = []
  let ids : Array[String] = []
  for item in items {
    let f = match item {
      Object(inner) => inner
      _ => raise IdentityCompatMalformed("adapters entry is not an object")
    }
    compat_require_keys(
      f,
      [
        "id", "same_instance_execution", "pre_execution_budget", "post_execution_ledger",
        "trap_classification", "memory_limit", "wall_clock_limit",
      ],
      "adapters entry",
    )
    let id = compat_string(f, "id", "adapters entry")
    for seen in ids {
      if seen == id {
        raise IdentityCompatMalformed("duplicate adapter id: " + id)
      }
    }
    ids.push(id)
    out.push({
      id,
      same_instance_execution: compat_bool(
        f, "same_instance_execution", "adapters entry",
      ),
      pre_execution_budget: compat_bool(
        f, "pre_execution_budget", "adapters entry",
      ),
      post_execution_ledger: compat_bool(
        f, "post_execution_ledger", "adapters entry",
      ),
      trap_classification: compat_bool(
        f, "trap_classification", "adapters entry",
      ),
      memory_limit: compat_bool(f, "memory_limit", "adapters entry"),
      wall_clock_limit: compat_bool(f, "wall_clock_limit", "adapters entry"),
    })
  }
  out
}

///|
fn compat_parse_strings(
  fields : Map[String, Json],
  key : String,
  what : String,
) -> Array[String] raise IdentityCompatError {
  let items = compat_array(fields, key, what)
  if items.length() > 32 {
    raise IdentityCompatResourceLimit(
      what + "." + key + " has too many entries",
    )
  }
  let out : Array[String] = []
  for item in items {
    match item {
      String(value) => {
        if value.length() > 256 {
          raise IdentityCompatResourceLimit(
            what + "." + key + " entry is too long",
          )
        }
        reject_compat_control(value, what + "." + key)
        out.push(value)
      }
      _ =>
        raise IdentityCompatMalformed(
          what + "." + key + " entry must be a string",
        )
    }
  }
  out
}

///|
/// 解析并自校验一份参考身份清单。
pub fn parse_identity_manifest(
  text : String,
) -> IdentityManifest raise IdentityCompatError {
  if @utf8.encode(text).length() > IDENTITY_VECTOR_MAX_BYTES {
    raise IdentityCompatResourceLimit(
      "identity vector exceeds " +
      IDENTITY_VECTOR_MAX_BYTES.to_string() +
      " bytes",
    )
  }
  let value = try @json.parse(text, reject_duplicate_keys=true) catch {
    _ => raise IdentityCompatMalformed("identity vector is not valid JSON")
  } noraise {
    v => v
  }
  let top = match value {
    Object(fields) => fields
    _ => raise IdentityCompatMalformed("identity vector must be a JSON object")
  }
  compat_require_keys(
    top,
    [
      "schema_version", "tool", "spec", "identities", "formats", "verification_levels",
      "evidence_capabilities", "adapters", "observation_phases", "incomparability",
      "manifest_sha256",
    ],
    "identity vector",
  )
  let schema = compat_string(top, "schema_version", "identity vector")
  if schema != IDENTITY_MANIFEST_SCHEMA_VERSION {
    raise IdentityCompatUnsupported("unsupported identity schema: " + schema)
  }
  let tool = compat_string(top, "tool", "identity vector")
  let spec = compat_string(top, "spec", "identity vector")
  let identities = compat_parse_identities(
    compat_array(top, "identities", "identity vector"),
  )
  let formats = compat_parse_formats(
    compat_array(top, "formats", "identity vector"),
  )
  let levels = compat_parse_levels(
    compat_array(top, "verification_levels", "identity vector"),
  )
  let evidence = compat_parse_evidence(
    compat_array(top, "evidence_capabilities", "identity vector"),
  )
  let adapters = compat_parse_adapters(
    compat_array(top, "adapters", "identity vector"),
  )
  let phases = compat_parse_strings(
    top, "observation_phases", "identity vector",
  )
  let incomparable = compat_parse_strings(
    top, "incomparability", "identity vector",
  )
  let digest = compat_hex64(top, "manifest_sha256", "identity vector")
  let canonical = identity_canonical_for(
    schema, tool, spec, identities, formats, levels, evidence, adapters, phases,
    incomparable,
  )
  let actual = @cert.sha256_hex(@utf8.encode(canonical))
  if actual != digest {
    raise IdentityCompatMalformed(
      "identity vector digest does not match its canonical text",
    )
  }
  {
    schema_version: schema,
    tool,
    spec,
    identities,
    formats,
    verification_levels: levels,
    evidence_capabilities: evidence,
    adapters,
    observation_phases: phases,
    incomparability: incomparable,
    manifest_sha256: digest,
  }
}

///|
/// 兼容性报告的规范 JSON。
pub fn IdentityCompatReport::to_json(self : IdentityCompatReport) -> String {
  let b = StringBuilder()
  b.write_string("{\n")
  b.write_string("  \"schema_version\": " + json_q(self.schema_version) + ",\n")
  b.write_string(
    "  \"reference_manifest_sha256\": " +
    json_q(self.reference_manifest_sha256) +
    ",\n",
  )
  b.write_string(
    "  \"current_manifest_sha256\": " +
    json_q(self.current_manifest_sha256) +
    ",\n",
  )
  b.write_string("  \"status\": " + json_q(self.status) + ",\n")
  b.write_string("  \"entries\": [")
  let mut i = 0
  for entry in self.entries {
    if i > 0 {
      b.write_string(",")
    }
    b.write_string(
      "\n    { \"kind\": " +
      json_q(entry.kind) +
      ", \"reference_id\": " +
      opt_q(entry.reference_id) +
      ", \"current_id\": " +
      opt_q(entry.current_id) +
      ", \"reference_status\": " +
      opt_q(entry.reference_status) +
      ", \"current_status\": " +
      opt_q(entry.current_status) +
      ", \"reference_sha256\": " +
      opt_q(entry.reference_sha256) +
      ", \"current_sha256\": " +
      opt_q(entry.current_sha256) +
      ", \"changes\": " +
      string_array_json(entry.changes) +
      " }",
    )
    i = i + 1
  }
  b.write_string("\n  ],\n")
  b.write_string("  \"formats\": [")
  let mut j = 0
  for entry in self.formats {
    if j > 0 {
      b.write_string(",")
    }
    b.write_string(
      "\n    { \"id\": " +
      json_q(entry.id) +
      ", \"changes\": " +
      string_array_json(entry.changes) +
      " }",
    )
    j = j + 1
  }
  b.write_string("\n  ],\n")
  b.write_string("  \"adapters\": [")
  j = 0
  for entry in self.adapters {
    if j > 0 {
      b.write_string(",")
    }
    b.write_string(
      "\n    { \"id\": " +
      json_q(entry.id) +
      ", \"changes\": " +
      string_array_json(entry.changes) +
      ", \"changed_capabilities\": " +
      string_array_json(entry.changed_capabilities) +
      " }",
    )
    j = j + 1
  }
  b.write_string("\n  ],\n")
  b.write_string(
    "  \"unchanged_entries\": " + self.unchanged_entries.to_string() + ",\n",
  )
  b.write_string(
    "  \"added_entries\": " + self.added_entries.to_string() + ",\n",
  )
  b.write_string(
    "  \"incompatible_entries\": " +
    self.incompatible_entries.to_string() +
    ",\n",
  )
  b.write_string(
    "  \"incompatible_formats\": " +
    self.incompatible_formats.to_string() +
    ",\n",
  )
  b.write_string(
    "  \"incompatible_adapters\": " +
    self.incompatible_adapters.to_string() +
    "\n",
  )
  b.write_string("}\n")
  b.to_string()
}

///|
fn opt_q(value : String?) -> String {
  match value {
    Some(v) => json_q(v)
    None => "null"
  }
}

///|
fn string_array_json(items : Array[String]) -> String {
  let b = StringBuilder()
  b.write_char('[')
  let mut i = 0
  for item in items {
    if i > 0 {
      b.write_string(", ")
    }
    b.write_string(json_q(item))
    i = i + 1
  }
  b.write_char(']')
  b.to_string()
}
