///|
/// 零信任独立验证器 V2 入口（LFS-2，Doc 06 §2）。
///
/// 只依赖 `wasm`、`cost`、`cert` 与 `utf8`。验证顺序：
/// V1 ABI v2 / 导入 / 静态配额 / 辅助函数模板；
/// V2 覆盖 + `OptWitness`；
/// V3 逆序擦除；
/// V4 `cert-v2` 逐字段重算绑定；
/// V5 `gc-restricted-2`（可选，完全独立扫描）。

///|
/// 验证一个 LFS-2 插桩模块。
///
/// `check_gc` 为真时按 `gc-restricted-2` 布局验证，否则按 ABI v2 验证。
pub fn verify_v2(
  instrumented : Bytes,
  original : Bytes?,
  policy : @cost.PolicyIdentity,
  witness : @cert.OptWitness?,
  check_gc : Bool,
  cost? : @cost.CostModel,
) -> VerifyV2Report {
  let cm = cost.unwrap_or(@cost.default_cost_model())
  verify_v2_mode(instrumented, original, policy, witness, check_gc, false, cm)
}

///|
/// GC 独立验证入口；`coalesce` 选择 `gc-restricted-2` 的零松弛合并形态。
pub fn verify_v2_gc_mode(
  instrumented : Bytes,
  original : Bytes?,
  policy : @cost.PolicyIdentity,
  coalesce : Bool,
  cost? : @cost.CostModel,
) -> VerifyV2Report {
  let cm = cost.unwrap_or(@cost.default_cost_model())
  verify_v2_mode(instrumented, original, policy, None, true, coalesce, cm)
}

