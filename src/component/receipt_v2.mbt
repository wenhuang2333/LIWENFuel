///|
/// C4：`component-receipt-v2`（Doc 07 §3）。
///
/// 在 `component-graph-v1` 组件图摘要与各内层 Core 模块绑定之上，增加：
///
/// - 每个内层 Core 模块的 `cert-v2` `policy_sha256` / `ruleset_v2_sha256`；
/// - 完整的 `InvocationBudgetContext` 帧账本；
/// - 全部帧消耗之和严格等于 `root_fuel_budget - final_remaining_fuel`。
///
/// 验证器不信任收据：逐帧检查 `exit_fuel <= entry_fuel`、成本非负、
/// 入口余额单调不增，并重算总账与规范摘要。预算重置、燃料退款、重复
/// 计费与策略哈希替换都会被拒绝。

///|
/// `component-receipt-v2` 的 schema 版本。
pub const COMPONENT_RECEIPT_V2_SCHEMA_VERSION : String = "component-receipt-v2"

///|
/// 检查报告 schema。
pub const COMPONENT_RECEIPT_V2_CHECK_SCHEMA_VERSION : String = "component-receipt-v2-check"

///|
/// 一个内层 Core 模块的 `cert-v2` 绑定。
pub(all) struct ComponentModuleBinding {
  /// 内层 Core 模块摘要
  module_sha256 : String
  /// `cert-v2` 策略摘要
  policy_sha256 : String
  /// `cert-v2` 规则集根摘要
  ruleset_v2_sha256 : String
}

///|
/// `component-receipt-v2`。
pub(all) struct ComponentReceiptV2 {
  /// `"component-receipt-v2"`
  schema_version : String
  /// 组件图摘要（`component-graph-v1` 规范编码）
  component_graph_sha256 : String
  /// 根燃料预算
  root_fuel_budget : Int64
  /// 全部调用结束后的剩余燃料
  final_remaining_fuel : Int64
  /// 根策略摘要
  policy_sha256 : String
  /// 完整帧账本
  context : InvocationBudgetContext
  /// 每个内层 Core 模块的 `cert-v2` 绑定
  modules : Array[ComponentModuleBinding]
  /// 不含本字段的规范编码摘要
  receipt_sha256 : String
}

///|
/// `component-receipt-v2` 的独立检查结果。
pub(all) struct ComponentReceiptV2Check {
  /// schema
  schema_version : String
  /// `verified` / `rejected`
  status : String
  /// 是否通过全部检查
  ok : Bool
  /// 检查过的项
  checks : Array[String]
  /// 违规项
  mismatches : Array[String]
  /// 收据声明摘要
  receipt_sha256 : String
  /// 独立重算摘要
  recomputed_sha256 : String
}

///|
/// 规范编码一份 `component-receipt-v2`（不含 `receipt_sha256`）。
pub fn ComponentReceiptV2::canonical_body(
  self : ComponentReceiptV2,
) -> String {
  let b = StringBuilder()
  b.write_string(self.schema_version + "\n")
  b.write_string("graph|" + self.component_graph_sha256 + "\n")
  b.write_string("root_fuel|" + self.root_fuel_budget.to_string() + "\n")
  b.write_string("final_fuel|" + self.final_remaining_fuel.to_string() + "\n")
  b.write_string("policy|" + self.policy_sha256 + "\n")
  b.write_string("invocation|" + self.context.invocation_id + "\n")
  b.write_string("ctx_root|" + self.context.root_fuel_budget.to_string() + "\n")
  b.write_string("ctx_final|" + self.context.remaining_fuel.to_string() + "\n")
  b.write_string("ctx_depth|" + self.context.current_depth.to_string() + "\n")
  b.write_string("ctx_max_depth|" + self.context.max_stack_depth.to_string() + "\n")
  b.write_string("ctx_policy|" + self.context.policy_sha256 + "\n")
  for m in self.modules {
    b.write_string(
      "module|" + m.module_sha256 + "|" + m.policy_sha256 + "|" +
      m.ruleset_v2_sha256 + "\n",
    )
  }
  for frame in self.context.frames {
    b.write_string(
      "frame|" + frame.component_instance.to_string() + "|" +
      frame.export_name + "|" + frame.entry_fuel.to_string() + "|" +
      frame.exit_fuel.to_string() + "|" +
      frame.canonical_abi_lift_cost.to_string() + "|" +
      frame.canonical_abi_lower_cost.to_string() + "|" +
      frame.status.to_string() + "\n",
    )
  }
  b.to_string()
}

///|
/// 计算收据摘要。
pub fn compute_component_receipt_v2_sha256(
  receipt : ComponentReceiptV2,
) -> String {
  @cert.sha256_hex(@utf8.encode(receipt.canonical_body()))
}

