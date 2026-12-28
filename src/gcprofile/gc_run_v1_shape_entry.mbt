///|
/// C71：`br_table` 的选择子在紧邻前一条指令为 `i32.const` 且值为非负
/// 字面值时是唯一索引。索引小于目标向量长度时取 `targets[selector]`，
/// 否则取 `default`；返回该标签深度。选择子未知、为负字面值或超出数组
/// 边界时返回 -1，调用方按全部目标处理。
fn gc_run_literal_br_table_depth(
  instrs : Array[@wasm.Instr],
  k : Int32,
  targets : Array[Int32],
  default : Int32,
) -> Int32 {
  if k <= 0 || k > instrs.length() {
    return -1
  }
  let prev = instrs[k - 1]
  if prev.opcode != 0x41 {
    return -1
  }
  match prev.imm {
    @wasm.Imm::I32(value) =>
      if value < 0 {
        -1
      } else if value.to_int64() < targets.length().to_int64() {
        targets[value]
      } else {
        default
      }
    _ => -1
  }
}

///|
/// 记录一条指向 `loop` 的分支。只有循环体末尾的单条 `br_if` 可以构成
/// 有界循环；其余回边（`br`、`br_table` 或多条分支）一律记为不可界。
/// C71 起 `br_table` 由字面选择子收窄到唯一标签，未命中标签不记录。
fn gc_run_record_back_edge(
  op : Int32,
  depth : Int32,
  site : Int32,
  starts : Array[Int32],
  kinds : Array[Int32],
  back_count : Array[Int32],
  back_site : Array[Int32],
  back_bad : Array[Bool],
) -> Unit {
  if depth >= 0 && depth < starts.length() {
    let frame = starts.length() - 1 - depth
    if kinds[frame] == 0x03 {
      let loop_start = starts[frame]
      back_count[loop_start] = back_count[loop_start] + 1
      if op != 0x0D || back_count[loop_start] > 1 {
        back_bad[loop_start] = true
      }
      if back_site[loop_start] < 0 {
        back_site[loop_start] = site
      }
    }
  }
}

///|
/// 为一个函数体配对结构化控制流，返回每个开启指令的 `end` 与 `else`
/// 位置，以及每个 `loop` 的迭代次数（0 表示无回边、单次执行）。回边不是
/// 规范递减或递增循环时按 `loop-cycle` 拒绝。C71 起 `br_table` 的选择子
/// 为紧邻的非负 `i32.const` 字面值时只记录被选中的标签（越界取
/// `default`），其余标签不构成回边；选择子未知或为负字面值时仍记录全部
/// 目标。
fn gc_run_branch_layout(
  instrs : Array[@wasm.Instr],
  local_kinds : Array[Int32],
  allow_indirect : Bool,
  known_values : Array[Int64],
  global_values : Array[Int64],
  i64_global_values : Array[Int64],
  i64_local_values : Array[Int64],
  i64_results : Array[Int64],
) -> (Array[Int32], Array[Int32], Array[Int64]) raise @wasm.LfError {
  let n = instrs.length()
  let open_end : Array[Int32] = []
  let open_else : Array[Int32] = []
  let loop_trips : Array[Int64] = []
  let back_count : Array[Int32] = []
  let back_site : Array[Int32] = []
  let back_bad : Array[Bool] = []
  let mut i = 0
  while i < n {
    open_end.push(-1)
    open_else.push(-1)
    loop_trips.push(0L)
    back_count.push(0)
    back_site.push(-1)
    back_bad.push(false)
    i = i + 1
  }
  let starts : Array[Int32] = []
  let kinds : Array[Int32] = []
  let mut k = 0
  while k < n {
    let op = instrs[k].opcode
    if op == 0x02 || op == 0x03 || op == 0x04 {
      starts.push(k)
      kinds.push(op)
    } else if op == 0x05 {
      if starts.length() > 0 {
        open_else[starts[starts.length() - 1]] = k
      }
    } else if op == 0x0B {
      if starts.length() > 0 {
        let start = starts[starts.length() - 1]
        let kind = kinds[starts.length() - 1]
        let _ = starts.pop()
        let _ = kinds.pop()
        open_end[start] = k
        if kind == 0x03 {
          if back_bad[start] || back_count[start] > 1 {
            gc_run_loop_unbounded(instrs[start].offset)
          }
          if back_count[start] == 1 {
            if back_site[start] != k - 1 {
              gc_run_loop_unbounded(instrs[start].offset)
            }
            loop_trips[start] = gc_run_loop_trip(
              instrs, start, k, local_kinds, allow_indirect, known_values, global_values,
              i64_global_values, i64_local_values, i64_results,
            )
          }
        }
      }
    } else if op == 0x0C || op == 0x0D || op == 0x0E {
      match instrs[k].imm {
        @wasm.Imm::Idx(value) =>
          gc_run_record_back_edge(
            op, value, k, starts, kinds, back_count, back_site, back_bad,
          )
        @wasm.Imm::BrTable(targets, default) => {
          let selected = gc_run_literal_br_table_depth(
            instrs, k, targets, default,
          )
          if selected >= 0 {
            gc_run_record_back_edge(
              op, selected, k, starts, kinds, back_count, back_site, back_bad,
            )
          } else {
            for target in targets {
              gc_run_record_back_edge(
                op, target, k, starts, kinds, back_count, back_site, back_bad,
              )
            }
            gc_run_record_back_edge(
              op, default, k, starts, kinds, back_count, back_site, back_bad,
            )
          }
        }
        _ => ()
      }
    }
    k = k + 1
  }
  (open_end, open_else, loop_trips)
}