///|
fn verify_v2_mode(
  instrumented : Bytes,
  original : Bytes?,
  policy : @cost.PolicyIdentity,
  witness : @cert.OptWitness?,
  check_gc : Bool,
  coalesce : Bool,
  cm : @cost.CostModel,
) -> VerifyV2Report {
  let violations : Array[ViolationV2] = []
  if check_gc {
    let result = verify_gc_v2_mode(
      instrumented,
      original,
      violations,
      coalesce,
      cost=cm,
    )
    return {
      ok: violations.length() == 0,
      level: if original is None {
        "structural"
      } else {
        "original-bound"
      },
      violations,
      functions_checked: 0,
      charge_points: result.sites.to_int64(),
      max_segment_cost: 0L,
      erased_sha256: result.erased_sha256,
      cert: None,
      gc_checked: true,
    }
  }
  let m = try @wasm.decode_module(instrumented) catch {
    e => {
      push_violation(
        violations,
        VF_101,
        -1,
        -1,
        "受检模块无法解码：" + e.describe(),
      )
      return {
        ok: false,
        level: "structural",
        violations,
        functions_checked: 0,
        charge_points: 0L,
        max_segment_cost: 0L,
        erased_sha256: "",
        cert: None,
        gc_checked: false,
      }
    }
  } noraise {
    v => v
  }
  let flags = policy_flags(policy)
  let abi = identify_abi_v2(m, policy, violations)
  let abi = match abi {
    Some(a) => a
    None =>
      return {
        ok: false,
        level: if original is None {
          "structural"
        } else {
          "original-bound"
        },
        violations,
        functions_checked: 0,
        charge_points: 0L,
        max_segment_cost: 0L,
        erased_sha256: "",
        cert: None,
        gc_checked: false,
      }
  }
  check_capability_v2(m, policy, flags, violations)
  check_static_quotas_v2(m, policy, flags, violations)
  // 见证索引。
  let total_funcs = abi.n_imp_f + abi.orig_def_funcs
  let witness = match witness {
    Some(w) => w
    None => {
      if flags.elide_leaf ||
        (
          flags.has_nan &&
          (match policy.opt {
            Some(o) => o.nan_lattice_elision || o.coalesce
            None => false
          })
        ) {
        push_violation(
          violations,
          VF_402,
          -1,
          -1,
          "优化策略启用但未提供 OptWitness",
        )
      }
      @cert.OptWitness::{
        schema_version: @cert.OPT_WITNESS_SCHEMA_VERSION,
        max_coalesce_slack: 0L,
        functions: [],
      }
    }
  }
  if witness.schema_version != @cert.OPT_WITNESS_SCHEMA_VERSION {
    push_violation(
      violations,
      VF_402,
      -1,
      -1,
      "OptWitness schema_version 不受支持",
    )
  }
  let witness_by_abs : Map[Int32, @cert.FuncOptWitness] = Map([])
  for fw in witness.functions {
    if witness_by_abs.contains(fw.func_index) {
      push_violation(
        violations,
        VF_402,
        fw.func_index,
        -1,
        "OptWitness 重复登记同一函数",
      )
    }
    witness_by_abs.set(fw.func_index, fw)
  }
  if witness.functions.length() != abi.orig_def_funcs {
    push_violation(
      violations,
      VF_402,
      -1,
      -1,
      "OptWitness 函数数与原始定义函数数不一致",
    )
  }
  let elided : Array[Bool] = Array::make(total_funcs, false)
  let sites_by_abs : Map[Int32, Array[@cert.ElidedNanSite]] = Map([])
  for fw in witness.functions {
    if fw.func_index >= 0 && fw.func_index < total_funcs {
      elided[fw.func_index] = fw.elided_leaf_stack
    }
    sites_by_abs.set(fw.func_index, fw.elided_nan_sites)
  }
  let m0_bodies : Array[@wasm.FuncBody] = []
  let m3_bodies : Array[Array[@wasm.Instr]] = []
  let stack_infos : Array[StackInfoV2?] = Array::make(total_funcs, None)
  let mut total_charges : Int64 = 0L
  let mut max_seg : Int64 = 0L
  let mut fi = 0
  while fi < abi.orig_def_funcs {
    let abs = abi.n_imp_f + fi
    let body = m.codes[fi]
    let fw = witness_by_abs.get(abs)
    let sites = match sites_by_abs.get(abs) {
      Some(s) => s
      None => []
    }
    let m3 = strip_trace_v2(body.instrs, abi, flags, violations, abs)
    let scan = strip_fuel_v2(m3, abi, cm, flags)
    let (m2, info) = strip_stack_v2(
      scan.m3,
      abi,
      flags,
      elided[abs] && flags.elide_leaf,
      violations,
      abs,
    )
    stack_infos[abs] = info
    let m1 = strip_quota_v2(m2, abi, flags, violations, abs)
    let nan_elide_allowed = match policy.opt {
      Some(o) => o.nan_lattice_elision
      None => false
    }
    let elided_mask : Array[Bool] = Array::make(m1.length() + 1, false)
    if nan_elide_allowed {
      for s in sites {
        if s.instr_idx >= 0 && s.instr_idx < elided_mask.length() {
          elided_mask[s.instr_idx] = true
        }
      }
    } else {
      for s in sites {
        push_violation(
          violations,
          VF_606,
          abs,
          s.instr_idx,
          "策略未启用 NaN 格消除，见证却登记了省略站点",
        )
      }
    }
    let m0 = strip_nan_v2(m1, abi, flags, elided_mask, violations, abs)
    if nan_elide_allowed {
      check_nan_elision_v2(m0, sites, violations, abs)
    }
    let cov = check_coverage_v2(
      scan.m3,
      scan,
      fw,
      policy,
      flags,
      abi,
      cm,
      violations,
      abs,
    )
    total_charges = total_charges + cov.charge_points
    if cov.max_segment_cost > max_seg {
      max_seg = cov.max_segment_cost
    }
    m0_bodies.push({ locals: body.locals, instrs: m0, })
    m3_bodies.push(scan.m3)
    fi = fi + 1
  }
  check_leaf_stack_v2(
    m0_bodies, abi, instrumented, witness, flags, stack_infos, policy, violations,
  )
  // 客体 ABI 隔离检查：结构模式与原模块绑定模式都不得访问 ABI 全局或调用/引用 ABI 辅助函数。
  check_abi_isolation_v2(m0_bodies, abi, violations)
  // 逆序擦除后的模块。
  let erased_module = build_erased_module(
    m, abi, m0_bodies, original, policy, flags, violations,
  )
  let erased_bytes = @wasm.encode_module(erased_module)
  let erased_sha = @cert.sha256_hex(erased_bytes)
  match original {
    Some(orig_bytes) => {
      if !bytes_eq(erased_bytes, orig_bytes) {
        push_violation(
          violations,
          VF_301,
          -1,
          -1,
          "逆序擦除后的字节与原模块不一致",
        )
        if flags.has_trace_digest {
          push_violation(
            violations,
            VF_902,
            -1,
            -1,
            "客体函数体中残留追踪片段或追踪片段位置被篡改",
          )
        }
      }
      // 非代码节的绑定。
      check_original_binding_v2(m, orig_bytes, abi, policy, flags, violations)
    }
    None => ()
  }
  // V4 证书。
  let cert = check_cert_v2(
    m, abi, m3_bodies, original, policy, flags, witness, erased_sha, total_charges,
    max_seg, cm, violations,
  )
  {
    ok: violations.length() == 0,
    level: if original is None {
      "structural"
    } else {
      "original-bound"
    },
    violations,
    functions_checked: abi.orig_def_funcs,
    charge_points: total_charges,
    max_segment_cost: max_seg,
    erased_sha256: erased_sha,
    cert,
    gc_checked: false,
  }
}

