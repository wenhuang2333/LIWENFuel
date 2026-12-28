///|
/// C3/C4 跨组件预算上下文与 `component-receipt-v2` 的黑盒测试。

///|
fn bc_policy_sha() -> String {
  "aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"
}

///|
fn bc_module(label : String) -> @component.ComponentModuleBinding {
  let _ = label
  @component.ComponentModuleBinding::{
    module_sha256: "1111111111111111111111111111111111111111111111111111111111111111",
    policy_sha256: bc_policy_sha(),
    ruleset_v2_sha256: "bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb",
  }
}

///|
fn bc_run_three() -> @component.InvocationBudgetContext raise {
  let ctx = @component.InvocationBudgetContext::new(
    "inv-A-B-C",
    1000L,
    4,
    bc_policy_sha(),
  )
  match ctx.enter_frame(1, "A", 10L) {
    Ok(g) => assert_eq(g.initial_fuel, 990L)
    Err(_) => fail("A enter")
  }
  match ctx.exit_frame(1, "A", 900L, 5L, 0) {
    Ok(_) => ()
    Err(_) => fail("A exit")
  }
  match ctx.enter_frame(2, "B", 20L) {
    Ok(g) => assert_eq(g.initial_fuel, 875L)
    Err(_) => fail("B enter")
  }
  match ctx.exit_frame(2, "B", 800L, 5L, 0) {
    Ok(_) => ()
    Err(_) => fail("B exit")
  }
  match ctx.enter_frame(3, "C", 30L) {
    Ok(g) => assert_eq(g.initial_fuel, 765L)
    Err(_) => fail("C enter")
  }
  match ctx.exit_frame(3, "C", 700L, 5L, 0) {
    Ok(_) => ()
    Err(_) => fail("C exit")
  }
  ctx
}

///|
test "component C3: sequential A -> B -> C conserves fuel" {
  let ctx = bc_run_three()
  assert_eq(ctx.current_depth, 0)
  assert_eq(ctx.open_frames(), 0)
  assert_eq(ctx.remaining_fuel, 695L)
  assert_eq(ctx.consumed(), 305L)
  assert_eq(ctx.frames.length(), 3)
  assert_eq(ctx.frames[0].entry_fuel, 990L)
  assert_eq(ctx.frames[0].exit_fuel, 900L)
  assert_eq(ctx.frames[1].entry_fuel, 875L)
  assert_eq(ctx.frames[2].entry_fuel, 765L)
}

///|
test "component C3: enter checks fuel and depth" {
  let ctx = @component.InvocationBudgetContext::new(
    "inv-limits",
    50L,
    1,
    bc_policy_sha(),
  )
  match ctx.enter_frame(1, "A", 40L) {
    Ok(_) => ()
    Err(_) => fail("first enter")
  }
  match ctx.enter_frame(2, "B", 0L) {
    Ok(_) => fail("depth limit not enforced")
    Err(e) =>
      match e {
        @component.BudgetError::StackDepthExceeded(_, _) => ()
        _ => fail("wrong depth error")
      }
  }
  match ctx.exit_frame(1, "A", 10L, 0L, 0) {
    Ok(_) => ()
    Err(_) => fail("exit")
  }
  match ctx.enter_frame(1, "A", 11L) {
    Ok(_) => fail("fuel limit not enforced")
    Err(e) =>
      match e {
        @component.BudgetError::FuelExhausted(_, _) => ()
        _ => fail("wrong fuel error")
      }
  }
}

///|
test "component C3: trap never refunds consumed fuel" {
  let ctx = @component.InvocationBudgetContext::new(
    "inv-trap",
    100L,
    2,
    bc_policy_sha(),
  )
  match ctx.enter_frame(1, "A", 10L) {
    Ok(_) => ()
    Err(_) => fail("enter")
  }
  match ctx.exit_frame_trap(1, "A", 1) {
    Ok(frame) => {
      assert_eq(frame.exit_fuel, 0L)
      assert_eq(frame.status, 1)
    }
    Err(_) => fail("trap exit")
  }
  assert_eq(ctx.remaining_fuel, 0L)
  assert_eq(ctx.consumed(), 100L)
  assert_eq(ctx.current_depth, 0)
}

