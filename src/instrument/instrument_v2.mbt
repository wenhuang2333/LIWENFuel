///|
/// LFS-2 六 Pass 统一插桩器（Doc 02 §3、Doc 03 §3、Doc 04、Doc 06、Doc 07）。
///
/// 规范组合序（ADR-103）：
/// `Capability -> NaN -> Mem/Table Quota -> Stack Depth -> Fuel+Opt -> Trace`。
///
/// ## 统一的 ABI v2 尾部布局（`src/verify_v2` 的 V1 必须逐项匹配）
///
/// 所有新增项都追加在原索引空间末尾。**全局**按下列固定顺序追加，
/// 未启用的维度不占位：
///
/// 1. Fuel 启用：`G_FUEL : mut i64 = start_fuel`
/// 2. Fuel 启用、或任一策略 Trap 维度启用：`G_STATUS : mut i32 = 0`
/// 3. Stack：`G_DEPTH : mut i32 = 0`、`G_DEPTH_MAX : mut i32 = max_limit`
/// 4. Mem：`G_MEM_CAP : mut i32 = max_pages`
/// 5. Table：`G_TBL_CAP : mut i32 = max_elems`
/// 6. Trace Digest：`G_TRACE_HASH : mut i64 = TRACE_HASH_INIT`、
///    `G_TRACE_EDGES : mut i64 = 0`
///
/// **函数**追加顺序（每一组内部也固定）：
///
/// 1. `$__lf_canon_f32`、`$__lf_canon_f64`
/// 2. `$__lf_mem_grow_guard`
/// 3. `$__lf_tbl_grow_guard`（按表索引升序，每个表一个）
/// 4. `$__lf_status_reset`
/// 5. `$__lf_depth_get`、`$__lf_depth_limit_set`
/// 6. `$__lf_mem_cap_set`、`$__lf_tbl_cap_set`
/// 7. Fuel：`$__lf_dyn_grow`、`$__lf_dyn_bulk8`、`$__lf_dyn_bulk1`、
///    `$__lf_dyn_table`、`$__lf_dyn_table_fill`、`$__lf_exhaust`、
///    `$__lf_fuel_get`、`$__lf_fuel_set`、`$__lf_status`
/// 8. Trace Digest：`$__lf_trace_get`、`$__lf_trace_edges_get`、
///    `$__lf_trace_reset`
///
/// **导出**按 Doc 02 §3.3 的顺序追加：Fuel 三件套、`__lf_status_reset`、
/// Stack 两件套、Mem/Table cap setter、Trace 三件套。
///
/// ## 动态成本与 Pass 3 的交互（关键）
///
/// Pass 3 把 `memory.grow 0` 替换为 `call $__lf_mem_grow_guard`。为了让
/// `memory.grow` 仍按 `200 + 8192*Δ` 计费，`$__lf_mem_grow_guard` 在真正的
/// `memory.grow 0` 之前调用 `$__lf_dyn_grow`（当 Fuel 启用时）。表守卫同理：
/// `$__lf_tbl_grow_guard` 在 `table.grow` 之前调用 `$__lf_dyn_table` 预扣
/// 固定 100。这样客体函数体里永远不出现 Quota + Dynamic 混合片段，
/// 全部动态收费都封装在尾部辅助函数中。

///|
/// LFS-2 插桩错误。
pub(all) suberror InstrumentV2Error {
  /// 输入不是合法 Wasm
  DecodeFailed(String)
  /// Pass 1 / 静态配额拒绝
  PolicyFailed(String)
  /// 新增 ABI 导出名与原模块冲突
  ExportCollision(String)
  /// 当前实现不支持的特性
  Unsupported(String)
}

///|
/// 错误的稳定短码。
pub fn InstrumentV2Error::code(self : InstrumentV2Error) -> String {
  match self {
    InstrumentV2Error::DecodeFailed(_) => "LF-V201"
    InstrumentV2Error::PolicyFailed(_) => "LF-V202"
    InstrumentV2Error::ExportCollision(_) => "LF-V203"
    InstrumentV2Error::Unsupported(_) => "LF-V204"
  }
}

///|
/// 人类可读描述。
pub fn InstrumentV2Error::describe(self : InstrumentV2Error) -> String {
  self.code() +
  " " +
  (match self {
    InstrumentV2Error::DecodeFailed(m) => m
    InstrumentV2Error::PolicyFailed(m) => m
    InstrumentV2Error::ExportCollision(m) => m
    InstrumentV2Error::Unsupported(m) => m
  })
}

///|
/// LFS-2 插桩配置。默认与 `PolicySpec` 的语义一致。
pub(all) struct InstrumentV2Config {
  /// 保留 `.debug_*` 自定义节
  keep_debug : Bool
  /// 严格 Trap 侧效应守恒（`slack > 0` 且区域有外部写副作用时拒绝合并）
  strict_exact_trap : Bool
  /// 追加 `liwenfuel.cert.v2` 自定义节
  emit_cert : Bool
}

///|
/// 默认配置。
pub fn InstrumentV2Config::default() -> InstrumentV2Config {
  { keep_debug: false, strict_exact_trap: false, emit_cert: true, }
}

///|
/// 各维度统计。
pub(all) struct InstrumentV2Stats {
  /// 未优化时 pre-Fuel 函数体的 LFS-1 计费点数量
  orig_charge_points : Int32
  /// 优化后实际插入的计费点数量
  opt_charge_points : Int32
  /// 登记的合并区域数量
  coalesced_regions : Int32
  /// 消除栈守卫的叶函数数量
  elided_leaf_funcs : Int32
  /// 消除 NaN 规范化的站点数量
  elided_nan_sites : Int32
  /// 实际插入的 NaN 规范化调用数量
  nan_inserts : Int32
  /// `memory.grow` 重写数量
  mem_rewrites : Int32
  /// `table.grow` 重写数量
  tbl_rewrites : Int32
  /// 施加栈守卫的函数数量
  stack_guarded : Int32
  /// 注入的追踪片段数量
  trace_sites : Int32
  /// 输入字节数
  input_bytes : Int32
  /// 输出字节数
  output_bytes : Int32
}

///|
/// 单函数的优化与计费明细，供浏览器端 Studio 逐函数可视化。
///
/// `points` 与 `CoalesceRegion` 使用同一 **pre-Fuel 函数体** 下标空间
/// （Pass 5 运行前），与 `verify_v2` 的擦除索引一致。
pub(all) struct FunctionV2Stats {
  /// 函数绝对索引（导入函数在前）
  func_index : Int32
  /// 未优化时 LFS-1 基础计费点数量
  base_charge_points : Int32
  /// 优化后计费点数量
  opt_charge_points : Int32
  /// 本函数最大单点金额
  max_segment_cost : Int64
  /// 合并区域数量
  coalesced_regions : Int32
  /// 消除的 NaN 规范化站点数量
  elided_nan_sites : Int32
  /// 是否消除叶函数栈守卫
  elided_leaf : Bool
  /// 计费点（`instr_idx` 升序）
  points : Array[@opt.FuelPoint]
}

///|
/// LFS-2 插桩结果。
pub(all) struct InstrumentV2Result {
  /// 治理、优化、计量、追踪后的模块字节（含 `liwenfuel.cert.v2`）
  bytes : Bytes
  /// `cert-v2`
  cert : @cert.CertificateV2
  /// 优化见证
  witness : @cert.OptWitness
  /// Pass 1 能力审计
  capability_audit : @policy.CapabilityAuditResult
  /// DigestMode 的边元数据
  trace_edges : Array[@trace.TraceEdgeMeta]
  /// EdgeBitmapMode 的边表
  edge_table : @trace.EdgeTable?
  /// 统计
  stats : InstrumentV2Stats
  /// 逐函数明细（顺序与代码节一致）
  functions : Array[FunctionV2Stats]
}

