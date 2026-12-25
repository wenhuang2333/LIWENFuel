///|
/// 插桩配置。
pub(all) struct Config {
  /// 检查策略
  policy : Policy
  /// 发射模式
  emit : Emit
  /// 模块初始燃料（LFS-1 §4.3，默认 100,000,000）
  start_fuel : Int64
  /// ABI 名称前缀（默认 `__lf_`）
  prefix : String
  /// 动态指令处理：插辅助函数或用固定权重
  dynamic : DynamicMode
  /// 是否保留 `.debug_*` 自定义节
  keep_debug : Bool
  /// 是否追加 `liwenfuel.cert` 证书（P1）
  cert : Bool
}

///|
/// 检查策略（LFS-1 §4.4.2）。
///
/// 两个策略都是**预扣费**：每个计量点在执行本段业务指令前扣除本段成本。
/// 区别只在“何时检查剩余燃料是否 < 0”：
/// - `Strict`：每个计量点扣费后立即检查。任一时刻剩余为负即在本段执行前 trap，
///   预算边界严格（超额执行至多为本段成本）。
/// - `BoundedLazy`：只在检查点（环头、函数入口、含内部调用的分段）扣费后检查，
///   从而减少内联检查的体积。检查点之间的未检查累计成本有可证明上界
///   `max_overrun_fuel`，写入证书与报告；无法证明时拒绝生成。
pub(all) enum Policy {
  /// 每个计量点扣费后立即检查（严格预算边界）
  Strict
  /// 只在检查点检查；超额有可证明上界
  BoundedLazy
}

///|
/// 发射模式：inline 内联片段；call 走 `F_CHARGE`（P1）。
pub(all) enum Emit {
  /// 内联片段
  Inline
  /// 调用扣费函数
  Call
}

///|
/// 动态指令处理模式。
pub(all) enum DynamicMode {
  /// 插入栈中性辅助函数计费
  Helper
  /// 拒绝含动态指令的模块
  Reject
}

///|
/// 默认配置：strict + inline + helper + start-fuel 1e8。
pub fn Config::default() -> Config {
  {
    policy: Policy::Strict,
    emit: Emit::Inline,
    start_fuel: 100000000L,
    prefix: "__lf_",
    dynamic: DynamicMode::Helper,
    keep_debug: false,
    cert: true,
  }
}

///|
/// LFS-1 §4.3：默认 start-fuel。
pub const DEFAULT_START_FUEL : Int64 = 100000000L

///|
/// 插桩结果。
pub(all) struct InstrumentResult {
  /// 插桩后的模块字节
  bytes : Bytes
  /// 计量点数量
  charge_points : Int
  /// 最大分段成本
  max_segment_cost : Int
  /// 该策略下的最大超额执行成本（strict 为 0 或最大段成本之外的上界；
  /// bounded-lazy 为可证明上界）。见 `Policy`。
  max_overrun_fuel : Int
  /// 动态指令站点：grow / bulk8 / bulk1 的数量
  dyn_grow : Int
  dyn_bulk8 : Int
  dyn_bulk1 : Int
  /// 使用固定权重的表操作数量（`table.grow` / `table.fill`，LIM-3 告警用）
  flat_table_ops : Int
  /// 告警文本
  warnings : Array[String]
  /// 原函数数量
  input_functions : Int
  /// 输出字节数
  output_bytes : Int
}

