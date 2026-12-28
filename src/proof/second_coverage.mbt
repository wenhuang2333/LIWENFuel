///|
/// Coverage Proof 的第二扫描器（检查器专用）。
///
/// 它不调用 `@verify.coverage_evidence` 或 `@verify.scan_function`，而是按
/// LFS-1 §4.4–§4.8 的规则重新识别片段、擦除插桩指令、维护死区并切分
/// 分段。与验证器一样，只共享 Wasm 解码器和 `cost-v1` 成本表；这两项
/// 以及本实现都登记在证明对象的 `checker.shared_tcb` 中。
///
/// 结构仍属于研究原型：片段形态按固定操作码序列匹配，覆盖 `core-mvp.1`
/// 的 Core Module 子集。无法识别的结构不会被静默跳过；它与声明见证的
/// 差异会由逐字段比对暴露为反例。

///|
priv enum SecondFragKind {
  EagerFrag
  ChargeFrag
  CheckFrag
  DynFrag
}

///|
priv struct SecondFrag {
  kind : SecondFragKind
  amount : Int64
  target : Int32
  len : Int32
}

///|
priv struct SecondCharge {
  pos : Int32
  amount : Int64
  has_check : Bool
}

///|
priv struct SecondSeg {
  start : Int32
  length : Int32
  cost : Int32
  is_loop_head : Bool
  is_entry : Bool
  call_target : Int32
}

///|
priv struct SecondScan {
  erased : Array[@wasm.Instr]
  charges : Array[SecondCharge]
  segments : Array[SecondSeg]
  max_segment_cost : Int32
  dyn_calls : Array[(Int32, Int32)]
  dyn_sites : Array[(Int32, Int32)]
}

///|
priv struct SecondCoverageEvidence {
  witnesses : Array[SecondCoverage]
  erased_sha256 : String
  erased_bodies : Array[Array[@wasm.Instr]]
  erased_locals : Array[Array[@wasm.LocalDecl]]
  invariant_errors : Array[(Int32, String)]
}

///|
priv struct SecondCoverage {
  func : Int32
  erased_instructions : Int32
  segments : Int32
  charges : Int32
  charge_total : Int64
  max_segment_cost : Int32
  dynamic_calls : Int32
  dynamic_sites : Int32
  segments_sha256 : String
  charges_sha256 : String
  dynamic_sha256 : String
}

///|
priv struct SecondCoverageAbi {
  original_functions : Int32
  imported_functions : Int32
  fuel_global : Int32
  exhaust_function : Int32
  dyn_functions : Array[Int32]
}

///|
fn second_coverage_abi(m : @wasm.Module) -> SecondCoverageAbi {
  let n_funcs = m.funcs.length()
  let imported_functions = m.imported_func_count()
  let has_helpers = n_funcs >= 7 && m.codes.length() == n_funcs
  let exhaust_function = if has_helpers {
    n_funcs - 7 + imported_functions
  } else {
    -1
  }
  let dyn_functions : Array[Int32] = if has_helpers {
    [
      n_funcs - 3 + imported_functions,
      n_funcs - 2 + imported_functions,
      n_funcs - 1 + imported_functions,
    ]
  } else {
    [-1, -1, -1]
  }
  let n_globals = m.globals.length()
  let fuel_global = if n_globals >= 2 {
    n_globals - 2 + m.imported_global_count()
  } else {
    -1
  }
  {
    original_functions: if n_funcs >= 7 {
      n_funcs - 7
    } else {
      0
    },
    imported_functions,
    fuel_global,
    exhaust_function,
    dyn_functions,
  }
}

