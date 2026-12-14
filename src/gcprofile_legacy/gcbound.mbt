///|
/// `gc-restricted-2` 的保守静态上界（`gc-bound-v1`）。
///
/// 只对满足以下条件的导出函数给出上界：
/// - 导出函数有定义函数体（不是导入函数）；
/// - 模块内任何函数体都没有循环或 `try` 指令；
/// - 直接调用图无环，且没有间接调用、尾调用或导入函数调用；
/// - 模块没有运行期长度站点，所有 GC 与 Core 指令都能静态定价。
///
/// 没有分支、块、`return` 或直接调用时报告 `straight-line-static`；有这些
/// 结构但无环时报告 `acyclic-static`。无调用时，每个静态站点在一条执行路径
/// 上最多经过一次；有直接调用时，按调用点重数把被调函数体的成本累加。两者
/// 都给出保守上界。扫描全部函数体而不是只看导出函数，避免 `start` 或其它
/// 入口经循环重复执行时低估。其他情况返回 `unbounded` 与原因，不猜测循环
/// 次数或运行期长度。

///|
/// GC 静态上界 schema。
pub const GC_BOUND_SCHEMA_VERSION : String = "gc-bound-v1"

///|
/// 一次 GC 静态上界分析结果。
pub(all) struct GcBoundReport {
  /// 固定为 `gc-restricted-2`
  profile : String
  /// 被分析的导出名
  export_name : String
  /// 模块 SHA-256
  module_sha256 : String
  /// `straight-line-static`、`acyclic-static` 或 `unbounded`
  kind : String
  /// 上界；`unbounded` 时为 `None`
  bound : Int64?
  /// 判定原因
  reason : String
  /// GC 成本站点数
  gc_sites : Int
  /// GC 静态成本合计
  gc_cost : Int64
  /// Core 收费点数量
  core_sites : Int
  /// Core 静态成本合计
  core_cost : Int64
}

///|
fn gc_bound_unbounded(
  export_name : String,
  module_sha256 : String,
  reason : String,
) -> GcBoundReport {
  {
    profile: "gc-restricted-2",
    export_name,
    module_sha256,
    kind: "unbounded",
    bound: None,
    reason,
    gc_sites: 0,
    gc_cost: 0L,
    core_sites: 0,
    core_cost: 0L,
  }
}

///|
/// 指令是否会让同一段代码重复执行：`loop`、异常控制与 `try_table`。
fn gc_bound_loop_opcode(opcode : Int) -> Bool {
  opcode == 0x03 ||
  (opcode >= 0x06 && opcode <= 0x0A) ||
  opcode == 0x1F
}

///|
/// 无法静态确定唯一目标的调用：`call_indirect`、`return_call*` 与
/// `call_ref`。直接 `call` 由调用图分析单独处理。
fn gc_bound_indirect_call_opcode(opcode : Int) -> Bool {
  opcode >= 0x11 && opcode <= 0x15
}

///|
/// 指令是否形成前向控制流但不会重复执行：`block`、`if`/`else`、`br`、
/// `br_if`、`br_table`、`return`、`br_on_null`、`br_on_non_null` 与
/// `br_on_cast*`。没有循环时，每个静态站点在一条执行路径上最多经过一次。
fn gc_bound_branch_opcode(opcode : Int) -> Bool {
  opcode == 0x02 ||
  opcode == 0x04 ||
  opcode == 0x05 ||
  (opcode >= 0x0C && opcode <= 0x0F) ||
  opcode == 0xD5 ||
  opcode == 0xD6 ||
  opcode == 0xFB18 ||
  opcode == 0xFB19
}

///|
/// 非负 Int64 加法；溢出返回 `None`。
fn gc_bound_i64_add(a : Int64, b : Int64) -> Int64? {
  if a < 0L || b < 0L || a > 9223372036854775807L - b {
    None
  } else {
    Some(a + b)
  }
}

///|
/// 非负 Int64 乘法；溢出返回 `None`。
fn gc_bound_i64_mul(a : Int64, b : Int64) -> Int64? {
  if a < 0L || b < 0L {
    None
  } else if a == 0L || b == 0L {
    Some(0L)
  } else if a > 9223372036854775807L / b {
    None
  } else {
    Some(a * b)
  }
}