///|
/// 一个结构化区间内单次执行的最大站点成本：顺序取和，`if` 取两支的较大
/// 者，`block` 取内容，有界循环按迭代次数乘以循环体最大值。分支提前
/// 离开只跳过代码，按未跳过计算仍是上界，因此不建模跳转目标。
fn gc_run_branch_max(
  instrs : Array[@wasm.Instr],
  costs : Array[Int64],
  open_end : Array[Int32],
  open_else : Array[Int32],
  loop_trips : Array[Int64],
  lo : Int32,
  hi : Int32,
) -> GcRunBodyMax raise @wasm.LfError {
  let mut sum : Int64 = 0L
  let mut bounded = false
  let mut k = lo
  while k < hi {
    let op = instrs[k].opcode
    if op == 0x04 {
      let end = open_end[k]
      if end < 0 {
        raise @wasm.LfError::Unsupported(
          "gc-run: unclosed structured control",
          instrs[k].offset,
        )
      }
      let else_pos = open_else[k]
      let then_hi = if else_pos >= 0 { else_pos } else { end }
      let then_result = gc_run_branch_max(
        instrs,
        costs,
        open_end,
        open_else,
        loop_trips,
        k + 1,
        then_hi,
      )
      let else_result = if else_pos >= 0 {
        gc_run_branch_max(
          instrs,
          costs,
          open_end,
          open_else,
          loop_trips,
          else_pos + 1,
          end,
        )
      } else {
        { cost: 0L, bounded_loop: false, }
      }
      let arm = if then_result.cost > else_result.cost {
        then_result
      } else {
        else_result
      }
      sum = gc_run_i64_add(sum, arm.cost)
      if then_result.bounded_loop || else_result.bounded_loop {
        bounded = true
      }
      k = end + 1
    } else if op == 0x02 {
      let end = open_end[k]
      if end < 0 {
        raise @wasm.LfError::Unsupported(
          "gc-run: unclosed structured control",
          instrs[k].offset,
        )
      }
      let inner = gc_run_branch_max(
        instrs,
        costs,
        open_end,
        open_else,
        loop_trips,
        k + 1,
        end,
      )
      sum = gc_run_i64_add(sum, inner.cost)
      if inner.bounded_loop {
        bounded = true
      }
      k = end + 1
    } else if op == 0x03 {
      let end = open_end[k]
      if end < 0 {
        raise @wasm.LfError::Unsupported(
          "gc-run: unclosed structured control",
          instrs[k].offset,
        )
      }
      let inner = gc_run_branch_max(
        instrs,
        costs,
        open_end,
        open_else,
        loop_trips,
        k + 1,
        end,
      )
      let trip = loop_trips[k]
      if trip > 0L {
        sum = gc_run_i64_add(sum, gc_run_i64_mul(inner.cost, trip))
        bounded = true
      } else {
        sum = gc_run_i64_add(sum, inner.cost)
      }
      if inner.bounded_loop {
        bounded = true
      }
      k = end + 1
    } else if op == 0x05 || op == 0x0B {
      k = k + 1
    } else {
      sum = gc_run_i64_add(sum, costs[k])
      k = k + 1
    }
  }
  { cost: sum, bounded_loop: bounded, }
}

