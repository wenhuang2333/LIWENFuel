///|
/// `gc-restricted-1` 运行期形状分析与控制流上界（迁移自 `gcprofile_legacy/gcrun.mbt`）。

///|
/// 一个函数体单次执行的最大成本，以及该成本是否依赖有界循环的迭代次数。
priv struct GcRunBodyMax {
  cost : Int64
  bounded_loop : Bool
}

///|
/// 控制流操作码：出现即让函数体不再是直线型。
///
/// 分支（`block`/`loop`/`if`/`else`/`br`/`br_if`/`br_table`/`return`/
/// `br_on_null`/`br_on_non_null`）与调用（`call`/`call_indirect` 及尾调用、
/// 函数引用调用）都可能让一个站点执行多次或跨函数执行。
fn gc_run_control_flow_opcode(op : Int32) -> Bool {
  if op >= 0x02 && op <= 0x05 {
    return true
  }
  if op >= 0x0C && op <= 0x15 {
    return true
  }
  op == 0xD5 || op == 0xD6
}

///|
/// 局部状态扫描的控制流屏障。直接 `call`（0x10）只可能不返回或 Traps，
/// 不会改写调用方局部，因此按直线型处理；尾调用、间接调用、函数引用调用、
/// 分支与跳转仍是屏障。C43 用它在调用点之前保留 C41/C42 的汇合状态。
fn gc_run_local_state_barrier(op : Int32) -> Bool {
  gc_run_control_flow_opcode(op) && op != 0x10
}

///|
/// 可进入结构化分支分析的操作码：`block`/`loop`/`if`/`else`/`br`/`br_if`/
/// `br_table`/`return`。`end`（0x0B）是结构配对符，不计入形状判定。
fn gc_run_branch_opcode(op : Int32) -> Bool {
  (op >= 0x02 && op <= 0x05) || (op >= 0x0C && op <= 0x0F)
}

///|
/// 间接、尾或函数引用调用操作码族：`call_indirect`（0x11）、`return_call`
/// （0x12）、`return_call_indirect`（0x13）、`call_ref`（0x14）、
/// `return_call_ref`（0x15）。调用方把目标可静态确定的 `return_call` 当作
/// 直接调用边处理，其余成员按目标可否枚举分类。
fn gc_run_indirect_opcode(op : Int32) -> Bool {
  op >= 0x11 && op <= 0x15
}

///|
/// 暂不分析的控制操作码：`br_on_null`（0xD5）与 `br_on_non_null`（0xD6）。
fn gc_run_unsupported_control_opcode(op : Int32) -> Bool {
  op == 0xD5 || op == 0xD6
}

///|
/// 把一个操作码加入升序去重数组。
fn gc_run_add_opcode(out : Array[Int32], op : Int32) -> Unit {
  for value in out {
    if value == op {
      return
    }
  }
  out.push(op)
  let mut i = 1
  while i < out.length() {
    let key = out[i]
    let mut j = i - 1
    while j >= 0 && out[j] > key {
      out[j + 1] = out[j]
      j = j - 1
    }
    out[j + 1] = key
    i = i + 1
  }
}

///|
/// 受检的 Int64 加法：只接受非负操作数，溢出即拒绝。
fn gc_run_i64_add(a : Int64, b : Int64) -> Int64 raise @wasm.LfError {
  if a < 0L || b < 0L || a > 9223372036854775807L - b {
    raise @wasm.LfError::Unsupported("gc-run: cost overflows i64", -1)
  }
  a + b
}

///|
/// 受检的 Int64 乘法：只接受非负操作数，溢出即拒绝。
fn gc_run_i64_mul(a : Int64, b : Int64) -> Int64 raise @wasm.LfError {
  if a < 0L || b < 0L {
    raise @wasm.LfError::Unsupported("gc-run: cost overflows i64", -1)
  }
  if a == 0L || b == 0L {
    return 0L
  }
  if a > 9223372036854775807L / b {
    raise @wasm.LfError::Unsupported("gc-run: cost overflows i64", -1)
  }
  a * b
}

///|
/// 从导出函数出发深度优先遍历直接调用图。
///
/// 灰色再次访问表示环；可达函数体含间接/尾调用、暂不分析的控制操作码或
/// 导入调用时分别报出具体原因，由调用方映射为形状原因。
fn gc_run_reach_dfs(
  node : Int32,
  edges : Array[Array[Int32]],
  import_call : Array[Bool],
  indirect_call : Array[Bool],
  unsupported_control : Array[Bool],
  colors : Array[Int32],
  order : Array[Int32],
) -> Unit raise @wasm.LfError {
  if colors[node] == 1 {
    raise @wasm.LfError::Unsupported(
      "gc-run: direct-call graph has a cycle", -1,
    )
  }
  if colors[node] == 2 {
    return
  }
  colors[node] = 1
  if indirect_call[node] {
    raise @wasm.LfError::Unsupported(
      "gc-run: reachable body has an indirect call", -1,
    )
  }
  if unsupported_control[node] {
    raise @wasm.LfError::Unsupported(
      "gc-run: reachable body has an unsupported control opcode", -1,
    )
  }
  if import_call[node] {
    raise @wasm.LfError::Unsupported(
      "gc-run: reachable body calls an imported function", -1,
    )
  }
  for target in edges[node] {
    gc_run_reach_dfs(
      target, edges, import_call, indirect_call, unsupported_control, colors, order,
    )
  }
  colors[node] = 2
  order.push(node)
}

