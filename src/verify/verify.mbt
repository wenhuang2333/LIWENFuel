///|
/// 验证配置。
pub(all) struct VerifyConfig {
  /// 是否要求扣费额恰好等于分段成本（`--exact`）
  exact : Bool
  /// 成本模型
  cost : @cost.CostModel
  /// ABI 名称前缀
  prefix : String
  /// 是否检查 lazy 检查点（P1）
  check_lazy : Bool
  /// 是否检查检查点完整性（strict 的“每段都要有检查”）。lazy 的 VF-204 也用它。
  check_points : Bool
}

///|
/// 默认配置：接受多扣，使用内建成本表，前缀 `__lf_`。
pub fn VerifyConfig::default() -> VerifyConfig {
  {
    exact: false,
    cost: @cost.default_cost_model(),
    prefix: "__lf_",
    check_lazy: false,
    check_points: true,
  }
}

///|
/// 独立验证一个插桩模块（LFS-1 §4.8）。
///
/// - **V1** ABI 与模板
/// - **V2** 覆盖与记账
/// - **V3** 擦除等价（提供原模块时做完整比较，否则输出 `erased_sha256`）
///
/// 验证器**不信任**证书，也不依赖 plan / instrument 包（红线 4、ADR-008）。
pub fn verify(
  instrumented : Bytes,
  original : Bytes?,
  cfg : VerifyConfig,
) -> VerifyReport {
  let violations : Array[Violation] = []
  let m = @wasm.decode_module(instrumented) catch {
    err => {
      violations.push({
        code: "VF-101",
        func: -1,
        offset: err.offset(),
        message: err.describe(),
      })
      return {
        ok: false,
        verification_level: "structural",
        violations,
        functions_checked: 0,
        charge_points: 0,
        max_segment_cost: 0,
        has_original: original is Some(_),
        erased_sha256: "",
      }
    }
  }
  // 识别 ABI（V1）
  let abi = identify_abi(m, cfg.prefix)
  check_v1(m, abi, violations)
  // 强制策略的来源：证书是**被检验的声明**，因此声明了 bounded_lazy 就按
  // bounded_lazy 检查其检查点布置与超额上界，而不是听调用方的命令行默认值。
  // 没有证书时才退回配置（R-04：不能让“验证器不知道策略”变成放过）。
  let declared_lazy = match cert_enforcement(m) {
    Some("bounded_lazy") => true
    Some(_) => false
    None => cfg.check_lazy
  }
  let has_cert = cert_enforcement(m) is Some(_)
  let eff = VerifyConfig::{
    exact: cfg.exact,
    cost: cfg.cost,
    prefix: cfg.prefix,
    check_lazy: declared_lazy,
    check_points: cfg.check_points || has_cert,
  }
  // V2 + V3
  let fuel_global = abi.fuel_global
  let dyn_funcs : Array[Int32] = [abi.dyn_grow, abi.dyn_bulk8, abi.dyn_bulk1]
  let mut total_charges = 0
  let mut max_seg = 0
  let erased_bodies : Array[Array[@wasm.Instr]] = []
  let scans : Array[ScanResult] = []
  let n_orig_funcs = if m.funcs.length() >= 7 {
    m.funcs.length() - 7
  } else {
    0
  }
  // 函数节与代码节必须一一对应；否则下面的按函数扫描会越界或漏扫。
  // 正常模块由解码器保证，这里再挡一次畸形输入（不是“丢一个函数还能过”）。
  if m.funcs.length() != m.codes.length() {
    violations.push({
      code: "VF-101",
      func: -1,
      offset: -1,
      message: "function count " +
      m.funcs.length().to_string() +
      " != code body count " +
      m.codes.length().to_string(),
    })
  }
  let n_imp_f = m.imported_func_count()
  let mut fi = 0
  while fi < n_orig_funcs && fi < m.codes.length() {
    let body = m.codes[fi]
    let scan = scan_function(
      body.instrs,
      cfg.cost,
      n_imp_f,
      fuel_global,
      abi.status_global,
      abi.exhaust_func,
      dyn_funcs,
    )
    check_v2(scan, fi, eff, violations)
    check_dyn_calls(
      scan,
      fi,
      [abi.dyn_grow, abi.dyn_bulk8, abi.dyn_bulk1],
      violations,
    )
    total_charges = total_charges + scan.charges.length()
    if scan.max_segment_cost < 0 {
      max_seg = -1
    } else if max_seg >= 0 && scan.max_segment_cost > max_seg {
      max_seg = scan.max_segment_cost
    }
    erased_bodies.push(scan.erased)
    scans.push(scan)
    fi = fi + 1
  }
  // V3：与提供的原模块逐指令比较
  let mut erased_sha = ""
  match original {
    Some(orig_bytes) => {
      let orig = @wasm.decode_module(orig_bytes) catch {
        err => {
          violations.push({
            code: "VF-301",
            func: -1,
            offset: err.offset(),
            message: "original undecodable: " + err.describe(),
          })
          return {
            ok: false,
            verification_level: "original-bound",
            violations,
            functions_checked: n_orig_funcs,
            charge_points: total_charges,
            max_segment_cost: max_seg,
            has_original: true,
            erased_sha256: "",
          }
        }
      }
      check_v3(orig, m, erased_bodies, abi, violations)
      // 擦除后的模块编码并取摘要，供外部比对（LFS-1 §4.8）
      erased_sha = @cert.sha256_hex(encode_erased(m, erased_bodies))
    }
    None => {
      // 未提供原模块：仍必须执行客体 ABI 隔离检查（VF-302）并输出擦除摘要
      check_abi_isolation(erased_bodies, abi, violations)
      erased_sha = @cert.sha256_hex(encode_erased(m, erased_bodies))
    }
  }
  // V5：独立重算 bounded-lazy 的超额上界（R-04）。
  // 口径取自配置：`check_lazy` 为真时按“只检查检查点”计算，否则每段都是检查点。
  let recomputed_overrun = recompute_max_overrun(scans, eff.check_lazy)
  // V4：证书绑定
  check_v4(
    m,
    original,
    cfg.cost,
    abi.fuel_global,
    erased_sha,
    total_charges,
    max_seg,
    recomputed_overrun,
    violations,
  )
  let level = match original {
    Some(_) => "original-bound"
    None => "structural"
  }
  {
    ok: violations.length() == 0,
    verification_level: level,
    violations,
    functions_checked: n_orig_funcs,
    charge_points: total_charges,
    max_segment_cost: max_seg,
    has_original: original is Some(_),
    erased_sha256: erased_sha,
  }
}