///|
/// 结构模式便捷入口。
pub fn verify_v2_structural(
  instrumented : Bytes,
  policy : @cost.PolicyIdentity,
  witness : @cert.OptWitness?,
) -> VerifyV2Report {
  verify_v2(instrumented, None, policy, witness, false)
}

///|
/// 导入能力与可变全局检查。
fn check_capability_v2(
  m : @wasm.Module,
  policy : @cost.PolicyIdentity,
  flags : PolicyFlags,
  violations : Array[ViolationV2],
) -> Unit {
  let cap = policy.capability
  let det = policy.determinism
  let mut imported_functions = 0
  for imp in m.imports {
    if imp.kind == 0x00 {
      imported_functions = imported_functions + 1
    }
    match cap {
      Some(c) => {
        if c.allow_modules.length() > 0 &&
          !c.allow_modules.contains(imp.module_name) {
          push_violation(
            violations,
            VF_105,
            -1,
            -1,
            "导入模块 '" + imp.module_name + "' 不在 allow_modules",
          )
        }
        if c.deny_modules.contains(imp.module_name) {
          push_violation(
            violations,
            VF_105,
            -1,
            -1,
            "导入模块 '" + imp.module_name + "' 被 deny_modules 拒绝",
          )
        }
        if hits_patterns_v2(c.deny_patterns, imp.module_name, imp.field_name) {
          push_violation(
            violations,
            VF_105,
            -1,
            -1,
            "导入 '" +
            imp.module_name +
            "::" +
            imp.field_name +
            "' 命中 deny_patterns",
          )
        }
      }
      None => ()
    }
    match det {
      Some(d) =>
        if d.reject_nondet_imports &&
          hits_patterns_v2(
            nondet_patterns_v2(),
            imp.module_name,
            imp.field_name,
          ) {
          push_violation(
            violations,
            VF_105,
            -1,
            -1,
            "非确定性导入 '" +
            imp.module_name +
            "::" +
            imp.field_name +
            "' 未被拒绝",
          )
        }
      None => ()
    }
    if imp.kind == 0x03 && is_mutable_global_import_v2(imp) {
      let forbid = (match cap {
          Some(c) => c.forbid_mutable_imported_globals
          None => false
        }) ||
        (match det {
          Some(d) => d.reject_mutable_imported_globals
          None => false
        })
      if forbid {
        push_violation(
          violations,
          VF_107,
          -1,
          -1,
          "可变导入全局 '" +
          imp.module_name +
          "::" +
          imp.field_name +
          "' 未被拒绝",
        )
      }
    }
  }
  match cap {
    Some(c) => {
      if c.max_imported_functions >= 0 &&
        imported_functions > c.max_imported_functions {
        push_violation(
          violations,
          VF_106,
          -1,
          -1,
          "导入函数数超过 max_imported_functions",
        )
      }
      if c.forbid_start_function {
        match m.start {
          Some(_) =>
            push_violation(
              violations,
              VF_106,
              -1,
              -1,
              "策略禁止 start 函数",
            )
          None => ()
        }
      }
    }
    None => ()
  }
  let _ = flags
}

///|
/// 默认非确定性导入模式。
fn nondet_patterns_v2() -> Array[String] {
  [
    "clock_time_get", "clock_res_get", "random_get", "environ_get", "environ_sizes_get",
    "args_get", "args_sizes_get", "poll_oneoff", "sock_*", "fd_write", "fd_read",
    "path_open", "proc_exit", "wasi:random/*", "wasi:clocks/*",
  ]
}

///|
/// 线性通配符匹配（`*` 匹配任意长度子串）。
fn wildcard_match_v2(pattern : String, text : String) -> Bool {
  let plen = pattern.length()
  let tlen = text.length()
  let mut pi = 0
  let mut ti = 0
  let mut star_idx = -1
  let mut match_idx = 0
  while ti < tlen {
    if pi < plen && pattern[pi] == text[ti] {
      pi = pi + 1
      ti = ti + 1
    } else if pi < plen && pattern[pi] == '*' {
      star_idx = pi
      match_idx = ti
      pi = pi + 1
    } else if star_idx != -1 {
      pi = star_idx + 1
      match_idx = match_idx + 1
      ti = match_idx
    } else {
      return false
    }
  }
  while pi < plen && pattern[pi] == '*' {
    pi = pi + 1
  }
  pi == plen
}

///|
/// 导入模式匹配：无 `*` 时精确匹配，含 `*` 时通配匹配。
fn pattern_matches_v2(
  pattern : String,
  module_name : String,
  field_name : String,
) -> Bool {
  if pattern.length() == 0 {
    return false
  }
  let hay = module_name + "::" + field_name
  if pattern.contains("*") {
    wildcard_match_v2(pattern, module_name) ||
    wildcard_match_v2(pattern, field_name) ||
    wildcard_match_v2(pattern, hay)
  } else {
    module_name == pattern || field_name == pattern || hay == pattern
  }
}

