///|
/// 每个函数的覆盖证据（Coverage Proof v1 的检查器材料）。
///
/// 这里的字段全部由**验证器自己的平铺扫描**重算，不读取插桩计划，也不信任
/// 收据里的汇总值。摘要是覆盖见证的规范编码：
///
/// - 分段行：`start:length:cost:loop:entry:call\n`
/// - 扣费行：`pos:amount:check\n`
///
/// `loop` / `entry` / `check` 只取 `0` 或 `1`。行序即扫描顺序，不排序，
/// 因为顺序本身也是见证的一部分。
pub(all) struct FunctionCoverage {
  /// 原函数索引（0 起）
  func : Int32
  /// 擦除后指令条数
  erased_instructions : Int32
  /// 重新切分得到的分段数
  segments : Int32
  /// 扣费记录数
  charges : Int32
  /// 扣费总额
  charge_total : Int64
  /// 最大分段成本
  max_segment_cost : Int32
  /// 动态辅助调用数
  dynamic_calls : Int32
  /// 动态成本指令数
  dynamic_sites : Int32
  /// 分段见证摘要
  segments_sha256 : String
  /// 扣费见证摘要
  charges_sha256 : String
  /// 动态调用与动态指令的见证摘要
  dynamic_sha256 : String
}

///|
/// 从插桩模块独立重算每个原函数的覆盖证据。
///
/// 与 `verify` 使用同一套解码器、成本表和扫描器；这三项是共享的可信计算基，
/// 调用方必须在证明对象的 `checker.shared_tcb` 中声明。返回 `None` 表示模块
/// 无法解码；其余结构问题由 `verify` 报违规。
pub fn coverage_evidence(
  instrumented : Bytes,
  cfg : VerifyConfig,
) -> Array[FunctionCoverage]? {
  let m = @wasm.decode_module(instrumented) catch { _ => return None }
  let abi = identify_abi(m, cfg.prefix)
  let n_orig_funcs = if m.funcs.length() >= 7 {
    m.funcs.length() - 7
  } else {
    0
  }
  let n_imp_f = m.imported_func_count()
  let dyn_funcs : Array[Int32] = [abi.dyn_grow, abi.dyn_bulk8, abi.dyn_bulk1]
  let out : Array[FunctionCoverage] = []
  let mut fi = 0
  while fi < n_orig_funcs && fi < m.codes.length() {
    let scan = scan_function(
      m.codes[fi].instrs,
      cfg.cost,
      n_imp_f,
      abi.fuel_global,
      abi.status_global,
      abi.exhaust_func,
      dyn_funcs,
    )
    let mut total = 0L
    for c in scan.charges {
      total = total + c.amount
    }
    out.push({
      func: fi,
      erased_instructions: scan.erased.length(),
      segments: scan.segments.length(),
      charges: scan.charges.length(),
      charge_total: total,
      max_segment_cost: scan.max_segment_cost,
      dynamic_calls: scan.dyn_calls.length(),
      dynamic_sites: scan.dyn_sites.length(),
      segments_sha256: segments_digest(scan),
      charges_sha256: charges_digest(scan),
      dynamic_sha256: dynamic_digest(scan),
    })
    fi = fi + 1
  }
  Some(out)
}

///|
/// 分段见证的规范文本摘要。
fn segments_digest(scan : ScanResult) -> String {
  let b = StringBuilder()
  for s in scan.segments {
    b.write_string(s.start.to_string())
    b.write_char(':')
    b.write_string(s.length.to_string())
    b.write_char(':')
    b.write_string(s.cost.to_string())
    b.write_char(':')
    b.write_string(if s.is_loop_head { "1" } else { "0" })
    b.write_char(':')
    b.write_string(if s.is_entry { "1" } else { "0" })
    b.write_char(':')
    b.write_string(s.call_target.to_string())
    b.write_char('\n')
  }
  @cert.sha256_hex(@utf8.encode(b.to_string()))
}

///|
/// 动态调用与动态成本指令的规范文本摘要。
///
/// - 辅助调用：`call:<pos>:<target>\n`
/// - 动态指令：`site:<pos>:<opcode>\n`
///
/// 两组记录按扫描顺序写入；调用记录在前，站点记录在后。
fn dynamic_digest(scan : ScanResult) -> String {
  let b = StringBuilder()
  for (pos, target) in scan.dyn_calls {
    b.write_string("call:")
    b.write_string(pos.to_string())
    b.write_char(':')
    b.write_string(target.to_string())
    b.write_char('\n')
  }
  for (pos, opcode) in scan.dyn_sites {
    b.write_string("site:")
    b.write_string(pos.to_string())
    b.write_char(':')
    b.write_string(opcode.to_string())
    b.write_char('\n')
  }
  @cert.sha256_hex(@utf8.encode(b.to_string()))
}

///|
/// 扣费见证的规范文本摘要。
fn charges_digest(scan : ScanResult) -> String {
  let b = StringBuilder()
  for c in scan.charges {
    b.write_string(c.pos.to_string())
    b.write_char(':')
    b.write_string(c.amount.to_string())
    b.write_char(':')
    b.write_string(if c.has_check { "1" } else { "0" })
    b.write_char('\n')
  }
  @cert.sha256_hex(@utf8.encode(b.to_string()))
}