///|
/// 按逆后序（拓扑序）累加每个函数体的执行次数。
fn gc_run_call_counts(
  body_count : Int32,
  edges : Array[Array[Int32]],
  edge_weights : Array[Array[Int64]],
  order : Array[Int32],
  root : Int32,
) -> Array[Int64] raise @wasm.LfError {
  let counts : Array[Int64] = []
  let mut i = 0
  while i < body_count {
    counts.push(0L)
    i = i + 1
  }
  if body_count > 0 {
    counts[root] = 1L
  }
  let mut k = order.length()
  while k > 0 {
    k = k - 1
    let node = order[k]
    let mut e = 0
    while e < edges[node].length() {
      let target = edges[node][e]
      counts[target] = gc_run_i64_add(
        counts[target],
        gc_run_i64_mul(counts[node], edge_weights[node][e]),
      )
      e = e + 1
    }
  }
  counts
}

///|
/// 为每个可达函数体的调用边写入执行权重：调用点外侧每层规范有界循环的
/// 迭代次数相乘。无回边的 `loop` 单次执行，权重保持 1。多值函数体按每个
/// 候选值分别计算迭代次数，对每个调用点取最大值，因此允许不同上下文下
/// 循环次数不同。布局失败（不可界回边）与 `gc_run_body_max` 一样按
/// `loop-cycle` 交给调用方。`param_kinds` 是每个函数体的参数类型数组。
fn gc_run_apply_edge_weights(
  codes : Array[@wasm.FuncBody],
  local_kinds : Array[Array[Int32]],
  param_kinds : Array[Array[Int32]],
  order : Array[Int32],
  edges : Array[Array[Int32]],
  edge_sites : Array[Array[Int32]],
  edge_weights : Array[Array[Int64]],
  allow_indirect : Bool,
  body_values : Array[Array[Int64]],
  body_params : Array[Array[Int64]],
  body_candidates : Array[Array[Array[Int64]]],
  global_values : Array[Int64],
  i64_global_values : Array[Int64],
  i64_results : Array[Int64],
) -> Unit raise @wasm.LfError {
  for node in order {
    let instrs = codes[node].instrs
    let site_weights : Array[Int64] = []
    let mut k = 0
    while k < instrs.length() {
      site_weights.push(1L)
      k = k + 1
    }
    let contexts : Array[(Array[Int64], Array[Int64])] = []
    if body_candidates[node].length() > 0 {
      for cand in body_candidates[node] {
        contexts.push(
          (
            gc_run_known_local_values(
              instrs,
              local_kinds[node],
              param_kinds[node],
              cand,
            ),
            cand,
          ),
        )
      }
    } else {
      contexts.push((body_values[node], body_params[node]))
    }
    for context in contexts {
      let (known_values, param_values) = context
      let i64_values = gc_run_known_i64_local_values(
        instrs,
        local_kinds[node],
        param_kinds[node],
        param_values,
        global_values,
        i64_global_values,
        known_values,
        i64_results,
      )
      let (open_end, _, loop_trips) = gc_run_branch_layout(
        instrs,
        local_kinds[node],
        allow_indirect,
        known_values,
        global_values,
        i64_global_values,
        i64_values,
        i64_results,
      )
      let ctx_weights : Array[Int64] = []
      let mut ck = 0
      while ck < instrs.length() {
        ctx_weights.push(1L)
        ck = ck + 1
      }
      ck = 0
      while ck < instrs.length() {
        if instrs[ck].opcode == 0x03 && open_end[ck] >= 0 && loop_trips[ck] > 0L {
          let trip = loop_trips[ck]
          let mut inner = ck + 1
          while inner < open_end[ck] {
            ctx_weights[inner] = gc_run_i64_mul(ctx_weights[inner], trip)
            inner = inner + 1
          }
        }
        ck = ck + 1
      }
      k = 0
      while k < instrs.length() {
        if site_weights[k] < ctx_weights[k] {
          site_weights[k] = ctx_weights[k]
        }
        k = k + 1
      }
    }
    let mut e = 0
    while e < edges[node].length() {
      edge_weights[node][e] = site_weights[edge_sites[node][e]]
      e = e + 1
    }
  }
}

///|
/// 把 DFS 或结构化分析失败文本映射为形状原因。
fn gc_run_call_failure_reason(message : String) -> String {
  if message.contains("loop") {
    GC_RUN_REASON_LOOP_CYCLE
  } else if message.contains("indirect") {
    GC_RUN_REASON_INDIRECT_CALL
  } else if message.contains("cycle") {
    GC_RUN_REASON_CALL_CYCLE
  } else if message.contains("imported") {
    GC_RUN_REASON_IMPORT_CALL
  } else {
    GC_RUN_REASON_CONTROL_OPCODE
  }
}

///|
/// 不能声明上界的回边循环。
fn gc_run_loop_unbounded(offset : Int32) -> Unit raise @wasm.LfError {
  raise @wasm.LfError::Unsupported(
    "gc-run: reachable body has a loop back edge", offset,
  )
}
