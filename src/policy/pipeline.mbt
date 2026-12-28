///|
/// LFS-2 策略流水线：按规范顺序组合 Pass 1–4，并追加 ABI v2 控制面。
///
/// 严格遵循 ADR-102（零新增导入）与 ADR-103（唯一规范组合序）：
/// 1. Capability Gate（只读）
/// 2. Determinism / NaN
/// 3. Mem & Table Quota
/// 4. Stack Depth
/// 5. Fuel + Opt（本包不实现，由 `src/instrument` LFS-2 路径续接）
/// 6. Trace（`src/trace`）
///
/// 所有新增全局、函数、导出都追加在索引空间尾部，原模块索引前缀不变。

///|
/// 追加式索引基址。调用方（例如 LFS-2 `instrument_v2`）先追加自己的
/// ABI 项，再把下一个空闲索引传进来，即可与 Fuel 维度共存。
pub(all) struct PolicyBases {
  /// 下一个空闲类型索引
  next_type : Int32
  /// 下一个空闲函数索引
  next_func : Int32
  /// 下一个空闲全局索引
  next_global : Int32
}

///|
/// 从模块末尾推导基址。
pub fn PolicyBases::from_module(m : @wasm.Module) -> PolicyBases {
  {
    next_type: m.type_index_count(),
    next_func: m.imported_func_count() + m.func_count(),
    next_global: m.imported_global_count() + m.global_count(),
  }
}

///|
/// 一次策略流水线的结果。
pub(all) struct PolicyResult {
  /// 重写后的模块（未编码）
  rewritten : @wasm.Module
  /// Pass 1 审计结果
  audit : CapabilityAuditResult
  /// 规范序已启用 Pass
  enabled_passes : Array[String]
  /// 插入的 NaN 规范化调用数
  nan_inserts : Int32
  /// 替换的 memory.grow 数
  mem_rewrites : Int32
  /// 替换的 table.grow 数
  tbl_rewrites : Int32
  /// 施加栈守卫的函数数
  stack_guarded : Int32
  /// 追加的全局数
  appended_globals : Int32
  /// 追加的函数数
  appended_functions : Int32
  /// 追加的类型数
  appended_types : Int32
}

///|
/// `() -> ()` 状态重置：`G_STATUS = 0`；栈深启用时同时 `G_DEPTH = 0`。
pub fn build_status_reset_body(
  g_status : Int32,
  g_depth : Int32?,
) -> @wasm.FuncBody {
  let instrs : Array[@wasm.Instr] = [i32_const(0), idx(0x24, g_status)]
  match g_depth {
    Some(g) => {
      instrs.push(i32_const(0))
      instrs.push(idx(0x24, g))
    }
    None => ()
  }
  instrs.push(end())
  { locals: [], instrs, }
}

///|
/// `() -> i32` 读取当前深度。
pub fn build_depth_get_body(g_depth : Int32) -> @wasm.FuncBody {
  { locals: [], instrs: [idx(0x23, g_depth), end()], }
}

///|
/// `(i32) -> ()` 动态设置深度限额。
pub fn build_depth_limit_set_body(g_depth_max : Int32) -> @wasm.FuncBody {
  { locals: [], instrs: [idx(0x20, 0), idx(0x24, g_depth_max), end()], }
}

///|
/// `(i32) -> ()` 动态收紧内存页数上限。
pub fn build_mem_cap_set_body(g_mem_cap : Int32) -> @wasm.FuncBody {
  { locals: [], instrs: [idx(0x20, 0), idx(0x24, g_mem_cap), end()], }
}

///|
/// `(i32) -> ()` 动态收紧表元素上限。
pub fn build_tbl_cap_set_body(g_tbl_cap : Int32) -> @wasm.FuncBody {
  { locals: [], instrs: [idx(0x20, 0), idx(0x24, g_tbl_cap), end()], }
}

///|
/// 追加一个类型条目并返回其索引。
fn add_type(t_base : Int32, types : Array[Bytes], entry : Bytes) -> Int32 {
  let i = t_base + types.length()
  types.push(entry)
  i
}

///|
/// 追加一个函数体并返回其索引。
fn add_func(
  f_base : Int32,
  funcs : Array[@wasm.FuncBody],
  func_types : Array[Int32],
  type_idx : Int32,
  body : @wasm.FuncBody,
) -> Int32 {
  let i = f_base + funcs.length()
  funcs.push(body)
  func_types.push(type_idx)
  i
}