///|
/// 一个函数体单次执行的最大站点成本，以及是否使用了有界循环。
fn gc_run_body_max(
  instrs : Array[@wasm.Instr],
  costs : Array[Int64],
  local_kinds : Array[Int32],
  allow_indirect : Bool,
  known_values : Array[Int64],
  global_values : Array[Int64],
  i64_global_values : Array[Int64],
  i64_local_values : Array[Int64],
  i64_results : Array[Int64],
) -> GcRunBodyMax raise @wasm.LfError {
  let (open_end, open_else, loop_trips) = gc_run_branch_layout(
    instrs, local_kinds, allow_indirect, known_values, global_values, i64_global_values,
    i64_local_values, i64_results,
  )
  gc_run_branch_max(
    instrs,
    costs,
    open_end,
    open_else,
    loop_trips,
    0,
    instrs.length(),
  )
}

///|
/// 把 GC 站点成本按函数体与指令位置展开。清单按函数体与偏移升序扫描，
/// 因此与解码后的指令序列合并即可；有站点找不到指令时按失败关闭处理。
fn gc_run_site_costs(
  inventory : @wasm.GcInventory,
  codes : Array[@wasm.FuncBody],
) -> Array[Array[Int64]] raise @wasm.LfError {
  let all : Array[Array[Int64]] = []
  let mut b = 0
  while b < codes.length() {
    let costs : Array[Int64] = []
    let mut k = 0
    while k < codes[b].instrs.length() {
      costs.push(0L)
      k = k + 1
    }
    all.push(costs)
    b = b + 1
  }
  let items = inventory.instructions
  let mut item = 0
  b = 0
  while b < codes.length() {
    let instrs = codes[b].instrs
    let mut k = 0
    while k < instrs.length() {
      if item < items.length() &&
        items[item].body_index == b &&
        items[item].offset == instrs[k].offset {
        let rule = match gc_cost_rule_v1(items[item].subopcode) {
          Some(value) => value
          None =>
            raise @wasm.LfError::Unsupported(
              "GC instruction without a gc-cost-v1 rule: " + items[item].name,
              items[item].offset,
            )
        }
        all[b][k] = rule.base.to_int64()
        item = item + 1
      }
      k = k + 1
    }
    b = b + 1
  }
  if item != items.length() {
    raise @wasm.LfError::Unsupported(
      "gc-run: GC site offset not found in the code section", -1,
    )
  }
  all
}

///|
/// 表写入或元素段操作：`table.set`（0x26）、`table.init`（0xFC0C）、
/// `elem.drop`（0xFC0D）、`table.copy`（0xFC0E）、`table.grow`（0xFC0F）、
/// `table.fill`（0xFC11）。`table.get`/`table.size` 只读，不计入。
fn gc_run_table_write_opcode(op : Int32) -> Bool {
  op == 0x26 ||
  op == 0xFC0C ||
  op == 0xFC0D ||
  op == 0xFC0E ||
  op == 0xFC0F ||
  op == 0xFC11
}