///|
/// 构造一条无立即数指令。
fn v2_op(opcode : Int32) -> @wasm.Instr {
  { opcode, name: @wasm.opcode_name(opcode), imm: @wasm.Imm::None, offset: -1, }
}

///|
/// 构造一条带索引立即数的指令。
fn v2_idx(opcode : Int32, i : Int32) -> @wasm.Instr {
  {
    opcode,
    name: @wasm.opcode_name(opcode),
    imm: @wasm.Imm::Idx(i),
    offset: -1,
  }
}

///|
/// 构造一条 `i32.const`。
fn v2_i32(v : Int32) -> @wasm.Instr {
  { opcode: 0x41, name: "i32.const", imm: @wasm.Imm::I32(v), offset: -1, }
}

///|
/// 构造一条 `i64.const`。
fn v2_i64(v : Int64) -> @wasm.Instr {
  { opcode: 0x42, name: "i64.const", imm: @wasm.Imm::I64(v), offset: -1, }
}

///|
/// 构造一条 `if (void)`。
fn v2_if_void() -> @wasm.Instr {
  { opcode: 0x04, name: "if", imm: @wasm.Imm::BlockType(b'\x40'), offset: -1, }
}

///|
/// 构造一条 `end`。
fn v2_end() -> @wasm.Instr {
  v2_op(0x0B)
}

///|
/// 构造一个 i64 可变全局条目。
fn v2_i64_global(init : Int64) -> Bytes {
  let out : Array[Byte] = [0x7E, 0x01, 0x42]
  for b in @wasm.encode_sleb64(init).to_array() {
    out.push(b)
  }
  out.push(0x0B)
  Bytes::from_array(out)
}

///|
/// `(i32) -> (i32)` 内存守卫；Fuel 启用时先调用 dyn_grow 计费再做配额检查（CM-14.1）。
fn build_mem_guard_v2(
  g_mem_cap : Int32,
  g_status : Int32,
  action : @cost.QuotaExceedAction,
  dyn_grow_fn : Int32,
) -> @wasm.FuncBody {
  let instrs : Array[@wasm.Instr] = []
  if dyn_grow_fn >= 0 {
    instrs.push(v2_idx(0x20, 0))
    instrs.push(v2_idx(0x10, dyn_grow_fn))
    instrs.push(v2_op(0x1A)) // drop
  }
  instrs.push({
    opcode: 0x3F,
    name: "memory.size",
    imm: @wasm.Imm::U32(0),
    offset: -1,
  })
  instrs.push(v2_op(0xAD)) // i64.extend_i32_u
  instrs.push(v2_idx(0x20, 0))
  instrs.push(v2_op(0xAD))
  instrs.push(v2_op(0x7C)) // i64.add
  instrs.push(v2_idx(0x23, g_mem_cap))
  instrs.push(v2_op(0xAD))
  instrs.push(v2_op(0x56)) // i64.gt_u
  instrs.push(v2_if_void())
  match action {
    @cost.QuotaExceedAction::TrapStatus => {
      instrs.push(v2_i32(3))
      instrs.push(v2_idx(0x24, g_status))
      instrs.push(v2_op(0x00)) // unreachable
    }
    @cost.QuotaExceedAction::ReturnNegOne => {
      instrs.push(v2_i32(-1))
      instrs.push(v2_op(0x0F)) // return
    }
  }
  instrs.push(v2_end())
  instrs.push(v2_idx(0x20, 0))
  instrs.push({
    opcode: 0x40,
    name: "memory.grow",
    imm: @wasm.Imm::U32(0),
    offset: -1,
  })
  instrs.push(v2_end())
  { locals: [], instrs, }
}

///|
/// `(reftype, i32) -> (i32)` 表守卫；Fuel 启用时先调用 dyn_table 预扣 100 再做配额检查（CM-14.1）。
fn build_tbl_guard_v2(
  table_idx : Int32,
  g_tbl_cap : Int32,
  g_status : Int32,
  action : @cost.QuotaExceedAction,
  dyn_table_fn : Int32,
) -> @wasm.FuncBody {
  let instrs : Array[@wasm.Instr] = []
  if dyn_table_fn >= 0 {
    instrs.push(v2_idx(0x10, dyn_table_fn))
  }
  instrs.push({
    opcode: 0xFC10,
    name: "table.size",
    imm: @wasm.Imm::Idx(table_idx),
    offset: -1,
  })
  instrs.push(v2_op(0xAD))
  instrs.push(v2_idx(0x20, 1))
  instrs.push(v2_op(0xAD))
  instrs.push(v2_op(0x7C))
  instrs.push(v2_idx(0x23, g_tbl_cap))
  instrs.push(v2_op(0xAD))
  instrs.push(v2_op(0x56))
  instrs.push(v2_if_void())
  match action {
    @cost.QuotaExceedAction::TrapStatus => {
      instrs.push(v2_i32(4))
      instrs.push(v2_idx(0x24, g_status))
      instrs.push(v2_op(0x00))
    }
    @cost.QuotaExceedAction::ReturnNegOne => {
      instrs.push(v2_i32(-1))
      instrs.push(v2_op(0x0F))
    }
  }
  instrs.push(v2_end())
  instrs.push(v2_idx(0x20, 0))
  instrs.push(v2_idx(0x20, 1))
  instrs.push({
    opcode: 0xFC0F,
    name: "table.grow",
    imm: @wasm.Imm::Idx(table_idx),
    offset: -1,
  })
  instrs.push(v2_end())
  { locals: [], instrs, }
}

///|
/// `() -> ()`：`G_FUEL -= 100` 并检查；表 `table.grow` 固定成本的辅助函数。
fn build_dyn_table_v2(g_fuel : Int32, f_exhaust : Int32) -> @wasm.FuncBody {
  {
    locals: [],
    instrs: [
      v2_idx(0x23, g_fuel),
      v2_i64(@cost.TABLE_FIXED_COST.to_int64()),
      v2_op(0x7D), // i64.sub
      v2_idx(0x24, g_fuel),
      v2_idx(0x23, g_fuel),
      v2_i64(0L),
      v2_op(0x53), // i64.lt_s
      v2_if_void(),
      v2_idx(0x10, f_exhaust),
      v2_end(),
      v2_end(),
    ],
  }
}

///|
/// `(i32) -> (i32)`：`G_FUEL -= n * TABLE_FILL_PER_ELEMENT` 并检查；
/// LFS-2 `table.fill`（`0xFC11`）动态元素计费辅助函数（ER-01 / TR-05）。
/// 固定基价 `TABLE_FIXED_COST = 100` 仍由分段静态成本计入，合计 `100 + n`。
fn build_dyn_table_fill_v2(g_fuel : Int32, f_exhaust : Int32) -> @wasm.FuncBody {
  {
    locals: [],
    instrs: [
      v2_idx(0x23, g_fuel),
      v2_idx(0x20, 0),
      v2_op(0xAD), // i64.extend_i32_u
      v2_i64(@cost.TABLE_FILL_PER_ELEMENT.to_int64()),
      v2_op(0x7E), // i64.mul
      v2_op(0x7D), // i64.sub
      v2_idx(0x24, g_fuel),
      v2_idx(0x23, g_fuel),
      v2_i64(0L),
      v2_op(0x53), // i64.lt_s
      v2_if_void(),
      v2_idx(0x10, f_exhaust),
      v2_end(),
      v2_idx(0x20, 0),
      v2_end(),
    ],
  }
}