///|
/// 检查新增 ABI 导出名是否与原模块冲突。
fn ensure_no_export_collision(
  mod : @wasm.Module,
  names : Array[String],
) -> Unit raise PolicyError {
  for e in mod.exports {
    if names.contains(e.name) {
      raise PolicyError::InvalidPolicy("export name collision: " + e.name)
    }
  }
}

///|
/// 取函数类型；缺失或畸形时 fail-closed。
fn func_type_or_error(
  mod : @wasm.Module,
  func_index : Int32,
) -> @wasm.FuncType raise PolicyError {
  let opt = try @wasm.func_type_of(mod, func_index) catch {
    e => raise PolicyError::UnsupportedFeature("function type: " + e.describe())
  } noraise {
    v => v
  }
  match opt {
    Some(ft) => ft
    None =>
      raise PolicyError::UnsupportedFeature(
        "missing type for function " + func_index.to_string(),
      )
  }
}

///|
/// 取表元素的原始引用类型编码（Core：单字节 `0x70`/`0x6F`）。
fn table_element_type_impl(
  mod : @wasm.Module,
  table_idx : Int32,
) -> Bytes raise @wasm.LfError {
  let funcref : Bytes = b"\x70"
  let mut pos = 0
  for imp in mod.imports {
    if imp.kind == 0x01 {
      if pos == table_idx {
        let r = @wasm.Reader::new(imp.desc)
        let start = r.offset()
        let b = r.read_byte()
        if b.to_int() == 0x63 || b.to_int() == 0x64 {
          let _ = @wasm.read_heaptype_imm(r)
        }
        return r.slice(start, r.offset())
      }
      pos = pos + 1
    }
  }
  let def_idx = table_idx - pos
  if def_idx != 0 {
    return funcref
  }
  let mut payload : Bytes? = None
  for (id, p) in mod.passthrough {
    if id == @wasm.SEC_TABLE {
      payload = Some(p)
    }
  }
  let sec = match payload {
    Some(p) => p
    None => return funcref
  }
  let r = @wasm.Reader::new(sec)
  let n = @wasm.u32_index(@wasm.read_uleb32(r))
  if n == 0 {
    return funcref
  }
  let first = r.read_byte()
  if first.to_int() == 0x40 {
    // 带初始化表达式的表：0x40 0x00 reftype limits expr
    let _ = r.read_byte()
    let start = r.offset()
    let b = r.read_byte()
    if b.to_int() == 0x63 || b.to_int() == 0x64 {
      let _ = @wasm.read_heaptype_imm(r)
    }
    return r.slice(start, r.offset())
  }
  if first.to_int() == 0x63 || first.to_int() == 0x64 {
    let start = r.offset() - 1
    let _ = @wasm.read_heaptype_imm(r)
    return r.slice(start, r.offset())
  }
  Bytes::from_array([first])
}

///|
/// 取表元素引用类型；解析失败时报错而非静默退回 `funcref`。
fn table_element_type(
  mod : @wasm.Module,
  table_idx : Int32,
) -> Bytes raise PolicyError {
  try table_element_type_impl(mod, table_idx) catch {
    e => raise PolicyError::InvalidPolicy("table element type: " + e.describe())
  } noraise {
    v => v
  }
}

///|
/// 计算叶函数栈消除后调用方需要预留的余量。
///
/// `weights` 按**绝对函数索引**排列（导入函数占 `0 .. num_imports`）。
/// 返回同长度数组；对每个调用方取它直接调用的纯叶函数权重的最大值。
/// `src/opt` 的 Leaf Stack Elision 与 Pass 4 的 `check_weight` 共用此结果。
pub fn compute_leaf_margins(
  num_imports : Int32,
  bodies : Array[@wasm.FuncBody],
  weights : Array[Int32],
) -> Array[Int32] {
  let total = num_imports + bodies.length()
  let margins = Array::make(total, 0)
  let cg = @cfg.build_call_graph(num_imports, bodies)
  for e in cg.edges {
    if cg.is_pure_leaf(e.callee) {
      let w = if e.callee >= 0 && e.callee < weights.length() {
        weights[e.callee]
      } else {
        0
      }
      if e.caller >= 0 && e.caller < total && w > margins[e.caller] {
        margins[e.caller] = w
      }
    }
  }
  margins
}

///|
/// 结果列表是否含 GC 引用类型（`FuncType` 只保留首字节，无法重建完整
/// valtype）。这类函数跳过栈守卫。
fn has_gc_ref_result(results : Array[Byte]) -> Bool {
  for b in results {
    if b == b'\x63' || b == b'\x64' {
      return true
    }
  }
  false
}