///|
test "component C3: exit rejects fuel inflation" {
  let ctx = @component.InvocationBudgetContext::new(
    "inv-inflate",
    100L,
    2,
    bc_policy_sha(),
  )
  match ctx.enter_frame(1, "A", 10L) {
    Ok(_) => ()
    Err(_) => fail("enter")
  }
  match ctx.exit_frame(1, "A", 91L, 0L, 0) {
    Ok(_) => fail("fuel inflation accepted")
    Err(e) =>
      match e {
        @component.BudgetError::FuelInflation(_, _) => ()
        _ => fail("wrong error")
      }
  }
  // 失败的退出不改变深度与余额。
  assert_eq(ctx.current_depth, 1)
  assert_eq(ctx.remaining_fuel, 90L)
}

///|
test "component C4: component-receipt-v2 verifies" {
  let ctx = bc_run_three()
  let receipt = @component.make_component_receipt_v2(
    "cccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccc",
    ctx,
    [bc_module("1111"), bc_module("2222")],
  )
  let check = @component.verify_component_receipt_v2(receipt)
  if !check.ok {
    let b = StringBuilder()
    for m in check.mismatches {
      b.write_string(m + "; ")
    }
    fail(b.to_string())
  }
  assert_eq(check.recomputed_sha256, receipt.receipt_sha256)
  assert_eq(receipt.final_remaining_fuel, 695L)
  assert_eq(receipt.root_fuel_budget, 1000L)
}

///|
test "component C4: tampered exit above entry is rejected" {
  let base = @component.make_component_receipt_v2(
    "cccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccc",
    bc_run_three(),
    [bc_module("1111")],
  )
  let frames = base.context.frames
  frames[1] = { ..frames[1], exit_fuel: frames[1].entry_fuel + 50L, }
  let tampered = { ..base, context: { ..base.context, frames, }, }.seal()
  let check = @component.verify_component_receipt_v2(tampered)
  assert_true(!check.ok)
}

///|
test "component C4: budget reset between frames is rejected" {
  let base = @component.make_component_receipt_v2(
    "cccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccc",
    bc_run_three(),
    [bc_module("1111")],
  )
  let frames = base.context.frames
  // 在 B 帧把入口余额抬回接近根预算：典型的跨组件预算重置。
  frames[1] = { ..frames[1], entry_fuel: 999L, }
  let tampered = { ..base, context: { ..base.context, frames, }, }.seal()
  let check = @component.verify_component_receipt_v2(tampered)
  assert_true(!check.ok)
}

///|
test "component C4: double-counted exit is rejected" {
  let base = @component.make_component_receipt_v2(
    "cccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccc",
    bc_run_three(),
    [bc_module("1111")],
  )
  let frames = base.context.frames
  // 让总账比 root - final 多扣一次，模拟重复计费。
  frames[2] = { ..frames[2], canonical_abi_lower_cost: 6L, }
  let tampered = { ..base, context: { ..base.context, frames, }, }.seal()
  let check = @component.verify_component_receipt_v2(tampered)
  assert_true(!check.ok)
}

///|
test "component C4: trap fuel refund is rejected" {
  let ctx = @component.InvocationBudgetContext::new(
    "inv-trap-receipt",
    100L,
    2,
    bc_policy_sha(),
  )
  match ctx.enter_frame(1, "A", 10L) {
    Ok(_) => ()
    Err(_) => fail("enter")
  }
  match ctx.exit_frame_trap(1, "A", 1) {
    Ok(_) => ()
    Err(_) => fail("trap exit")
  }
  let base = @component.make_component_receipt_v2(
    "cccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccc",
    ctx,
    [bc_module("1111")],
  )
  // 伪造“Trap 后退款”：把 exit_fuel 和最终余额同时抬回入口值。
  let frames = base.context.frames
  frames[0] = { ..frames[0], exit_fuel: 90L, status: 1, }
  let refunded = {
    ..base,
    final_remaining_fuel: 90L,
    context: { ..base.context, remaining_fuel: 90L, frames, },
  }.seal()
  let check = @component.verify_component_receipt_v2(refunded)
  assert_true(!check.ok)
}