///|
/// 分析一个导出函数的保守静态上界。
pub fn gc_bound_v2(
  input : Bytes,
  export_name? : String,
) -> GcBoundReport raise @wasm.LfError {
  let decoded = @wasm.decode_module_gc_v2(input)
  let module_sha256 = @cert.sha256_hex(input)
  let wanted = export_name
  let mut target_name = ""
  let mut target_index = -1
  for entry in decoded.exports {
    if entry.kind == b'\x00' && target_index < 0 {
      match wanted {
        Some(name) =>
          if entry.name == name {
            target_name = entry.name
            target_index = entry.index
          }
        None => {
          target_name = entry.name
          target_index = entry.index
        }
      }
    }
  }
  if target_index < 0 {
    return gc_bound_unbounded(target_name, module_sha256, "export-not-found")
  }
  let imported = decoded.imported_func_count()
  let body_index = target_index - imported
  if body_index < 0 || body_index >= decoded.codes.length() {
    return gc_bound_unbounded(target_name, module_sha256, "imported-function")
  }
  let body_count = decoded.codes.length()
  let edges : Array[Array[Int]] = []
  for _ in 0..<body_count {
    edges.push([])
  }
  let mut has_branch = false
  let mut has_call = false
  let mut body = 0
  while body < body_count {
    for ins in decoded.codes[body].instrs {
      if gc_bound_loop_opcode(ins.opcode) {
        return gc_bound_unbounded(target_name, module_sha256, "control-flow")
      }
      if gc_bound_indirect_call_opcode(ins.opcode) {
        return gc_bound_unbounded(target_name, module_sha256, "indirect-call")
      }
      if ins.opcode == 0x10 {
        let target = match ins.imm {
          @wasm.Imm::Idx(value) => value
          _ => -1
        }
        if target < 0 {
          return gc_bound_unbounded(target_name, module_sha256, "call-target")
        }
        if target < imported {
          return gc_bound_unbounded(target_name, module_sha256, "import-call")
        }
        let callee = target - imported
        if callee < 0 || callee >= body_count {
          return gc_bound_unbounded(target_name, module_sha256, "call-target")
        }
        edges[body].push(callee)
        has_call = true
      }
      if gc_bound_branch_opcode(ins.opcode) {
        has_branch = true
      }
    }
    body = body + 1
  }
  let costs = gc_cost_sites_v2(input)
  if costs.unresolved_sites > 0 {
    return gc_bound_unbounded(target_name, module_sha256, "runtime-length-site")
  }
  let core = try gc_core_charge_summary_v2(input) catch {
    _ => None
  } noraise {
    value => Some(value)
  }
  let (core_sites, core_cost) = match core {
    Some(value) => value
    None => return gc_bound_unbounded(
        target_name,
        module_sha256,
        "dynamic-core-instruction",
      )
  }
  let gc_cost = match costs.total_cost {
    Some(value) => value
    None => 0L
  }
  let body_costs : Array[Int64] = Array::make(body_count, 0L)
  for site in costs.sites {
    match site.cost {
      Some(value) => {
        let index = site.body_index
        if index >= 0 && index < body_count {
          body_costs[index] = match gc_bound_i64_add(body_costs[index], value) {
            Some(next) => next
            None => return gc_bound_unbounded(
                target_name,
                module_sha256,
                "cost-overflow",
              )
          }
        }
      }
      None => return gc_bound_unbounded(
          target_name,
          module_sha256,
          "runtime-length-site",
        )
    }
  }
  let cm = @cost.default_cost_model()
  let mut core_body = 0
  for code in decoded.codes {
    for ins in code.instrs {
      if ins.opcode < 0xFB00 {
        match gc5_core_cost(cm, ins, imported) {
          Some(value) =>
            if value > 0 {
              body_costs[core_body] = match gc_bound_i64_add(
                body_costs[core_body],
                value.to_int64(),
              ) {
                Some(next) => next
                None => return gc_bound_unbounded(
                    target_name,
                    module_sha256,
                    "cost-overflow",
                  )
              }
            }
          None => return gc_bound_unbounded(
              target_name,
              module_sha256,
              "dynamic-core-instruction",
            )
        }
      }
    }
    core_body = core_body + 1
  }
  // 统一走拓扑执行次数计算：导出函数执行一次，`start` 也执行一次。这样
  // `!has_call` 与 `has_call` 两个分支对 `start == export` 的模块给出同一
  // 口径（2 次执行），不会出现 4 与 18 的矛盾。
  let mut bound = 0L
  {
    let indegree : Array[Int] = Array::make(body_count, 0)
    for source in 0..<body_count {
      for target in edges[source] {
        indegree[target] = indegree[target] + 1
      }
    }
    let queue : Array[Int] = []
    for index in 0..<body_count {
      if indegree[index] == 0 {
        queue.push(index)
      }
    }
    let order : Array[Int] = []
    let mut head = 0
    while head < queue.length() {
      let node = queue[head]
      head = head + 1
      order.push(node)
      for target in edges[node] {
        indegree[target] = indegree[target] - 1
        if indegree[target] == 0 {
          queue.push(target)
        }
      }
    }
    if order.length() < body_count {
      return gc_bound_unbounded(target_name, module_sha256, "call-cycle")
    }
    let executions : Array[Int64] = Array::make(body_count, 0L)
    executions[body_index] = 1L
    match decoded.start {
      Some(index) =>
        if index < imported {
          return gc_bound_unbounded(target_name, module_sha256, "import-call")
        } else {
          let start_body = index - imported
          if start_body < 0 || start_body >= body_count {
            return gc_bound_unbounded(target_name, module_sha256, "call-target")
          }
          executions[start_body] = match gc_bound_i64_add(
            executions[start_body],
            1L,
          ) {
            Some(value) => value
            None => return gc_bound_unbounded(
                target_name,
                module_sha256,
                "cost-overflow",
              )
          }
        }
      None => ()
    }
    for node in order {
      for target in edges[node] {
        executions[target] = match gc_bound_i64_add(
          executions[target],
          executions[node],
        ) {
          Some(value) => value
          None => return gc_bound_unbounded(
              target_name,
              module_sha256,
              "cost-overflow",
            )
        }
      }
    }
    for index in 0..<body_count {
      let term = match gc_bound_i64_mul(executions[index], body_costs[index]) {
        Some(value) => value
        None => return gc_bound_unbounded(
            target_name,
            module_sha256,
            "cost-overflow",
          )
      }
      bound = match gc_bound_i64_add(bound, term) {
        Some(value) => value
        None => return gc_bound_unbounded(
            target_name,
            module_sha256,
            "cost-overflow",
          )
      }
    }
  }
  let kind = if has_branch || has_call {
    "acyclic-static"
  } else {
    "straight-line-static"
  }
  {
    profile: "gc-restricted-2",
    export_name: target_name,
    module_sha256,
    kind,
    bound: Some(bound),
    reason: kind,
    gc_sites: costs.gc_instruction_count,
    gc_cost,
    core_sites,
    core_cost,
  }
}