///|
/// 按 DOC-06 §6.3 的固定顺序重写模块。
///
/// 顺序固定以保证确定性（INV-7）：
/// 1. 解码并做支持性扫描
/// 2. 统计导入/定义的函数与全局数量
/// 3. 分配新索引
/// 4. 追加类型条目
/// 5. 逐函数重写
/// 6. 追加全局、函数、代码体与导出
/// 7. 按规范节序编码
pub fn instrument(
  input : Bytes,
  cfg : Config,
  cost? : @cost.CostModel,
) -> InstrumentResult raise @wasm.LfError {
  // CM-08: fail closed — Emit::Call (F_CHARGE) 尚未实现，不能静默回退到 inline。
  match cfg.emit {
    Emit::Call =>
      raise @wasm.LfError::Unsupported("emit=call (F_CHARGE) is not implemented", 0)
    Emit::Inline => ()
  }
  // TR-01 / CM-14: start_fuel 必须落在 [0, FUEL_MAX] 内，避免负数或 i64 下溢绕过耗尽。
  if cfg.start_fuel < 0L || cfg.start_fuel > 4611686018427387903L {
    raise @wasm.LfError::LimitExceeded("start_fuel must be within 0..4611686018427387903")
  }
  let m = @wasm.decode_module(input)
  // CM-24: threads/shared memory 在计量插桩入口 fail-closed 拒绝（GC 检查器按向量放行）。
  if has_shared_memory(m) {
    raise @wasm.LfError::Unsupported("threads (shared memory)", 0)
  }
  match validate_metering_semantics(m) {
    Some(msg) => raise @wasm.LfError::Malformed(msg, 0)
    None => ()
  }
  // 检查导出名冲突（LF-E003）
  let reserved = [
    cfg.prefix + "fuel_get",
    cfg.prefix + "fuel_set",
    cfg.prefix + "status",
  ]
  for name in reserved {
    for e in m.exports {
      if e.name == name {
        raise @wasm.LfError::ExportCollision(name)
      }
    }
  }
  // 2. 统计
  let n_imp_f = m.imported_func_count()
  let n_f = m.func_count()
  let n_imp_g = m.imported_global_count()
  let n_g = m.global_count()
  // 3. 分配索引
  let g_fuel = n_imp_g + n_g
  let g_status = g_fuel + 1
  let f_base = n_imp_f + n_f
  let f_exhaust = f_base
  let f_fuel_get = f_base + 1
  let f_fuel_set = f_base + 2
  let f_status = f_base + 3
  let f_dyn_grow = f_base + 4
  let f_dyn_bulk8 = f_base + 5
  let f_dyn_bulk1 = f_base + 6
  let idx = Indices::{
    fuel_global: g_fuel,
    status_global: g_status,
    exhaust_func: f_exhaust,
    dyn_grow: f_dyn_grow,
    dyn_bulk8: f_dyn_bulk8,
    dyn_bulk1: f_dyn_bulk1,
    fuel_get: f_fuel_get,
    fuel_set: f_fuel_set,
    status_fget: f_status,
  }
  // 规划
  let cm = cost.unwrap_or(@cost.default_cost_model())
  let planner = @plan.Planner::new(cm, n_imp_f)
  let mut total_charge = 0
  let mut max_seg = 0
  let mut max_overrun = 0
  let mut dyn_grow_n = 0
  let mut dyn_bulk8_n = 0
  let mut dyn_bulk1_n = 0
  let mut flat_table = 0
  let warnings : Array[String] = []
  let new_codes : Array[@wasm.FuncBody] = []
  let op_index = @wasm.OpIndex::new()
  let mut fi = 0
  while fi < m.codes.length() {
    let body = m.codes[fi]
    let fp = planner.plan_func(fi, body)
    if fp.max_segment_cost < 0 {
      raise @wasm.LfError::LimitExceeded("segment cost overflow in function " + fi.to_string())
    }
    // 动态指令处理
    for (_, opcode) in fp.dynamic_sites {
      match opcode {
        0x40 => dyn_grow_n = dyn_grow_n + 1
        0xFC0A | 0xFC0B => dyn_bulk8_n = dyn_bulk8_n + 1
        0xFC08 | 0xFC0C | 0xFC0E => dyn_bulk1_n = dyn_bulk1_n + 1
        // table.grow / table.fill：常数 100，并入分段预扣费，无辅助函数。
        0xFC0F | 0xFC11 => flat_table = flat_table + 1
        _ => ()
      }
    }
    let is_reject = match cfg.dynamic {
      DynamicMode::Reject => true
      DynamicMode::Helper => false
    }
    if is_reject && fp.dynamic_sites.length() > 0 {
      raise @wasm.LfError::Unsupported("dynamic-cost instruction with --dynamic reject", 0)
    }
    // bounded-lazy 必须能证明超额上界；含无法静态限定的动态指令时拒绝，
    // 而不是给出一个“看起来有界、实际没有”的模块（LFS-1 §4.4.2）。
    let is_bounded_lazy = match cfg.policy {
      Policy::BoundedLazy => true
      Policy::Strict => false
    }
    if is_bounded_lazy {
      let ov = fp.max_overrun_fuel()
      if ov < 0 {
        raise @wasm.LfError::Unsupported(
          "bounded-lazy cannot bound dynamic cost in function " + fi.to_string() + "; use strict",
          0,
        )
      }
      if ov > max_overrun {
        max_overrun = ov
      }
    }
    // 5. 重写函数体
    let rewritten = rewrite_func(body, fp, idx, cfg, op_index)
    let entry_check = match cfg.policy {
      // bounded-lazy：函数入口检查必须独立于首段成本（R-02）。首段成本为 0
      // 时规划器不登记分段，入口标记会被零成本前缀吞掉；这里补一条检查点。
      Policy::BoundedLazy =>
        body.instrs.length() > 0 &&
        (fp.segments.length() == 0 || fp.segments[0].start_index > 0)
      Policy::Strict => false
    }
    new_codes.push({ locals: rewritten.locals, instrs: rewritten.instrs })
    // 检查点也是计量点：证书的 `charge_points` 按擦除后片段数计，入口检查
    // 片段同样计入（验证器从模块重算，数量必须一致）。
    total_charge = total_charge + fp.segments.length()
    if entry_check {
      total_charge = total_charge + 1
    }
    if fp.max_segment_cost > max_seg {
      max_seg = fp.max_segment_cost
    }
    fi = fi + 1
  }
  if flat_table > 0 {
    warnings.push(
      "table.grow/fill 按固定权重 100 计费，未随 n 增长（LIM-3）；成本并入所在分段预扣费",
    )
  }
  // FR-13：默认丢弃调试节并告警；保留时告警偏移已失效
  let mut dropped_debug = 0
  for c in m.customs {
    if is_debug_section(c.name) {
      dropped_debug = dropped_debug + 1
    }
  }
  if dropped_debug > 0 {
    if cfg.keep_debug {
      warnings.push("保留了 " + dropped_debug.to_string() + " 个调试节；插桩后其字节偏移已失效")
    } else {
      warnings.push("丢弃了 " + dropped_debug.to_string() + " 个 .debug_* 自定义节（--keep-debug 可保留）")
    }
  }
  // 4/6. 组装新模块
  let out = append_abi(m, idx, cfg, new_codes)
  // P1 证书：先编码无证书版本，再追加 `liwenfuel.cert` 自定义节（LFS-1 §4.9）。
  let base_bytes = @wasm.encode_module(out)
  let orig_sha = @cert.sha256_hex(input)
  // `erased_sha256` 的定义：把计量片段擦除后的模块（即原函数体）与不含证书的
  // 结构节一起编码后的摘要。验证器用同一口径重算（LFS-1 §4.8、§4.9）。
  let erased_sha = @cert.sha256_hex(encode_erased_view(m, out))
  let with_cert = match cfg.cert {
    true => {
      let rs = @cost.ruleset(cm)
      let cert = @cert.Certificate::{
        schema_version: @cert.CERT_SCHEMA_VERSION,
        spec: "LFS-1",
        spec_version: "LFS-1",
        cost_model_id: rs.cost_model_id,
        support_profile: rs.profile_version,
        support_profile_sha256: rs.support_profile_sha256,
        abi_version: rs.abi_version,
        abi_sha256: rs.abi_sha256,
        rule_id: rs.rule_id,
        rule_sha256: rs.rule_sha256,
        dynamic_cost_sha256: rs.dynamic_cost_sha256,
        policy_sha256: rs.policy_sha256,
        ruleset_sha256: rs.ruleset_sha256,
        enforcement: enforcement_name(cfg.policy),
        policy: policy_name(cfg.policy),
        emit: emit_name(cfg.emit),
        start_fuel: cfg.start_fuel,
        max_segment_cost: (max_seg).to_int64(),
        max_overrun_fuel: (max_overrun).to_int64(),
        opcode_coverage: (@wasm.op_table().length()).to_int64(),
        charge_points: (total_charge).to_int64(),
        orig_sha256: orig_sha,
        erased_sha256: erased_sha,
        tool: "liwenfuel@0.5.0",
      }
      let customs : Array[@wasm.Custom] = []
      for c in out.customs {
        if c.name != @cert.CERT_SECTION_NAME {
          customs.push(c)
        }
      }
      customs.push({ name: @cert.CERT_SECTION_NAME, payload: cert.to_bytes() })
      @wasm.encode_module({
        types: out.types,
        imports: out.imports,
        funcs: out.funcs,
        globals: out.globals,
        exports: out.exports,
        start: out.start,
        codes: out.codes,
        passthrough: out.passthrough,
        customs,
      })
    }
    false => base_bytes
  }
  let bytes = with_cert
  {
    bytes,
    charge_points: total_charge,
    max_segment_cost: max_seg,
    max_overrun_fuel: max_overrun,
    dyn_grow: dyn_grow_n,
    dyn_bulk8: dyn_bulk8_n,
    dyn_bulk1: dyn_bulk1_n,
    flat_table_ops: flat_table,
    warnings,
    input_functions: m.funcs.length(),
    output_bytes: bytes.length(),
  }
}