///|
fn second_coverage_evidence(metered : Bytes) -> SecondCoverageEvidence? {
  let m = second_module_from_bytes(metered) catch { _ => return None }
  let abi = second_coverage_abi(m)
  let out : Array[SecondCoverage] = []
  let erased_bodies : Array[Array[@wasm.Instr]] = []
  let erased_locals : Array[Array[@wasm.LocalDecl]] = []
  let invariant_errors : Array[(Int32, String)] = []
  let mut fi = 0
  while fi < abi.original_functions && fi < m.codes.length() {
    let scan = second_coverage_scan(m.codes[fi].instrs, abi)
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
      segments_sha256: second_coverage_segments_digest(scan),
      charges_sha256: second_coverage_charges_digest(scan),
      dynamic_sha256: second_coverage_dynamic_digest(scan),
    })
    match second_coverage_invariant_error(scan, abi) {
      Some(message) => invariant_errors.push((fi, message))
      None => ()
    }
    match second_coverage_edge_error(scan, abi) {
      Some(message) => invariant_errors.push((fi, message))
      None => ()
    }
    erased_bodies.push(scan.erased)
    erased_locals.push(m.codes[fi].locals)
    fi = fi + 1
  }
  let erased_sha256 = second_coverage_erased_digest(m, erased_bodies)
  Some({
    witnesses: out,
    erased_sha256,
    erased_bodies,
    erased_locals,
    invariant_errors,
  })
}

///|
/// 独立检查覆盖见证的内部一致性：每个分段起点恰有一条足额扣费，
/// 每个动态成本指令前恰有一条对应种类的辅助调用，且没有游离记录。
///
/// 这些性质在 `verify` 的 V2 中已有检查；这里由第二扫描器从自己的
/// 指令序列重新判断，避免只相信验证器的结论。
fn second_coverage_invariant_error(
  scan : SecondScan,
  abi : SecondCoverageAbi,
) -> String? {
  let used_charges : Array[Bool] = Array::make(scan.charges.length(), false)
  for seg in scan.segments {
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
      return Some("segment at " + seg.start.to_string() + " has no charge")
    }
    used_charges[found] = true
    if scan.charges[found].amount < seg.cost.to_int64() {
      return Some(
        "charge at " +
        seg.start.to_string() +
        " is " +
        scan.charges[found].amount.to_string() +
        ", below segment cost " +
        seg.cost.to_string(),
      )
    }
  }
  let mut c = 0
  while c < scan.charges.length() {
    let charge = scan.charges[c]
    if !used_charges[c] && !(charge.pos == 0 && charge.amount == 0L) {
      return Some(
        "stray charge of " +
        charge.amount.to_string() +
        " at position " +
        charge.pos.to_string(),
      )
    }
    c = c + 1
  }
  let used_calls : Array[Bool] = Array::make(scan.dyn_calls.length(), false)
  for (pos, opcode) in scan.dyn_sites {
    let kind = second_coverage_dynamic_code(opcode)
    if kind < 0 || kind >= abi.dyn_functions.length() {
      continue
    }
    let want = abi.dyn_functions[kind]
    let mut total = 0
    let mut matching = 0
    let mut k = 0
    while k < scan.dyn_calls.length() {
      if scan.dyn_calls[k].0 == pos {
        used_calls[k] = true
        total = total + 1
        if scan.dyn_calls[k].1 == want {
          matching = matching + 1
        }
      }
      k = k + 1
    }
    if total == 0 {
      return Some(
        "dynamic instruction at " + pos.to_string() + " has no helper call",
      )
    }
    if total > 1 {
      return Some(
        "dynamic instruction at " +
        pos.to_string() +
        " has " +
        total.to_string() +
        " helper calls",
      )
    }
    if matching != 1 {
      return Some(
        "dynamic helper at position " +
        pos.to_string() +
        " does not match the instruction kind",
      )
    }
  }
  let mut k = 0
  while k < scan.dyn_calls.length() {
    if !used_calls[k] {
      return Some(
        "stray dynamic helper call at position " +
        scan.dyn_calls[k].0.to_string(),
      )
    }
    k = k + 1
  }
  None
}

