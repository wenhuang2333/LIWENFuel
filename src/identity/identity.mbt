///|
/// 版本化身份清单（远期规划 §4.1）。
///
/// 把成本模型、动态公式、强制策略、Core ABI、特性矩阵、整套规则、GC
/// Profile 与 GC 成本模型各自的独立摘要集中到一个封闭报告，并列出公开
/// 报告与证明格式、验证层级、证据能力、适配器能力和不可比较类别。
///
/// 清单只汇总发布身份，不改变任何身份的计算方式；摘要变化必须在所有
/// 引用方同步，不能用清单掩盖单个身份的漂移。

///|
pub const IDENTITY_MANIFEST_SCHEMA_VERSION : String = "identity-manifest-v1"

///|
pub const IDENTITY_TOOL_VERSION : String = "liwenfuel@0.5.1"

///|
pub const IDENTITY_SPEC : String = "LFS-1"

///|
/// 一个独立身份。
pub(all) struct IdentityEntry {
  /// 身份种类，如 `cost_model`、`gc_profile`
  kind : String
  /// 身份 ID
  id : String
  /// `frozen` / `defined` / `defined-unsupported` / `evaluating`
  status : String
  /// 规范文本摘要
  sha256 : String
}

///|
/// 一个公开格式。
pub(all) struct FormatEntry {
  id : String
  purpose : String
}

///|
/// 一个验证层级。
pub(all) struct VerificationLevel {
  id : String
  scope : String
}

///|
/// 一项证据能力。
pub(all) struct EvidenceCapability {
  id : String
  format : String
}

///|
/// 一个运行时适配器及其能力。
pub(all) struct AdapterEntry {
  id : String
  same_instance_execution : Bool
  pre_execution_budget : Bool
  post_execution_ledger : Bool
  trap_classification : Bool
  memory_limit : Bool
  wall_clock_limit : Bool
}

///|
/// 身份清单。
pub(all) struct IdentityManifest {
  schema_version : String
  tool : String
  spec : String
  identities : Array[IdentityEntry]
  formats : Array[FormatEntry]
  verification_levels : Array[VerificationLevel]
  evidence_capabilities : Array[EvidenceCapability]
  adapters : Array[AdapterEntry]
  observation_phases : Array[String]
  incomparability : Array[String]
  manifest_sha256 : String
}

///|
/// `metering-layout-v1` 的规范文本：插桩追加的 ABI 结构。
///
/// 导出名以宿主可配置的 prefix 开头，因此用后缀名表达；类型、函数和全局
/// 索引都相对于追加块，原有索引空间保持不变。
pub fn metering_layout_canonical() -> String {
  let b = StringBuilder()
  b.write_string("metering-layout-v1\n")
  b.write_string("order|append-only|types,funcs,globals,exports\n")
  b.write_string("type|0|()->()\n")
  b.write_string("type|1|()->i64\n")
  b.write_string("type|2|(i64)->()\n")
  b.write_string("type|3|()->i32\n")
  b.write_string("type|4|(i32)->(i32)\n")
  b.write_string("type|5|(i32,i32,i32)->(i32,i32,i32)\n")
  b.write_string("function|F_EXHAUST|0\n")
  b.write_string("function|fuel_get|1\n")
  b.write_string("function|fuel_set|2\n")
  b.write_string("function|status|3\n")
  b.write_string("function|F_DYN_GROW|4\n")
  b.write_string("function|F_DYN_BULK8|5\n")
  b.write_string("function|F_DYN_BULK1|5\n")
  b.write_string("global|G_FUEL|mut|i64\n")
  b.write_string("global|G_STATUS|mut|i32\n")
  b.write_string("export|fuel_get|function|1\n")
  b.write_string("export|fuel_set|function|2\n")
  b.write_string("export|status|function|3\n")
  b.write_string("indices|original-prefix-preserved\n")
  b.to_string()
}

///|
/// 插桩结构身份。
pub fn metering_layout_sha256() -> String {
  @cert.sha256_hex(@utf8.encode(metering_layout_canonical()))
}