///|
/// 重写单个函数体：在每个计量点插入片段，在动态指令前插入辅助调用。
fn rewrite_func(
  body : @wasm.FuncBody,
  fp : @plan.FuncPlan,
  idx : Indices,
  cfg : Config,
  op_index : @wasm.OpIndex,
) -> @wasm.FuncBody {
  // 建立「指令下标 -> 片段」映射，键为分段起点下标
  let charge_at : Array[Array[@wasm.Instr]] = Array::make(body.instrs.length(), [])
  let is_lazy = match cfg.policy {
    Policy::BoundedLazy => true
    Policy::Strict => false
  }
  let mut has_entry_segment = false
  for seg in fp.segments {
    if seg.start_index == 0 {
      has_entry_segment = true
    }
    if seg.start_index < body.instrs.length() {
      let off = body.instrs[seg.start_index].offset
      if is_lazy {
        // BoundedLazy：计量点只扣费；在检查点（环头、入口、含调用段）扣费后检查。
        if seg.is_check_point() {
          charge_at[seg.start_index] = eager_fragment(idx, seg.cost, off)
        } else {
          charge_at[seg.start_index] = charge_only_fragment(idx, seg.cost, off)
        }
      } else {
        charge_at[seg.start_index] = eager_fragment(idx, seg.cost, off)
      }
    }
  }
  // 零成本结构前缀会吞掉入口分段（R-02）。bounded-lazy 的入口检查必须存在：
  // 在函数第一条指令前补一条“只检查”的片段（金额 0），不带扣费——
  // 零成本前缀本来就不欠费，缺的是“预算为负时在入口就停”的检查。
  if is_lazy && !has_entry_segment && body.instrs.length() > 0 {
    charge_at[0] = check_only_fragment(idx, body.instrs[0].offset)
  }
  // 建立「指令下标 -> 动态辅助调用」映射。
  // `table.grow` / `table.fill` 虽然也在 `dynamic_sites` 里，但 `dyn_kind()` 对它们
  // 返回 `None`：它们的成本是常数，已由 `segment_cost` 并入本段预扣费，
  // 因此这里不插任何调用（插了会重复计费）。
  let dyn_at : Array[Array[@wasm.Instr]] = Array::make(body.instrs.length(), [])
  for (site, opcode) in fp.dynamic_sites {
    if site < body.instrs.length() {
      let info = op_index.get(opcode)
      match info {
        Some(i) => {
          match i.dyn_kind() {
            Some(kind) => dyn_at[site] = dyn_call(kind, idx, body.instrs[site].offset)
            None => ()
          }
        }
        None => ()
      }
    }
  }
  let new_instrs : Array[@wasm.Instr] = []
  let mut i = 0
  while i < body.instrs.length() {
    for f in dyn_at[i] {
      new_instrs.push(f)
    }
    for f in charge_at[i] {
      new_instrs.push(f)
    }
    new_instrs.push(body.instrs[i])
    i = i + 1
  }
  { locals: body.locals, instrs: new_instrs }
}