///|
/// 独立检查入口、分支目标和循环回边是否都落在已扣费的分段上。
///
/// 分支目标是标签深度，不是字节偏移；这里用第二扫描器自己的控制栈把
/// `block` / `loop` / `if` 与各自的 `end` 配对，再核对每个可达目标。
/// 目标可以是分段起点、分段内部，或一串零成本 `end` 之后的位置；其他
/// 情况说明执行可能进入未计量的代码。
fn second_coverage_edge_error(
  scan : SecondScan,
  abi : SecondCoverageAbi,
) -> String? {
  let instrs = scan.erased
  let n = instrs.length()
  let live = second_coverage_liveness(instrs)
  let ends : Array[Int32] = Array::make(n, -1)
  let open : Array[Int32] = []
  let mut i = 0
  while i < n {
    let code = instrs[i].opcode
    if code == 0x02 || code == 0x03 || code == 0x04 {
      open.push(i)
    } else if code == 0x0B && open.length() > 0 {
      let start = open[open.length() - 1]
      let _ = open.pop()
      ends[start] = i
    }
    i = i + 1
  }
  let first = second_coverage_first_chargeable(instrs, live, abi, 0)
  if first < n {
    match second_coverage_segment_at(scan.segments, first) {
      Some(_) => ()
      None =>
        return Some(
          "entry position " + first.to_string() + " has no charged segment",
        )
    }
  }
  let stack : Array[Int32] = []
  i = 0
  while i < n {
    let code = instrs[i].opcode
    if code == 0x02 || code == 0x03 || code == 0x04 {
      stack.push(i)
    } else if code == 0x0B {
      if stack.length() > 0 {
        let _ = stack.pop()
      }
    }
    if code == 0x03 && live[i] {
      let body = second_coverage_first_chargeable(instrs, live, abi, i + 1)
      if body < n {
        match second_coverage_segment_at(scan.segments, body) {
          Some(_) => ()
          None =>
            return Some(
              "loop at " + i.to_string() + " has no charged segment at its body",
            )
        }
      }
    }
    if (
        code == 0x0C ||
        code == 0x0D ||
        code == 0x0E ||
        code == 0xD5 ||
        code == 0xD6
      ) &&
      live[i] {
      let labels : Array[Int32] = []
      if code == 0x0E {
        match instrs[i].imm {
          @wasm.Imm::BrTable(ts, default) => {
            for t in ts {
              labels.push(t)
            }
            labels.push(default)
          }
          _ => ()
        }
      } else {
        match instrs[i].imm {
          @wasm.Imm::Idx(l) => labels.push(l)
          _ => ()
        }
      }
      for label in labels {
        match second_coverage_label_target(instrs, ends, stack, label) {
          Some(target) =>
            if !second_coverage_target_covered(
                instrs,
                scan.segments,
                abi,
                target,
              ) {
              return Some(
                "branch at " +
                i.to_string() +
                " targets position " +
                target.to_string() +
                " without a charged segment",
              )
            }
          None =>
            return Some(
              "branch at " +
              i.to_string() +
              " has an unresolved label " +
              label.to_string(),
            )
        }
      }
    }
    i = i + 1
  }
  None
}

///|
fn second_coverage_first_chargeable(
  instrs : Array[@wasm.Instr],
  live : Array[Bool],
  abi : SecondCoverageAbi,
  start : Int32,
) -> Int32 {
  let mut i = start
  while i < instrs.length() {
    if live[i] && second_coverage_cost(abi.imported_functions, instrs[i]) > 0 {
      return i
    }
    i = i + 1
  }
  i
}

///|
/// 标记擦除序列中每条指令是否在可达代码里。
///
/// 与擦除阶段使用同一套死区规则，但输入已经是擦除后的序列。
fn second_coverage_liveness(instrs : Array[@wasm.Instr]) -> Array[Bool] {
  let live : Array[Bool] = Array::make(instrs.length(), true)
  let mut dead = false
  let mut dead_depth = 0
  let mut i = 0
  while i < instrs.length() {
    let code = instrs[i].opcode
    live[i] = !dead
    if dead {
      if code == 0x02 || code == 0x03 || code == 0x04 {
        dead_depth = dead_depth + 1
      } else if code == 0x05 {
        if dead_depth == 0 {
          dead = false
        }
      } else if code == 0x0B {
        if dead_depth > 0 {
          dead_depth = dead_depth - 1
        } else {
          dead = false
        }
      }
    } else if second_coverage_unconditional(code) {
      dead = true
      dead_depth = 0
    }
    i = i + 1
  }
  live
}

///|
fn second_coverage_segment_at(
  segments : Array[SecondSeg],
  pos : Int32,
) -> SecondSeg? {
  for seg in segments {
    if seg.start == pos {
      return Some(seg)
    }
  }
  None
}