///|
fn identity_entries() -> Array[IdentityEntry] {
  let cm = @cost.default_cost_model()
  let rs = @cost.ruleset(cm)
  let gc_cost = @gcprofile.gc_cost_model_report()
  let gc_cost_v1 = @gcprofile.gc_cost_model_report_v1()
  let gc_cost_v2 = @gcprofile.gc_cost_model_report_v2()
  [
    {
      kind: "cost_model",
      id: rs.cost_model_id,
      status: "frozen",
      sha256: rs.rule_sha256,
    },
    {
      kind: "dynamic_cost",
      id: rs.cost_model_id,
      status: "frozen",
      sha256: rs.dynamic_cost_sha256,
    },
    {
      kind: "enforcement_policy",
      id: "LFS-1",
      status: "defined",
      sha256: rs.policy_sha256,
    },
    {
      kind: "core_abi",
      id: rs.abi_version,
      status: "defined",
      sha256: rs.abi_sha256,
    },
    {
      kind: "feature_profile",
      id: rs.profile_version,
      status: "defined",
      sha256: rs.support_profile_sha256,
    },
    {
      kind: "ruleset",
      id: "ruleset-v1",
      status: "defined",
      sha256: rs.ruleset_sha256,
    },
    {
      kind: "metering_layout",
      id: "metering-layout-v1",
      status: "defined",
      sha256: metering_layout_sha256(),
    },
    {
      kind: "gc_profile",
      id: @gcprofile.GC_PROFILE_VERSION,
      status: @gcprofile.GC_PROFILE_STATUS,
      sha256: @gcprofile.gc_profile_sha256(),
    },
    {
      kind: "gc_cost_model",
      id: gc_cost.cost_model,
      status: gc_cost.status,
      sha256: gc_cost.model_sha256,
    },
    {
      kind: "gc_profile_v1",
      id: @gcprofile.GC_PROFILE_V1_VERSION,
      status: @gcprofile.GC_PROFILE_V1_STATUS,
      sha256: @gcprofile.gc_profile_v1_sha256(),
    },
    {
      kind: "gc_profile_v2",
      id: @gcprofile.GC_PROFILE_V2_VERSION,
      status: @gcprofile.GC_PROFILE_V2_STATUS,
      sha256: @gcprofile.gc_profile_v2_sha256(),
    },
    {
      kind: "gc_cost_model_v1",
      id: gc_cost_v1.cost_model,
      status: gc_cost_v1.status,
      sha256: gc_cost_v1.model_sha256,
    },
    {
      kind: "gc_cost_model_v2",
      id: gc_cost_v2.cost_model,
      status: gc_cost_v2.status,
      sha256: gc_cost_v2.model_sha256,
    },
    {
      kind: "gc_metering_layout_v1",
      id: @gcprofile.GC_METERING_LAYOUT_V1_ID,
      status: "defined",
      sha256: @gcprofile.gc_metering_layout_v1_sha256(),
    },
    {
      kind: "gc_metering_layout_v2",
      id: @gcprofile.GC_METERING_LAYOUT_V2_ID,
      status: "defined",
      sha256: @gcprofile.gc_metering_layout_v2_sha256(),
    },
  ]
}