///|
/// 擦除 eager 片段：逐位置匹配片段模板，命中则整段略去。
///
/// 供测试与验证器参考用法；正式的擦除逻辑在 verify 包独立实现（ADR-008）。
pub fn erase_eager(instrs : Array[@wasm.Instr]) -> Array[@wasm.Instr] {
  let out : Array[@wasm.Instr] = []
  let mut i = 0
  while i < instrs.length() {
    // 片段是 10 条指令：global.get/i64.const/i64.sub/global.set/global.get/i64.const/i64.lt_s/if/call/end
    if i + 9 < instrs.length() && matches_eager(instrs, i) {
      i = i + 10
    } else {
      out.push(instrs[i])
      i = i + 1
    }
  }
  out
}

///|
/// 判断 `instrs[i..i+10]` 是否构成一个 eager 片段。
fn matches_eager(instrs : Array[@wasm.Instr], i : Int) -> Bool {
  instrs[i].opcode == 0x23 &&
  instrs[i + 1].opcode == 0x42 &&
  instrs[i + 2].opcode == 0x7D &&
  instrs[i + 3].opcode == 0x24 &&
  instrs[i + 4].opcode == 0x23 &&
  instrs[i + 5].opcode == 0x42 &&
  instrs[i + 6].opcode == 0x53 &&
  instrs[i + 7].opcode == 0x04 &&
  instrs[i + 8].opcode == 0x10 &&
  instrs[i + 9].opcode == 0x0B
}