///|
fn second_coverage_position_covered(
  segments : Array[SecondSeg],
  pos : Int32,
  n : Int32,
) -> Bool {
  if pos >= n {
    return true
  }
  for seg in segments {
    if seg.start == pos {
      return true
    }
    if seg.start < pos && pos < seg.start + seg.length {
      return true
    }
  }
  false
}

///|
fn second_coverage_target_covered(
  instrs : Array[@wasm.Instr],
  segments : Array[SecondSeg],
  abi : SecondCoverageAbi,
  pos : Int32,
) -> Bool {
  let mut p = pos
  while p < instrs.length() {
    if second_coverage_position_covered(segments, p, instrs.length()) {
      return true
    }
    if second_coverage_cost(abi.imported_functions, instrs[p]) == 0 {
      p = p + 1
      continue
    }
    return false
  }
  true
}

///|
fn second_coverage_label_target(
  instrs : Array[@wasm.Instr],
  ends : Array[Int32],
  stack : Array[Int32],
  label : Int32,
) -> Int32? {
  if label == stack.length() {
    return Some(instrs.length())
  }
  let idx = stack.length() - 1 - label
  if idx < 0 || idx >= stack.length() {
    return None
  }
  let open = stack[idx]
  if instrs[open].opcode == 0x03 {
    return Some(open + 1)
  }
  if ends[open] < 0 {
    return None
  }
  Some(ends[open] + 1)
}

///|
/// 直接比较擦除后的业务结构与原模块的函数体。
///
/// 擦除摘要只把擦除结果与证书声明绑定；这里额外把每条擦除后的指令与
/// 原模块逐字节比较（忽略字节偏移），使“擦除后比对业务结构”不再只依赖
/// 验证器的 V3。返回第一个不一致的函数与说明。
fn second_coverage_structure_error(
  original : Bytes,
  second : SecondCoverageEvidence,
) -> (Int32, String)? {
  let orig = second_module_from_bytes(original) catch {
    _ => return Some((-1, "cannot decode the original module"))
  }
  if orig.codes.length() != second.erased_bodies.length() {
    return Some(
      (
        -1,
        "original has " +
        orig.codes.length().to_string() +
        " function bodies, erased result has " +
        second.erased_bodies.length().to_string(),
      ),
    )
  }
  let mut fi = 0
  while fi < orig.codes.length() {
    let a = orig.codes[fi]
    let b = second.erased_bodies[fi]
    let b_locals = second.erased_locals[fi]
    if a.locals.length() != b_locals.length() {
      return Some((fi, "local declaration count differs"))
    }
    let mut li = 0
    while li < a.locals.length() {
      if a.locals[li].count != b_locals[li].count ||
        a.locals[li].valtype != b_locals[li].valtype {
        return Some((fi, "local declaration " + li.to_string() + " differs"))
      }
      li = li + 1
    }
    if a.instrs.length() != b.length() {
      return Some(
        (
          fi,
          "original has " +
          a.instrs.length().to_string() +
          " instructions, erased result has " +
          b.length().to_string(),
        ),
      )
    }
    let mut ii = 0
    while ii < a.instrs.length() {
      let x = second_encode_instr(a.instrs[ii])
      let y = second_encode_instr(b[ii])
      if x != y {
        return Some(
          (
            fi,
            "instruction " +
            ii.to_string() +
            " differs from the original at opcode 0x" +
            a.instrs[ii].opcode.to_string(),
          ),
        )
      }
      ii = ii + 1
    }
    fi = fi + 1
  }
  None
}