///|
/// 上界报告的 JSON 表示；键序固定。
pub fn GcBoundReport::to_json(self : GcBoundReport) -> String {
  let bound_text = match self.bound {
    Some(value) => value.to_string()
    None => "null"
  }
  let b = StringBuilder()
  b.write_string("{\n")
  b.write_string("  \"schema_version\": \"" + GC_BOUND_SCHEMA_VERSION + "\",\n")
  b.write_string("  \"profile\": \"" + self.profile + "\",\n")
  b.write_string("  \"export\": \"" + gcr_escape(self.export_name) + "\",\n")
  b.write_string("  \"module_sha256\": \"" + self.module_sha256 + "\",\n")
  b.write_string("  \"kind\": \"" + self.kind + "\",\n")
  b.write_string("  \"bound\": " + bound_text + ",\n")
  b.write_string("  \"reason\": \"" + self.reason + "\",\n")
  b.write_string("  \"gc_sites\": " + self.gc_sites.to_string() + ",\n")
  b.write_string("  \"gc_cost\": " + self.gc_cost.to_string() + ",\n")
  b.write_string("  \"core_sites\": " + self.core_sites.to_string() + ",\n")
  b.write_string("  \"core_cost\": " + self.core_cost.to_string() + "\n")
  b.write_string("}")
  b.to_string()
}
