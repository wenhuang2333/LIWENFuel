///|
/// Pass 4：浮点三值格抽象解释消除冗余 NaN 规范化（Doc 04 §2 Pass 4）。
///
/// ## 可验证的局部消除规则
///
/// 真正的消除决策只依赖一个 **2–3 条指令的局部窗口**，因此 `src/verify_v2`
/// 可以单趟独立复核，完全不需要重跑抽象解释器：
///
/// 1. `reason = "consumed_by_float_cmp"`（直接消费）：
///    A/B 类浮点算术指令 `i` 的结果在 `i + 1` 处被同类型浮点比较
///    （`f32/f64.{eq,ne,lt,gt,le,ge}`）立即消费。IEEE-754 比较对所有
///    NaN payload 产生**完全相同的 i32 布尔值**，因此结果位模式不可观测。
/// 2. `reason = "consumed_by_float_cmp"`（隔一个纯压栈）：
///    `i + 1` 是纯浮点压栈（`f32.const` / `f64.const` / `local.get` /
///    `global.get`），`i + 2` 是同类型浮点比较同时消费两者。验证器可对
///    已通过 Wasm 类型校验的模块直接信任栈类型：比较操作码本身已确定
///    两个操作数都是对应浮点类型。
///
/// 其他任何消费方式（`store`、`reinterpret`、`return`、`call`、局部变量、
/// 跨块）都**不消除**：非规范 NaN 位模式绝不能泄漏。
///
/// ## 下标约定
///
/// `ElidedNanSite.instr_idx` 指向**原始（pre-NaN）函数体**的指令下标。
/// Pass 2 是第一个修改函数体的 Pass，因此此处下标就是解码后的原始体。

///|
/// 浮点抽象值格：`Bot ⊏ NonNaN ⊏ CanonNaN ⊏ Top`。
#derive(Eq)
pub(all) enum FloatLattice {
  /// 不可达 / 无浮点值
  Bot
  /// 静态已知绝非 NaN
  NonNaN
  /// 若为 NaN 则必为规范位模式
  CanonNaN
  /// 可能含任意非规范 NaN payload
  Top
}

///|
/// 格的稳定名称。
pub fn FloatLattice::name(self : FloatLattice) -> String {
  match self {
    FloatLattice::Bot => "bot"
    FloatLattice::NonNaN => "non_nan"
    FloatLattice::CanonNaN => "canon_nan"
    FloatLattice::Top => "top"
  }
}

///|
/// 最小上界。用于抽象栈合并；保守方向永远是 `Top`。
pub fn FloatLattice::join(
  self : FloatLattice,
  other : FloatLattice,
) -> FloatLattice {
  match self {
    FloatLattice::Bot => other
    FloatLattice::NonNaN =>
      match other {
        FloatLattice::Bot => FloatLattice::NonNaN
        FloatLattice::NonNaN => FloatLattice::NonNaN
        _ => FloatLattice::Top
      }
    FloatLattice::CanonNaN =>
      match other {
        FloatLattice::Bot => FloatLattice::CanonNaN
        FloatLattice::CanonNaN => FloatLattice::CanonNaN
        _ => FloatLattice::Top
      }
    FloatLattice::Top => FloatLattice::Top
  }
}

///|
/// 指令结果的保守格值（只描述“该指令若产生浮点值”的格元素）。
///
/// 这只是给测试与统计用的上界说明；消除判定不使用它，而使用下面的局部规则。
pub fn producer_lattice(instr : @wasm.Instr) -> FloatLattice {
  let op = instr.opcode
  // D 类：整数转浮点，永不为 NaN。
  if (op >= 0xB2 && op <= 0xB5) || (op >= 0xB7 && op <= 0xBA) {
    return FloatLattice::NonNaN
  }
  // C 类：abs / neg 在非 NaN 输入上保持非 NaN；保守返回 Top。
  if op == 0x8B ||
    op == 0x8C ||
    op == 0x98 ||
    op == 0x99 ||
    op == 0x9A ||
    op == 0xA6 {
    return FloatLattice::Top
  }
  if @wasm.needs_nan_canon_f32(op) || @wasm.needs_nan_canon_f64(op) {
    return FloatLattice::Top
  }
  if op == 0x43 ||
    op == 0x44 ||
    op == 0x2A ||
    op == 0x2B ||
    op == 0xBE ||
    op == 0xBF ||
    op == 0x20 ||
    op == 0x23 {
    return FloatLattice::Top
  }
  FloatLattice::Bot
}

///|
/// 该操作码是否产生 f32 结果（A 类）。
fn is_f32_producer(op : Int32) -> Bool {
  @wasm.needs_nan_canon_f32(op)
}

///|
/// 该操作码是否产生 f64 结果（B 类）。
fn is_f64_producer(op : Int32) -> Bool {
  @wasm.needs_nan_canon_f64(op)
}

///|
/// 是否为对应类型的浮点比较。
fn is_cmp_for(is_f32 : Bool, op : Int32) -> Bool {
  if is_f32 {
    op >= 0x5B && op <= 0x60
  } else {
    op >= 0x61 && op <= 0x66
  }
}

///|
/// 是否为可隔在中间的纯浮点压栈指令。
fn is_pure_float_push(op : Int32) -> Bool {
  op == 0x20 || // local.get
  op == 0x23 || // global.get
  op == 0x43 || // f32.const
  op == 0x44 // f64.const
}

///|
/// 规划一个函数体的 NaN 消除站点。
///
/// 返回的站点按 `instr_idx` 升序，且每个产生指令至多登记一次。
pub fn plan_nan_elision(
  instrs : Array[@wasm.Instr],
) -> Array[@cert.ElidedNanSite] {
  let out : Array[@cert.ElidedNanSite] = []
  let n = instrs.length()
  let mut i = 0
  while i < n {
    let op = instrs[i].opcode
    let is_f32 = is_f32_producer(op)
    let is_f64 = is_f64_producer(op)
    if is_f32 || is_f64 {
      let mut elide = false
      if i + 1 < n && is_cmp_for(is_f32, instrs[i + 1].opcode) {
        elide = true
      } else if i + 2 < n &&
        is_pure_float_push(instrs[i + 1].opcode) &&
        is_cmp_for(is_f32, instrs[i + 2].opcode) {
        elide = true
      }
      if elide {
        out.push({ instr_idx: i, reason: "consumed_by_float_cmp", })
      }
    }
    i = i + 1
  }
  out
}