///|
/// 命中任一模式。
fn hits_patterns_v2(
  patterns : Array[String],
  module_name : String,
  field_name : String,
) -> Bool {
  for p in patterns {
    if pattern_matches_v2(p, module_name, field_name) {
      return true
    }
  }
  false
}

///|
/// 导入全局是否可变（描述符 = valtype + mutability）。
fn is_mutable_global_import_v2(imp : @wasm.Import) -> Bool {
  if imp.kind != 0x03 || imp.desc.length() < 2 {
    return false
  }
  // 单字节 valtype 或多字节引用类型：可变性字节是最后一个字节。
  imp.desc[imp.desc.length() - 1] == 0x01
}

///|
/// 校验逆序擦除后的客体函数体未直接访问 ABI 全局或调用/引用 ABI 辅助函数（VF_302）。
fn check_abi_isolation_v2(
  m0_bodies : Array[@wasm.FuncBody],
  abi : AbiV2,
  violations : Array[ViolationV2],
) -> Unit {
  let abi_global_start = if abi.orig_globals >= 0 {
    abi.n_imp_g + abi.orig_globals
  } else {
    -1
  }
  let mut fi = 0
  while fi < m0_bodies.length() {
    let abs = abi.n_imp_f + fi
    let mut k = 0
    for ins in m0_bodies[fi].instrs {
      if ins.opcode == 0x23 || ins.opcode == 0x24 {
        match ins.imm {
          @wasm.Imm::Idx(i) => {
            let hit_named = i >= 0 &&
              (
                i == abi.g_fuel ||
                i == abi.g_status ||
                i == abi.g_depth ||
                i == abi.g_depth_max ||
                i == abi.g_mem_cap ||
                i == abi.g_tbl_cap ||
                i == abi.g_trace_hash ||
                i == abi.g_trace_edges
              )
            let hit_tail = abi_global_start >= 0 && i >= abi_global_start
            if hit_named || hit_tail {
              push_violation(
                violations,
                VF_302,
                abs,
                k,
                "客体函数体访问了 ABI v2 内部全局",
              )
            }
          }
          _ => ()
        }
      } else if ins.opcode == 0x10 || ins.opcode == 0x12 || ins.opcode == 0xD2 {
        match ins.imm {
          @wasm.Imm::Idx(i) =>
            if abi.f_base >= 0 && i >= abi.f_base {
              push_violation(
                violations,
                VF_302,
                abs,
                k,
                "客体函数体直接调用或引用了 ABI v2 辅助函数",
              )
            }
          _ => ()
        }
      }
      k = k + 1
    }
    fi = fi + 1
  }
}