///|
/// 策略的显示名（兼容短标签）。
pub fn policy_name(p : Policy) -> String {
  match p {
    Policy::Strict => "eager"
    Policy::BoundedLazy => "lazy"
  }
}

///|
/// 强制级别的稳定名称（写入证书与报告）：`strict` / `bounded_lazy`。
pub fn enforcement_name(p : Policy) -> String {
  match p {
    Policy::Strict => "strict"
    Policy::BoundedLazy => "bounded_lazy"
  }
}

///|
/// 发射模式的显示名。
pub fn emit_name(e : Emit) -> String {
  match e {
    Emit::Inline => "inline"
    Emit::Call => "call"
  }
}


///|
/// 计算擦除视图：结构节取自插桩后的模块，函数体取自原模块，且不含证书节。
///
/// 用于 `erased_sha256`。验证器在 V4 中用同一口径重算。
fn encode_erased_view(orig : @wasm.Module, instrumented : @wasm.Module) -> Bytes {
  // 原函数恢复为擦除后的版本，ABI 辅助函数保留（它们是结构追加，不是片段）。
  let codes : Array[@wasm.FuncBody] = []
  let mut i = 0
  while i < instrumented.codes.length() {
    if i < orig.codes.length() {
      codes.push(orig.codes[i])
    } else {
      codes.push(instrumented.codes[i])
    }
    i = i + 1
  }
  let customs : Array[@wasm.Custom] = []
  for c in instrumented.customs {
    if c.name != @cert.CERT_SECTION_NAME {
      customs.push(c)
    }
  }
  @wasm.encode_module({
    types: instrumented.types,
    imports: instrumented.imports,
    funcs: instrumented.funcs,
    globals: instrumented.globals,
    exports: instrumented.exports,
    start: instrumented.start,
    codes,
    passthrough: instrumented.passthrough,
    customs,
  })
}