///|
test "component C4: policy hash mismatch is rejected" {
  let base = @component.make_component_receipt_v2(
    "cccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccc",
    bc_run_three(),
    [bc_module("1111")],
  )
  let bad_module : @component.ComponentModuleBinding = {
    module_sha256: "dddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddd",
    policy_sha256: "eeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeee",
    ruleset_v2_sha256: "bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb",
  }
  let tampered = { ..base, modules: [bad_module], }.seal()
  let check = @component.verify_component_receipt_v2(tampered)
  assert_true(!check.ok)
}

///|
test "component C4: seal tamper is rejected" {
  let base = @component.make_component_receipt_v2(
    "cccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccc",
    bc_run_three(),
    [bc_module("1111")],
  )
  let tampered = {
    ..base,
    receipt_sha256: "ffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffff",
  }
  let check = @component.verify_component_receipt_v2(tampered)
  assert_true(!check.ok)
  assert_eq(check.recomputed_sha256, base.receipt_sha256)
}

///|
test "component C4: canonical hash resists delimiter injection (CM-07)" {
  let ctx1 = @component.InvocationBudgetContext::new(
    "inv-1",
    100L,
    2,
    bc_policy_sha(),
  )
  match ctx1.enter_frame(1, "a|100|0|0|0|0\nframe|2|b", 0L) {
    Ok(_) => ()
    Err(_) => fail("enter1")
  }
  match ctx1.exit_frame(1, "a|100|0|0|0|0\nframe|2|b", 90L, 0L, 0) {
    Ok(_) => ()
    Err(_) => fail("exit1")
  }
  let ctx2 = @component.InvocationBudgetContext::new(
    "inv-1",
    100L,
    2,
    bc_policy_sha(),
  )
  match ctx2.enter_frame(1, "a", 0L) {
    Ok(_) => ()
    Err(_) => fail("enter2a")
  }
  match ctx2.exit_frame(1, "a", 100L, 0L, 0) {
    Ok(_) => ()
    Err(_) => fail("exit2a")
  }
  match ctx2.enter_frame(2, "b", 0L) {
    Ok(_) => ()
    Err(_) => fail("enter2b")
  }
  match ctx2.exit_frame(2, "b", 90L, 0L, 0) {
    Ok(_) => ()
    Err(_) => fail("exit2b")
  }
  let graph_sha = "cccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccc"
  let r1 = @component.make_component_receipt_v2(graph_sha, ctx1, [
    bc_module("1"),
  ])
  let r2 = @component.make_component_receipt_v2(graph_sha, ctx2, [
    bc_module("1"),
  ])
  assert_true(r1.receipt_sha256 != r2.receipt_sha256)
  assert_true(@component.verify_component_receipt_v2(r1).ok)
  assert_true(@component.verify_component_receipt_v2(r2).ok)
}

///|
test "component C4: rejects empty modules and lower_cost exceeding exit_fuel (MS-04)" {
  let empty_mods = @component.make_component_receipt_v2(
    "cccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccc",
    bc_run_three(),
    [],
  )
  assert_true(!@component.verify_component_receipt_v2(empty_mods).ok)
  let base = @component.make_component_receipt_v2(
    "cccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccc",
    bc_run_three(),
    [bc_module("1")],
  )
  let frames = base.context.frames
  frames[0] = { ..frames[0], canonical_abi_lower_cost: 901L, }
  let bad_lower = { ..base, context: { ..base.context, frames, }, }.seal()
  assert_true(!@component.verify_component_receipt_v2(bad_lower).ok)
}