///|
fn format_entries() -> Array[FormatEntry] {
  [
    { id: @contract.CONTRACT_SCHEMA_VERSION, purpose: "WIT contract identity", },
    { id: @abi.ABI_MAP_SCHEMA_VERSION, purpose: "Canonical ABI function map", },
    {
      id: @abi.ABI_REPORT_SCHEMA_VERSION,
      purpose: "Canonical ABI cost ledger",
    },
    {
      id: @abi.ABI_BOUNDARY_SCHEMA_VERSION,
      purpose: "Canonical ABI boundary check",
    },
    { id: @gate.GATE_POLICY_SCHEMA_VERSION, purpose: "proof admission policy", },
    {
      id: @invocation.INVOCATION_REPORT_SCHEMA_VERSION,
      purpose: "invocation budget context",
    },
    {
      id: @component.COMPONENT_RECEIPT_SCHEMA_VERSION,
      purpose: "component receipt",
    },
    {
      id: @component.COMPONENT_GRAPH_SCHEMA_VERSION,
      purpose: "component graph",
    },
    {
      id: @component.COMPONENT_GRAPH_DIFF_SCHEMA_VERSION,
      purpose: "component graph diff",
    },
    {
      id: @future.FUTURE_REPORT_SCHEMA_VERSION,
      purpose: "future continuation context",
    },
    {
      id: @stream.STREAM_REPORT_SCHEMA_VERSION,
      purpose: "stream continuation context",
    },
    { id: @proof.PROOF_SCHEMA_VERSION, purpose: "coverage and bound proofs", },
    { id: "gc-profile-v1", purpose: "closed GC profile", },
    { id: "gc-admission-v1", purpose: "GC admission decision", },
    { id: "gc-type-graph-v1", purpose: "GC type graph", },
    { id: "gc-instruction-inventory-v1", purpose: "GC instruction inventory", },
    { id: "gc-cost-model-v1", purpose: "GC cost model", },
    { id: "gc-metering-plan-v1", purpose: "GC metering plan", },
    { id: "gc-plan-check-v1", purpose: "GC plan check", },
    { id: "gc-cost-sites-v1", purpose: "GC per-site cost report", },
    { id: "gc-precharge-plan-v1", purpose: "GC precharge plan", },
    { id: "gc-instrument-v1", purpose: "gc-restricted-1 precharge artifact", },
    {
      id: "gc-instrument-check-v1",
      purpose: "gc-restricted-1 independent check",
    },
    {
      id: "gc-instrument-v2",
      purpose: "gc-restricted-2 precharge artifact with Core charges",
    },
    {
      id: "gc-instrument-check-v2",
      purpose: "gc-restricted-2 independent check",
    },
    { id: "gc-run-report-v2", purpose: "gc-restricted-1 runtime differential", },
    { id: "gc-run-report-v3", purpose: "gc-restricted-2 runtime differential", },
    { id: "gc-receipt-v1", purpose: "gc-restricted-2 runtime receipt", },
    {
      id: "gc-receipt-check-v1",
      purpose: "independent GC receipt replay check",
    },
    {
      id: "gc-reference-receipt-check-v1",
      purpose: "reference Python receipt check",
    },
    {
      id: "gc-bound-v1",
      purpose: "conservative acyclic GC static bound with direct calls",
    },
    { id: "gc-vector-pack-v2", purpose: "public GC Phase B vector pack", },
    { id: "provenance-statement-v1", purpose: "release provenance statement", },
  ]
}

///|
fn verification_levels() -> Array[VerificationLevel] {
  [
    { id: "V1", scope: "ABI and instrumentation template", },
    { id: "V2", scope: "coverage and accounting", },
    { id: "V3", scope: "erase equivalence", },
    { id: "V4", scope: "original-bound or conditional-bound", },
  ]
}

///|
fn evidence_capabilities() -> Array[EvidenceCapability] {
  [
    {
      id: "coverage",
      format: @proof.PROOF_SCHEMA_VERSION + "/" + @proof.COVERAGE_PROOF_FORMAT,
    },
    {
      id: "bound",
      format: @proof.PROOF_SCHEMA_VERSION + "/" + @proof.BOUND_PROOF_FORMAT,
    },
  ]
}

///|
fn adapter_entries() -> Array[AdapterEntry] {
  // 与 `capabilities` 发布的适配器能力保持一致；`manifest` 与
  // `capabilities` 的输出由集成检查逐字段比对，漂移会立刻失败。
  [
    {
      id: "v8-same-instance",
      same_instance_execution: true,
      pre_execution_budget: true,
      post_execution_ledger: true,
      trap_classification: true,
      memory_limit: false,
      wall_clock_limit: false,
    },
    {
      id: "wasm5-process-per-call",
      same_instance_execution: false,
      pre_execution_budget: false,
      post_execution_ledger: false,
      trap_classification: false,
      memory_limit: false,
      wall_clock_limit: false,
    },
    {
      id: "wasmoon-process-per-call",
      same_instance_execution: false,
      pre_execution_budget: false,
      post_execution_ledger: false,
      trap_classification: false,
      memory_limit: false,
      wall_clock_limit: false,
    },
  ]
}

///|
/// 不可比较类别（与 LIA 报告一致）。
pub fn identity_incomparability() -> Array[String] {
  [
    "passed", "failed", "declared-unsupported", "not-executed", "not-applicable",
    "not-comparable",
  ]
}