///|
/// 封装收据摘要。
pub fn ComponentReceiptV2::seal(
  self : ComponentReceiptV2,
) -> ComponentReceiptV2 {
  { ..self, receipt_sha256: compute_component_receipt_v2_sha256(self) }
}

///|
/// 从上下文与模块绑定构造并封装一份收据。
pub fn make_component_receipt_v2(
  component_graph_sha256 : String,
  context : InvocationBudgetContext,
  modules : Array[ComponentModuleBinding],
) -> ComponentReceiptV2 {
  let draft : ComponentReceiptV2 = {
    schema_version: COMPONENT_RECEIPT_V2_SCHEMA_VERSION,
    component_graph_sha256,
    root_fuel_budget: context.root_fuel_budget,
    final_remaining_fuel: context.remaining_fuel,
    policy_sha256: context.policy_sha256,
    context,
    modules,
    receipt_sha256: "",
  }
  draft.seal()
}

///|
/// 独立验证 `component-receipt-v2`。
///
/// 只使用收据自身字段与规范编码重算，不导入任何构建侧状态。
pub fn verify_component_receipt_v2(
  receipt : ComponentReceiptV2,
) -> ComponentReceiptV2Check {
  let checks : Array[String] = []
  let mismatches : Array[String] = []
  let ctx = receipt.context

  checks.push("schema")
  if receipt.schema_version != COMPONENT_RECEIPT_V2_SCHEMA_VERSION {
    mismatches.push("schema_version 不是 " + COMPONENT_RECEIPT_V2_SCHEMA_VERSION)
  }

  checks.push("identity.graph")
  if !is_hex64(receipt.component_graph_sha256) {
    mismatches.push("component_graph_sha256 不是小写 SHA-256")
  }
  checks.push("identity.policy")
  if !is_hex64(receipt.policy_sha256) {
    mismatches.push("policy_sha256 不是小写 SHA-256")
  }
  if ctx.policy_sha256 != receipt.policy_sha256 {
    mismatches.push("上下文 policy_sha256 与收据不一致")
  }
  checks.push("identity.invocation")
  if ctx.invocation_id.length() == 0 {
    mismatches.push("invocation_id 为空")
  }

  checks.push("budget.root")
  if receipt.root_fuel_budget != ctx.root_fuel_budget {
    mismatches.push("root_fuel_budget 与上下文不一致")
  }
  checks.push("budget.final")
  if receipt.final_remaining_fuel != ctx.remaining_fuel {
    mismatches.push("final_remaining_fuel 与上下文不一致")
  }
  checks.push("budget.depth")
  if ctx.current_depth != 0 {
    mismatches.push("仍有未退出的调用帧")
  }
  if ctx.max_stack_depth < 0 {
    mismatches.push("max_stack_depth 为负")
  }

  checks.push("modules.binding")
  for m in receipt.modules {
    if !is_hex64(m.module_sha256) || !is_hex64(m.policy_sha256) ||
      !is_hex64(m.ruleset_v2_sha256) {
      mismatches.push("内层模块绑定含非 SHA-256 字段")
    }
    if m.policy_sha256 != receipt.policy_sha256 {
      mismatches.push("内层模块 policy_sha256 与收据不一致")
    }
  }

  checks.push("frames.shape")
  let mut prev_entry : Int64 = receipt.root_fuel_budget
  let mut total : Int64 = 0L
  let mut index = 0
  for frame in ctx.frames {
    let tag = "frame[" + index.to_string() + "]"
    if frame.exit_fuel < 0L {
      mismatches.push(tag + " 尚未退出")
    }
    if frame.canonical_abi_lift_cost < 0L {
      mismatches.push(tag + " lift 成本为负")
    }
    if frame.canonical_abi_lower_cost < 0L {
      mismatches.push(tag + " lower 成本为负")
    }
    if frame.exit_fuel > frame.entry_fuel {
      mismatches.push(tag + " 退出余额大于入口余额")
    }
    if frame.status < 0 {
      mismatches.push(tag + " 状态码为负")
    }
    // 非零状态表示 Trap：按 fail-closed 语义余额必须归零，否则无法
    // 排除“捕获异常后恢复已消耗燃料”的退款攻击。
    if frame.status != 0 && frame.exit_fuel != 0L {
      mismatches.push(tag + " Trap 帧仍在退款")
    }
    if frame.entry_fuel > prev_entry {
      mismatches.push(tag + " 入口余额超过上一帧，疑似预算重置")
    }
    total =
      total + (frame.entry_fuel - frame.exit_fuel) +
      frame.canonical_abi_lift_cost + frame.canonical_abi_lower_cost
    prev_entry = frame.exit_fuel - frame.canonical_abi_lower_cost
    index = index + 1
  }

  checks.push("ledger.total")
  let want = receipt.root_fuel_budget - receipt.final_remaining_fuel
  if total != want {
    mismatches.push(
      "帧消耗之和 " + total.to_string() + " 不等于 " + want.to_string(),
    )
  }
  if receipt.final_remaining_fuel < 0L {
    mismatches.push("final_remaining_fuel 为负")
  }

  checks.push("seal.receipt")
  let recomputed = compute_component_receipt_v2_sha256(receipt)
  if receipt.receipt_sha256 != recomputed {
    mismatches.push("receipt_sha256 与规范编码不一致")
  }

  let ok = mismatches.length() == 0
  {
    schema_version: COMPONENT_RECEIPT_V2_CHECK_SCHEMA_VERSION,
    status: if ok { "verified" } else { "rejected" },
    ok,
    checks,
    mismatches,
    receipt_sha256: receipt.receipt_sha256,
    recomputed_sha256: recomputed,
  }
}