///|
/// 静态内存/表配额检查。
fn check_static_quotas_v2(
  m : @wasm.Module,
  policy : @cost.PolicyIdentity,
  flags : PolicyFlags,
  violations : Array[ViolationV2],
) -> Unit {
  // 拒绝 threads 提案的 shared 线性内存（limits flags bit 1），无论是否配置 memory_quota。
  for imp in m.imports {
    if imp.kind == 0x02 &&
      imp.desc.length() > 0 &&
      (imp.desc[0].to_int() & 0x02) != 0 {
      push_violation(
        violations,
        VF_106,
        -1,
        -1,
        "不支持 shared 线性内存导入",
      )
    }
  }
  for (id, payload) in m.passthrough {
    if id == @wasm.SEC_MEMORY {
      let r = @wasm.Reader::new(payload)
      let n = @wasm.u32_index(@wasm.read_uleb32(r)) catch {
        _ => {
          push_violation(
            violations,
            VF_106,
            -1,
            -1,
            "内存节计数无法解码",
          )
          return
        }
      }
      let mut mi = 0
      while mi < n {
        let mflags = r.read_byte().to_int() catch {
            _ => {
              push_violation(
                violations,
                VF_106,
                -1,
                -1,
                "内存 limits flags 截断",
              )
              return
            }
          }
        if (mflags & 0x02) != 0 {
          push_violation(
            violations,
            VF_106,
            -1,
            -1,
            "不支持 shared 线性内存",
          )
        }
        let _ = @wasm.read_uleb32(r) catch {
          _ => {
            push_violation(
              violations,
              VF_106,
              -1,
              -1,
              "内存 limits min 无法解码",
            )
            return
          }
        }
        if (mflags & 0x01) != 0 {
          let _ = @wasm.read_uleb32(r) catch {
            _ => {
              push_violation(
                violations,
                VF_106,
                -1,
                -1,
                "内存 limits max 无法解码",
              )
              return
            }
          }
        }
        mi = mi + 1
      }
    }
  }
  let mems = try @wasm.decode_memory_limits(m) catch {
    _ => {
      push_violation(violations, VF_106, -1, -1, "内存 limits 无法解码")
      return
    }
  } noraise {
    v => v
  }
  let tables = try @wasm.decode_table_limits(m) catch {
    _ => {
      push_violation(violations, VF_106, -1, -1, "表 limits 无法解码")
      return
    }
  } noraise {
    v => v
  }
  match policy.memory_quota {
    Some(q) => {
      if mems.length() > 1 {
        push_violation(
          violations,
          VF_106,
          -1,
          -1,
          "memory_quota 不支持多内存模块",
        )
      }
      for lim in mems {
        if q.max_pages < 0 ||
          lim.min.reinterpret_as_uint() > q.max_pages.reinterpret_as_uint() {
          push_violation(
            violations,
            VF_106,
            -1,
            -1,
            "初始内存页数超过 max_pages",
          )
        }
        match lim.max {
          Some(mx) =>
            if q.max_pages < 0 ||
              mx.reinterpret_as_uint() > q.max_pages.reinterpret_as_uint() {
              push_violation(
                violations,
                VF_106,
                -1,
                -1,
                "内存 max 未收紧到 max_pages",
              )
            }
          None =>
            push_violation(
              violations,
              VF_106,
              -1,
              -1,
              "内存 limits 缺少 max，配额无法静态约束",
            )
        }
      }
    }
    None => ()
  }
  match policy.table_quota {
    Some(q) => {
      if tables.length() > 1 {
        push_violation(
          violations,
          VF_106,
          -1,
          -1,
          "table_quota 不支持多表模块",
        )
      }
      for lim in tables {
        if q.max_elems < 0 ||
          lim.min.reinterpret_as_uint() > q.max_elems.reinterpret_as_uint() {
          push_violation(
            violations,
            VF_106,
            -1,
            -1,
            "初始表元素数超过 max_elems",
          )
        }
        match lim.max {
          Some(mx) =>
            if q.max_elems < 0 ||
              mx.reinterpret_as_uint() > q.max_elems.reinterpret_as_uint() {
              push_violation(
                violations,
                VF_106,
                -1,
                -1,
                "表 max 未收紧到 max_elems",
              )
            }
          None =>
            push_violation(
              violations,
              VF_106,
              -1,
              -1,
              "表 limits 缺少 max，配额无法静态约束",
            )
        }
      }
    }
    None => ()
  }
  let _ = flags
}

///|
/// 构造擦除后的模块。
fn build_erased_module(
  metered : @wasm.Module,
  abi : AbiV2,
  m0_bodies : Array[@wasm.FuncBody],
  original : Bytes?,
  policy : @cost.PolicyIdentity,
  flags : PolicyFlags,
  violations : Array[ViolationV2],
) -> @wasm.Module {
  let _ = policy
  let _ = flags
  let codes : Array[@wasm.FuncBody] = []
  match original {
    Some(orig_bytes) => {
      let orig = try @wasm.decode_module(orig_bytes) catch {
        _ => {
          push_violation(
            violations,
            VF_301,
            -1,
            -1,
            "原模块无法解码，无法做逆序擦除绑定",
          )
          return metered
        }
      } noraise {
        v => v
      }
      if orig.codes.length() != abi.orig_def_funcs {
        push_violation(
          violations,
          VF_302,
          -1,
          -1,
          "原模块定义函数数与 ABI 擦除边界不一致",
        )
      }
      let n = if orig.codes.length() < m0_bodies.length() {
        orig.codes.length()
      } else {
        m0_bodies.length()
      }
      let mut i = 0
      while i < n {
        codes.push({
          locals: orig.codes[i].locals,
          instrs: m0_bodies[i].instrs,
        })
        i = i + 1
      }
      while i < m0_bodies.length() {
        codes.push(m0_bodies[i])
        i = i + 1
      }
      {
        types: orig.types,
        imports: orig.imports,
        funcs: orig.funcs,
        globals: orig.globals,
        exports: orig.exports,
        start: orig.start,
        codes,
        passthrough: orig.passthrough,
        customs: orig.customs,
      }
    }
    None => {
      // 结构模式下没有原始字节，至少移除验证器自身追加的证书节，
      // 让擦除结果回到业务模块的自定义节集合。
      let customs : Array[@wasm.Custom] = []
      for c in metered.customs {
        if c.name != @cert.CERT_V2_SECTION_NAME {
          customs.push(c)
        }
      }
      {
        types: metered.types[0:abi.orig_types].to_owned(),
        imports: metered.imports,
        funcs: metered.funcs[0:abi.orig_def_funcs].to_owned(),
        globals: metered.globals[0:abi.orig_globals].to_owned(),
        exports: metered.exports[0:abi.orig_exports].to_owned(),
        start: metered.start,
        codes: m0_bodies,
        passthrough: metered.passthrough,
        customs,
      }
    }
  }
}

