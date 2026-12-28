///|
/// C2：组件边界检查点（远期规划 §3.3 C2）的静态原型。
///
/// 把一次导出调用定义为预算决策点。检查器从原始 Core 模块沿直接调用
/// 计算可达函数集合，要求该集合全部落在 C1 的函数标注内，拒绝间接调用
/// 造成的未知覆盖，并检查声明预算至少覆盖可达函数的静态预扣费。
///
/// 所有可达的 ABI 转换函数共享同一个 `invocation_id`；该 id 绑定 C1
/// 报告摘要、导出名和预算。这里绑定的是静态归属，不是运行期参数或返回
/// 读数的观测；宿主执行仍需单独记录入口余额、扣费事件和出口余额。

///|
pub const ABI_BOUNDARY_SCHEMA_VERSION : String = "canonical-abi-boundary-v1"

///|
/// 边界报告中的一个可达函数。
pub(all) struct AbiBoundaryFunction {
  /// 函数索引
  index : Int32
  /// 角色名
  role : String
  /// 外部标注
  label : String
  /// 该函数的静态预扣燃料
  precharged_fuel : Int64
}

///|
/// 边界报告汇总。
pub(all) struct AbiBoundaryTotals {
  /// 可达的 guest 定义函数数
  reachable_functions : Int32
  /// 其中已标注的数量
  attributed_functions : Int32
  /// 其中未标注的数量
  unattributed_functions : Int32
  /// 其中 ABI 转换角色（非业务）的数量
  conversion_functions : Int32
  /// 可达函数的静态预扣燃料
  precharged_fuel : Int64
  /// 声明预算
  budget : Int64
}

///|
/// 一次导出调用的边界检查点。
pub(all) struct AbiBoundaryReport {
  /// `admitted` / `rejected`
  result : String
  /// 导出名
  export_name : String
  /// 绑定本次调用的标识
  invocation_id : String
  /// 声明预算
  budget : Int64
  /// C1 报告身份
  artifact : AbiArtifact
  /// C1 报告的 `report_sha256`
  abi_report_sha256 : String
  /// 可达函数及其归属
  functions : Array[AbiBoundaryFunction]
  /// ABI 转换函数（与 `functions` 同一次 invocation）
  conversions : Array[AbiBoundaryFunction]
  /// 汇总
  totals : AbiBoundaryTotals
  /// 检查结果
  checks : Array[AbiCheck]
}

///|
/// 内部调用图遍历结果。
priv struct BoundaryGraph {
  /// 按索引升序的可达函数
  functions : Array[Int32]
  /// 可达函数是否出现间接调用
  indirect : Bool
  /// 遍历中是否有越界调用目标
  out_of_range : Bool
}

