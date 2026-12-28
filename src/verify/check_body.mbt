///|
/// V2：覆盖与记账（LFS-1 §4.8）。
///
/// 对擦除后的序列独立重新切分；每个成本 > 0 的分段起点必须紧跟一条扣费记录，
/// 金额 ≥ 分段成本（`--exact` 要求相等）；未被任何分段消费的扣费记录 → VF-203。
///
/// `check_points` 为真时额外要求每个检查点分段带有检查（VF-204）：
/// - `Strict` 策略要求每个分段都带检查；
/// - `BoundedLazy` 策略只要求检查点（环头、入口、含调用段）带检查。
pub fn check_v2(
  scan : ScanResult,
  func_index : Int32,
  cfg : VerifyConfig,
  violations : Array[Violation],
) -> Unit {
  let used : Array[Bool] = Array::make(scan.charges.length(), false)
  for seg in scan.segments {
    if seg.cost < 0 {
      violations.push({
        code: "VF-202",
        func: func_index,
        offset: seg.start,
        message: "segment cost overflowed i32",
      })
      continue
    }
    // 找到 pos == seg.start 的扣费记录
    let mut found = -1
    let mut k = 0
    while k < scan.charges.length() {
      if scan.charges[k].pos == seg.start {
        found = k
        break
      }
      k = k + 1
    }
    if found < 0 {
      violations.push({
        code: "VF-201",
        func: func_index,
        offset: seg.start,
        message: "missing charge point at segment start",
      })
    } else {
      used[found] = true
      // 检查点完整性（VF-204）。strict 要求每个分段带检查；
      // bounded-lazy 只要求检查点带检查（其余段允许只有扣费）。
      if cfg.check_points {
        let needs_check = if cfg.check_lazy {
          seg.is_loop_head || seg.is_entry || seg.call_target >= 0
        } else {
          true
        }
        if needs_check && !scan.charges[found].has_check {
          violations.push({
            code: "VF-204",
            func: func_index,
            offset: seg.start,
            message: "missing check at segment start (enforcement requires a check here)",
          })
        }
      }
      let amount = scan.charges[found].amount
      if cfg.exact {
        if amount != seg.cost.to_int64() {
          violations.push({
            code: "VF-202",
            func: func_index,
            offset: seg.start,
            message: "charge amount " +
            amount.to_string() +
            " != segment cost " +
            seg.cost.to_string(),
          })
        }
      } else if amount < seg.cost.to_int64() {
        violations.push({
          code: "VF-202",
          func: func_index,
          offset: seg.start,
          message: "charge amount " +
          amount.to_string() +
          " < segment cost " +
          seg.cost.to_string(),
        })
      }
    }
  }
  // 函数入口检查必须独立于首段成本存在（R-02）。
  //
  // 零成本结构前缀（`block` / `loop` / `if` 的前半段）会让入口分段成本为 0，
  // 而成本为 0 的分段不登记计量点。若就此丢失入口标记，bounded-lazy 的函数
  // 可以在零预算下执行完整个零成本前缀且没有任何检查。这里要求擦除后序列的
  // 位置 0 上必须有一条带检查的片段：它位于函数第一条指令之前，独立于任何
  // 分段成本。
  //
  // 该片段（S-LAZY 检查点，金额 0）不属于任何分段，因此标记为已消费；
  // 它前面的“未消费即游离”规则不能把它误判成 VF-203。
  if cfg.check_lazy && cfg.check_points {
    let mut entry_found = false
    let mut e = 0
    while e < scan.charges.length() {
      let c = scan.charges[e]
      if c.pos == 0 && c.has_check {
        entry_found = true
        if c.amount == 0L {
          used[e] = true
        }
      }
      e = e + 1
    }
    if !entry_found {
      violations.push({
        code: "VF-204",
        func: func_index,
        offset: 0,
        message: "missing entry check: bounded-lazy requires a check before the first instruction, independent of the first segment's cost",
      })
    }
  }
  // 未被消费的扣费记录 → 游离片段（VF-203）
  let mut c = 0
  while c < scan.charges.length() {
    if !used[c] {
      violations.push({
        code: "VF-203",
        func: func_index,
        offset: scan.charges[c].pos,
        message: "stray charge fragment",
      })
    }
    c = c + 1
  }
}