///|
/// 构造身份清单。
pub fn identity_manifest() -> IdentityManifest {
  let identities = identity_entries()
  let formats = format_entries()
  let levels = verification_levels()
  let evidence = evidence_capabilities()
  let adapters = adapter_entries()
  let phases = ["pre-execution", "post-execution", "trap-classification"]
  let incomparable = identity_incomparability()
  let canonical = identity_canonical(
    identities, formats, levels, evidence, adapters, phases, incomparable,
  )
  {
    schema_version: IDENTITY_MANIFEST_SCHEMA_VERSION,
    tool: IDENTITY_TOOL_VERSION,
    spec: IDENTITY_SPEC,
    identities,
    formats,
    verification_levels: levels,
    evidence_capabilities: evidence,
    adapters,
    observation_phases: phases,
    incomparability: incomparable,
    manifest_sha256: @cert.sha256_hex(@utf8.encode(canonical)),
  }
}

///|
fn bool_text(value : Bool) -> String {
  if value {
    "true"
  } else {
    "false"
  }
}

///|
/// 清单的规范文本。
pub fn identity_manifest_canonical() -> String {
  identity_canonical(
    identity_entries(),
    format_entries(),
    verification_levels(),
    evidence_capabilities(),
    adapter_entries(),
    ["pre-execution", "post-execution", "trap-classification"],
    identity_incomparability(),
  )
}

///|
fn identity_canonical(
  identities : Array[IdentityEntry],
  formats : Array[FormatEntry],
  levels : Array[VerificationLevel],
  evidence : Array[EvidenceCapability],
  adapters : Array[AdapterEntry],
  phases : Array[String],
  incomparable : Array[String],
) -> String {
  identity_canonical_for(
    IDENTITY_MANIFEST_SCHEMA_VERSION,
    IDENTITY_TOOL_VERSION,
    IDENTITY_SPEC,
    identities,
    formats,
    levels,
    evidence,
    adapters,
    phases,
    incomparable,
  )
}

///|
fn identity_canonical_for(
  schema_version : String,
  tool : String,
  spec : String,
  identities : Array[IdentityEntry],
  formats : Array[FormatEntry],
  levels : Array[VerificationLevel],
  evidence : Array[EvidenceCapability],
  adapters : Array[AdapterEntry],
  phases : Array[String],
  incomparable : Array[String],
) -> String {
  let b = StringBuilder()
  b.write_string(schema_version + "\n")
  b.write_string("tool=" + tool + "\n")
  b.write_string("spec=" + spec + "\n")
  for item in identities {
    b.write_string(
      "identity|" +
      item.kind +
      "|" +
      item.id +
      "|" +
      item.status +
      "|" +
      item.sha256 +
      "\n",
    )
  }
  for item in formats {
    b.write_string("format|" + item.id + "|" + item.purpose + "\n")
  }
  for item in levels {
    b.write_string("level|" + item.id + "|" + item.scope + "\n")
  }
  for item in evidence {
    b.write_string("evidence|" + item.id + "|" + item.format + "\n")
  }
  for item in adapters {
    b.write_string(
      "adapter|" +
      item.id +
      "|" +
      bool_text(item.same_instance_execution) +
      "|" +
      bool_text(item.pre_execution_budget) +
      "|" +
      bool_text(item.post_execution_ledger) +
      "|" +
      bool_text(item.trap_classification) +
      "|" +
      bool_text(item.memory_limit) +
      "|" +
      bool_text(item.wall_clock_limit) +
      "\n",
    )
  }
  for item in phases {
    b.write_string("phase|" + item + "\n")
  }
  for item in incomparable {
    b.write_string("incomparable|" + item + "\n")
  }
  b.to_string()
}

