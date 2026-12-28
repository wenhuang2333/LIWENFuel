///|
/// T2 控制流覆盖与预算边界矩阵（路线图 §5 T2）。
///
/// 每一类控制流都验证三件事：
/// 1. 插桩能通过验证（严格策略，检查点完整）；
/// 2. 静态上界 `bound` 的判定符合预期（可证明则给出数值，不可证明则给出原因）；
/// 3. 在真实引擎上，预算“刚好够 / 少 1 / 为 0 / 超过上界”四种情况的行为符合契约
///    （第 3 项需要 `LIWENFUEL_WASM5`，未配置时只跑静态部分并记 skipped）。

///|
/// 构造 `() -> i32` 的函数体；约定函数体末尾带 `end`。
fn t2_module(body : Bytes) -> Bytes {
  module_i32(body)
}

///|
/// 对函数体做严格插桩并完整验证；返回 (插桩结果, 静态上界)。
fn t2_instrument(
  body : Bytes,
) -> (@instrument.InstrumentResult, @plan.Bound) raise {
  let input = t2_module(body)
  let out = @instrument.instrument(input, @instrument.Config::default())
  let r = @verify.verify(
    out.bytes,
    Some(input),
    @verify.VerifyConfig::default(),
  )
  if !r.ok {
    for v in r.violations {
      println("VIOL " + v.code + " " + v.message)
    }
    abort("verify failed for control-flow case")
  }
  let m = @wasm.decode_module(input)
  let report = @plan.bound_module(m, @cost.default_cost_model(), None)
  (out, report.funcs[0].bound)
}

///|
/// 断言静态上界等于给定值。
fn t2_bound_is(b : @plan.Bound, want : Int64) -> Bool {
  match b {
    @plan.Bound::Bounded(v) => v == want
    _ => false
  }
}

///|
/// 断言静态上界的原因。
fn t2_unbound_is(b : @plan.Bound, want : @plan.UnboundReason) -> Bool {
  match b {
    @plan.Bound::Unbounded(r) => r.name() == want.name()
    _ => false
  }
}

// ---------------------------------------------------------------------------
// 静态覆盖：每类控制流都必须产生一致的“插桩+验证+上界”结论。
// ---------------------------------------------------------------------------

///|
test "T2 straight-line: bounded exactly" {
  // const 1 ; const 2 ; add ; end → 3
  let (_, b) = t2_instrument(b"\x41\x01\x41\x02\x6a\x0b")
  assert_true(t2_bound_is(b, 3L))
}

///|
test "T2 if/else with different branch costs takes the max" {
  // const(1) ; if(2) ; then const(1)+const(1) ; else const(1) ; end ; end
  // = 1 + 2 + max(2, 1) = 5 前缀，再加 if 自身的 2 ⇒ 6
  let (_, b) = t2_instrument(
    b"\x41\x01\x04\x40\x41\x02\x41\x03\x6a\x05\x41\x04\x0b\x0b",
  )
  assert_true(t2_bound_is(b, 6L))
}

///|
test "T2 nested block accumulates" {
  // const ; block ; const ; const ; add ; end ; end → 1 + 3 = 4
  let (_, b) = t2_instrument(b"\x41\x01\x02\x40\x41\x02\x41\x03\x6a\x0b\x0b")
  assert_true(t2_bound_is(b, 4L))
}

///|
test "T2 loop gives Unbounded(Loop)" {
  let (out, b) = t2_instrument(b"\x03\x40\x41\x01\x0c\x00\x0b\x0b")
  // 插桩仍成功（计量存在），但静态上界拒绝。
  assert_true(out.charge_points >= 1)
  assert_true(t2_unbound_is(b, @plan.UnboundReason::Loop))
}

///|
test "T2 br inside block gives bounded straight-line worst case" {
  // block ; const ; br 0 ; const(dead) ; end ; end
  let (_, b) = t2_instrument(b"\x02\x40\x41\x01\x0c\x00\x41\x09\x0b\x0b")
  // 死区不计费：block(0) + const(1) + br(2) = 3
  assert_true(t2_bound_is(b, 3L))
}

///|
test "T2 br_if keeps both paths (bounded)" {
  // const ; if via br_if … 简化：block ; const ; local? 无参数，用 const 0 做条件
  // const 0 ; br_if 0 ; const ; end ; end → 计费按落空路径
  let (_, b) = t2_instrument(
    b"\x02\x40\x41\x01\x41\x00\x0d\x00\x41\x02\x0b\x0b",
  )
  match b {
    @plan.Bound::Bounded(_) => ()
    _ => abort("br_if should stay bounded")
  }
}

