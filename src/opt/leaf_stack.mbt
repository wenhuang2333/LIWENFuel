///|
/// Pass 3：调用图叶函数栈守卫消除（Doc 04 §2 Pass 3，定理 4.2）。
///
/// 只有同时满足下列条件的定义函数才允许消除入口 / 出口栈守卫：
///
/// 1. 无任何调用指令（`call` / `call_indirect` / `call_ref` / `return_call*`）；
/// 2. 不是导出函数、start 入口，也不被元素段、`ref.func` 或间接调用引用；
/// 3. 模块不含任何间接调用 / 导入或导出的表（保守策略：一旦存在，所有
///    叶函数都不消除，避免宿主通过表拿到内部函数引用）。
///
/// 对调用方 `g`，检查权重提升为 `W(g) + max({0} ∪ W(f))`，其中 `f` 是 `g`
/// 直接调用且被消除的叶函数；提交到 `G_DEPTH` 的仍是 `W(g)`。
///
/// `elided` / `weights` / `check_weights` / `leaf_margins` 都按**绝对函数
/// 索引**排列（导入函数占 `0 .. num_imports`）。

///|
/// 单模块的叶函数栈消除计划。
pub(all) struct LeafStackPlan {
  /// 每个绝对函数索引是否消除栈守卫
  elided : Array[Bool]
  /// 每个函数的提交权重 `W(f)`
  weights : Array[Int]
  /// 每个函数的检查权重 `W(f) + leaf_callee_margin(f)`
  check_weights : Array[Int]
  /// 每个调用方需要预留的直接叶被调余量
  leaf_margins : Array[Int]
}

///|
/// 恒等计划：不消除任何函数，检查权重等于提交权重。
pub fn LeafStackPlan::identity(
  total : Int,
  weights : Array[Int],
) -> LeafStackPlan {
  let w : Array[Int] = Array::make(total, 0)
  let mut i = 0
  while i < total && i < weights.length() {
    w[i] = weights[i]
    i = i + 1
  }
  let check : Array[Int] = Array::make(total, 0)
  let mut j = 0
  while j < total {
    check[j] = w[j]
    j = j + 1
  }
  {
    elided: Array::make(total, false),
    weights: w,
    check_weights: check,
    leaf_margins: Array::make(total, 0),
  }
}

///|
/// 模块是否存在任何间接函数引用渠道（元素段、表、`ref.func`、间接调用）。
///
/// 这是保守充分条件：只要存在任一渠道，就整体放弃叶函数消除。
fn has_indirect_func_channel(
  mod : @wasm.Module,
  orig_bytes : Bytes,
) -> Bool {
  // 受保护的函数索引集合也顺带收集，见 `plan_leaf_stack`。
  for imp in mod.imports {
    if imp.kind == 0x01 {
      return true
    }
  }
  for e in mod.exports {
    if e.kind == 0x01 {
      return true
    }
  }
  let mut has_elem = false
  for (id, _) in mod.passthrough {
    if id == @wasm.SEC_ELEMENT {
      has_elem = true
    }
  }
  if has_elem {
    return true
  }
  for body in mod.codes {
    for ins in body.instrs {
      let op = ins.opcode
      if op == 0xD2 || op == 0x11 || op == 0x13 || op == 0x14 || op == 0x15 {
        return true
      }
    }
  }
  let _ = orig_bytes
  false
}

///|
/// 收集被元素段 / `ref.func` / 导出 / start 保护的函数索引。
fn collect_protected(
  mod : @wasm.Module,
  orig_bytes : Bytes,
  total : Int,
) -> Array[Bool] {
  let guarded : Array[Bool] = Array::make(total, false)
  for e in mod.exports {
    if e.kind == 0x00 && e.index >= 0 && e.index < total {
      guarded[e.index] = true
    }
  }
  match mod.start {
    Some(i) => if i >= 0 && i < total {
      guarded[i] = true
    }
    None => ()
  }
  // `ref.func` 指令直接保护其目标。
  for body in mod.codes {
    for ins in body.instrs {
      if ins.opcode == 0xD2 {
        match ins.imm {
          @wasm.Imm::Idx(t) =>
            if t >= 0 && t < total {
              guarded[t] = true
            }
          _ => ()
        }
      }
    }
  }
  // 元素段 / 常量表达式 / 声明集合。扫描失败时保守保护全部函数。
  let scanned : @wasm.GcRefFuncScope? = try {
    Some(@wasm.scan_ref_func_scope(orig_bytes))
  } catch {
    _ => None
  }
  match scanned {
    Some(scope) => {
      for item in scope.declared {
        if item >= 0 && item < total {
          guarded[item] = true
        }
      }
      for item in scope.elem_func_uses {
        if item.value >= 0 && item.value < total {
          guarded[item.value] = true
        }
      }
      for item in scope.const_uses {
        if item.value >= 0 && item.value < total {
          guarded[item.value] = true
        }
      }
    }
    None => {
      let mut i = 0
      while i < total {
        guarded[i] = true
        i = i + 1
      }
    }
  }
  guarded
}

///|
/// 构建叶函数栈消除计划。
pub fn plan_leaf_stack(
  mod : @wasm.Module,
  weights : Array[Int],
  orig_bytes : Bytes,
) -> LeafStackPlan {
  let num_imports = mod.imported_func_count()
  let total = num_imports + mod.codes.length()
  let w : Array[Int] = Array::make(total, 0)
  let mut i = 0
  while i < total && i < weights.length() {
    w[i] = weights[i]
    i = i + 1
  }
  let guarded = collect_protected(mod, orig_bytes, total)
  let channel = has_indirect_func_channel(mod, orig_bytes)
  let cg = @cfg.build_call_graph(num_imports, mod.codes)
  let elided : Array[Bool] = Array::make(total, false)
  let mut k = 0
  while k < mod.codes.length() {
    let g = num_imports + k
    elided[g] = !channel && !guarded[g] && cg.is_pure_leaf(g)
    k = k + 1
  }
  let margins : Array[Int] = Array::make(total, 0)
  for e in cg.edges {
    if e.callee >= 0 && e.callee < total && elided[e.callee] &&
      e.caller >= 0 && e.caller < total {
      if w[e.callee] > margins[e.caller] {
        margins[e.caller] = w[e.callee]
      }
    }
  }
  let check : Array[Int] = Array::make(total, 0)
  let mut j = 0
  while j < total {
    check[j] = w[j] + margins[j]
    j = j + 1
  }
  { elided, weights: w, check_weights: check, leaf_margins: margins }
}