///|
fn second_coverage_erased_digest(
  m : @wasm.Module,
  erased_bodies : Array[Array[@wasm.Instr]],
) -> String {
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
  let customs : Array[@wasm.Custom] = []
  for c in m.customs {
    if c.name != @cert.CERT_SECTION_NAME {
      customs.push(c)
    }
  }
  let erased = second_encode_module({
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
  second_sha256_hex(erased)
}

///|
fn second_coverage_scan(
  instrs : Array[@wasm.Instr],
  abi : SecondCoverageAbi,
) -> SecondScan {
  let erased : Array[@wasm.Instr] = []
  let charges : Array[SecondCharge] = []
  let dyn_calls : Array[(Int32, Int32)] = []
  let dyn_sites : Array[(Int32, Int32)] = []
  let mut dead = false
  let mut dead_depth = 0
  let mut i = 0
  while i < instrs.length() {
    match second_coverage_fragment(instrs, i, abi) {
      Some(frag) => {
        match frag.kind {
          DynFrag => if !dead { dyn_calls.push((erased.length(), frag.target)) }
          _ =>
            charges.push({
              pos: erased.length(),
              amount: frag.amount,
              has_check: second_frag_has_check(frag.kind),
            })
        }
        i = i + frag.len
      }
      None => {
        let code = instrs[i].opcode
        if second_coverage_dynamic_code(code) >= 0 && !dead {
          dyn_sites.push((erased.length(), code))
        }
        erased.push(instrs[i])
        if dead {
          if code == 0x02 || code == 0x03 || code == 0x04 {
            dead_depth = dead_depth + 1
          } else if code == 0x05 {
            if dead_depth == 0 {
              dead = false
            }
          } else if code == 0x0B {
            if dead_depth > 0 {
              dead_depth = dead_depth - 1
            } else {
              dead = false
            }
          }
        } else if second_coverage_unconditional(code) {
          dead = true
          dead_depth = 0
        }
        i = i + 1
      }
    }
  }
  let segments = second_coverage_rescan(erased, abi)
  let mut max_cost = 0
  for s in segments {
    if s.cost > max_cost {
      max_cost = s.cost
    }
  }
  {
    erased,
    charges,
    segments,
    max_segment_cost: max_cost,
    dyn_calls,
    dyn_sites,
  }
}

///|
fn second_coverage_fragment(
  instrs : Array[@wasm.Instr],
  i : Int32,
  abi : SecondCoverageAbi,
) -> SecondFrag? {
  let n = instrs.length()
  if i + 9 < n &&
    instrs[i].opcode == 0x23 &&
    second_coverage_idx(instrs[i].imm, abi.fuel_global) &&
    instrs[i + 1].opcode == 0x42 &&
    instrs[i + 2].opcode == 0x7D &&
    instrs[i + 3].opcode == 0x24 &&
    second_coverage_idx(instrs[i + 3].imm, abi.fuel_global) &&
    instrs[i + 4].opcode == 0x23 &&
    second_coverage_idx(instrs[i + 4].imm, abi.fuel_global) &&
    instrs[i + 5].opcode == 0x42 &&
    instrs[i + 6].opcode == 0x53 &&
    instrs[i + 7].opcode == 0x04 &&
    second_coverage_void_block(instrs[i + 7].imm) &&
    instrs[i + 8].opcode == 0x10 &&
    second_coverage_idx(instrs[i + 8].imm, abi.exhaust_function) &&
    instrs[i + 9].opcode == 0x0B {
    let amount = match instrs[i + 1].imm {
      @wasm.Imm::I64(v) => v
      _ => 0L
    }
    let zero = match instrs[i + 5].imm {
      @wasm.Imm::I64(v) => v == 0L
      _ => false
    }
    if !zero {
      return None
    }
    return Some({ kind: EagerFrag, amount, target: -1, len: 10, })
  }
  if i + 3 < n &&
    instrs[i].opcode == 0x23 &&
    second_coverage_idx(instrs[i].imm, abi.fuel_global) &&
    instrs[i + 1].opcode == 0x42 &&
    instrs[i + 2].opcode == 0x7D &&
    instrs[i + 3].opcode == 0x24 &&
    second_coverage_idx(instrs[i + 3].imm, abi.fuel_global) {
    let amount = match instrs[i + 1].imm {
      @wasm.Imm::I64(v) => v
      _ => 0L
    }
    return Some({ kind: ChargeFrag, amount, target: -1, len: 4, })
  }
  if i + 5 < n &&
    instrs[i].opcode == 0x23 &&
    second_coverage_idx(instrs[i].imm, abi.fuel_global) &&
    instrs[i + 1].opcode == 0x42 &&
    instrs[i + 2].opcode == 0x53 &&
    instrs[i + 3].opcode == 0x04 &&
    second_coverage_void_block(instrs[i + 3].imm) &&
    instrs[i + 4].opcode == 0x10 &&
    second_coverage_idx(instrs[i + 4].imm, abi.exhaust_function) &&
    instrs[i + 5].opcode == 0x0B {
    let zero = match instrs[i + 1].imm {
      @wasm.Imm::I64(v) => v == 0L
      _ => false
    }
    if !zero {
      return None
    }
    return Some({ kind: CheckFrag, amount: 0L, target: -1, len: 6, })
  }
  if i < n && instrs[i].opcode == 0x10 {
    match instrs[i].imm {
      @wasm.Imm::Idx(t) =>
        if second_coverage_contains(abi.dyn_functions, t) {
          return Some({ kind: DynFrag, amount: 0L, target: t, len: 1, })
        }
      _ => ()
    }
  }
  None
}

///|
fn second_frag_has_check(kind : SecondFragKind) -> Bool {
  match kind {
    EagerFrag | CheckFrag => true
    _ => false
  }
}

///|
fn second_coverage_idx(imm : @wasm.Imm, want : Int32) -> Bool {
  match imm {
    @wasm.Imm::Idx(i) => i == want
    _ => false
  }
}

///|
fn second_coverage_void_block(imm : @wasm.Imm) -> Bool {
  match imm {
    @wasm.Imm::BlockType(v) => v == b'\x40'
    _ => false
  }
}

///|
fn second_coverage_contains(xs : Array[Int32], v : Int32) -> Bool {
  for x in xs {
    if x == v {
      return true
    }
  }
  false
}

///|
fn second_coverage_rescan(
  instrs : Array[@wasm.Instr],
  abi : SecondCoverageAbi,
) -> Array[SecondSeg] {
  let out : Array[SecondSeg] = []
  let mut seg_start = 0
  let mut seg_cost = 0
  let mut seg_is_loop = false
  let mut seg_has_instr = false
  let mut seg_call_target = -1
  let mut next_is_loop_head = false
  let mut dead = false
  let mut dead_depth = 0
  let mut i = 0
  while i < instrs.length() {
    let instr = instrs[i]
    let code = instr.opcode
    if code == 0x02 || code == 0x03 || code == 0x04 {
      if !dead {
        if !seg_has_instr {
          seg_start = i
        }
        seg_cost = seg_cost +
          second_coverage_cost(abi.imported_functions, instr)
        if next_is_loop_head && seg_cost > 0 {
          seg_is_loop = true
          next_is_loop_head = false
        }
        seg_has_instr = true
      } else {
        dead_depth = dead_depth + 1
      }
      second_coverage_flush(
        out,
        seg_start,
        i + 1,
        seg_cost,
        seg_is_loop,
        i == 0,
        seg_call_target,
      )
      seg_cost = 0
      seg_is_loop = false
      seg_call_target = -1
      seg_has_instr = false
      if code == 0x03 {
        next_is_loop_head = true
      }
      i = i + 1
    } else if code == 0x05 {
      if !dead {
        if !seg_has_instr {
          seg_start = i
        }
        seg_cost = seg_cost +
          second_coverage_cost(abi.imported_functions, instr)
        seg_has_instr = true
      }
      second_coverage_flush(
        out,
        seg_start,
        i + 1,
        seg_cost,
        seg_is_loop,
        i == 0,
        seg_call_target,
      )
      seg_cost = 0
      seg_is_loop = false
      seg_call_target = -1
      seg_has_instr = false
      if dead_depth == 0 {
        dead = false
      }
      i = i + 1
    } else if code == 0x0B {
      second_coverage_flush(
        out,
        seg_start,
        i,
        seg_cost,
        seg_is_loop,
        i == 0,
        seg_call_target,
      )
      seg_cost = 0
      seg_is_loop = false
      seg_call_target = -1
      seg_has_instr = false
      if dead_depth > 0 {
        dead_depth = dead_depth - 1
      } else {
        dead = false
      }
      i = i + 1
    } else if second_coverage_terminator(code) {
      if !dead {
        if !seg_has_instr {
          seg_start = i
          if next_is_loop_head {
            seg_is_loop = true
            next_is_loop_head = false
          }
        }
        seg_cost = seg_cost +
          second_coverage_cost(abi.imported_functions, instr)
        if code == 0x12 {
          match instr.imm {
            @wasm.Imm::Idx(t) => seg_call_target = t
            _ => seg_call_target = 0
          }
        } else if code == 0x13 || code == 0x15 {
          seg_call_target = 0
        }
        seg_has_instr = true
      }
      second_coverage_flush(
        out,
        seg_start,
        i + 1,
        seg_cost,
        seg_is_loop,
        i == 0,
        seg_call_target,
      )
      seg_cost = 0
      seg_is_loop = false
      seg_call_target = -1
      seg_has_instr = false
      if second_coverage_unconditional(code) {
        dead = true
      }
      i = i + 1
    } else {
      if !dead {
        if !seg_has_instr {
          seg_start = i
          if next_is_loop_head {
            seg_is_loop = true
            next_is_loop_head = false
          }
        }
        seg_cost = seg_cost +
          second_coverage_cost(abi.imported_functions, instr)
        if code == 0x10 || code == 0x14 {
          match instr.imm {
            @wasm.Imm::Idx(t) => seg_call_target = t
            _ => seg_call_target = 0
          }
        } else if code == 0x11 {
          seg_call_target = 0
        }
        seg_has_instr = true
      }
      i = i + 1
    }
  }
  second_coverage_flush(
    out,
    seg_start,
    instrs.length(),
    seg_cost,
    seg_is_loop,
    false,
    seg_call_target,
  )
  out
}

///|
fn second_coverage_flush(
  out : Array[SecondSeg],
  start : Int32,
  end_pos : Int32,
  cost : Int32,
  is_loop : Bool,
  entry_hint : Bool,
  call_target : Int32,
) -> Unit {
  if cost > 0 {
    let is_entry = entry_hint || start == 0
    let length = if end_pos > start { end_pos - start } else { 0 }
    if length > 0 {
      out.push({
        start,
        length,
        cost,
        is_loop_head: is_loop,
        is_entry,
        call_target,
      })
    }
  }
}

///|
fn second_coverage_cost(imported_funcs : Int32, instr : @wasm.Instr) -> Int32 {
  if instr.opcode == 0x10 {
    match instr.imm {
      @wasm.Imm::Idx(idx) =>
        if idx < imported_funcs {
          second_import_call_cost()
        } else {
          second_static_cost(0x10)
        }
      _ => second_static_cost(0x10)
    }
  } else {
    second_segment_cost(instr.opcode)
  }
}

///|
fn second_coverage_terminator(code : Int32) -> Bool {
  match code {
    0x0C | 0x0D | 0x0E | 0x0F | 0x12 | 0x13 | 0x00 | 0xD5 | 0xD6 => true
    _ => false
  }
}

///|
fn second_coverage_unconditional(code : Int32) -> Bool {
  match code {
    0x0C | 0x0E | 0x0F | 0x12 | 0x13 | 0x00 => true
    _ => false
  }
}

///|
fn second_coverage_dynamic_code(code : Int32) -> Int32 {
  match code {
    0x40 => 0
    0xFC0A | 0xFC0B => 1
    0xFC08 | 0xFC0C | 0xFC0E => 2
    _ => -1
  }
}

///|
fn second_coverage_segments_digest(scan : SecondScan) -> String {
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
  second_sha256_hex(@utf8.encode(b.to_string()))
}

///|
fn second_coverage_charges_digest(scan : SecondScan) -> String {
  let b = StringBuilder()
  for c in scan.charges {
    b.write_string(c.pos.to_string())
    b.write_char(':')
    b.write_string(c.amount.to_string())
    b.write_char(':')
    b.write_string(if c.has_check { "1" } else { "0" })
    b.write_char('\n')
  }
  second_sha256_hex(@utf8.encode(b.to_string()))
}

///|
fn second_coverage_dynamic_digest(scan : SecondScan) -> String {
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
  second_sha256_hex(@utf8.encode(b.to_string()))
}