///|
/// 读取证书声明的强制策略，作为**检查口径的来源**。
///
/// 证书本身仍不被信任：这里只取 `enforcement` 字段决定“按哪种策略检查”，
/// 其余字段由 V4 逐项重算比对。证书畸形时返回 `None`，由 V4 报错。
fn cert_enforcement(m : @wasm.Module) -> String? {
  let mut found : Bytes? = None
  for c in m.customs {
    if c.name == @cert.CERT_SECTION_NAME {
      if found is Some(_) {
        return None
      }
      found = Some(c.payload)
    }
  }
  match found {
    Some(payload) =>
      match @cert.parse_certificate(payload) {
        Some(cert) => Some(cert.enforcement)
        None => None
      }
    None => None
  }
}

///|
/// 把模块的原始函数体替换为擦除后的版本并编码，用于计算 `erased_sha256`。
///
/// 只用于摘要，不写出文件。
fn encode_erased(
  m : @wasm.Module,
  erased_bodies : Array[Array[@wasm.Instr]],
) -> Bytes {
  let codes : Array[@wasm.FuncBody] = []
  let mut i = 0
  while i < m.codes.length() {
    if i < erased_bodies.length() {
      codes.push({ locals: m.codes[i].locals, instrs: erased_bodies[i], })
    } else {
      codes.push(m.codes[i])
    }
    i = i + 1
  }
  // 证书节不参与摘要：instrument 在追加证书前计算 `erased_sha256`，
  // 因此这里也必须剔除证书节后编码。
  let customs : Array[@wasm.Custom] = []
  for c in m.customs {
    if c.name != @cert.CERT_SECTION_NAME {
      customs.push(c)
    }
  }
  @wasm.encode_module({
    types: m.types,
    imports: m.imports,
    funcs: m.funcs,
    globals: m.globals,
    exports: m.exports,
    start: m.start,
    codes,
    passthrough: m.passthrough,
    customs,
  })
}