///|
/// V2（续）：动态辅助调用必须与擦除后的动态指令一一对应（R-01）。
///
/// 擦除视图不包含辅助调用，因此删除或替换 `F_DYN_*` 调用不会改变
/// `erased_sha256`——证书绑定看不见这类改动。验证器必须从**动态指令本身**
/// 独立推导应有的调用，并逐点核对：
///
/// - 每个动态点（`memory.grow` / bulk 指令）前必须恰有一条辅助调用；
/// - 调用的目标必须是该指令种类对应的那个辅助函数；
/// - 任何没有对应动态指令的辅助调用都是游离片段。
///
/// 检查只看擦除后的指令序列与调用记录，不读证书、不读插桩器的计划。
///
/// `targets` 按 kind 顺序给出：`[0]` grow、`[1]` bulk8、`[2]` bulk1。
pub fn check_dyn_calls(
  scan : ScanResult,
  func_index : Int32,
  targets : Array[Int32],
  violations : Array[Violation],
) -> Unit {
  let used : Array[Bool] = Array::make(scan.dyn_calls.length(), false)
  for (pos, opcode) in scan.dyn_sites {
    let kind = dyn_kind_code(opcode)
    if kind < 0 || kind >= targets.length() {
      continue
    }
    let want = targets[kind]
    let mut total = 0
    let mut matching = 0
    let mut k = 0
    while k < scan.dyn_calls.length() {
      if scan.dyn_calls[k].0 == pos {
        used[k] = true
        total = total + 1
        if scan.dyn_calls[k].1 == want {
          matching = matching + 1
        }
      }
      k = k + 1
    }
    if total == 0 {
      violations.push({
        code: "VF-205",
        func: func_index,
        offset: pos,
        message: "dynamic cost instruction has no helper call before it",
      })
    } else if total > 1 {
      violations.push({
        code: "VF-205",
        func: func_index,
        offset: pos,
        message: "dynamic cost instruction has " +
        total.to_string() +
        " helper calls; exactly one is allowed",
      })
    } else if matching != 1 {
      violations.push({
        code: "VF-205",
        func: func_index,
        offset: pos,
        message: "dynamic helper call does not match the instruction kind",
      })
    }
  }
  // 没有对应动态指令的辅助调用 → 游离动态调用。
  let mut k = 0
  while k < scan.dyn_calls.length() {
    if !used[k] {
      violations.push({
        code: "VF-205",
        func: func_index,
        offset: scan.dyn_calls[k].0,
        message: "stray dynamic helper call (no matching dynamic instruction follows)",
      })
    }
    k = k + 1
  }
}