///|
/// 比较两个导入描述。
fn import_eq_v2(a : @wasm.Import, b : @wasm.Import) -> Bool {
  a.module_name == b.module_name &&
  a.field_name == b.field_name &&
  a.kind == b.kind &&
  bytes_eq(a.desc, b.desc)
}

///|
/// 非代码节与证书的原始绑定。
fn check_original_binding_v2(
  metered : @wasm.Module,
  orig_bytes : Bytes,
  abi : AbiV2,
  policy : @cost.PolicyIdentity,
  flags : PolicyFlags,
  violations : Array[ViolationV2],
) -> Unit {
  let orig = try @wasm.decode_module(orig_bytes) catch {
    _ => return
  } noraise {
    v => v
  }
  let mut ok = true
  if orig.imports.length() != metered.imports.length() {
    ok = false
  } else {
    let mut i = 0
    while i < orig.imports.length() {
      if !import_eq_v2(orig.imports[i], metered.imports[i]) {
        ok = false
      }
      i = i + 1
    }
  }
  if orig.types.length() != abi.orig_types {
    ok = false
  } else {
    let mut i = 0
    while i < orig.types.length() {
      if !bytes_eq(orig.types[i], metered.types[i]) {
        ok = false
      }
      i = i + 1
    }
  }
  if orig.funcs.length() != abi.orig_def_funcs {
    ok = false
  } else {
    let mut i = 0
    while i < orig.funcs.length() {
      if orig.funcs[i] != metered.funcs[i] {
        ok = false
      }
      i = i + 1
    }
  }
  if orig.globals.length() != abi.orig_globals {
    ok = false
  } else {
    let mut i = 0
    while i < orig.globals.length() {
      if !bytes_eq(orig.globals[i], metered.globals[i]) {
        ok = false
      }
      i = i + 1
    }
  }
  if orig.exports.length() != abi.orig_exports {
    ok = false
  } else {
    let mut i = 0
    while i < orig.exports.length() {
      let a = orig.exports[i]
      let b = metered.exports[i]
      if a.name != b.name || a.kind != b.kind || a.index != b.index {
        ok = false
      }
      i = i + 1
    }
  }
  if orig.start != metered.start {
    ok = false
  }
  // 透传节：按顺序逐项比对（防止重复 section id 互相覆盖）；内存/表按策略收紧。
  if orig.passthrough.length() != metered.passthrough.length() {
    ok = false
  } else {
    let mut pi = 0
    while pi < orig.passthrough.length() {
      let (id, payload) = orig.passthrough[pi]
      let (got_id, got) = metered.passthrough[pi]
      if id != got_id {
        ok = false
      } else {
        let mut tighten_ok = true
        let expected = if id == @wasm.SEC_MEMORY {
          match policy.memory_quota {
            Some(q) =>
              try @wasm.tighten_memory_section_max(payload, q.max_pages) catch {
                _ => {
                  tighten_ok = false
                  payload
                }
              } noraise {
                v => v
              }
            None => payload
          }
        } else if id == @wasm.SEC_TABLE {
          match policy.table_quota {
            Some(q) =>
              try @wasm.tighten_table_section_max(payload, q.max_elems) catch {
                _ => {
                  tighten_ok = false
                  payload
                }
              } noraise {
                v => v
              }
            None => payload
          }
        } else {
          payload
        }
        if !tighten_ok || !bytes_eq(got, expected) {
          ok = false
        }
      }
      pi = pi + 1
    }
  }
  if !ok {
    push_violation(
      violations,
      VF_303,
      -1,
      -1,
      "非代码节与逆序擦除预期不一致",
    )
  }
  let _ = flags
}

///|
/// 规范已启用 Pass 列表。
fn enabled_passes_v2(policy : @cost.PolicyIdentity) -> Array[String] {
  let out : Array[String] = []
  if policy.capability is Some(_) || policy.determinism is Some(_) {
    out.push("capability")
  }
  match policy.determinism {
    Some(d) => if d.canonicalize_nan { out.push("nan") }
    None => ()
  }
  if policy.memory_quota is Some(_) {
    out.push("mem_quota")
  }
  if policy.table_quota is Some(_) {
    out.push("table_quota")
  }
  if policy.stack_depth is Some(_) {
    out.push("stack_depth")
  }
  if policy.fuel is Some(_) {
    out.push("fuel")
  }
  match policy.opt {
    Some(o) => if o.coalesce { out.push("opt_coalesce") }
    None => ()
  }
  match policy.trace {
    Some(t) => if t.enabled { out.push("trace") }
    None => ()
  }
  out
}

///|
/// 数组相等。
fn str_arrays_eq(a : Array[String], b : Array[String]) -> Bool {
  if a.length() != b.length() {
    return false
  }
  let mut i = 0
  while i < a.length() {
    if a[i] != b[i] {
      return false
    }
    i = i + 1
  }
  true
}