///|
/// 枚举 `call_indirect` 的静态可能目标（完整函数索引空间）。
///
/// 返回非空 `Some` 需同时满足：模块恰有一张本地定义、`(ref null func)`、
/// 无初始化表达式的表；元素段全部为活动索引式段并指向表 0；没有被动、
/// 声明或表达式段；没有 start 节；表未导出；任一函数体都不含表写入或
/// 元素段操作。满足时表内容只由这些元素段决定，任一 `call_indirect` 只能
/// 命中该函数集合；集合按目标类型再过滤也只会更小，因此全集合是保守上界。
fn gc_run_indirect_targets(
  original : Bytes,
  m : @wasm.Module,
) -> Array[Int32]? raise @wasm.LfError {
  let tables = @wasm.scan_table_decls(original)
  if tables.length() != 1 {
    return None
  }
  let table = tables[0]
  if table.imported || table.has_init || table.element_type != "(ref null func)" {
    return None
  }
  let counts = @wasm.scan_segment_counts(original)
  let elements = @wasm.scan_element_decls(original)
  if elements.length() != counts.element_count || elements.length() == 0 {
    return None
  }
  for element in elements {
    if element.table_index != 0 || element.element_type != "(ref func)" {
      return None
    }
  }
  let scope = @wasm.scan_ref_func_scope(original)
  match scope.start_index {
    Some(_) => return None
    None => ()
  }
  for export_use in scope.export_uses {
    if export_use.kind == "table" {
      return None
    }
  }
  for code in m.codes {
    for ins in code.instrs {
      if gc_run_table_write_opcode(ins.opcode) {
        return None
      }
    }
  }
  let targets : Array[Int32] = []
  for entry in scope.elem_func_uses {
    targets.push(entry.value)
  }
  Some(targets)
}

///|
/// 重建原模块的形状、站点与静态成本。
///
/// 导出不存在、不是函数、或 GC 指令没有 `gc-cost-v1` 规则都直接报错。
pub fn gc_run_shape(
  original : Bytes,
  export_name : String,
) -> GcRunShape raise @wasm.LfError {
  gc_run_shape_with_args(original, export_name, [])
}

///|
/// 导出函数的函数索引与函数体索引：按名字找到导出项；缺失导出或非函数
/// 导出抛出，导入函数的导出体索引为 -1。
fn gc_run_export_indices(
  m : @wasm.Module,
  export_name : String,
) -> (Int32, Int32) raise @wasm.LfError {
  let mut found : Int32? = None
  let mut found_kind = b'\x00'
  for e in m.exports {
    if e.name == export_name {
      found = Some(e.index)
      found_kind = e.kind
    }
  }
  let func_index = match found {
    Some(value) => value
    None =>
      raise @wasm.LfError::Unsupported("export not found: " + export_name, -1)
  }
  if found_kind != b'\x00' {
    raise @wasm.LfError::Unsupported(
      "export is not a function: " + export_name,
      -1,
    )
  }
  let imported = m.imported_func_count()
  let body_index = if func_index >= imported {
    func_index - imported
  } else {
    -1
  }
  (func_index, body_index)
}

///|
/// 导出函数的参数类型：0x7F 为 i32、0x7E 为 i64，其他类型为 0。执行器
/// 据此按参数类型传入 `--arg` 值（V8 对 i64 参数要求 BigInt）。导出缺失、
/// 非函数导出或导入函数体返回空数组。
pub fn gc_run_export_param_kinds(
  original : Bytes,
  export_name : String,
) -> Array[Int32] raise @wasm.LfError {
  let m = @wasm.decode_module_gc_casts(original)
  let (_, body_index) = gc_run_export_indices(m, export_name)
  if body_index < 0 {
    []
  } else {
    let graph = @wasm.parse_gc_type_graph(original)
    gc_run_param_kinds(graph, m, body_index)
  }
}

