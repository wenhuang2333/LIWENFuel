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
  func_index : Int,
  cfg : VerifyConfig,
  violations : Array[Violation],
) -> Unit {
  let used : Array[Bool] = Array::make(scan.charges.length(), false)
  for seg in scan.segments {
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
            message: "charge amount " + amount.to_string() + " != segment cost " + seg.cost.to_string(),
          })
        }
      } else {
        if amount < seg.cost.to_int64() {
          violations.push({
            code: "VF-202",
            func: func_index,
            offset: seg.start,
            message: "charge amount " + amount.to_string() + " < segment cost " + seg.cost.to_string(),
          })
        }
      }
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
/// V3：擦除等价（LFS-1 §4.8）。
///
/// 擦除后的各函数体与原模块逐指令相等；其余各节除允许的追加外与原模块相等。
pub fn check_v3(
  orig : @wasm.Module,
  instrumented : @wasm.Module,
  erased_bodies : Array[Array[@wasm.Instr]],
  abi : Abi,
  violations : Array[Violation]
) -> Unit {
  // 导入段必须逐字节不变（插桩只追加，不改写在先的函数/全局导入语义）。
  // V3 之前不比较 import，导致 import 描述符被改写后仍放行（D02/D13）。
  if orig.imports.length() != instrumented.imports.length() {
    violations.push({
      code: "VF-301",
      func: -1,
      offset: -1,
      message: "import count changed: " + orig.imports.length().to_string() + " vs " + instrumented.imports.length().to_string(),
    })
  } else {
    let mut k = 0
    while k < orig.imports.length() {
      if !import_equal(orig.imports[k], instrumented.imports[k]) {
        violations.push({
          code: "VF-301",
          func: -1,
          offset: -1,
          message: "import changed: " + orig.imports[k].module_name + "." + orig.imports[k].field_name,
        })
      }
      k = k + 1
    }
  }
  // 函数体逐指令比较
  let n = orig.codes.length()
  if n != erased_bodies.length() {
    violations.push({ code: "VF-301", func: -1, offset: -1, message: "function count mismatch after erase" })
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
        message: "instruction count mismatch after erase: " + a.length().to_string() + " vs " + b.length().to_string(),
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
    // 局部变量声明必须一致
    if orig.codes[fi].locals.length() != instrumented.codes[fi].locals.length() {
      violations.push({ code: "VF-301", func: fi, offset: -1, message: "locals mismatch" })
    }
    fi = fi + 1
  }
  // 原代码不得访问新增全局（VF-302）：检查擦除后的函数体
  let mut g = 0
  while g < erased_bodies.length() {
    for instr in erased_bodies[g] {
      if instr.opcode == 0x23 || instr.opcode == 0x24 {
        match instr.imm {
          @wasm.Imm::Idx(i) => {
            if i == abi.fuel_global || i == abi.status_global {
              violations.push({
                code: "VF-302",
                func: g,
                offset: instr.offset,
                message: "original code accesses ABI global",
              })
            }
          }
          _ => ()
        }
      }
    }
    g = g + 1
  }
  // 非追加式改动（VF-303）：原导出前缀必须保留
  let n_exp = orig.exports.length()
  if instrumented.exports.length() < n_exp {
    violations.push({ code: "VF-303", func: -1, offset: -1, message: "original exports removed" })
  } else {
    let mut e = 0
    while e < n_exp {
      if instrumented.exports[e].name != orig.exports[e].name ||
        instrumented.exports[e].index != orig.exports[e].index {
        violations.push({ code: "VF-303", func: -1, offset: -1, message: "export prefix changed: " + orig.exports[e].name })
      }
      e = e + 1
    }
  }
  // 原函数前缀必须保留（类型索引与函数体数量）
  if instrumented.funcs.length() < orig.funcs.length() {
    violations.push({ code: "VF-303", func: -1, offset: -1, message: "original functions removed" })
  }
  // 原全局前缀必须保留
  if instrumented.globals.length() < orig.globals.length() {
    violations.push({ code: "VF-303", func: -1, offset: -1, message: "original globals removed" })
  }
  // 原有类型条目必须保留
  if instrumented.types.length() < orig.types.length() {
    violations.push({ code: "VF-303", func: -1, offset: -1, message: "original types removed" })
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
    (@wasm.Imm::MemArg(a1, a2), @wasm.Imm::MemArg(b1, b2)) => a1 == b1 && a2 == b2
    (@wasm.Imm::BlockType(x), @wasm.Imm::BlockType(y)) => x == y
    (@wasm.Imm::CallIndirect(x1, x2), @wasm.Imm::CallIndirect(y1, y2)) => x1 == y1 && x2 == y2
    (@wasm.Imm::RefType(x), @wasm.Imm::RefType(y)) => x == y
    (@wasm.Imm::ValTypes(x), @wasm.Imm::ValTypes(y)) => byte_arrays_equal(x, y)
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
fn int_arrays_equal(a : Array[Int], b : Array[Int]) -> Bool {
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