///|
/// 计算一次导出调用的静态边界检查点。
pub fn analyse_boundary(
  original : Bytes,
  metered : Bytes,
  contract_text : String,
  map_text : String,
  export_name : String,
  budget : Int64,
) -> AbiBoundaryReport raise AbiError {
  if budget < 0L {
    raise AbiError::AbiMalformed("boundary budget must be non-negative")
  }
  let report = analyse(original, metered, contract_text, map_text)
  let contract = try @contract.parse_contract(contract_text) catch {
    @contract.ContractError::ContractMalformed(msg) =>
      raise AbiError::AbiMalformed(msg)
    @contract.ContractError::ContractUnsupported(msg) =>
      raise AbiError::AbiUnsupported(msg)
    @contract.ContractError::ContractResourceLimit(msg) =>
      raise AbiError::AbiResourceLimit(msg)
  } noraise {
    c => c
  }
  let m = @wasm.decode_module(original) catch {
    _ => raise AbiError::AbiMalformed("cannot decode the original module")
  }
  let export_index = find_function_export(m, export_name)
  let imported = m.imported_func_count()
  let graph = match export_index {
    Some(index) =>
      if index < imported || index - imported >= m.codes.length() {
        { functions: [], indirect: false, out_of_range: true, }
      } else {
        walk_direct_calls(m, imported, index - imported)
      }
    None => { functions: [], indirect: false, out_of_range: false, }
  }
  let in_contract = contract_has_export(contract, export_name)
  let checks : Array[AbiCheck] = []
  let c1_failures = report.checks.filter(fn(c) { c.status == "fail" })
  let _ = check(
    checks,
    "BC-200",
    report.result != "rejected",
    if c1_failures.length() == 0 {
      "the C1 report passed its hard checks"
    } else {
      "the C1 report is rejected: " +
      c1_failures[0].id +
      " " +
      c1_failures[0].detail
    },
  )
  let _ = check(
    checks,
    "BC-201",
    export_index is Some(_) && !graph.out_of_range && in_contract,
    match export_index {
      None => "export '" + export_name + "' is missing or is not a function"
      Some(_) =>
        if graph.out_of_range {
          "export '" +
          export_name +
          "' targets an imported or out-of-range function"
        } else if !in_contract {
          "export '" + export_name + "' is not declared in the contract"
        } else {
          "export '" + export_name + "' is a defined guest function"
        }
    },
  )
  let report_map : Map[Int32, AbiFunctionReport] = Map([])
  for item in report.functions {
    report_map[item.index] = item
  }
  let functions : Array[AbiBoundaryFunction] = []
  let conversions : Array[AbiBoundaryFunction] = []
  let unattributed : Array[Int32] = []
  let mut precharged = 0L
  let mut precharged_overflow = false
  for local_index in graph.functions {
    let index = local_index + imported
    match report_map.get(index) {
      Some(item) => {
        let entry : AbiBoundaryFunction = {
          index,
          role: item.role,
          label: item.label,
          precharged_fuel: item.precharged_fuel,
        }
        functions.push(entry)
        if item.precharged_fuel < 0L ||
          precharged > 9223372036854775807L - item.precharged_fuel {
          precharged_overflow = true
        } else {
          precharged = precharged + item.precharged_fuel
        }
        if item.role != "guest-business" {
          conversions.push(entry)
        }
      }
      None => unattributed.push(index)
    }
  }
  let _ = check(
    checks,
    "BC-202",
    unattributed.length() == 0,
    if unattributed.length() == 0 {
      "every reachable guest function has a C1 role"
    } else {
      "reachable functions outside the C1 map: " + int_array_abi(unattributed)
    },
  )
  let _ = check(
    checks,
    "BC-203",
    !graph.indirect && !graph.out_of_range,
    if graph.indirect {
      "an indirect call is reachable, so conversion coverage is unknown"
    } else if graph.out_of_range {
      "a reachable call target is outside the defined function space"
    } else {
      "the reachable call graph contains only direct calls"
    },
  )
  let _ = check(
    checks,
    "BC-204",
    !precharged_overflow && budget >= precharged,
    if precharged_overflow {
      "reachable static pre-charge overflows Int64"
    } else if budget >= precharged {
      "budget " +
      budget.to_string() +
      " covers the reachable static pre-charge " +
      precharged.to_string()
    } else {
      "budget " +
      budget.to_string() +
      " does not cover the reachable static pre-charge " +
      precharged.to_string()
    },
  )
  let invocation_id = boundary_invocation_id(
    report.report_sha256,
    export_name,
    budget,
  )
  {
    result: boundary_decision(checks),
    export_name,
    invocation_id,
    budget,
    artifact: report.artifact,
    abi_report_sha256: report.report_sha256,
    functions,
    conversions,
    totals: {
      reachable_functions: graph.functions.length(),
      attributed_functions: functions.length(),
      unattributed_functions: unattributed.length(),
      conversion_functions: conversions.length(),
      precharged_fuel: precharged,
      budget,
    },
    checks,
  }
}

///|
fn boundary_decision(checks : Array[AbiCheck]) -> String {
  for check in checks {
    if check.status != "pass" {
      return "rejected"
    }
  }
  "admitted"
}

///|
fn boundary_invocation_id(
  report_sha256 : String,
  export_name : String,
  budget : Int64,
) -> String {
  let name_bytes = @utf8.encode(export_name)
  @cert.sha256_hex(
    @utf8.encode(
      ABI_BOUNDARY_SCHEMA_VERSION +
      "\n" +
      report_sha256 +
      "\n" +
      name_bytes.length().to_string() +
      ":" +
      export_name +
      "\n" +
      budget.to_string(),
    ),
  )
}

///|
fn find_function_export(m : @wasm.Module, name : String) -> Int32? {
  for e in m.exports {
    if e.kind == 0x00 && e.name == name {
      return Some(e.index)
    }
  }
  None
}

///|
fn contract_has_export(
  contract : @contract.ContractDescription,
  name : String,
) -> Bool {
  for world in contract.worlds {
    for item in world.exports {
      if item.name == name {
        return true
      }
    }
  }
  false
}

///|
/// 从导出函数沿直接调用遍历可达的 guest 定义函数（按索引升序返回）。
fn walk_direct_calls(
  m : @wasm.Module,
  imported : Int32,
  start : Int32,
) -> BoundaryGraph {
  let visited : Map[Int32, Bool] = Map([])
  let queue : Array[Int32] = [start]
  visited.set(start, true)
  let mut indirect = false
  let mut out_of_range = false
  match m.start {
    Some(start_func) =>
      if start_func >= imported {
        let local_start = start_func - imported
        if local_start < 0 || local_start >= m.codes.length() {
          out_of_range = true
        } else if !visited.contains(local_start) {
          visited.set(local_start, true)
          queue.push(local_start)
        }
      }
    None => ()
  }
  let mut i = 0
  while i < queue.length() {
    let func_index = queue[i]
    i = i + 1
    if func_index < 0 || func_index >= m.codes.length() {
      out_of_range = true
      continue
    }
    for instr in m.codes[func_index].instrs {
      match instr.opcode {
        0x10 | 0x12 =>
          match instr.imm {
            @wasm.Imm::Idx(target) =>
              if target >= imported {
                let next = target - imported
                if next < 0 || next >= m.codes.length() {
                  out_of_range = true
                } else if !visited.contains(next) {
                  visited.set(next, true)
                  queue.push(next)
                }
              }
            _ => ()
          }
        0x11 | 0x13 | 0x14 | 0x15 => indirect = true
        _ => ()
      }
    }
  }
  let functions : Array[Int32] = []
  for index in 0..<m.codes.length() {
    if visited.contains(index) {
      functions.push(index)
    }
  }
  { functions, indirect, out_of_range, }
}