///|
/// 规范 JSON 输出（字段顺序固定，便于跨语言复核）。
pub fn ComponentReceiptV2::to_json(
  self : ComponentReceiptV2,
) -> String {
  let b = StringBuilder()
  b.write_string("{\n")
  b.write_string("  \"schema_version\": " + @cert.json_escape(self.schema_version) + ",\n")
  b.write_string(
    "  \"component_graph_sha256\": " +
    @cert.json_escape(self.component_graph_sha256) + ",\n",
  )
  b.write_string("  \"root_fuel_budget\": " + self.root_fuel_budget.to_string() + ",\n")
  b.write_string(
    "  \"final_remaining_fuel\": " + self.final_remaining_fuel.to_string() + ",\n",
  )
  b.write_string("  \"policy_sha256\": " + @cert.json_escape(self.policy_sha256) + ",\n")
  b.write_string("  \"context\": {\n")
  b.write_string(
    "    \"invocation_id\": " + @cert.json_escape(self.context.invocation_id) + ",\n",
  )
  b.write_string(
    "    \"root_fuel_budget\": " + self.context.root_fuel_budget.to_string() + ",\n",
  )
  b.write_string(
    "    \"remaining_fuel\": " + self.context.remaining_fuel.to_string() + ",\n",
  )
  b.write_string(
    "    \"max_stack_depth\": " + self.context.max_stack_depth.to_string() + ",\n",
  )
  b.write_string(
    "    \"current_depth\": " + self.context.current_depth.to_string() + ",\n",
  )
  b.write_string(
    "    \"policy_sha256\": " + @cert.json_escape(self.context.policy_sha256) + ",\n",
  )
  b.write_string("    \"frames\": [")
  let mut fi = 0
  for f in self.context.frames {
    if fi > 0 {
      b.write_string(",")
    }
    b.write_string("\n      {")
    b.write_string(" \"component_instance\": " + f.component_instance.to_string())
    b.write_string(", \"export_name\": " + @cert.json_escape(f.export_name))
    b.write_string(", \"entry_fuel\": " + f.entry_fuel.to_string())
    b.write_string(", \"exit_fuel\": " + f.exit_fuel.to_string())
    b.write_string(
      ", \"canonical_abi_lift_cost\": " + f.canonical_abi_lift_cost.to_string(),
    )
    b.write_string(
      ", \"canonical_abi_lower_cost\": " + f.canonical_abi_lower_cost.to_string(),
    )
    b.write_string(", \"status\": " + f.status.to_string())
    b.write_string(" }")
    fi = fi + 1
  }
  if fi > 0 {
    b.write_string("\n    ")
  }
  b.write_string("]\n  },\n")
  b.write_string("  \"modules\": [")
  let mut mi = 0
  for m in self.modules {
    if mi > 0 {
      b.write_string(",")
    }
    b.write_string("\n    {")
    b.write_string(" \"module_sha256\": " + @cert.json_escape(m.module_sha256))
    b.write_string(", \"policy_sha256\": " + @cert.json_escape(m.policy_sha256))
    b.write_string(
      ", \"ruleset_v2_sha256\": " + @cert.json_escape(m.ruleset_v2_sha256),
    )
    b.write_string(" }")
    mi = mi + 1
  }
  if mi > 0 {
    b.write_string("\n  ")
  }
  b.write_string("],\n")
  b.write_string("  \"receipt_sha256\": " + @cert.json_escape(self.receipt_sha256) + "\n")
  b.write_string("}\n")
  b.to_string()
}