///|
/// V4：解析并逐字段重算 `cert-v2`。
fn check_cert_v2(
  m : @wasm.Module,
  abi : AbiV2,
  m3_bodies : Array[Array[@wasm.Instr]],
  original : Bytes?,
  policy : @cost.PolicyIdentity,
  flags : PolicyFlags,
  witness : @cert.OptWitness,
  erased_sha : String,
  charge_points : Int64,
  max_seg : Int64,
  cm : @cost.CostModel,
  violations : Array[ViolationV2],
) -> @cert.CertificateV2? {
  let mut payload : Bytes? = None
  let mut cert_count = 0
  for c in m.customs {
    if c.name == @cert.CERT_V2_SECTION_NAME {
      cert_count = cert_count + 1
      payload = Some(c.payload)
    }
  }
  if cert_count > 1 {
    push_violation(
      violations,
      VF_401,
      -1,
      -1,
      "存在重复的 liwenfuel.cert.v2 自定义节：" +
      cert_count.to_string(),
    )
    return None
  }
  let text = match payload {
    Some(p) =>
      try @utf8.decode(p) catch {
        _ => {
          push_violation(
            violations,
            VF_401,
            -1,
            -1,
            "cert-v2 载荷不是合法 UTF-8",
          )
          return None
        }
      } noraise {
        v => v
      }
    None => {
      push_violation(
        violations,
        VF_401,
        -1,
        -1,
        "缺少 liwenfuel.cert.v2 自定义节",
      )
      return None
    }
  }
  let cert = try @cert.parse_certificate_v2_strict(text) catch {
    e => {
      push_violation(
        violations,
        VF_401,
        -1,
        -1,
        "cert-v2 无法解析：" + cert_error_text_v2(e),
      )
      return None
    }
  } noraise {
    v => v
  }
  let rs = @cost.ruleset(cm)
  if cert.schema_version != @cert.CERT_V2_SCHEMA_VERSION {
    push_violation(
      violations,
      VF_401,
      -1,
      -1,
      "cert schema_version 不受支持",
    )
  }
  if cert.spec != "LFS-2" || cert.spec_version != "2.0.0" {
    push_violation(
      violations,
      VF_401,
      -1,
      -1,
      "cert spec/spec_version 不受支持",
    )
  }
  if cert.cost_model_id != rs.cost_model_id ||
    cert.rule_sha256 != rs.rule_sha256 {
    push_violation(
      violations,
      VF_401,
      -1,
      -1,
      "cert 成本模型身份不一致",
    )
  }
  if cert.support_profile != @cost.SUPPORT_PROFILE_LFS2 ||
    cert.support_profile_sha256 != @cost.support_profile_lfs2_sha256() {
    push_violation(violations, VF_401, -1, -1, "cert 支持 profile 不一致")
  }
  if cert.abi_version != @cost.LFS_ABI_V2_VERSION ||
    cert.abi_sha256 != @cost.abi_v2_sha256() {
    push_violation(violations, VF_401, -1, -1, "cert ABI 身份不一致")
  }
  if cert.policy_sha256 != @cost.policy_v2_sha256(policy) {
    push_violation(violations, VF_401, -1, -1, "cert policy_sha256 不一致")
  }
  if cert.opt_profile_sha256 != @cost.opt_profile_sha256(policy.opt) {
    push_violation(
      violations,
      VF_401,
      -1,
      -1,
      "cert opt_profile_sha256 不一致",
    )
  }
  if cert.trace_profile_sha256 != @cost.trace_profile_sha256(policy.trace) {
    push_violation(
      violations,
      VF_401,
      -1,
      -1,
      "cert trace_profile_sha256 不一致",
    )
  }
  if cert.ruleset_v2_sha256 != @cost.ruleset_v2_sha256(rs.rule_sha256, policy) {
    push_violation(
      violations,
      VF_401,
      -1,
      -1,
      "cert ruleset_v2_sha256 不一致",
    )
  }
  if !str_arrays_eq(cert.enabled_passes, enabled_passes_v2(policy)) {
    push_violation(
      violations,
      VF_401,
      -1,
      -1,
      "cert enabled_passes 与策略不一致",
    )
  }
  let want_start = match policy.fuel {
    Some(f) => f.start_fuel
    None => 0L
  }
  if cert.start_fuel < 0L || cert.start_fuel != want_start {
    push_violation(
      violations,
      VF_403,
      -1,
      -1,
      "cert start_fuel 不一致或为负",
    )
  }
  let want_slack = match policy.opt {
    Some(o) => o.max_coalesce_slack
    None => 0L
  }
  if cert.max_coalesce_slack != want_slack {
    push_violation(
      violations,
      VF_403,
      -1,
      -1,
      "cert max_coalesce_slack 不一致",
    )
  }
  let want_stack = match policy.stack_depth {
    Some(s) => s.max_limit
    None => 0
  }
  if cert.max_stack_limit != want_stack {
    push_violation(violations, VF_403, -1, -1, "cert max_stack_limit 不一致")
  }
  let want_mem = match policy.memory_quota {
    Some(q) => q.max_pages
    None => 0
  }
  if cert.max_mem_pages != want_mem {
    push_violation(violations, VF_403, -1, -1, "cert max_mem_pages 不一致")
  }
  let want_tbl = match policy.table_quota {
    Some(q) => q.max_elems
    None => 0
  }
  if cert.max_tbl_elems != want_tbl {
    push_violation(violations, VF_403, -1, -1, "cert max_tbl_elems 不一致")
  }
  if cert.charge_points != charge_points {
    push_violation(
      violations,
      VF_403,
      -1,
      -1,
      "cert charge_points 与独立重算不一致",
    )
  }
  if cert.max_segment_cost != max_seg {
    push_violation(
      violations,
      VF_403,
      -1,
      -1,
      "cert max_segment_cost 与独立重算不一致",
    )
  }
  if flags.has_fuel && flags.is_lazy {
    // bounded_lazy：用 `@verify` 的独立路径级实现重算超额上界。
    let dyn_funcs : Array[Int32] = [
      abi.f_dyn_grow,
      abi.f_dyn_bulk8,
      abi.f_dyn_bulk1,
    ]
    if abi.f_dyn_table_fill >= 0 {
      dyn_funcs.push(abi.f_dyn_table_fill)
    }
    let scans : Array[@verify.ScanResult] = []
    for body in m3_bodies {
      scans.push(
        @verify.scan_function(
          body,
          cm,
          abi.n_imp_f,
          abi.g_fuel,
          abi.g_status,
          abi.f_exhaust,
          dyn_funcs,
        ),
      )
    }
    let overrun = @verify.recompute_max_overrun(scans, true).to_int64()
    if overrun < 0L || cert.max_overrun_fuel != overrun {
      push_violation(
        violations,
        VF_403,
        -1,
        -1,
        "cert max_overrun_fuel 与独立路径级重算不一致",
      )
    }
  } else if flags.has_fuel {
    if cert.max_overrun_fuel != 0L {
      push_violation(
        violations,
        VF_403,
        -1,
        -1,
        "strict 下 max_overrun_fuel 必须为 0",
      )
    }
  } else if cert.max_overrun_fuel < 0L {
    push_violation(
      violations,
      VF_403,
      -1,
      -1,
      "max_overrun_fuel 为负，无法证明有界",
    )
  }
  if cert.opt_witness_sha256 != @cert.opt_witness_sha256(witness) {
    push_violation(
      violations,
      VF_402,
      -1,
      -1,
      "cert opt_witness_sha256 与见证不一致",
    )
  }
  if cert.tool != "liwenfuel/1.0.0" {
    push_violation(violations, VF_401, -1, -1, "cert tool 字段不一致")
  }
  match original {
    Some(orig_bytes) => {
      let want_orig = @cert.sha256_hex(orig_bytes)
      if cert.orig_sha256 != want_orig {
        push_violation(
          violations,
          VF_401,
          -1,
          -1,
          "cert orig_sha256 与原模块不一致",
        )
      }
      if cert.erased_sha256 != erased_sha {
        push_violation(
          violations,
          VF_401,
          -1,
          -1,
          "cert erased_sha256 与独立擦除不一致",
        )
      }
      if cert.erased_sha256 != cert.orig_sha256 {
        push_violation(
          violations,
          VF_401,
          -1,
          -1,
          "cert erased_sha256 不等于 orig_sha256",
        )
      }
    }
    None => {
      if cert.erased_sha256 != erased_sha {
        push_violation(
          violations,
          VF_401,
          -1,
          -1,
          "cert erased_sha256 与独立擦除不一致",
        )
      }
      if cert.orig_sha256 != cert.erased_sha256 {
        push_violation(
          violations,
          VF_401,
          -1,
          -1,
          "cert erased_sha256 不等于 orig_sha256",
        )
      }
    }
  }
  let _ = abi
  Some(cert)
}

///|
/// `CertError` 的可读描述。
fn cert_error_text_v2(e : @cert.CertError) -> String {
  match e {
    @cert.CertError::CertTooLarge => "载荷超过上限"
    @cert.CertError::CertNotUtf8 => "载荷不是合法 UTF-8"
    @cert.CertError::CertNotCanonical(r) => "非规范编码：" + r
    @cert.CertError::CertMissingField(f) => "缺少字段：" + f
    @cert.CertError::CertBadField(f, r) => "字段 " + f + " 非法：" + r
  }
}
