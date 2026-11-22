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
}

///|
/// 默认配置：接受多扣，使用内建成本表，前缀 `__lf_`。
pub fn VerifyConfig::default() -> VerifyConfig {
  {
    exact: false,
    cost: @cost.default_cost_model(),
    prefix: "__lf_",
    check_lazy: false,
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
      violations.push({ code: err.code(), func: -1, offset: err.offset(), message: err.describe() })
      return {
        ok: false,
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
  // V2 + V3
  let fuel_global = abi.fuel_global
  let dyn_funcs : Array[Int] = [abi.dyn_grow, abi.dyn_bulk8, abi.dyn_bulk1]
  let mut total_charges = 0
  let mut max_seg = 0
  let erased_bodies : Array[Array[@wasm.Instr]] = []
  let n_orig_funcs = m.funcs.length() - 7
  let n_imp_f = m.imported_func_count()
  let mut fi = 0
  while fi < n_orig_funcs {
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
    check_v2(scan, fi, cfg, violations)
    total_charges = total_charges + scan.charges.length()
    if scan.max_segment_cost > max_seg {
      max_seg = scan.max_segment_cost
    }
    erased_bodies.push(scan.erased)
    fi = fi + 1
  }
  // V3：与提供的原模块逐指令比较
  let mut erased_sha = ""
  match original {
    Some(orig_bytes) => {
      let orig = @wasm.decode_module(orig_bytes) catch {
        err => {
          violations.push({ code: "VF-301", func: -1, offset: err.offset(), message: "original undecodable: " + err.describe() })
          return {
            ok: false,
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
      erased_sha = @wasm.empty_sha256()
    }
    None => {
      erased_sha = @wasm.empty_sha256()
    }
  }
  {
    ok: violations.length() == 0,
    violations,
    functions_checked: n_orig_funcs,
    charge_points: total_charges,
    max_segment_cost: max_seg,
    has_original: original is Some(_),
    erased_sha256: erased_sha,
  }
}