///|
/// 取表元素引用类型的原始编码（与 `src/policy` 的口径一致）。
fn table_reftype_v2(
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
/// 动态指令的辅助函数种类：`0=Grow, 1=Bulk8, 2=Bulk1, 3=TableFill, -1=none`。
fn dyn_kind_v2(opcode : Int32) -> Int32 {
  if opcode == 0x40 {
    0
  } else if opcode == 0xFC0A || opcode == 0xFC0B {
    1
  } else if opcode == 0xFC08 || opcode == 0xFC0C || opcode == 0xFC0E {
    2
  } else if opcode == 0xFC11 {
    3
  } else {
    -1
  }
}

///|
/// 共享内存检查结果：区分合法无共享内存、存在共享内存与畸形内存节。
priv enum SharedMemCheck {
  NoShared
  HasShared
  Malformed(String)
}

///|
/// 检查模块是否存在 shared 线性内存（limits flags bit 1，threads 提案）。
/// GC 结构检查器需按向量接受 `shared_with_max`（`gc_profile_test.py`），
/// 因此 fail-closed 拒绝放在计量/执行插桩入口；畸形内存节单独报告解码失败。
fn has_shared_memory(mod : @wasm.Module) -> SharedMemCheck {
  for imp in mod.imports {
    if imp.kind == 0x02 &&
      imp.desc.length() > 0 &&
      (imp.desc[0].to_int() & 0x02) != 0 {
      return SharedMemCheck::HasShared
    }
  }
  for (id, payload) in mod.passthrough {
    if id == @wasm.SEC_MEMORY {
      let r = @wasm.Reader::new(payload)
      let n = @wasm.u32_index(@wasm.read_uleb32(r)) catch {
        _ => return SharedMemCheck::Malformed("bad memory section count")
      }
      let mut i = 0
      while i < n {
        let flags = r.read_byte().to_int() catch {
            _ =>
              return SharedMemCheck::Malformed("truncated memory limits flags")
          }
        if (flags & 0x02) != 0 {
          return SharedMemCheck::HasShared
        }
        let _ = @wasm.read_uleb32(r) catch {
          _ => return SharedMemCheck::Malformed("bad memory limits min")
        }
        if (flags & 0x01) != 0 {
          let _ = @wasm.read_uleb32(r) catch {
            _ => return SharedMemCheck::Malformed("bad memory limits max")
          }
        }
        i = i + 1
      }
    }
  }
  SharedMemCheck::NoShared
}

///|

///|
/// 校验仅在计量/执行阶段 fail-closed 的语义条件（保留 `decode_module` 对
/// `vector-pack-v1.json` 与 `gc_profile_test.py` 的结构兼容）：
/// 重复导出名、以及内存/表的无符号 `min > max`。
fn validate_metering_semantics(mod : @wasm.Module) -> String? {
  let seen : Map[String, Bool] = Map([])
  for e in mod.exports {
    if seen.contains(e.name) {
      return Some("duplicate export name: " + e.name)
    }
    seen[e.name] = true
  }
  for imp in mod.imports {
    if imp.kind == 0x02 {
      let r = @wasm.Reader::new(imp.desc)
      let flags = r.read_byte().to_int() catch {
          _ => return Some("bad imported memory limits")
        }
      let min_u = @wasm.read_uleb32(r) catch {
        _ => return Some("bad imported memory limits")
      }
      if (flags & 0x01) != 0 {
        let max_u = @wasm.read_uleb32(r) catch {
          _ => return Some("bad imported memory limits")
        }
        if min_u > max_u {
          return Some("limits min exceeds max")
        }
      }
    } else if imp.kind == 0x01 {
      let r = @wasm.Reader::new(imp.desc)
      let rt = r.read_byte().to_int() catch {
          _ => return Some("bad imported table limits")
        }
      if rt == 0x63 || rt == 0x64 {
        let _ = @wasm.read_heaptype_imm(r) catch {
          _ => return Some("bad imported table limits")
        }
      }
      let flags = r.read_byte().to_int() catch {
          _ => return Some("bad imported table limits")
        }
      let min_u = @wasm.read_uleb32(r) catch {
        _ => return Some("bad imported table limits")
      }
      if flags == 1 {
        let max_u = @wasm.read_uleb32(r) catch {
          _ => return Some("bad imported table limits")
        }
        if min_u > max_u {
          return Some("table limits min exceeds max")
        }
      }
    }
  }
  for (id, payload) in mod.passthrough {
    if id == @wasm.SEC_MEMORY {
      let r = @wasm.Reader::new(payload)
      let n = @wasm.u32_index(@wasm.read_uleb32(r)) catch {
        _ => return Some("bad memory limits")
      }
      let mut i = 0
      while i < n {
        let flags = r.read_byte().to_int() catch {
            _ => return Some("bad memory limits")
          }
        let min_u = @wasm.read_uleb32(r) catch {
          _ => return Some("bad memory limits")
        }
        if (flags & 0x01) != 0 {
          let max_u = @wasm.read_uleb32(r) catch {
            _ => return Some("bad memory limits")
          }
          if min_u > max_u {
            return Some("limits min exceeds max")
          }
        }
        i = i + 1
      }
    } else if id == @wasm.SEC_TABLE {
      let r = @wasm.Reader::new(payload)
      let n = @wasm.u32_index(@wasm.read_uleb32(r)) catch {
        _ => return Some("bad table limits")
      }
      let mut i = 0
      while i < n {
        let first = r.read_byte().to_int() catch {
            _ => return Some("bad table limits")
          }
        let mut has_init = false
        let rt = if first == 0x40 {
          has_init = true
          let _ = r.read_byte() catch { _ => return Some("bad table limits") }
          r.read_byte().to_int() catch {
            _ => return Some("bad table limits")
          }
        } else {
          first
        }
        if rt == 0x63 || rt == 0x64 {
          let _ = @wasm.read_heaptype_imm(r) catch {
            _ => return Some("bad table limits")
          }
        }
        let flags = r.read_byte().to_int() catch {
            _ => return Some("bad table limits")
          }
        let min_u = @wasm.read_uleb32(r) catch {
          _ => return Some("bad table limits")
        }
        if flags == 1 {
          let max_u = @wasm.read_uleb32(r) catch {
            _ => return Some("bad table limits")
          }
          if min_u > max_u {
            return Some("table limits min exceeds max")
          }
        }
        if has_init {
          @wasm.skip_const_expr(r) catch {
            _ => return Some("bad table init expr")
          }
        }
        i = i + 1
      }
    }
  }
  None
}

///|
/// 扫描原始定义函数体，判断是否包含 `table.fill`（`0xFC11`）。
fn has_table_fill_v2(mod : @wasm.Module) -> Bool {
  for body in mod.codes {
    for ins in body.instrs {
      if ins.opcode == 0xFC11 {
        return true
      }
    }
  }
  false
}

///|
/// 把 `memory` 节的每个定义内存初始页数 +1，为位图追踪保留一页。
fn extend_memory_one_page(payload : Bytes) -> Bytes raise @wasm.LfError {
  let r = @wasm.Reader::new(payload)
  let n = @wasm.u32_index(@wasm.read_uleb32(r))
  let out : Array[Byte] = []
  @policy.push_uleb_bytes(out, n)
  let mut i = 0
  while i < n {
    let off = r.offset()
    let flags = r.read_byte().to_int()
    if (flags & 0x04) != 0 {
      raise @wasm.LfError::Unsupported("memory64", off)
    }
    if flags > 7 {
      raise @wasm.LfError::Unsupported(
        "unsupported limits flags " + flags.to_string(),
        off,
      )
    }
    let has_max = (flags & 0x01) != 0
    let min_u = @wasm.read_uleb32(r)
    if min_u >= 32768U {
      raise @wasm.LfError::LimitExceeded(
        "bitmap trace requires initial memory < 32768 pages",
      )
    }
    let min = min_u.reinterpret_as_int()
    let max = if has_max {
      let max_u = @wasm.read_uleb32(r)
      if max_u < min_u {
        raise @wasm.LfError::Malformed("memory limits min exceeds max", off)
      }
      if max_u >= 65536U {
        raise @wasm.LfError::LimitExceeded(
          "cannot extend memory beyond 65536 pages",
        )
      }
      Some(max_u.reinterpret_as_int())
    } else {
      None
    }
    out.push(flags.to_byte())
    @policy.push_uleb_bytes(out, min + 1)
    match max {
      Some(m) => @policy.push_uleb_bytes(out, m + 1)
      None => ()
    }
    i = i + 1
  }
  if !r.at_end() {
    raise @wasm.LfError::Malformed(
      "trailing bytes in memory section",
      r.offset(),
    )
  }
  Bytes::from_array(out)
}

///|
/// 统计一个函数体中是否含 A/B 类浮点指令。
fn has_nan_producers(instrs : Array[@wasm.Instr]) -> Bool {
  for ins in instrs {
    if @wasm.needs_nan_canon_f32(ins.opcode) ||
      @wasm.needs_nan_canon_f64(ins.opcode) {
      return true
    }
  }
  false
}

///|
/// 收集 `table.grow` 使用的表索引（升序、去重）。
fn collect_table_sites(mod : @wasm.Module) -> Array[Int32] {
  let sites : Array[Int32] = []
  for body in mod.codes {
    for ins in body.instrs {
      if ins.opcode == 0xFC0F {
        let t = match ins.imm {
          @wasm.Imm::Idx(v) => Some(v)
          @wasm.Imm::U32(v) => Some(v)
          _ => None
        }
        match t {
          Some(v) => if !sites.contains(v) { sites.push(v) }
          None => ()
        }
      }
    }
  }
  sites.sort()
  sites
}

///|
/// 校验 `OptWitness` 中的每个合并区域恰好对应 pre-Fuel 函数体里的一个
/// 结构化区域。这是生产侧的 fail-closed 检查：Phase 3 的 `src/verify_v2`
/// 无法重跑优化器，只能按这些边界做独立复核，因此边界一旦漂移就必须
/// 在签发证书前拒绝。
fn validate_witness_regions(
  instrs : Array[@wasm.Instr],
  regions : Array[@cert.CoalesceRegion],
) -> Unit raise InstrumentV2Error {
  if regions.length() == 0 {
    return
  }
  let tree = @cfg.build_region_tree(instrs)
  for r in regions {
    let mut found = false
    for node in tree.nodes {
      if node.kind == @cfg.RegionKind::Block ||
        node.kind == @cfg.RegionKind::IfThenElse {
        if node.start_idx == r.start_idx && node.end_idx + 1 == r.end_idx {
          found = true
        }
      }
      if node.kind == @cfg.RegionKind::Loop {
        if node.start_idx + 1 == r.start_idx && node.end_idx == r.end_idx {
          found = true
        }
      }
    }
    if !found {
      raise InstrumentV2Error::Unsupported(
        "opt witness region [" +
        r.start_idx.to_string() +
        ", " +
        r.end_idx.to_string() +
        ") is not a structured region",
      )
    }
  }
}

///|
/// 执行六 Pass 插桩。
pub fn instrument_v2(
  orig_bytes : Bytes,
  policy : @cost.PolicyIdentity,
  cost? : @cost.CostModel,
) -> InstrumentV2Result raise InstrumentV2Error {
  instrument_v2_with_config(
    orig_bytes,
    policy,
    InstrumentV2Config::default(),
    cost?,
  )
}

///|
/// 带配置的六 Pass 插桩。
pub fn instrument_v2_with_config(
  orig_bytes : Bytes,
  policy : @cost.PolicyIdentity,
  config : InstrumentV2Config,
  cost? : @cost.CostModel,
) -> InstrumentV2Result raise InstrumentV2Error {
  let mod = try @wasm.decode_module(orig_bytes) catch {
    e => raise InstrumentV2Error::DecodeFailed(e.describe())
  } noraise {
    v => v
  }
  // CM-24: threads/shared memory 在计量插桩入口 fail-closed 拒绝；畸形内存节返回解码错误。
  match has_shared_memory(mod) {
    SharedMemCheck::HasShared =>
      raise InstrumentV2Error::Unsupported("threads (shared memory)")
    SharedMemCheck::Malformed(msg) =>
      raise InstrumentV2Error::DecodeFailed("LF-E001 " + msg)
    SharedMemCheck::NoShared => ()
  }
  match validate_metering_semantics(mod) {
    Some(msg) => raise InstrumentV2Error::DecodeFailed("LF-E001 " + msg)
    None => ()
  }
  let n_imp_f = mod.imported_func_count()
  let n_def = mod.codes.length()
  let n_imp_g = mod.imported_global_count()
  let n_g = mod.global_count()
  // ---- Pass 1: capability gate + static quotas（只读） ----
  let audit = try
    @policy.audit_capability(mod, policy.capability, policy.determinism)
  catch {
    e => raise InstrumentV2Error::PolicyFailed(e.describe())
  } noraise {
    v => v
  }
  try
    @policy.check_static_quotas(mod, policy.memory_quota, policy.table_quota)
  catch {
    e => raise InstrumentV2Error::PolicyFailed(e.describe())
  } noraise {
    _ => ()
  }
  let has_fuel = match policy.fuel {
    Some(_) => true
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
  let canonicalize_nan = match policy.determinism {
    Some(d) => d.canonicalize_nan
    None => false
  }
  let trace_enabled = match policy.trace {
    Some(t) => t.enabled
    None => false
  }
  let trace_mode = match policy.trace {
    Some(t) => t.mode
    None => "digest"
  }
  let has_trace_digest = trace_enabled && trace_mode == "digest"
  let has_trace_bitmap = trace_enabled && trace_mode == "bitmap"
  if trace_enabled && !has_trace_digest && !has_trace_bitmap {
    raise InstrumentV2Error::Unsupported(
      "unknown trace mode '" + trace_mode + "'",
    )
  }
  if has_trace_bitmap && has_mem {
    raise InstrumentV2Error::Unsupported(
      "bitmap trace cannot be combined with memory_quota because the reserved bitmap page overlaps guest linear memory 0; use trace mode 'digest'",
    )
  }
  let needs_status = has_fuel || has_mem || has_tbl || has_stack
  let stack_limit = match policy.stack_depth {
    Some(s) => s.max_limit
    None => 0
  }
  let stack_mode = match policy.stack_depth {
    Some(s) => s.mode
    None => @cost.StackLimitMode::UnitDepth
  }
  let elide_leaf_policy = match policy.stack_depth {
    Some(s) => s.elide_leaf
    None => false
  }
  let opt_leaf = match policy.opt {
    Some(o) => o.leaf_stack_elision
    None => false
  }
  let opt_nan = match policy.opt {
    Some(o) => o.nan_lattice_elision
    None => false
  }
  let max_slack = match policy.opt {
    Some(o) => o.max_coalesce_slack
    None => 0L
  }
  let fuel_policy = policy.fuel
  let start_fuel = match fuel_policy {
    Some(f) => {
      if f.start_fuel < 0L || f.start_fuel > 4611686018427387903L {
        raise InstrumentV2Error::PolicyFailed(
          "start_fuel must be within 0..4611686018427387903",
        )
      }
      if f.max_segment_cost <= 0L {
        raise InstrumentV2Error::PolicyFailed(
          "max_segment_cost must be positive",
        )
      }
      if f.enforcement != "strict" && f.enforcement != "bounded_lazy" {
        raise InstrumentV2Error::Unsupported(
          "unknown fuel enforcement '" + f.enforcement + "'",
        )
      }
      f.start_fuel
    }
    None => 0L
  }
  let is_bounded_lazy = match fuel_policy {
    Some(f) => f.enforcement == "bounded_lazy"
    None => false
  }
  // ---- 扫描 Pass 2/3 站点 ----
  let need_canon = canonicalize_nan &&
    has_nan_producers(flatten_bodies(mod.codes))
  let mut has_mem_grow = false
  for body in mod.codes {
    for ins in body.instrs {
      if ins.opcode == 0x40 {
        let idx = match ins.imm {
          @wasm.Imm::U32(v) => v
          @wasm.Imm::Idx(v) => v
          _ => -1
        }
        if idx != 0 {
          raise InstrumentV2Error::Unsupported("multi-memory memory.grow")
        }
        has_mem_grow = true
      }
    }
  }
  let table_sites = collect_table_sites(mod)
  let has_table_fill = has_table_fill_v2(mod)
  let need_mem_guard = has_mem && has_mem_grow
  let need_tbl_guards = has_tbl && table_sites.length() > 0
  // ---- 栈深权重与叶函数计划 ----
  let weights_abs : Array[Int32] = Array::make(n_imp_f + n_def, 0)
  let mut wi = 0
  while wi < n_def {
    weights_abs[n_imp_f + wi] = @policy.compute_frame_weight(
      mod.codes[wi],
      stack_mode,
    )
    wi = wi + 1
  }
  let elide_leaf = has_stack && elide_leaf_policy && opt_leaf
  let leaf_plan = if elide_leaf {
    @opt.plan_leaf_stack(mod, weights_abs, orig_bytes)
  } else {
    @opt.LeafStackPlan::identity(n_imp_f + n_def, weights_abs)
  }
  // ---- ABI v2 全局索引（固定顺序） ----
  let mut next_g = n_imp_g + n_g
  let new_globals : Array[Bytes] = []
  let mut g_fuel = -1
  let mut g_status = -1
  let mut g_depth = -1
  let mut g_depth_max = -1
  let mut g_mem_cap = -1
  let mut g_tbl_cap = -1
  let mut g_trace_hash = -1
  let mut g_trace_edges = -1
  if has_fuel {
    g_fuel = next_g
    next_g = next_g + 1
    new_globals.push(v2_i64_global(start_fuel))
  }
  if needs_status {
    g_status = next_g
    next_g = next_g + 1
    new_globals.push(@policy.i32_global_entry(0, true))
  }
  if has_stack {
    g_depth = next_g
    next_g = next_g + 1
    new_globals.push(@policy.i32_global_entry(0, true))
    g_depth_max = next_g
    next_g = next_g + 1
    new_globals.push(@policy.i32_global_entry(stack_limit, true))
  }
  if has_mem {
    let m = match policy.memory_quota {
      Some(v) => v
      None => raise InstrumentV2Error::Unsupported("memory quota missing")
    }
    g_mem_cap = next_g
    next_g = next_g + 1
    new_globals.push(@policy.i32_global_entry(m.max_pages, true))
  }
  if has_tbl {
    let t = match policy.table_quota {
      Some(v) => v
      None => raise InstrumentV2Error::Unsupported("table quota missing")
    }
    g_tbl_cap = next_g
    next_g = next_g + 1
    new_globals.push(@policy.i32_global_entry(t.max_elems, true))
  }
  if has_trace_digest {
    g_trace_hash = next_g
    next_g = next_g + 1
    new_globals.push(v2_i64_global(@trace.TRACE_HASH_INIT))
    g_trace_edges = next_g
    next_g = next_g + 1
    new_globals.push(v2_i64_global(0L))
  }
  // ---- ABI v2 函数索引（固定顺序） ----
  let f_base = n_imp_f + n_def
  let mut fp = f_base
  let mut f_canon_f32 = -1
  let mut f_canon_f64 = -1
  if need_canon {
    f_canon_f32 = fp
    fp = fp + 1
    f_canon_f64 = fp
    fp = fp + 1
  }
  let mut f_mem_guard = -1
  if need_mem_guard {
    f_mem_guard = fp
    fp = fp + 1
  }
  let f_tbl_guard : Map[Int32, Int32] = Map([])
  if need_tbl_guards {
    for t in table_sites {
      f_tbl_guard.set(t, fp)
      fp = fp + 1
    }
  }
  let mut f_status_reset = -1
  if needs_status {
    f_status_reset = fp
    fp = fp + 1
  }
  let mut f_depth_get = -1
  let mut f_depth_limit_set = -1
  if has_stack {
    f_depth_get = fp
    fp = fp + 1
    f_depth_limit_set = fp
    fp = fp + 1
  }
  let mut f_mem_cap_set = -1
  if has_mem {
    f_mem_cap_set = fp
    fp = fp + 1
  }
  let mut f_tbl_cap_set = -1
  if has_tbl {
    f_tbl_cap_set = fp
    fp = fp + 1
  }
  let mut f_dyn_grow = -1
  let mut f_dyn_bulk8 = -1
  let mut f_dyn_bulk1 = -1
  let mut f_dyn_table = -1
  let mut f_dyn_table_fill = -1
  let mut f_exhaust = -1
  let mut f_fuel_get = -1
  let mut f_fuel_set = -1
  let mut f_status = -1
  if has_fuel {
    f_dyn_grow = fp
    fp = fp + 1
    f_dyn_bulk8 = fp
    fp = fp + 1
    f_dyn_bulk1 = fp
    fp = fp + 1
    if need_tbl_guards {
      f_dyn_table = fp
      fp = fp + 1
    }
    if has_table_fill {
      f_dyn_table_fill = fp
      fp = fp + 1
    }
    f_exhaust = fp
    fp = fp + 1
    f_fuel_get = fp
    fp = fp + 1
    f_fuel_set = fp
    fp = fp + 1
    f_status = fp
    fp = fp + 1
  }
  let mut f_trace_get = -1
  let mut f_trace_edges_get = -1
  let mut f_trace_reset = -1
  if has_trace_digest {
    f_trace_get = fp
    fp = fp + 1
    f_trace_edges_get = fp
    fp = fp + 1
    f_trace_reset = fp
    fp = fp + 1
  }
  // ---- 导出名冲突检查 ----
  let abi_names : Array[String] = []
  if has_fuel {
    abi_names.push("__lf_fuel_get")
    abi_names.push("__lf_fuel_set")
    abi_names.push("__lf_status")
  }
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
  if has_trace_digest {
    abi_names.push("__lf_trace_get")
    abi_names.push("__lf_trace_edges_get")
    abi_names.push("__lf_trace_reset")
  }
  for name in abi_names {
    for e in mod.exports {
      if e.name == name {
        raise InstrumentV2Error::ExportCollision(name)
      }
    }
  }
  // ---- 类型表：多返回值包裹 block 类型先分配 ----
  let t_base = mod.type_index_count()
  let appended_types : Array[Bytes] = []
  let block_type_map : Map[String, Int32] = Map([])
  let mut bfi = 0
  while bfi < n_def {
    let ft : @wasm.FuncType? = try
      @wasm.func_type_of(mod, n_imp_f + bfi)
    catch {
      e =>
        raise InstrumentV2Error::Unsupported("function type: " + e.describe())
    } noraise {
      v => v
    }
    match ft {
      Some(f) =>
        if f.results.length() > 1 ||
          (
            f.results.length() == 1 &&
            (f.results[0] == b'\x63' || f.results[0] == b'\x64')
          ) {
          let key = @cert.to_hex(Bytes::from_array(f.results))
          if !block_type_map.contains(key) {
            block_type_map.set(key, t_base + appended_types.length())
            appended_types.push(@policy.func_type_entry([], f.results))
          }
        }
      None => ()
    }
    bfi = bfi + 1
  }
  // ---- 追加辅助函数（顺序必须与上面的索引分配完全一致） ----
  let appended_funcs : Array[@wasm.FuncBody] = []
  let appended_func_types : Array[Int32] = []
  if need_canon {
    let t32 = t_base + appended_types.length()
    appended_types.push(@policy.func_type_entry([0x7D], [0x7D]))
    appended_funcs.push(@policy.build_canon_f32_body())
    appended_func_types.push(t32)
    let t64 = t_base + appended_types.length()
    appended_types.push(@policy.func_type_entry([0x7C], [0x7C]))
    appended_funcs.push(@policy.build_canon_f64_body())
    appended_func_types.push(t64)
  }
  if need_mem_guard {
    let action = match policy.memory_quota {
      Some(m) => m.on_exceed
      None => @cost.QuotaExceedAction::TrapStatus
    }
    let t = t_base + appended_types.length()
    appended_types.push(@policy.func_type_entry([0x7F], [0x7F]))
    appended_funcs.push(
      build_mem_guard_v2(g_mem_cap, g_status, action, f_dyn_grow),
    )
    appended_func_types.push(t)
  }
  if need_tbl_guards {
    let action = match policy.table_quota {
      Some(t) => t.on_exceed
      None => @cost.QuotaExceedAction::TrapStatus
    }
    for table_idx in table_sites {
      let rt = try table_reftype_v2(mod, table_idx) catch {
        e =>
          raise InstrumentV2Error::Unsupported("table reftype: " + e.describe())
      } noraise {
        v => v
      }
      let params : Array[Byte] = []
      for b in rt.to_array() {
        params.push(b)
      }
      params.push(0x7F)
      let t = t_base + appended_types.length()
      appended_types.push(@policy.func_type_entry(params, [0x7F]))
      let f = match f_tbl_guard.get(table_idx) {
        Some(v) => v
        None =>
          raise InstrumentV2Error::Unsupported("table guard index missing")
      }
      appended_funcs.push(
        build_tbl_guard_v2(table_idx, g_tbl_cap, g_status, action, f_dyn_table),
      )
      appended_func_types.push(t)
      let _ = f
    }
  }
  if needs_status {
    let depth = if has_stack { Some(g_depth) } else { None }
    let t = t_base + appended_types.length()
    appended_types.push(@policy.func_type_entry([], []))
    appended_funcs.push(@policy.build_status_reset_body(g_status, depth))
    appended_func_types.push(t)
  }
  if has_stack {
    let t = t_base + appended_types.length()
    appended_types.push(@policy.func_type_entry([], [0x7F]))
    appended_funcs.push(@policy.build_depth_get_body(g_depth))
    appended_func_types.push(t)
    let t2 = t_base + appended_types.length()
    appended_types.push(@policy.func_type_entry([0x7F], []))
    appended_funcs.push(@policy.build_depth_limit_set_body(g_depth_max))
    appended_func_types.push(t2)
  }
  if has_mem {
    let t = t_base + appended_types.length()
    appended_types.push(@policy.func_type_entry([0x7F], []))
    appended_funcs.push(@policy.build_mem_cap_set_body(g_mem_cap))
    appended_func_types.push(t)
  }
  if has_tbl {
    let t = t_base + appended_types.length()
    appended_types.push(@policy.func_type_entry([0x7F], []))
    appended_funcs.push(@policy.build_tbl_cap_set_body(g_tbl_cap))
    appended_func_types.push(t)
  }
  let idxs = Indices::{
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
  if has_fuel {
    let t = t_base + appended_types.length()
    appended_types.push(@policy.func_type_entry([0x7F], [0x7F]))
    appended_funcs.push({ locals: [], instrs: dyn_grow_body(idxs), })
    appended_func_types.push(t)
    let t2 = t_base + appended_types.length()
    appended_types.push(
      @policy.func_type_entry([0x7F, 0x7F, 0x7F], [0x7F, 0x7F, 0x7F]),
    )
    appended_funcs.push({
      locals: [
        { count: 1, valtype: b"\x7f", },
        { count: 1, valtype: b"\x7f", },
        { count: 1, valtype: b"\x7f", },
      ],
      instrs: dyn_bulk8_body(idxs),
    })
    appended_func_types.push(t2)
    let t3 = t_base + appended_types.length()
    appended_types.push(
      @policy.func_type_entry([0x7F, 0x7F, 0x7F], [0x7F, 0x7F, 0x7F]),
    )
    appended_funcs.push({
      locals: [
        { count: 1, valtype: b"\x7f", },
        { count: 1, valtype: b"\x7f", },
        { count: 1, valtype: b"\x7f", },
      ],
      instrs: dyn_bulk1_body(idxs),
    })
    appended_func_types.push(t3)
    if need_tbl_guards {
      let t4 = t_base + appended_types.length()
      appended_types.push(@policy.func_type_entry([], []))
      appended_funcs.push(build_dyn_table_v2(g_fuel, f_exhaust))
      appended_func_types.push(t4)
    }
    if has_table_fill {
      let t4b = t_base + appended_types.length()
      appended_types.push(@policy.func_type_entry([0x7F], [0x7F]))
      appended_funcs.push(build_dyn_table_fill_v2(g_fuel, f_exhaust))
      appended_func_types.push(t4b)
    }
    let t5 = t_base + appended_types.length()
    appended_types.push(@policy.func_type_entry([], []))
    appended_funcs.push({ locals: [], instrs: exhaust_body(idxs), })
    appended_func_types.push(t5)
    let t6 = t_base + appended_types.length()
    appended_types.push(@policy.func_type_entry([], [0x7E]))
    appended_funcs.push({ locals: [], instrs: fuel_get_body(idxs), })
    appended_func_types.push(t6)
    let t7 = t_base + appended_types.length()
    appended_types.push(@policy.func_type_entry([0x7E], []))
    appended_funcs.push({
      locals: [{ count: 1, valtype: b"\x7e", }],
      instrs: fuel_set_body(idxs),
    })
    appended_func_types.push(t7)
    let t8 = t_base + appended_types.length()
    appended_types.push(@policy.func_type_entry([], [0x7F]))
    appended_funcs.push({ locals: [], instrs: status_body(idxs), })
    appended_func_types.push(t8)
  }
  if has_trace_digest {
    let t = t_base + appended_types.length()
    appended_types.push(@policy.func_type_entry([], [0x7E]))
    appended_funcs.push(@trace.build_trace_get_body(g_trace_hash))
    appended_func_types.push(t)
    let t2 = t_base + appended_types.length()
    appended_types.push(@policy.func_type_entry([], [0x7E]))
    appended_funcs.push(@trace.build_trace_edges_get_body(g_trace_edges))
    appended_func_types.push(t2)
    let t3 = t_base + appended_types.length()
    appended_types.push(@policy.func_type_entry([], []))
    appended_funcs.push(
      @trace.build_trace_reset_body(g_trace_hash, g_trace_edges),
    )
    appended_func_types.push(t3)
  }
  // ---- Pass 2 -> Pass 3 -> Pass 4 ----
  let nan_elided_maps : Array[Map[Int32, Bool]] = []
  let mut npi = 0
  while npi < n_def {
    let sites = if canonicalize_nan && opt_nan {
      @opt.plan_nan_elision(mod.codes[npi].instrs)
    } else {
      let empty : Array[@cert.ElidedNanSite] = []
      empty
    }
    let m : Map[Int32, Bool] = Map([])
    for s in sites {
      m.set(s.instr_idx, true)
    }
    nan_elided_maps.push(m)
    npi = npi + 1
  }
  let mem_guard_fn : Int32? = if need_mem_guard {
    Some(f_mem_guard)
  } else {
    None
  }
  let mut nan_inserts = 0
  let mut mem_rewrites = 0
  let mut tbl_rewrites = 0
  let mut stack_guarded = 0
  let bodies3 : Array[@wasm.FuncBody] = []
  let mut fi = 0
  while fi < n_def {
    let mut b = mod.codes[fi]
    if need_canon {
      let (nb, n) = @policy.rewrite_body_nan_canon(
        b,
        f_canon_f32,
        f_canon_f64,
        nan_elided_maps[fi],
      )
      b = nb
      nan_inserts = nan_inserts + n
    }
    if has_mem || has_tbl {
      let (nb, m, t) = @policy.rewrite_body_quota(b, mem_guard_fn, f_tbl_guard)
      b = nb
      mem_rewrites = mem_rewrites + m
      tbl_rewrites = tbl_rewrites + t
    }
    let abs = n_imp_f + fi
    if has_stack && !leaf_plan.elided[abs] {
      let ft : @wasm.FuncType? = try @wasm.func_type_of(mod, abs) catch {
        e =>
          raise InstrumentV2Error::Unsupported("function type: " + e.describe())
      } noraise {
        v => v
      }
      let bt = match ft {
        Some(f) =>
          if f.results.length() == 0 ||
            (
              f.results.length() == 1 &&
              f.results[0] != b'\x63' &&
              f.results[0] != b'\x64'
            ) {
            @policy.result_blocktype(f.results, 0)
          } else {
            let key = @cert.to_hex(Bytes::from_array(f.results))
            let ti = match block_type_map.get(key) {
              Some(v) => v
              None => 0
            }
            @policy.result_blocktype(f.results, ti)
          }
        None => @policy.result_blocktype([], 0)
      }
      b = @policy.rewrite_body_stack_depth(
        b,
        bt,
        weights_abs[abs],
        leaf_plan.check_weights[abs],
        g_depth,
        g_depth_max,
        g_status,
      )
      stack_guarded = stack_guarded + 1
    }
    bodies3.push(b)
    fi = fi + 1
  }
  // ---- Pass 5: Fuel + Opt ----
  let cm = cost.unwrap_or(@cost.default_cost_model())
  let opt_result = @opt.plan_optimizations(
    mod,
    policy,
    mod.codes,
    bodies3,
    weights_abs,
    leaf_plan,
    cm,
    strict_exact_trap=config.strict_exact_trap,
  )
  let mut max_segment_cost = 0L
  let mut max_overrun_fuel = 0L
  let mut orig_charge_points = 0
  let mut opt_charge_points = 0
  let mut coalesced_regions = 0
  let mut elided_nan_sites = 0
  let bodies5 : Array[@wasm.FuncBody] = []
  let function_stats : Array[FunctionV2Stats] = []
  let mut fj = 0
  while fj < n_def {
    let per = opt_result.per_func[fj]
    let plan = per.fuel
    validate_witness_regions(bodies3[fj].instrs, plan.regions)
    orig_charge_points = orig_charge_points + plan.base_charge_points
    coalesced_regions = coalesced_regions + plan.regions.length()
    elided_nan_sites = elided_nan_sites + per.nan_sites.length()
    if has_fuel {
      if plan.max_overrun_fuel < 0L && is_bounded_lazy {
        raise InstrumentV2Error::Unsupported(
          "bounded_lazy cannot bound dynamic cost in function " + fj.to_string(),
        )
      }
      if plan.max_overrun_fuel > max_overrun_fuel {
        max_overrun_fuel = plan.max_overrun_fuel
      }
      if plan.max_segment_cost > max_segment_cost {
        max_segment_cost = plan.max_segment_cost
      }
      opt_charge_points = opt_charge_points + plan.points.length()
      let n = bodies3[fj].instrs.length()
      let charge_at : Array[Array[@wasm.Instr]] = Array::make(n, [])
      for p in plan.points {
        let frag = if p.is_check_only {
          check_only_fragment(idxs, bodies3[fj].instrs[p.instr_idx].offset)
        } else if p.is_charge_only {
          charge_only_fragment_i64(
            idxs,
            p.cost,
            bodies3[fj].instrs[p.instr_idx].offset,
          )
        } else {
          eager_fragment_i64(
            idxs,
            p.cost,
            bodies3[fj].instrs[p.instr_idx].offset,
          )
        }
        charge_at[p.instr_idx] = frag
      }
      let dyn_at : Array[Array[@wasm.Instr]] = Array::make(n, [])
      let mut di = 0
      while di < n {
        let ins = bodies3[fj].instrs[di]
        match dyn_kind_v2(ins.opcode) {
          0 => dyn_at[di] = dyn_call(@wasm.DynKind::Grow, idxs, ins.offset)
          1 => dyn_at[di] = dyn_call(@wasm.DynKind::Bulk8, idxs, ins.offset)
          2 => dyn_at[di] = dyn_call(@wasm.DynKind::Bulk1, idxs, ins.offset)
          3 =>
            dyn_at[di] = [
              {
                opcode: 0x10,
                name: "call",
                imm: @wasm.Imm::Idx(f_dyn_table_fill),
                offset: ins.offset,
              },
            ]
          _ => ()
        }
        di = di + 1
      }
      let out_instrs : Array[@wasm.Instr] = []
      let mut ii = 0
      while ii < n {
        for x in dyn_at[ii] {
          out_instrs.push(x)
        }
        for x in charge_at[ii] {
          out_instrs.push(x)
        }
        out_instrs.push(bodies3[fj].instrs[ii])
        ii = ii + 1
      }
      bodies5.push({ locals: bodies3[fj].locals, instrs: out_instrs, })
    } else {
      bodies5.push(bodies3[fj])
    }
    function_stats.push({
      func_index: n_imp_f + fj,
      base_charge_points: plan.base_charge_points,
      opt_charge_points: if has_fuel {
        plan.points.length()
      } else {
        0
      },
      max_segment_cost: if has_fuel {
        plan.max_segment_cost
      } else {
        0L
      },
      coalesced_regions: plan.regions.length(),
      elided_nan_sites: per.nan_sites.length(),
      elided_leaf: per.elided_leaf,
      points: plan.points,
    })
    fj = fj + 1
  }
  // ---- Pass 6: Trace ----
  let trace_edges : Array[@trace.TraceEdgeMeta] = []
  let mut trace_sites = 0
  let mut edge_table : @trace.EdgeTable? = None
  let mut passthrough : Array[(Int32, Bytes)] = mod.passthrough.copy()
  let bodies6 : Array[@wasm.FuncBody] = []
  if has_trace_digest {
    let mut ti = 0
    while ti < bodies5.length() {
      let (nb, metas) = @trace.instrument_body_trace_digest(
        bodies5[ti],
        n_imp_f + ti,
        g_trace_hash,
        g_trace_edges,
      )
      bodies6.push(nb)
      trace_sites = trace_sites + metas.length()
      for m in metas {
        trace_edges.push(m)
      }
      ti = ti + 1
    }
  } else if has_trace_bitmap {
    let base = match @trace.bitmap_base_offset(mod) {
      Some(v) => v
      None =>
        raise InstrumentV2Error::Unsupported(
          "bitmap trace requires a defined linear memory",
        )
    }
    // 为位图保留一页：把 memory 节中每个定义内存的初始页数 +1。
    let mut found_mem = false
    let extended : Array[(Int32, Bytes)] = []
    for (id, payload) in passthrough {
      if id == @wasm.SEC_MEMORY {
        let np = try extend_memory_one_page(payload) catch {
          e =>
            raise InstrumentV2Error::Unsupported(
              "bitmap memory: " + e.describe(),
            )
        } noraise {
          v => v
        }
        extended.push((id, np))
        found_mem = true
      } else {
        extended.push((id, payload))
      }
    }
    if !found_mem {
      raise InstrumentV2Error::Unsupported(
        "bitmap trace requires a defined linear memory",
      )
    }
    passthrough = extended
    let entries : Array[@trace.EdgeTableEntry] = []
    let mut ordinal = 0
    let mut ti = 0
    while ti < bodies5.length() {
      let (nb, table) = @trace.instrument_body_bitmap(
        bodies5[ti],
        n_imp_f + ti,
        base,
        ordinal,
      )
      bodies6.push(nb)
      ordinal = ordinal + table.entries.length()
      if ordinal > @trace.BITMAP_PAGE_BYTES * 8 {
        raise InstrumentV2Error::Unsupported(
          "bitmap trace exceeds single reserved page (524288 edges)",
        )
      }
      trace_sites = trace_sites + table.entries.length()
      for e in table.entries {
        entries.push(e)
      }
      ti = ti + 1
    }
    edge_table = Some({ base_offset: base, entries, })
  } else {
    for b in bodies5 {
      bodies6.push(b)
    }
  }
  // ---- 收紧 memory/table limits（双保险） ----
  let tightened : Array[(Int32, Bytes)] = []
  for (id, payload) in passthrough {
    if id == @wasm.SEC_MEMORY {
      match policy.memory_quota {
        Some(m) => {
          let np = try
            @wasm.tighten_memory_section_max(payload, m.max_pages)
          catch {
            e =>
              raise InstrumentV2Error::PolicyFailed(
                "memory limits: " + e.describe(),
              )
          } noraise {
            v => v
          }
          tightened.push((id, np))
        }
        None => tightened.push((id, payload))
      }
    } else if id == @wasm.SEC_TABLE {
      match policy.table_quota {
        Some(t) => {
          let np = try
            @wasm.tighten_table_section_max(payload, t.max_elems)
          catch {
            e =>
              raise InstrumentV2Error::PolicyFailed(
                "table limits: " + e.describe(),
              )
          } noraise {
            v => v
          }
          tightened.push((id, np))
        }
        None => tightened.push((id, payload))
      }
    } else {
      tightened.push((id, payload))
    }
  }
  // ---- 追加控制面导出（固定顺序） ----
  let exports : Array[@wasm.Export] = mod.exports.copy()
  if has_fuel {
    exports.push({ name: "__lf_fuel_get", kind: 0x00, index: f_fuel_get, })
    exports.push({ name: "__lf_fuel_set", kind: 0x00, index: f_fuel_set, })
    exports.push({ name: "__lf_status", kind: 0x00, index: f_status, })
  }
  if needs_status {
    exports.push({
      name: "__lf_status_reset",
      kind: 0x00,
      index: f_status_reset,
    })
  }
  if has_stack {
    exports.push({ name: "__lf_depth_get", kind: 0x00, index: f_depth_get, })
    exports.push({
      name: "__lf_depth_limit_set",
      kind: 0x00,
      index: f_depth_limit_set,
    })
  }
  if has_mem {
    exports.push({ name: "__lf_mem_cap_set", kind: 0x00, index: f_mem_cap_set, })
  }
  if has_tbl {
    exports.push({ name: "__lf_tbl_cap_set", kind: 0x00, index: f_tbl_cap_set, })
  }
  if has_trace_digest {
    exports.push({ name: "__lf_trace_get", kind: 0x00, index: f_trace_get, })
    exports.push({
      name: "__lf_trace_edges_get",
      kind: 0x00,
      index: f_trace_edges_get,
    })
    exports.push({ name: "__lf_trace_reset", kind: 0x00, index: f_trace_reset, })
  }
  // ---- 组装模块 ----
  let types = mod.types.copy()
  for t in appended_types {
    types.push(t)
  }
  let funcs = mod.funcs.copy()
  for t in appended_func_types {
    funcs.push(t)
  }
  let globals = mod.globals.copy()
  for g in new_globals {
    globals.push(g)
  }
  let codes = bodies6.copy()
  for b in appended_funcs {
    codes.push(b)
  }
  let base_module : @wasm.Module = {
    types,
    imports: mod.imports,
    funcs,
    globals,
    exports,
    start: mod.start,
    codes,
    passthrough: tightened,
    customs: mod.customs,
  }
  // ---- cert-v2 ----
  let orig_sha256 = @cert.sha256_hex(orig_bytes)
  let rs = @cost.ruleset(cm)
  let witness = opt_result.witness
  let cert : @cert.CertificateV2 = {
    schema_version: @cert.CERT_V2_SCHEMA_VERSION,
    spec: "LFS-2",
    spec_version: "2.0.0",
    cost_model_id: rs.cost_model_id,
    rule_sha256: rs.rule_sha256,
    support_profile: @cost.SUPPORT_PROFILE_LFS2,
    support_profile_sha256: @cost.support_profile_lfs2_sha256(),
    abi_version: @cost.LFS_ABI_V2_VERSION,
    abi_sha256: @cost.abi_v2_sha256(),
    policy_sha256: @cost.policy_v2_sha256(policy),
    opt_profile_sha256: @cost.opt_profile_sha256(policy.opt),
    opt_witness_sha256: @cert.opt_witness_sha256(witness),
    trace_profile_sha256: @cost.trace_profile_sha256(policy.trace),
    ruleset_v2_sha256: @cost.ruleset_v2_sha256(rs.rule_sha256, policy),
    enabled_passes: opt_result.enabled_passes,
    start_fuel,
    max_segment_cost,
    max_overrun_fuel,
    max_coalesce_slack: max_slack,
    max_stack_limit: stack_limit,
    max_mem_pages: match policy.memory_quota {
      Some(m) => m.max_pages
      None => 0
    },
    max_tbl_elems: match policy.table_quota {
      Some(t) => t.max_elems
      None => 0
    },
    charge_points: opt_charge_points.to_int64(),
    orig_sha256,
    erased_sha256: orig_sha256,
    tool: "liwenfuel/1.0.0",
  }
  let customs : Array[@wasm.Custom] = []
  for c in base_module.customs {
    if c.name != @cert.CERT_SECTION_NAME && c.name != @cert.CERT_V2_SECTION_NAME {
      if config.keep_debug || !c.name.has_prefix(".debug_") {
        customs.push(c)
      }
    }
  }
  if config.emit_cert {
    customs.push({
      name: @cert.CERT_V2_SECTION_NAME,
      payload: @utf8.encode(@cert.encode_certificate_v2(cert)),
    })
  }
  let final_bytes = @wasm.encode_module({
    types: base_module.types,
    imports: base_module.imports,
    funcs: base_module.funcs,
    globals: base_module.globals,
    exports: base_module.exports,
    start: base_module.start,
    codes: base_module.codes,
    passthrough: base_module.passthrough,
    customs,
  })
  let mut elided_leaf_funcs = 0
  let mut li = 0
  while li < leaf_plan.elided.length() {
    if leaf_plan.elided[li] {
      elided_leaf_funcs = elided_leaf_funcs + 1
    }
    li = li + 1
  }
  let stats : InstrumentV2Stats = {
    orig_charge_points,
    opt_charge_points,
    coalesced_regions,
    elided_leaf_funcs,
    elided_nan_sites,
    nan_inserts,
    mem_rewrites,
    tbl_rewrites,
    stack_guarded,
    trace_sites,
    input_bytes: orig_bytes.length(),
    output_bytes: final_bytes.length(),
  }
  {
    bytes: final_bytes,
    cert,
    witness,
    capability_audit: audit,
    trace_edges,
    edge_table,
    stats,
    functions: function_stats,
  }
}

///|
/// 把一个模块的全部函数体指令拼成一个数组，仅用于“是否存在浮点产生指令”扫描。
fn flatten_bodies(bodies : Array[@wasm.FuncBody]) -> Array[@wasm.Instr] {
  let out : Array[@wasm.Instr] = []
  for b in bodies {
    for ins in b.instrs {
      out.push(ins)
    }
  }
  out
}