///|
/// 清单的规范 JSON。
pub fn IdentityManifest::to_json(self : IdentityManifest) -> String {
  let b = StringBuilder()
  b.write_string("{\n")
  b.write_string("  \"schema_version\": " + json_q(self.schema_version) + ",\n")
  b.write_string("  \"tool\": " + json_q(self.tool) + ",\n")
  b.write_string("  \"spec\": " + json_q(self.spec) + ",\n")
  b.write_string("  \"identities\": [")
  let mut i = 0
  for item in self.identities {
    if i > 0 {
      b.write_string(",")
    }
    b.write_string(
      "\n    { \"kind\": " +
      json_q(item.kind) +
      ", \"id\": " +
      json_q(item.id) +
      ", \"status\": " +
      json_q(item.status) +
      ", \"sha256\": " +
      json_q(item.sha256) +
      " }",
    )
    i = i + 1
  }
  b.write_string("\n  ],\n")
  b.write_string("  \"formats\": [")
  i = 0
  for item in self.formats {
    if i > 0 {
      b.write_string(",")
    }
    b.write_string(
      "\n    { \"id\": " +
      json_q(item.id) +
      ", \"purpose\": " +
      json_q(item.purpose) +
      " }",
    )
    i = i + 1
  }
  b.write_string("\n  ],\n")
  b.write_string("  \"verification_levels\": [")
  i = 0
  for item in self.verification_levels {
    if i > 0 {
      b.write_string(",")
    }
    b.write_string(
      "\n    { \"id\": " +
      json_q(item.id) +
      ", \"scope\": " +
      json_q(item.scope) +
      " }",
    )
    i = i + 1
  }
  b.write_string("\n  ],\n")
  b.write_string("  \"evidence_capabilities\": [")
  i = 0
  for item in self.evidence_capabilities {
    if i > 0 {
      b.write_string(",")
    }
    b.write_string(
      "\n    { \"id\": " +
      json_q(item.id) +
      ", \"format\": " +
      json_q(item.format) +
      " }",
    )
    i = i + 1
  }
  b.write_string("\n  ],\n")
  b.write_string("  \"adapters\": [")
  i = 0
  for item in self.adapters {
    if i > 0 {
      b.write_string(",")
    }
    b.write_string(
      "\n    { \"id\": " +
      json_q(item.id) +
      ", \"same_instance_execution\": " +
      bool_text(item.same_instance_execution) +
      ", \"pre_execution_budget\": " +
      bool_text(item.pre_execution_budget) +
      ", \"post_execution_ledger\": " +
      bool_text(item.post_execution_ledger) +
      ", \"trap_classification\": " +
      bool_text(item.trap_classification) +
      ", \"memory_limit\": " +
      bool_text(item.memory_limit) +
      ", \"wall_clock_limit\": " +
      bool_text(item.wall_clock_limit) +
      " }",
    )
    i = i + 1
  }
  b.write_string("\n  ],\n")
  b.write_string("  \"observation_phases\": [")
  i = 0
  for item in self.observation_phases {
    if i > 0 {
      b.write_string(", ")
    }
    b.write_string(json_q(item))
    i = i + 1
  }
  b.write_string("],\n")
  b.write_string("  \"incomparability\": [")
  i = 0
  for item in self.incomparability {
    if i > 0 {
      b.write_string(", ")
    }
    b.write_string(json_q(item))
    i = i + 1
  }
  b.write_string("],\n")
  b.write_string(
    "  \"manifest_sha256\": " + json_q(self.manifest_sha256) + "\n",
  )
  b.write_string("}\n")
  b.to_string()
}

///|
fn json_q(s : String) -> String {
  let out : Array[Byte] = [b'"']
  let hex = b"0123456789abcdef"
  for b in @utf8.encode(s).to_array() {
    let code = b.to_int()
    match code {
      0x22 => {
        out.push(b'\\')
        out.push(b'"')
      }
      0x5C => {
        out.push(b'\\')
        out.push(b'\\')
      }
      0x08 => {
        out.push(b'\\')
        out.push(b'b')
      }
      0x0C => {
        out.push(b'\\')
        out.push(b'f')
      }
      0x0A => {
        out.push(b'\\')
        out.push(b'n')
      }
      0x0D => {
        out.push(b'\\')
        out.push(b'r')
      }
      0x09 => {
        out.push(b'\\')
        out.push(b't')
      }
      _ =>
        if code < 0x20 {
          out.push(b'\\')
          out.push(b'u')
          out.push(b'0')
          out.push(b'0')
          out.push(hex[code >> 4])
          out.push(hex[code & 0x0F])
        } else {
          out.push(b)
        }
    }
  }
  out.push(b'"')
  @utf8.decode_lossy(Bytes::from_array(out))
}
