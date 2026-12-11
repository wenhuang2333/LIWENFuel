///|
/// 回归：无条件转移后的死区内若含嵌套 `if`/`block`/`loop`，验证器不得在
/// 死区里的指令上要求计量点（路线图 §5.1 官方套件暴露的真实缺陷）。
///
/// 形态：`(block (if (br 0 ...) (then ..) (else ..)))`。
/// 规划器把整段视为死区不放置计量；验证器此前在进入嵌套 `if` 时清掉 `dead`，
/// 于是在死区内产生假的 VF-201。修复后两者一致。
fn dead_code_seed() -> Bytes {
  // 函数体：block; if; br 0; else; end; end; end（形似 r5.wat 的结构）
  // 这里直接用字节构造：block(result i32) if(result i32) br 0 ... end end end
  let body : Bytes = b"\x02\x7f\x04\x7f\x0c\x00\x05\x41\x00\x0b\x0b\x41\x01\x0b"
  build_module(body, false, false, "run")
}

///|
test "verify: dead code inside nested if does not yield false VF-201" {
  let seed = dead_code_seed()
  let res = @instrument.instrument(seed, @instrument.Config::default()) catch {
    e => abort("instrument failed: " + e.describe())
  }
  let cfg = @verify.VerifyConfig::{
    exact: false,
    cost: @cost.default_cost_model(),
    prefix: "__lf_",
    check_lazy: false,
    check_points: true,
  }
  let report = @verify.verify(res.bytes, Some(seed), cfg)
  if !report.ok {
    for v in report.violations {
      println(v.code + " " + v.message)
    }
  }
  assert_true(report.ok)
}

///|
/// 回归：死区里的动态成本指令不得要求辅助调用（路线图 §5.1 官方套件
/// 的 br/return/unreachable 测试暴露的真实缺陷）。
///
/// 形态：`(block (i32.const 0) (br 0) (memory.grow) (drop))`。
test "verify: dead dynamic instruction does not yield VF-205" {
  // block; i32.const 0; br 0; memory.grow; drop; end; end
  let body : Bytes = b"\x02\x40\x41\x00\x0c\x00\x40\x00\x1a\x0b\x0b"
  let report = instrument_and_verify(body, true) catch {
    _ => abort("instrument/verify failed")
  }
  if !report.ok {
    for v in report.violations {
      println(v.code + " " + v.message)
    }
  }
  assert_true(report.ok)
}

///|
/// 断言模块能插桩并通过验证。
fn dead_code_assert_ok(body : Bytes, with_memory : Bool) -> Unit raise {
  let report = instrument_and_verify(body, with_memory) catch {
    _ => abort("instrument/verify failed")
  }
  if !report.ok {
    for v in report.violations {
      println(v.code + " " + v.message)
    }
  }
  assert_true(report.ok)
}

///|
/// 回归：`block; unreachable; block; nop; end; i32.const 1; drop; end; end`
/// 中内层 block 的 end 只关闭嵌套层，外层块仍在死区；`i32.const` 与 `drop`
/// 不得被要求计量点。
test "verify: one-level dead block does not clear the outer dead flag" {
  // block; unreachable; block; nop; end; i32.const 1; drop; end; end
  dead_code_assert_ok(b"\x02\x40\x00\x02\x40\x01\x0b\x41\x01\x1a\x0b\x0b", false)
}

///|
/// 回归：两层嵌套 `block`/`loop` 的死区，内层 end 依次关闭后仍保持死区，
/// 直到最外层 end 才恢复可达。
test "verify: two-level dead nesting keeps the dead flag until the outer end" {
  // block; unreachable; block; loop; nop; end; end; i32.const 1; drop; end; end
  dead_code_assert_ok(
    b"\x02\x40\x00\x02\x40\x03\x40\x01\x0b\x0b\x41\x01\x1a\x0b\x0b",
    false,
  )
}

///|
/// 回归：死区内的 `if`/`else` 嵌套，else 与内层 end 都不能清掉外层死区。
test "verify: dead if-else nesting does not revive the outer block" {
  // block; unreachable; if; nop; else; nop; end; i32.const 1; drop; end; end
  dead_code_assert_ok(
    b"\x02\x40\x00\x04\x40\x01\x05\x01\x0b\x41\x01\x1a\x0b\x0b",
    false,
  )
}

///|
/// 回归：死区内嵌套 `block` 且含 `memory.grow`，不得因误判可达而产生 VF-205。
test "verify: dead memory.grow inside nested block yields no VF-205" {
  // block; unreachable; block; i32.const 0; memory.grow; drop; end; end; end
  dead_code_assert_ok(
    b"\x02\x40\x00\x02\x40\x41\x00\x40\x00\x1a\x0b\x0b\x0b",
    true,
  )
}