///|
/// 在解码后的模块上执行 Pass 1–4。
///
/// Pass 1 与静态配额检查失败时抛 `PolicyError`，不产生部分输出。
pub fn apply_policy_passes(
  mod : @wasm.Module,
  spec : PolicySpec,
  bases : PolicyBases,
) -> PolicyResult raise PolicyError {
  let policy = spec.identity
  // Pass 1：只读能力审计（同时执行 forbid_floats）
  let audit = audit_capability(mod, policy.capability, policy.determinism)
  // Pass 2 无静态检查；Pass 3 静态初始配额在此 fail-closed
  check_static_quotas(mod, policy.memory_quota, policy.table_quota)
  let enabled = enabled_passes_canonical(policy)
  let has_nan = match policy.determinism {
    Some(d) => d.canonicalize_nan
    None => false
  }
  let has_mem = match policy.memory_quota {
    Some(_) => true
    None => false
  }
  let has_tbl = match policy.table_quota {
    Some(_) => true
    None => false
  }
  let has_stack = match policy.stack_depth {
    Some(_) => true
    None => false
  }
  let needs_status = has_mem || has_tbl || has_stack
  // 扫描站点，决定是否真的追加辅助函数（启用但无站点时保持零注入）
  let mut has_mem_grow = false
  let mut has_arith_float = false
  let table_sites : Array[Int32] = []
  for body in mod.codes {
    for ins in body.instrs {
      if @wasm.needs_nan_canon_f32(ins.opcode) ||
        @wasm.needs_nan_canon_f64(ins.opcode) {
        has_arith_float = true
      }
      if ins.opcode == 0x40 {
        let is_mem0 = match ins.imm {
          @wasm.Imm::U32(v) => v == 0
          @wasm.Imm::Idx(v) => v == 0
          _ => false
        }
        if is_mem0 {
          has_mem_grow = true
        } else if has_mem {
          raise PolicyError::UnsupportedFeature(
            "memory_quota does not support multi-memory index != 0",
          )
        }
      } else if ins.opcode == 0xFC0F {
        match ins.imm {
          @wasm.Imm::Idx(t) => {
            if has_tbl && t != 0 {
              raise PolicyError::UnsupportedFeature(
                "table_quota does not support multi-table index != 0",
              )
            }
            if !table_sites.contains(t) {
              table_sites.push(t)
            }
          }
          @wasm.Imm::U32(t) => {
            if has_tbl && t != 0 {
              raise PolicyError::UnsupportedFeature(
                "table_quota does not support multi-table index != 0",
              )
            }
            if !table_sites.contains(t) {
              table_sites.push(t)
            }
          }
          _ => ()
        }
      }
    }
  }
  table_sites.sort()
  let append_canon = has_nan && has_arith_float
  // 全局索引按 Doc 02 §3.1 的顺序分配
  let mut next_g = bases.next_global
  let mut g_status = -1
  let new_globals : Array[Bytes] = []
  if needs_status {
    g_status = next_g
    next_g = next_g + 1
    new_globals.push(i32_global_entry(0, true))
  }
  let mut g_depth = -1
  let mut g_depth_max = -1
  match policy.stack_depth {
    Some(s) => {
      g_depth = next_g
      next_g = next_g + 1
      new_globals.push(i32_global_entry(0, true))
      g_depth_max = next_g
      next_g = next_g + 1
      new_globals.push(i32_global_entry(s.max_limit, true))
    }
    None => ()
  }
  let mut g_mem_cap = -1
  match policy.memory_quota {
    Some(m) => {
      g_mem_cap = next_g
      next_g = next_g + 1
      new_globals.push(i32_global_entry(m.max_pages, true))
    }
    None => ()
  }
  let mut g_tbl_cap = -1
  match policy.table_quota {
    Some(t) => {
      g_tbl_cap = next_g
      next_g = next_g + 1
      new_globals.push(i32_global_entry(t.max_elems, true))
    }
    None => ()
  }
  // 类型 / 函数 / 导出追加即从这里开始
  let t_base = bases.next_type
  let f_base = bases.next_func
  let appended_types : Array[Bytes] = []
  let appended_funcs : Array[@wasm.FuncBody] = []
  let appended_func_types : Array[Int32] = []
  let appended_exports : Array[@wasm.Export] = []
  // Canonical NaN helpers
  let mut f_canon_f32 = -1
  let mut f_canon_f64 = -1
  if append_canon {
    let t32 = add_type(t_base, appended_types, func_type_entry([0x7D], [0x7D]))
    f_canon_f32 = add_func(
      f_base,
      appended_funcs,
      appended_func_types,
      t32,
      build_canon_f32_body(),
    )
    let t64 = add_type(t_base, appended_types, func_type_entry([0x7C], [0x7C]))
    f_canon_f64 = add_func(
      f_base,
      appended_funcs,
      appended_func_types,
      t64,
      build_canon_f64_body(),
    )
  }
  // Memory guard
  let mut f_mem_guard = -1
  if has_mem && has_mem_grow {
    let action = match policy.memory_quota {
      Some(m) => m.on_exceed
      None => @cost.QuotaExceedAction::TrapStatus
    }
    let t = add_type(t_base, appended_types, func_type_entry([0x7F], [0x7F]))
    f_mem_guard = add_func(
      f_base,
      appended_funcs,
      appended_func_types,
      t,
      build_mem_grow_guard_body(g_mem_cap, g_status, action),
    )
  }
  // Table guards
  let tbl_guard_map : Map[Int32, Int32] = Map([])
  if has_tbl {
    let action = match policy.table_quota {
      Some(t) => t.on_exceed
      None => @cost.QuotaExceedAction::TrapStatus
    }
    for table_idx in table_sites {
      let rt = table_element_type(mod, table_idx)
      let params : Array[Byte] = []
      for b in rt.to_array() {
        params.push(b)
      }
      params.push(0x7F)
      let t = add_type(t_base, appended_types, func_type_entry(params, [0x7F]))
      let f = add_func(
        f_base,
        appended_funcs,
        appended_func_types,
        t,
        build_tbl_grow_guard_body(table_idx, g_tbl_cap, g_status, action),
      )
      tbl_guard_map.set(table_idx, f)
    }
  }
  // ABI v2 控制面导出
  let abi_names : Array[String] = []
  if needs_status {
    abi_names.push("__lf_status_reset")
  }
  if has_stack {
    abi_names.push("__lf_depth_get")
    abi_names.push("__lf_depth_limit_set")
  }
  if has_mem {
    abi_names.push("__lf_mem_cap_set")
  }
  if has_tbl {
    abi_names.push("__lf_tbl_cap_set")
  }
  ensure_no_export_collision(mod, abi_names)
  if needs_status {
    let t = add_type(t_base, appended_types, func_type_entry([], []))
    let depth = if has_stack { Some(g_depth) } else { None }
    let f = add_func(
      f_base,
      appended_funcs,
      appended_func_types,
      t,
      build_status_reset_body(g_status, depth),
    )
    appended_exports.push({ name: "__lf_status_reset", kind: 0x00, index: f, })
  }
  if has_stack {
    let t = add_type(t_base, appended_types, func_type_entry([], [0x7F]))
    let f = add_func(
      f_base,
      appended_funcs,
      appended_func_types,
      t,
      build_depth_get_body(g_depth),
    )
    appended_exports.push({ name: "__lf_depth_get", kind: 0x00, index: f, })
    let t2 = add_type(t_base, appended_types, func_type_entry([0x7F], []))
    let f2 = add_func(
      f_base,
      appended_funcs,
      appended_func_types,
      t2,
      build_depth_limit_set_body(g_depth_max),
    )
    appended_exports.push({
      name: "__lf_depth_limit_set",
      kind: 0x00,
      index: f2,
    })
  }
  if has_mem {
    let t = add_type(t_base, appended_types, func_type_entry([0x7F], []))
    let f = add_func(
      f_base,
      appended_funcs,
      appended_func_types,
      t,
      build_mem_cap_set_body(g_mem_cap),
    )
    appended_exports.push({ name: "__lf_mem_cap_set", kind: 0x00, index: f, })
  }
  if has_tbl {
    let t = add_type(t_base, appended_types, func_type_entry([0x7F], []))
    let f = add_func(
      f_base,
      appended_funcs,
      appended_func_types,
      t,
      build_tbl_cap_set_body(g_tbl_cap),
    )
    appended_exports.push({ name: "__lf_tbl_cap_set", kind: 0x00, index: f, })
  }
  // 多值返回的包裹 block 需要 `() -> (results...)` 类型。GC 引用结果
  // （`0x63`/`0x64`）在 `FuncType` 中只保留首字节，无法重建完整 valtype，
  // 因此这类函数跳过栈守卫，避免写出截断的类型条目。
  let block_type_map : Map[String, Int32] = Map([])
  let n_imp_f = mod.imported_func_count()
  let mut fi = 0
  if has_stack {
    while fi < mod.codes.length() {
      let ft = func_type_or_error(mod, n_imp_f + fi)
      if ft.results.length() > 1 && !has_gc_ref_result(ft.results) {
        let key = @cert.to_hex(Bytes::from_array(ft.results))
        if !block_type_map.contains(key) {
          let empty : Array[Byte] = []
          let idx = add_type(
            t_base,
            appended_types,
            func_type_entry(empty, ft.results),
          )
          block_type_map.set(key, idx)
        }
      }
      fi = fi + 1
    }
  }
  // 权重（仅 WeightedFrame 需要逐函数估算；UnitDepth 恒为 1）
  let weights : Array[Int32] = []
  match policy.stack_depth {
    Some(s) =>
      for body in mod.codes {
        weights.push(compute_frame_weight(body, s.mode))
      }
    None => ()
  }
  // 规范顺序重写：NaN -> Quota -> Stack
  let new_codes : Array[@wasm.FuncBody] = []
  let mut nan_inserts = 0
  let mut mem_rewrites = 0
  let mut tbl_rewrites = 0
  let mut stack_guarded = 0
  fi = 0
  while fi < mod.codes.length() {
    let mut b = mod.codes[fi]
    if append_canon {
      let elided : Map[Int32, Bool] = Map([])
      let (nb, n) = rewrite_body_nan_canon(b, f_canon_f32, f_canon_f64, elided)
      b = nb
      nan_inserts = nan_inserts + n
    }
    if has_mem || has_tbl {
      let mem_fn = if has_mem && has_mem_grow {
        Some(f_mem_guard)
      } else {
        None
      }
      let (nb, m, t) = rewrite_body_quota(b, mem_fn, tbl_guard_map)
      b = nb
      mem_rewrites = mem_rewrites + m
      tbl_rewrites = tbl_rewrites + t
    }
    let ft = func_type_or_error(mod, n_imp_f + fi)
    if has_stack {
      if has_gc_ref_result(ft.results) {
        raise PolicyError::UnsupportedFeature(
          "stack_depth guard cannot wrap GC reference result type in function " +
          (n_imp_f + fi).to_string(),
        )
      }
      let bt = if ft.results.length() <= 1 {
        result_blocktype(ft.results, 0)
      } else {
        let key = @cert.to_hex(Bytes::from_array(ft.results))
        let idx = match block_type_map.get(key) {
          Some(i) => i
          None => 0
        }
        result_blocktype(ft.results, idx)
      }
      let w = weights[fi]
      b = rewrite_body_stack_depth(b, bt, w, w, g_depth, g_depth_max, g_status)
      stack_guarded = stack_guarded + 1
    }
    new_codes.push(b)
    fi = fi + 1
  }
  // 组装
  let types = mod.types.copy()
  for t in appended_types {
    types.push(t)
  }
  let funcs = mod.funcs.copy()
  let codes = new_codes.copy()
  let mut k = 0
  while k < appended_funcs.length() {
    funcs.push(appended_func_types[k])
    codes.push(appended_funcs[k])
    k = k + 1
  }
  let globals = mod.globals.copy()
  for g in new_globals {
    globals.push(g)
  }
  let exports = mod.exports.copy()
  for e in appended_exports {
    exports.push(e)
  }
  {
    rewritten: {
      types,
      imports: mod.imports,
      funcs,
      globals,
      exports,
      start: mod.start,
      codes,
      passthrough: mod.passthrough,
      customs: mod.customs,
    },
    audit,
    enabled_passes: enabled,
    nan_inserts,
    mem_rewrites,
    tbl_rewrites,
    stack_guarded,
    appended_globals: new_globals.length(),
    appended_functions: appended_funcs.length(),
    appended_types: appended_types.length(),
  }
}

///|
/// 从字节输入执行 Pass 1–4，返回重写后的模块。
pub fn apply_policy_bytes(
  input : Bytes,
  spec : PolicySpec,
) -> PolicyResult raise PolicyError {
  let mod = try @wasm.decode_module(input) catch {
    e => raise PolicyError::UnsupportedFeature("decode: " + e.describe())
  } noraise {
    v => v
  }
  apply_policy_passes(mod, spec, PolicyBases::from_module(mod))
}

///|
/// 从字节输入执行 Pass 1–4（允许 `wasm-gc` 类型层与 GC 指令）。
pub fn apply_policy_bytes_gc(
  input : Bytes,
  spec : PolicySpec,
) -> PolicyResult raise PolicyError {
  let mod = try @wasm.decode_module_gc_v2(input) catch {
    e => raise PolicyError::UnsupportedFeature("decode: " + e.describe())
  } noraise {
    v => v
  }
  apply_policy_passes(mod, spec, PolicyBases::from_module(mod))
}