///|
/// 与 `gc_run_shape` 相同，但把该次调用的 `--arg` 字符串纳入分析：导出函数
/// 的 i32 参数在 0..2^31-1 的十进制取值可作为规范循环的迭代初值或递增上界
/// （C38 起 0 是已知值，但不是循环界），也可经扩展进入 i64 表达式窗口；
/// i64 参数在 0..2^63-1 的十进制取值可作为 i64 表达式窗口的叶子、初值或
/// 上界。已知参数还会经直接调用点继续传播给被调函数体。
pub fn gc_run_shape_with_args(
  original : Bytes,
  export_name : String,
  arguments : Array[String],
) -> GcRunShape raise @wasm.LfError {
  let m = @wasm.decode_module_gc_casts(original)
  let imported = m.imported_func_count()
  let body_count = m.codes.length()
  let (func_index, body_index) = gc_run_export_indices(m, export_name)
  let graph = @wasm.parse_gc_type_graph(original)
  let body_local_kinds : Array[Array[Int32]] = []
  let body_param_kinds : Array[Array[Int32]] = []
  let mut locals_body = 0
  while locals_body < body_count {
    body_local_kinds.push(gc_run_local_kinds(graph, m, locals_body))
    body_param_kinds.push(gc_run_param_kinds(graph, m, locals_body))
    locals_body = locals_body + 1
  }
  let root_params = gc_run_known_params(graph, m, body_index, arguments)
  let inventory = @wasm.scan_gc_instructions(original)
  let indirect_targets = gc_run_indirect_targets(original, m)
  let mut site_count = 0
  let mut total : Int64 = 0L
  let body_sites : Array[Int32] = []
  let body_cost : Array[Int64] = []
  let branch_body : Array[Bool] = []
  let indirect_body : Array[Bool] = []
  let enumerated_body : Array[Bool] = []
  let unsupported_body : Array[Bool] = []
  let import_call : Array[Bool] = []
  let edges : Array[Array[Int32]] = []
  let edge_sites : Array[Array[Int32]] = []
  let edge_weights : Array[Array[Int64]] = []
  let mut i = 0
  while i < body_count {
    body_sites.push(0)
    body_cost.push(0L)
    branch_body.push(false)
    indirect_body.push(false)
    enumerated_body.push(false)
    unsupported_body.push(false)
    import_call.push(false)
    edges.push([])
    edge_sites.push([])
    edge_weights.push([])
    i = i + 1
  }
  for item in inventory.instructions {
    let rule = match gc_cost_rule_v1(item.subopcode) {
      Some(value) => value
      None =>
        raise @wasm.LfError::Unsupported(
          "GC instruction without a gc-cost-v1 rule: " + item.name,
          item.offset,
        )
    }
    let is_static = match rule.source {
      GcCostSource::Static => true
      _ => false
    }
    if !is_static {
      raise @wasm.LfError::Unsupported(
        "gc-restricted-1 cast rule is not static: " + item.name,
        item.offset,
      )
    }
    let cost = rule.base.to_int64()
    site_count = site_count + 1
    total = gc_run_i64_add(total, cost)
    body_sites[item.body_index] = body_sites[item.body_index] + 1
    body_cost[item.body_index] = gc_run_i64_add(
      body_cost[item.body_index],
      cost,
    )
  }
  let flow : Array[Int32] = []
  let mut b = 0
  while b < body_count {
    let instrs = m.codes[b].instrs
    let mut k = 0
    while k < instrs.length() {
      let ins = instrs[k]
      if gc_run_control_flow_opcode(ins.opcode) {
        gc_run_add_opcode(flow, ins.opcode)
      }
      if gc_run_branch_opcode(ins.opcode) {
        branch_body[b] = true
      }
      if ins.opcode != 0x12 && gc_run_indirect_opcode(ins.opcode) {
        let mut enumerated = false
        if ins.opcode == 0x11 || ins.opcode == 0x13 {
          match indirect_targets {
            Some(targets) =>
              match ins.imm {
                @wasm.Imm::CallIndirect(_, table) =>
                  if table == 0 {
                    enumerated = true
                    enumerated_body[b] = true
                    for target in targets {
                      if target < 0 || target >= imported + body_count {
                        raise @wasm.LfError::Unsupported(
                          "gc-run: indirect call target out of range",
                          ins.offset,
                        )
                      }
                      if target < imported {
                        import_call[b] = true
                      } else {
                        edges[b].push(target - imported)
                        edge_sites[b].push(k)
                        edge_weights[b].push(1L)
                      }
                    }
                  }
                _ => ()
              }
            None => ()
          }
        }
        if !enumerated {
          indirect_body[b] = true
        }
      }
      if gc_run_unsupported_control_opcode(ins.opcode) {
        unsupported_body[b] = true
      }
      if ins.opcode == 0x10 || ins.opcode == 0x12 {
        let target = match ins.imm {
          @wasm.Imm::Idx(value) => value
          _ => -1
        }
        if target < imported {
          import_call[b] = true
        } else {
          let callee = target - imported
          if callee >= 0 && callee < body_count {
            edges[b].push(callee)
            edge_sites[b].push(k)
            edge_weights[b].push(1L)
          } else {
            raise @wasm.LfError::Unsupported(
              "gc-run: call target out of range", -1,
            )
          }
        }
      }
      k = k + 1
    }
    b = b + 1
  }
  let root_charge = if body_index >= 0 && body_index < body_count {
    body_cost[body_index]
  } else {
    0L
  }
  let mut shape = GC_RUN_SHAPE_CONTROL_FLOW
  let mut reason = GC_RUN_REASON_CONTROL_OPCODE
  let mut expected = root_charge
  let mut bound_kind = GC_RUN_BOUND_NONE
  let mut bound = 0L
  let mut reachable_bodies = 0
  let mut reachable_sites = 0
  let mut call_edges = 0
  let mut max_exec : Int64 = 0L
  if flow.length() == 0 && body_index >= 0 {
    shape = GC_RUN_SHAPE_FLAT
    reason = GC_RUN_REASON_STRAIGHT_LINE
    expected = root_charge
    bound_kind = GC_RUN_BOUND_STATIC
    bound = total
    reachable_bodies = 1
    reachable_sites = body_sites[body_index]
    max_exec = 1L
  } else if body_index >= 0 {
    let colors : Array[Int32] = []
    let order : Array[Int32] = []
    let mut c = 0
    while c < body_count {
      colors.push(0)
      c = c + 1
    }
    let mut failure = ""
    let _ = try
      gc_run_reach_dfs(
        body_index, edges, import_call, indirect_body, unsupported_body, colors,
        order,
      )
    catch {
      e => {
        failure = e.describe()
        0
      }
    } noraise {
      _ => 0
    }
    if failure == "" {
      let mut edge_total = 0
      let mut has_branch = false
      for node in order {
        edge_total = edge_total + edges[node].length()
        if branch_body[node] {
          has_branch = true
        }
      }
      if has_branch {
        let body_params : Array[Array[Int64]] = []
        let mut params_body = 0
        while params_body < body_count {
          body_params.push([])
          params_body = params_body + 1
        }
        if body_index >= 0 && body_index < body_count {
          body_params[body_index] = root_params
        }
        let body_values : Array[Array[Int64]] = []
        let body_candidates : Array[Array[Array[Int64]]] = []
        let mut values_body = 0
        while values_body < body_count {
          body_values.push([])
          body_candidates.push([])
          values_body = values_body + 1
        }
        let ref_scope = @wasm.scan_ref_func_scope(original)
        gc_run_propagate_params(
          graph,
          m,
          imported,
          body_count,
          order,
          body_params,
          body_local_kinds,
          body_values,
          body_candidates,
          ref_scope.declared,
          ref_scope.const_uses,
        )
        let costs = gc_run_site_costs(inventory, m.codes)
        let global_values = gc_run_known_global_values(graph, m)
        let i64_global_values = gc_run_known_i64_global_values(graph, m)
        let i64_results = gc_run_direct_i64_results(
          graph, m, imported, body_count, global_values, i64_global_values,
        )
        let mut weighted : Int64 = 0L
        let mut bounded_loop = false
        let mut branch_failure = ""
        let mut counts : Array[Int64] = []
        let allow_indirect = match indirect_targets {
          Some(_) => true
          None => false
        }
        let _ = try {
          gc_run_apply_edge_weights(
            m.codes,
            body_local_kinds,
            body_param_kinds,
            order,
            edges,
            edge_sites,
            edge_weights,
            allow_indirect,
            body_values,
            body_params,
            body_candidates,
            global_values,
            i64_global_values,
            i64_results,
          )
          counts = gc_run_call_counts(
            body_count, edges, edge_weights, order, body_index,
          )
          for node in order {
            let instrs = m.codes[node].instrs
            let candidates = body_candidates[node]
            let mut node_cost : Int64 = 0L
            let mut node_bounded = false
            if candidates.length() > 1 {
              for cand in candidates {
                let cand_values = gc_run_known_local_values(
                  instrs,
                  body_local_kinds[node],
                  body_param_kinds[node],
                  cand,
                )
                let cand_i64_values = gc_run_known_i64_local_values(
                  instrs,
                  body_local_kinds[node],
                  body_param_kinds[node],
                  cand,
                  global_values,
                  i64_global_values,
                  cand_values,
                  i64_results,
                )
                let cand_max = gc_run_body_max(
                  instrs,
                  costs[node],
                  body_local_kinds[node],
                  allow_indirect,
                  cand_values,
                  global_values,
                  i64_global_values,
                  cand_i64_values,
                  i64_results,
                )
                if cand_max.cost > node_cost {
                  node_cost = cand_max.cost
                }
                if cand_max.bounded_loop {
                  node_bounded = true
                }
              }
            } else {
              let body_i64_values = gc_run_known_i64_local_values(
                instrs,
                body_local_kinds[node],
                body_param_kinds[node],
                body_params[node],
                global_values,
                i64_global_values,
                body_values[node],
                i64_results,
              )
              let own = gc_run_body_max(
                instrs,
                costs[node],
                body_local_kinds[node],
                allow_indirect,
                body_values[node],
                global_values,
                i64_global_values,
                body_i64_values,
                i64_results,
              )
              node_cost = own.cost
              node_bounded = own.bounded_loop
            }
            weighted = gc_run_i64_add(
              weighted,
              gc_run_i64_mul(counts[node], node_cost),
            )
            if node_bounded {
              bounded_loop = true
            }
          }
        } catch {
          e => {
            branch_failure = e.describe()
            0
          }
        } noraise {
          _ => 0
        }
        if branch_failure.contains("overflows") {
          raise @wasm.LfError::Unsupported(branch_failure, -1)
        }
        if branch_failure == "" {
          for node in order {
            reachable_sites = reachable_sites + body_sites[node]
            if counts[node] > max_exec {
              max_exec = counts[node]
            }
          }
          shape = GC_RUN_SHAPE_BRANCH_GRAPH
          reason = if bounded_loop {
            GC_RUN_REASON_BOUNDED_LOOP
          } else {
            GC_RUN_REASON_ACYCLIC_BRANCHES
          }
          expected = weighted
          bound_kind = GC_RUN_BOUND_BRANCH_GRAPH
          bound = weighted
          reachable_bodies = order.length()
          call_edges = edge_total
        } else {
          reason = gc_run_call_failure_reason(branch_failure)
        }
      } else if edge_total > 0 {
        let counts = gc_run_call_counts(
          body_count, edges, edge_weights, order, body_index,
        )
        let mut weighted : Int64 = 0L
        let mut enumerated = false
        for node in order {
          weighted = gc_run_i64_add(
            weighted,
            gc_run_i64_mul(counts[node], body_cost[node]),
          )
          reachable_sites = reachable_sites + body_sites[node]
          if counts[node] > max_exec {
            max_exec = counts[node]
          }
          if enumerated_body[node] {
            enumerated = true
          }
        }
        shape = GC_RUN_SHAPE_CALL_GRAPH
        reason = GC_RUN_REASON_ACYCLIC_CALLS
        expected = weighted
        bound_kind = if enumerated {
          GC_RUN_BOUND_CALL_GRAPH_UPPER
        } else {
          GC_RUN_BOUND_CALL_GRAPH
        }
        bound = weighted
        reachable_bodies = order.length()
        call_edges = edge_total
      }
    } else {
      reason = gc_run_call_failure_reason(failure)
    }
  } else {
    reason = GC_RUN_REASON_IMPORTED_EXPORT
  }
  {
    export_name,
    func_index,
    body_index,
    shape,
    shape_reason: reason,
    body_count,
    site_count,
    static_cost_total: total,
    expected_charge: expected,
    bound_kind,
    bound,
    reachable_body_count: reachable_bodies,
    reachable_site_count: reachable_sites,
    call_edge_count: call_edges,
    max_body_executions: max_exec,
    control_flow_opcodes: flow,
  }
}

///|