///|
fn int_array_abi(items : Array[Int32]) -> String {
  let b = StringBuilder()
  b.write_string("[")
  let mut i = 0
  for item in items {
    if i > 0 {
      b.write_string(", ")
    }
    b.write_string(item.to_string())
    i = i + 1
  }
  b.write_string("]")
  b.to_string()
}

///|
/// 规范 JSON 编码。
pub fn AbiBoundaryReport::to_json(self : AbiBoundaryReport) -> String {
  let b = StringBuilder()
  b.write_string("{\n")
  b.write_string(
    "  \"schema_version\": " + json_q(ABI_BOUNDARY_SCHEMA_VERSION) + ",\n",
  )
  b.write_string("  \"proposition\": \"canonical-abi-boundary\",\n")
  b.write_string("  \"result\": " + json_q(self.result) + ",\n")
  b.write_string("  \"export\": " + json_q(self.export_name) + ",\n")
  b.write_string("  \"invocation_id\": " + json_q(self.invocation_id) + ",\n")
  b.write_string("  \"budget\": " + self.budget.to_string() + ",\n")
  b.write_string("  \"artifact\": {\n")
  b.write_string(
    "    \"contract_sha256\": " + json_q(self.artifact.contract_sha256) + ",\n",
  )
  b.write_string(
    "    \"original_sha256\": " + json_q(self.artifact.original_sha256) + ",\n",
  )
  b.write_string(
    "    \"metered_sha256\": " + json_q(self.artifact.metered_sha256) + ",\n",
  )
  b.write_string("    \"rule_id\": " + json_q(self.artifact.rule_id) + ",\n")
  b.write_string(
    "    \"rule_sha256\": " + json_q(self.artifact.rule_sha256) + ",\n",
  )
  b.write_string(
    "    \"support_profile\": " + json_q(self.artifact.support_profile) + ",\n",
  )
  b.write_string(
    "    \"abi_version\": " +
    json_q(self.artifact.canonical_abi_version) +
    ",\n",
  )
  b.write_string(
    "    \"verification_level\": " +
    json_q(self.artifact.verification_level) +
    ",\n",
  )
  b.write_string(
    "    \"abi_report_sha256\": " + json_q(self.abi_report_sha256) + "\n",
  )
  b.write_string("  },\n")
  b.write_string("  \"functions\": [")
  let mut i = 0
  for item in self.functions {
    if i > 0 {
      b.write_string(",")
    }
    write_boundary_function(b, item)
    i = i + 1
  }
  if i > 0 {
    b.write_string("\n  ")
  }
  b.write_string("],\n")
  b.write_string("  \"conversions\": [")
  i = 0
  for item in self.conversions {
    if i > 0 {
      b.write_string(",")
    }
    write_boundary_function(b, item)
    i = i + 1
  }
  if i > 0 {
    b.write_string("\n  ")
  }
  b.write_string("],\n")
  b.write_string("  \"totals\": {\n")
  b.write_string(
    "    \"reachable_functions\": " +
    self.totals.reachable_functions.to_string() +
    ",\n",
  )
  b.write_string(
    "    \"attributed_functions\": " +
    self.totals.attributed_functions.to_string() +
    ",\n",
  )
  b.write_string(
    "    \"unattributed_functions\": " +
    self.totals.unattributed_functions.to_string() +
    ",\n",
  )
  b.write_string(
    "    \"conversion_functions\": " +
    self.totals.conversion_functions.to_string() +
    ",\n",
  )
  b.write_string(
    "    \"precharged_fuel\": " +
    self.totals.precharged_fuel.to_string() +
    ",\n",
  )
  b.write_string("    \"budget\": " + self.totals.budget.to_string() + "\n")
  b.write_string("  },\n")
  b.write_string("  \"checks\": [")
  i = 0
  for check in self.checks {
    if i > 0 {
      b.write_string(",")
    }
    b.write_string("\n    { \"id\": " + json_q(check.id))
    b.write_string(", \"status\": " + json_q(check.status))
    b.write_string(", \"detail\": " + json_q(check.detail) + " }")
    i = i + 1
  }
  if i > 0 {
    b.write_string("\n  ")
  }
  b.write_string("]\n")
  b.write_string("}")
  b.to_string()
}

///|
fn write_boundary_function(
  b : StringBuilder,
  item : AbiBoundaryFunction,
) -> Unit {
  b.write_string("\n    { \"index\": " + item.index.to_string())
  b.write_string(", \"role\": " + json_q(item.role))
  b.write_string(", \"label\": " + json_q(item.label))
  b.write_string(
    ", \"precharged_fuel\": " + item.precharged_fuel.to_string() + " }",
  )
}
