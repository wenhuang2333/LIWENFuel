///|
/// Pass 3：线性内存与表硬配额（Doc 03 §2.1，定理 3.1）。
///
/// 静态期拒绝初始大小已超配额的模块；动态期把 `memory.grow 0` /
/// `table.grow t` 替换为尾部辅助函数调用。
///
/// 辅助函数严格使用 `i64.extend_i32_u` + `i64.add` + `i64.gt_u`：
/// `memory.size ∈ [0, 2^16]`，`delta ∈ [0, 2^32-1]`，在 u64 上相加
/// 最大 `2^32 + 2^16 - 1`，绝不可能溢出。若错误地写成 32 位加法，
/// `S + 0xFFFF_FFFF` 会回绕成 `S - 1`，直接绕过配额检查。

///|
/// 静态门禁：初始内存页数 / 表元素数超过配额时 fail-closed。
pub fn check_static_quotas(
  mod : @wasm.Module,
  mem_q : @cost.MemoryQuotaPolicy?,
  tbl_q : @cost.TableQuotaPolicy?,
) -> Unit raise PolicyError {
  let mems = try @wasm.decode_memory_limits(mod) catch {
    e => raise PolicyError::UnsupportedFeature("memory limits: " + e.describe())
  } noraise {
    v => v
  }
  let tables = try @wasm.decode_table_limits(mod) catch {
    e => raise PolicyError::UnsupportedFeature("table limits: " + e.describe())
  } noraise {
    v => v
  }
  match mem_q {
    Some(m) =>
      if m.enforce_static_initial {
        for lim in mems {
          if lim.min > m.max_pages {
            raise PolicyError::StaticLimitExceeded(
              "initial memory pages " +
              lim.min.to_string() +
              " exceed max_pages " +
              m.max_pages.to_string(),
            )
          }
        }
      }
    None => ()
  }
  match tbl_q {
    Some(t) =>
      for lim in tables {
        if lim.min > t.max_elems {
          raise PolicyError::StaticLimitExceeded(
            "initial table elements " +
            lim.min.to_string() +
            " exceed max_elems " +
            t.max_elems.to_string(),
          )
        }
      }
    None => ()
  }
}

///|
/// `(i32) -> (i32)` 内存增长守卫。
///
/// `TrapStatus` 模式严格按 Doc 03 §2.1：
/// ```
/// memory.size 0
/// i64.extend_i32_u
/// local.get 0
/// i64.extend_i32_u
/// i64.add
/// global.get G_MEM_CAP
/// i64.extend_i32_u
/// i64.gt_u
/// if (void)
///   i32.const 3
///   global.set G_STATUS
///   unreachable
/// end
/// local.get 0
/// memory.grow 0
/// end
/// ```
/// `ReturnNegOne` 模式把 `if` 体改为 `i32.const -1; return`。
pub fn build_mem_grow_guard_body(
  g_mem_cap : Int32,
  g_status : Int32,
  action : @cost.QuotaExceedAction,
) -> @wasm.FuncBody {
  let instrs : Array[@wasm.Instr] = [
    mk(0x3F, @wasm.Imm::U32(0)), // memory.size 0
    op(0xAD), // i64.extend_i32_u
    idx(0x20, 0),
    op(0xAD), // i64.extend_i32_u
    op(0x7C), // i64.add
    idx(0x23, g_mem_cap),
    op(0xAD), // i64.extend_i32_u
    op(0x56), // i64.gt_u
    block(0x04, @wasm.Imm::BlockType(0x40)),
  ]
  match action {
    @cost.QuotaExceedAction::TrapStatus => {
      instrs.push(i32_const(3))
      instrs.push(idx(0x24, g_status))
      instrs.push(op(0x00)) // unreachable
    }
    @cost.QuotaExceedAction::ReturnNegOne => {
      instrs.push(i32_const(-1))
      instrs.push(op(0x0F)) // return
    }
  }
  instrs.push(end()) // end if
  instrs.push(idx(0x20, 0))
  instrs.push(mk(0x40, @wasm.Imm::U32(0))) // memory.grow 0
  instrs.push(end())
  { locals: [], instrs, }
}

///|
/// `(reftype, i32) -> (i32)` 表增长守卫：`local 0 = init_val`，
/// `local 1 = delta`。`table.grow` 的成功返回值是新旧大小，失败返回 -1。
pub fn build_tbl_grow_guard_body(
  table_idx : Int32,
  g_tbl_cap : Int32,
  g_status : Int32,
  action : @cost.QuotaExceedAction,
) -> @wasm.FuncBody {
  let instrs : Array[@wasm.Instr] = [
    mk(0xFC10, @wasm.Imm::Idx(table_idx)), // table.size
    op(0xAD), // i64.extend_i32_u
    idx(0x20, 1),
    op(0xAD), // i64.extend_i32_u
    op(0x7C), // i64.add
    idx(0x23, g_tbl_cap),
    op(0xAD), // i64.extend_i32_u
    op(0x56), // i64.gt_u
    block(0x04, @wasm.Imm::BlockType(0x40)),
  ]
  match action {
    @cost.QuotaExceedAction::TrapStatus => {
      instrs.push(i32_const(4))
      instrs.push(idx(0x24, g_status))
      instrs.push(op(0x00))
    }
    @cost.QuotaExceedAction::ReturnNegOne => {
      instrs.push(i32_const(-1))
      instrs.push(op(0x0F))
    }
  }
  instrs.push(end()) // end if
  instrs.push(idx(0x20, 0))
  instrs.push(idx(0x20, 1))
  instrs.push(mk(0xFC0F, @wasm.Imm::Idx(table_idx))) // table.grow
  instrs.push(end())
  { locals: [], instrs, }
}

///|
/// 把函数体中的 `memory.grow 0` / `table.grow t` 替换为守卫调用。
///
/// 返回 `(新函数体, 内存替换数, 表替换数)`。没有对应守卫时原指令保留，
/// 这样只启用一个维度时不会误改另一个维度。
pub fn rewrite_body_quota(
  body : @wasm.FuncBody,
  mem_guard_fn : Int32?,
  tbl_guard_fns : Map[Int32, Int32],
) -> (@wasm.FuncBody, Int32, Int32) {
  let instrs : Array[@wasm.Instr] = []
  let mut mem_n = 0
  let mut tbl_n = 0
  for ins in body.instrs {
    if ins.opcode == 0x40 {
      let is_mem0 = match ins.imm {
        @wasm.Imm::U32(v) => v == 0
        @wasm.Imm::Idx(v) => v == 0
        _ => false
      }
      if is_mem0 {
        match mem_guard_fn {
          Some(f) => {
            instrs.push(idx(0x10, f))
            mem_n = mem_n + 1
          }
          None => instrs.push(ins)
        }
      } else {
        instrs.push(ins)
      }
    } else if ins.opcode == 0xFC0F {
      let table = match ins.imm {
        @wasm.Imm::Idx(t) => Some(t)
        @wasm.Imm::U32(t) => Some(t)
        _ => None
      }
      match table {
        Some(t) =>
          match tbl_guard_fns.get(t) {
            Some(f) => {
              instrs.push(idx(0x10, f))
              tbl_n = tbl_n + 1
            }
            None => instrs.push(ins)
          }
        None => instrs.push(ins)
      }
    } else {
      instrs.push(ins)
    }
  }
  ({ locals: body.locals, instrs, }, mem_n, tbl_n)
}
