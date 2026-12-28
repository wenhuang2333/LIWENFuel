///|
/// Pass 2：IEEE-754 确定性净化（Doc 03 §2.3，ADR-106）。
///
/// 只对 A 类（f32 算术/舍入/`demote_f64`）与 B 类（f64 算术/舍入/
/// `promote_f32`）插入 `call $__lf_canon_f32/f64`。C 类 `abs`/`neg`/
/// `copysign`、D 类整数转换、E 类常量/加载/重解释一律保持原比特。
///
/// 插入位置是**紧接在浮点指令之后**，单条 `call`（2–3 字节），因此
/// V3 逆序擦除只需检查并剥离这一条调用，复杂度 O(1)。

///|
/// `(f32) -> (f32)` 规范 Quiet NaN 辅助函数体。
///
/// ```
/// local.get 0
/// i32.const 0x7FC00000
/// f32.reinterpret_i32
/// local.get 0
/// local.get 0
/// f32.eq
/// select
/// end
/// ```
pub fn build_canon_f32_body() -> @wasm.FuncBody {
  {
    locals: [],
    instrs: [
      idx(0x20, 0),
      i32_const(0x7FC00000),
      op(0xBE), // f32.reinterpret_i32
      idx(0x20, 0),
      idx(0x20, 0),
      op(0x5B), // f32.eq
      op(0x1B), // select
      end(),
    ],
  }
}

///|
/// `(f64) -> (f64)` 规范 Quiet NaN 辅助函数体。
///
/// ```
/// local.get 0
/// i64.const 0x7FF8000000000000
/// f64.reinterpret_i64
/// local.get 0
/// local.get 0
/// f64.eq
/// select
/// end
/// ```
pub fn build_canon_f64_body() -> @wasm.FuncBody {
  {
    locals: [],
    instrs: [
      idx(0x20, 0),
      i64_const(0x7FF8000000000000L),
      op(0xBF), // f64.reinterpret_i64
      idx(0x20, 0),
      idx(0x20, 0),
      op(0x61), // f64.eq
      op(0x1B), // select
      end(),
    ],
  }
}

///|
/// 在 A/B 类浮点指令后插入规范化调用。
///
/// - `elided_indices` 中值为 `true` 的指令下标会被跳过（供 `opt-v1`
///   的 NaN 格消除标明“结果被浮点比较消费，无需规范化”）。
/// - 返回 `(新函数体, 插入调用数)`。
pub fn rewrite_body_nan_canon(
  body : @wasm.FuncBody,
  canon_f32_fn : Int32,
  canon_f64_fn : Int32,
  elided_indices : Map[Int32, Bool],
) -> (@wasm.FuncBody, Int32) {
  let instrs : Array[@wasm.Instr] = []
  let mut inserted = 0
  let mut i = 0
  while i < body.instrs.length() {
    let ins = body.instrs[i]
    instrs.push(ins)
    let elided = match elided_indices.get(i) {
      Some(v) => v
      None => false
    }
    if !elided {
      if @wasm.needs_nan_canon_f32(ins.opcode) {
        instrs.push(idx(0x10, canon_f32_fn))
        inserted = inserted + 1
      } else if @wasm.needs_nan_canon_f64(ins.opcode) {
        instrs.push(idx(0x10, canon_f64_fn))
        inserted = inserted + 1
      }
    }
    i = i + 1
  }
  ({ locals: body.locals, instrs, }, inserted)
}