///|
/// V3：擦除等价（LFS-1 §4.8）。
///
/// 擦除后的各函数体与原模块逐指令相等；其余各节除允许的追加外与原模块相等。
pub fn check_v3(
  orig : @wasm.Module,
  instrumented : @wasm.Module,
  erased_bodies : Array[Array[@wasm.Instr]],
  abi : Abi,
  violations : Array[Violation],
) -> Unit {
  // 导入段必须逐字节不变（插桩只追加，不改写在先的函数/全局导入语义）。
  // V3 之前不比较 import，导致 import 描述符被改写后仍放行（D02/D13）。
  if orig.imports.length() != instrumented.imports.length() {
    violations.push({
      code: "VF-301",
      func: -1,
      offset: -1,
      message: "import count changed: " +
      orig.imports.length().to_string() +
      " vs " +
      instrumented.imports.length().to_string(),
    })
  } else {
    let mut k = 0
    while k < orig.imports.length() {
      if !import_equal(orig.imports[k], instrumented.imports[k]) {
        violations.push({
          code: "VF-301",
          func: -1,
          offset: -1,
          message: "import changed: " +
          orig.imports[k].module_name +
          "." +
          orig.imports[k].field_name,
        })
      }
      k = k + 1
    }
  }
  // 函数体逐指令比较
  let n = orig.codes.length()
  if n != erased_bodies.length() {
    violations.push({
      code: "VF-301",
      func: -1,
      offset: -1,
      message: "function count mismatch after erase",
    })
    return
  }
  let mut fi = 0
  while fi < n {
    let a = orig.codes[fi].instrs
    let b = erased_bodies[fi]
    if a.length() != b.length() {
      violations.push({
        code: "VF-301",
        func: fi,
        offset: -1,
        message: "instruction count mismatch after erase: " +
        a.length().to_string() +
        " vs " +
        b.length().to_string(),
      })
    } else {
      let mut i = 0
      while i < a.length() {
        if a[i].opcode != b[i].opcode || !imm_equal(a[i].imm, b[i].imm) {
          violations.push({
            code: "VF-301",
            func: fi,
            offset: a[i].offset,
            message: "instruction mismatch at index " + i.to_string(),
          })
          break
        }
        i = i + 1
      }
    }
    // 局部变量声明必须逐组一致：组数、每组数量、每组值类型（R-05）。
    // 只比较组数会放过“一个 i32 局部被换成 i64 局部、声明数组长度不变”的变异，
    // 而局部类型改变会直接改变函数语义。
    let orig_locals = orig.codes[fi].locals
    let got_locals = instrumented.codes[fi].locals
    if orig_locals.length() != got_locals.length() {
      violations.push({
        code: "VF-301",
        func: fi,
        offset: -1,
        message: "locals mismatch",
      })
    } else {
      let mut lk = 0
      while lk < orig_locals.length() {
        if orig_locals[lk].count != got_locals[lk].count ||
          orig_locals[lk].valtype != got_locals[lk].valtype {
          violations.push({
            code: "VF-301",
            func: fi,
            offset: -1,
            message: "locals declaration mismatch at group " + lk.to_string(),
          })
          break
        }
        lk = lk + 1
      }
    }
    fi = fi + 1
  }
  // 原代码不得访问新增全局或直接调用/引用 ABI 辅助函数（VF-302）：检查擦除后的函数体
  check_abi_isolation(erased_bodies, abi, violations)
  // 非追加式改动（VF-303）：原导出前缀必须保留
  let n_exp = orig.exports.length()
  if instrumented.exports.length() < n_exp {
    violations.push({
      code: "VF-303",
      func: -1,
      offset: -1,
      message: "original exports removed",
    })
  } else {
    let mut e = 0
    while e < n_exp {
      if instrumented.exports[e].name != orig.exports[e].name ||
        instrumented.exports[e].index != orig.exports[e].index ||
        instrumented.exports[e].kind != orig.exports[e].kind {
        violations.push({
          code: "VF-303",
          func: -1,
          offset: -1,
          message: "export prefix changed: " + orig.exports[e].name,
        })
      }
      e = e + 1
    }
  }
  // 导出只能追加 ABI 的三条（`fuel_get` / `fuel_set` / `status`）。
  // 只检查“原前缀还在”会放过攻击者新增一个导出，把内部函数暴露给宿主的
  // 变异（M14）；LFS-1 V1 要求不存在多余导出。
  if instrumented.exports.length() > n_exp + 3 {
    violations.push({
      code: "VF-303",
      func: -1,
      offset: -1,
      message: "unexpected extra exports: " +
      instrumented.exports.length().to_string() +
      " exports, original has " +
      n_exp.to_string() +
      " plus 3 ABI",
    })
  }
  // 原函数前缀必须保留：类型索引逐个相同（R-05）。
  // 只比较函数数量会放过“把某个定义函数的类型索引换掉”的变异；
  // 参数/返回值类型改变后，擦除后的指令序列仍然可能逐指令相同。
  if instrumented.funcs.length() < orig.funcs.length() {
    violations.push({
      code: "VF-303",
      func: -1,
      offset: -1,
      message: "original functions removed",
    })
  } else {
    let mut fk = 0
    while fk < orig.funcs.length() {
      if instrumented.funcs[fk] != orig.funcs[fk] {
        violations.push({
          code: "VF-303",
          func: fk,
          offset: -1,
          message: "function type index changed: " +
          orig.funcs[fk].to_string() +
          " vs " +
          instrumented.funcs[fk].to_string(),
        })
      }
      fk = fk + 1
    }
  }
  // 原有类型条目必须逐字节保留（插桩只在末尾追加 ABI 类型）。
  if instrumented.types.length() < orig.types.length() {
    violations.push({
      code: "VF-303",
      func: -1,
      offset: -1,
      message: "original types removed",
    })
  } else {
    let mut tk = 0
    while tk < orig.types.length() {
      if !bytes_equal(instrumented.types[tk], orig.types[tk]) {
        violations.push({
          code: "VF-303",
          func: -1,
          offset: -1,
          message: "type entry changed at index " + tk.to_string(),
        })
      }
      tk = tk + 1
    }
  }
  // 原全局前缀必须逐字节保留：类型、可变性、初始化表达式都不能变。
  // 只比较数量会放过“i64.const 1 改成 i64.const 2”这类初值篡改。
  if instrumented.globals.length() < orig.globals.length() {
    violations.push({
      code: "VF-303",
      func: -1,
      offset: -1,
      message: "original globals removed",
    })
  } else {
    let mut gk = 0
    while gk < orig.globals.length() {
      if !bytes_equal(instrumented.globals[gk], orig.globals[gk]) {
        violations.push({
          code: "VF-303",
          func: -1,
          offset: -1,
          message: "global entry changed at index " + gk.to_string(),
        })
      }
      gk = gk + 1
    }
  }
  // start 函数必须仍然是同一个（R-05）。改变了入口就等于改变了模块语义，
  // 而函数体逐指令比较看不见这一点。
  let same_start = match (orig.start, instrumented.start) {
    (None, None) => true
    (Some(a), Some(b)) => a == b
    _ => false
  }
  if !same_start {
    violations.push({
      code: "VF-303",
      func: -1,
      offset: -1,
      message: "start function changed",
    })
  }
  // 透传节（table / memory / element / data / datacount）必须逐字节保留（R-05）。
  // 这些节携带 memory 的 min/max、表的元素类型与初始内容、data 段与当前页数，
  // 都是原模块语义的一部分；插桩是追加式改动，没有理由改动它们。
  if orig.passthrough.length() != instrumented.passthrough.length() {
    violations.push({
      code: "VF-303",
      func: -1,
      offset: -1,
      message: "passthrough section count changed: " +
      orig.passthrough.length().to_string() +
      " vs " +
      instrumented.passthrough.length().to_string(),
    })
  } else {
    let mut pk = 0
    while pk < orig.passthrough.length() {
      let (oid, opayload) = orig.passthrough[pk]
      let (iid, ipayload) = instrumented.passthrough[pk]
      if oid != iid || !bytes_equal(opayload, ipayload) {
        violations.push({
          code: "VF-303",
          func: -1,
          offset: -1,
          message: "passthrough section changed: id " + oid.to_string(),
        })
      }
      pk = pk + 1
    }
  }
}