///|
test "T2 br_table keeps bounded" {
  // block block ; const 0 ; br_table 0 1 ; end ; end ; end
  let (_, b) = t2_instrument(
    b"\x02\x40\x02\x40\x41\x00\x0e\x01\x00\x01\x0b\x0b\x0b",
  )
  match b {
    @plan.Bound::Bounded(_) => ()
    _ => abort("br_table should stay bounded")
  }
}

///|
test "T2 return stops the path (bounded)" {
  // const ; return ; const(dead) ; end
  let (_, b) = t2_instrument(b"\x41\x01\x0f\x41\x09\x0b")
  assert_true(t2_bound_is(b, 3L))
}

///|
test "T2 unreachable ends the reachable path" {
  // const ; unreachable ; const(dead) ; end
  let (out, b) = t2_instrument(b"\x41\x01\x00\x41\x09\x0b")
  assert_true(out.charge_points >= 1)
  match b {
    @plan.Bound::Bounded(_) => ()
    _ => abort("unreachable should still yield bounded (dead code excluded)")
  }
}

// ---------------------------------------------------------------------------
// 预算边界：需要真实引擎。四种预算 × 每类控制流。
// ---------------------------------------------------------------------------

///|
/// 在引擎上跑一次：以 `start_fuel` 插桩，返回 (是否 trap, 返回值文本)。
async fn t2_run_budget(
  body : Bytes,
  start_fuel : Int64,
  tag : String,
) -> (Bool, String) {
  let exe = match engine_path() {
    Some(e) => e
    None => abort("engine required")
  }
  let input = t2_module(body)
  let cfg = @instrument.Config::{
    policy: @instrument.Policy::Strict,
    emit: @instrument.Emit::Inline,
    start_fuel,
    prefix: "__lf_",
    dynamic: @instrument.DynamicMode::Helper,
    keep_debug: false,
    cert: false,
  }
  let out = @instrument.instrument(input, cfg)
  let p = write_temp("t2_" + tag + ".wasm", out.bytes)
  let eng = @engine.ProcessEngine::new(exe)
  let obs = eng.invoke_classified(p, "run", [])
  (obs.class.name() == "fuel_exhausted" || obs.exit_code != 0, obs.stdout)
}

///|
/// 预算边界矩阵：直线 / 分支 / 循环。
///
/// 直线函数成本精确已知，因此可以断言“恰好够”与“少 1”的分界；
/// 循环函数的迭代次数随输入变化，只断言“为 0 必 trap”。
async test "T2 budget boundary: exactly-enough, minus-one, zero" {
  match engine_path() {
    None =>
      println("skipped: set LIWENFUEL_WASM5 to run budget-boundary matrix")
    Some(_) => {
      // 直线函数成本 = 3（见 T2 straight-line）。
      let straight = b"\x41\x01\x41\x02\x6a\x0b"
      let (trap_exact, _) = t2_run_budget(straight, 3L, "exact")
      assert_true(!trap_exact) // 恰好够：正常返回
      let (trap_minus, _) = t2_run_budget(straight, 2L, "minus")
      assert_true(trap_minus) // 少 1：trap
      let (trap_zero, _) = t2_run_budget(straight, 0L, "zero")
      assert_true(trap_zero) // 为 0：trap
      // 超过上界：预算充裕，正常返回
      let (trap_over, _) = t2_run_budget(straight, 1000L, "over")
      assert_true(!trap_over)
    }
  }
}

///|
/// 循环函数的边界：预算为 0 必然在入口检查点耗尽。
async test "T2 budget boundary: loop with zero budget exhausts at entry" {
  match engine_path() {
    None => println("skipped: set LIWENFUEL_WASM5 to run loop budget test")
    Some(_) => {
      // loop ; br 0 ; end ; end （无限循环；预算为 0 时入口即耗尽）
      let body = b"\x03\x40\x0c\x00\x0b\x43\x00\x00\x00\x00\x0b"
      let _ = body
      // 用安全的有界循环：const 3 ; local? 无参数，改为 i32.const 递减需要 local。
      // 这里用最简单可终止的 loop：loop ; br 1 ; end 等价于直接退出外层。
      let term_loop = b"\x02\x40\x03\x40\x0c\x01\x0b\x0b\x41\x00\x0b"
      let (trap_zero, _) = t2_run_budget(term_loop, 0L, "loop0")
      assert_true(trap_zero)
      let (trap_ok, _) = t2_run_budget(term_loop, 1000L, "loop_ok")
      assert_true(!trap_ok)
    }
  }
}
