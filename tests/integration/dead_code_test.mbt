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