///|
/// 立即数是否相等（逐字段比较）。
fn imm_equal(a : @wasm.Imm, b : @wasm.Imm) -> Bool {
  match (a, b) {
    (@wasm.Imm::None, @wasm.Imm::None) => true
    (@wasm.Imm::U32(x), @wasm.Imm::U32(y)) => x == y
    (@wasm.Imm::Idx(x), @wasm.Imm::Idx(y)) => x == y
    (@wasm.Imm::Idx2(x1, x2), @wasm.Imm::Idx2(y1, y2)) => x1 == y1 && x2 == y2
    (@wasm.Imm::I32(x), @wasm.Imm::I32(y)) => x == y
    (@wasm.Imm::I64(x), @wasm.Imm::I64(y)) => x == y
    (@wasm.Imm::F32Bits(x), @wasm.Imm::F32Bits(y)) => x == y
    (@wasm.Imm::F64Bits(x), @wasm.Imm::F64Bits(y)) => x == y
    (@wasm.Imm::MemArg(a1, a2), @wasm.Imm::MemArg(b1, b2)) =>
      a1 == b1 && a2 == b2
    (@wasm.Imm::BlockType(x), @wasm.Imm::BlockType(y)) => x == y
    (@wasm.Imm::BlockTypeIdx(x), @wasm.Imm::BlockTypeIdx(y)) => x == y
    (@wasm.Imm::CallIndirect(x1, x2), @wasm.Imm::CallIndirect(y1, y2)) =>
      x1 == y1 && x2 == y2
    (@wasm.Imm::RefType(x), @wasm.Imm::RefType(y)) => x == y
    (@wasm.Imm::ValTypes(x), @wasm.Imm::ValTypes(y)) => byte_arrays_equal(x, y)
    (@wasm.Imm::SelectTypeBytes(x), @wasm.Imm::SelectTypeBytes(y)) => x == y
    (@wasm.Imm::BrTable(t1, d1), @wasm.Imm::BrTable(t2, d2)) =>
      d1 == d2 && int_arrays_equal(t1, t2)
    _ => false
  }
}

///|
/// 两个导入项是否等价（名称、种类、描述符原始字节）。
fn import_equal(a : @wasm.Import, b : @wasm.Import) -> Bool {
  a.module_name == b.module_name &&
  a.field_name == b.field_name &&
  a.kind == b.kind &&
  bytes_equal(a.desc, b.desc)
}

///|
/// 两个字节串是否逐字节相等。
fn bytes_equal(a : Bytes, b : Bytes) -> Bool {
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
/// 校验客体擦除后函数体未直接访问 ABI 全局或调用/引用 ABI 辅助函数（VF-302）。
///
/// 同时服务于 `original-bound` 与 `structural` 两种模式；
/// 合法的计量片段与 `F_DYN_*` 调用在进入前已由 `scan_function` 擦除。
fn check_abi_isolation(
  erased_bodies : Array[Array[@wasm.Instr]],
  abi : Abi,
  violations : Array[Violation],
) -> Unit {
  let mut g = 0
  while g < erased_bodies.length() {
    for instr in erased_bodies[g] {
      if instr.opcode == 0x23 || instr.opcode == 0x24 {
        match instr.imm {
          @wasm.Imm::Idx(i) =>
            if i >= 0 && (i == abi.fuel_global || i == abi.status_global) {
              violations.push({
                code: "VF-302",
                func: g,
                offset: instr.offset,
                message: "original code accesses ABI global",
              })
            }
          _ => ()
        }
      } else if instr.opcode == 0x10 ||
        instr.opcode == 0x12 ||
        instr.opcode == 0xD2 {
        match instr.imm {
          @wasm.Imm::Idx(i) =>
            if i >= 0 &&
              (
                i == abi.exhaust_func ||
                i == abi.fuel_get ||
                i == abi.fuel_set ||
                i == abi.status ||
                i == abi.dyn_grow ||
                i == abi.dyn_bulk8 ||
                i == abi.dyn_bulk1
              ) {
              violations.push({
                code: "VF-302",
                func: g,
                offset: instr.offset,
                message: "original code references ABI helper function",
              })
            }
          _ => ()
        }
      }
    }
    g = g + 1
  }
}

///|
/// 两个字节数组是否逐元素相等。
fn byte_arrays_equal(a : Array[Byte], b : Array[Byte]) -> Bool {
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
/// 两个整数数组是否逐元素相等。
fn int_arrays_equal(a : Array[Int32], b : Array[Int32]) -> Bool {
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
