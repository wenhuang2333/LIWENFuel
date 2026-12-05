///|
/// 计量语义测试（路线图 Phase 1：Strict / Bounded-Lazy 封口）。
///
/// 这些测试守住三条契约：
/// 1. Strict 在每个计量点都带检查；Bounded-Lazy 只在检查点带检查。
/// 2. Bounded-Lazy 输出可证明的 `max_overrun_fuel`；含无法限定的动态指令时拒绝。
/// 3. `verify` 能按策略检查检查点完整性（VF-204），并把 `verification_level`
///    与 `erased_sha256` 暴露到报告。

///|
/// 构造只含给定策略的插桩结果。
fn instrument_policy(body : Bytes, lazy : Bool) -> @instrument.InstrumentResult raise {
  let input = build_module(body, false, false, "run")
  let cfg = @instrument.Config::{
    policy: if lazy {
      @instrument.Policy::BoundedLazy
    } else {
      @instrument.Policy::Strict
    },
    emit: @instrument.Emit::Inline,
    start_fuel: 100000000L,
    prefix: "__lf_",
    dynamic: @instrument.DynamicMode::Helper,
    keep_debug: false,
    cert: true,
  }
  @instrument.instrument(input, cfg)
}

///|
/// 从字节里读出 `liwenfuel.cert` 的 JSON 文本。
fn cert_text(mod_bytes : Bytes) -> String raise {
  let m = @wasm.decode_module(mod_bytes)
  let mut out = ""
  for c in m.customs {
    if c.name == "liwenfuel.cert" {
      out = @utf8.decode_lossy(c.payload)
    }
  }
  out
}

///|
/// 直线函数：strict 与 bounded-lazy 都能验证，且检查点完整性检查通过。
test "Phase1 straight-line: strict and bounded-lazy both verify with check-point proof" {
  // i32.const 1 ; i32.const 2 ; i32.add ; end
  let body = b"\x41\x01\x41\x02\x6a\x0b"
  let strict = instrument_policy(body, false)
  let laz = instrument_policy(body, true)
  let input = build_module(body, false, false, "run")
  // strict：每段带检查（check_lazy=false ⇒ 要求每段带检查）
  let rs = @verify.verify(strict.bytes, Some(input), @verify.VerifyConfig::{
    exact: false, cost: @cost.default_cost_model(), prefix: "__lf_",
    check_lazy: false, check_points: true,
  })
  assert_true(rs.ok)
  // bounded-lazy：只有检查点带检查
  let rl = @verify.verify(laz.bytes, Some(input), @verify.VerifyConfig::{
    exact: false, cost: @cost.default_cost_model(), prefix: "__lf_",
    check_lazy: true, check_points: true,
  })
  assert_true(rl.ok)
  assert_eq(rs.verification_level, "original-bound")
}

///|
/// 直线函数的 bounded-lazy 超额上界等于“入口段之后的累计成本”。
test "Phase1 bounded-lazy overrun is a provable non-negative bound" {
  // i32.const 1 ; i32.const 2 ; i32.add ; end —— 段内 3 条，成本 3
  let laz = instrument_policy(b"\x41\x01\x41\x02\x6a\x0b", true)
  assert_true(laz.max_overrun_fuel >= 0)
  // 直线函数只有入口一个检查点，因此上界应等于整段成本
  assert_eq(laz.max_overrun_fuel, 3)
}

///|
/// strict 的 `max_overrun_fuel` 为 0：检查后剩余非负才执行本段。
test "Phase1 strict max_overrun_fuel is 0" {
  let s = instrument_policy(b"\x41\x01\x41\x02\x6a\x0b", false)
  assert_eq(s.max_overrun_fuel, 0)
}

///|
/// 含 `memory.grow`（成本依赖运行期数据）时，bounded-lazy 必须拒绝，而不是给出假上界。
test "Phase1 bounded-lazy refuses unbounded dynamic cost" {
  let input = build_module(b"\x41\x01\x40\x00\x1a\x0b", true, false, "run")
  let cfg = @instrument.Config::{
    policy: @instrument.Policy::BoundedLazy,
    emit: @instrument.Emit::Inline,
    start_fuel: 100000000L,
    prefix: "__lf_",
    dynamic: @instrument.DynamicMode::Helper,
    keep_debug: false,
    cert: true,
  }
  let err = try @instrument.instrument(input, cfg) catch { e => e } noraise {
    _ => abort("expected rejection for unbounded dynamic cost under bounded-lazy")
  }
  assert_eq(err.code(), "LF-E002")
}

///|
/// 环头：bounded-lazy 的片段带检查（环头是检查点），strict 也带检查。
test "Phase1 loop head carries a check under bounded-lazy" {
  // loop ; i32.const 1 ; br 0 ; end ; end
  let body = b"\x03\x40\x41\x01\x0c\x00\x0b\x0b"
  let laz = instrument_policy(body, true)
  let m = @wasm.decode_module(laz.bytes)
  // 函数体里至少应出现一条 i64.lt_s（检查片段的一部分）
  let mut has_check = false
  for i in m.codes[0].instrs {
    if i.opcode == 0x53 {
      has_check = true
    }
  }
  assert_true(has_check)
}

///|
/// 证书里应带完整 rule_sha256、enforcement 与 max_overrun_fuel。
test "Phase1 certificate carries rule_sha256, enforcement, max_overrun_fuel" {
  let laz = instrument_policy(b"\x41\x2a\x0b", true)
  let text = cert_text(laz.bytes)
  assert_true(text.contains("rule_sha256"))
  assert_true(text.contains("enforcement"))
  assert_true(text.contains("bounded_lazy"))
  assert_true(text.contains("max_overrun_fuel"))
}
///|
/// I-01：计量收据（receipt）应携带第三方核验所需的声明。
test "I-01 receipt carries coverage, abi version and overrun" {
  let input = build_module(b"\x41\x01\x41\x02\x6a\x0b", false, false, "run")
  let out = @instrument.instrument(input, @instrument.Config::default())
  let m = @wasm.decode_module(out.bytes)
  let mut payload = b""
  for c in m.customs {
    if c.name == "liwenfuel.cert" {
      payload = c.payload
    }
  }
  assert_true(payload.length() > 0)
  let cert = match @cert.parse_certificate(payload) {
    Some(c) => c
    None => abort("certificate did not parse")
  }
  // 规则身份：短 ID + 完整摘要
  assert_eq(cert.rule_id.length(), 16)
  assert_eq(cert.rule_sha256.length(), 64)
  // 强制级别与超额上界
  assert_eq(cert.enforcement, "strict")
  assert_eq(cert.max_overrun_fuel, 0L)
  // 覆盖率与检查点计数（收据的“计量声明”部分）
  assert_eq(cert.opcode_coverage, 209L)
  assert_true(cert.charge_points >= 1L)
  // ABI 版本与工具版本
  assert_eq(cert.abi_version, "LFS-1.abi.1")
  assert_eq(cert.tool, "liwenfuel@0.2.0")
}

///|
/// I-01：收据的键序是规范的一部分——序列化后必须按字典序排列且可往返。
test "I-01 receipt serializes deterministically and round-trips" {
  let input = build_module(b"\x41\x2a\x0b", false, false, "run")
  let out = @instrument.instrument(input, @instrument.Config::default())
  let m = @wasm.decode_module(out.bytes)
  let mut payload = b""
  for c in m.customs {
    if c.name == "liwenfuel.cert" {
      payload = c.payload
    }
  }
  let cert = match @cert.parse_certificate(payload) {
    Some(c) => c
    None => abort("certificate did not parse")
  }
  let again = cert.to_bytes()
  assert_eq(again, payload)
  let text = @utf8.decode_lossy(payload)
  // 键序检查：abi_version < charge_points < emit < enforcement < erased_sha256 ...
  let before = fn(a : String, b : String) -> Bool {
    let ia = find_pos(text, a)
    let ib = find_pos(text, b)
    match (ia, ib) {
      (Some(x), Some(y)) => x < y
      _ => false
    }
  }
  assert_true(before("\"abi_version\"", "\"charge_points\""))
  assert_true(before("\"charge_points\"", "\"emit\""))
  assert_true(before("\"emit\"", "\"enforcement\""))
  assert_true(before("\"enforcement\"", "\"erased_sha256\""))
  assert_true(before("\"rule_id\"", "\"rule_sha256\""))
}

///|
/// 在字符串中找子串的起始下标。
fn find_pos(s : String, needle : String) -> Int? {
  if needle.length() == 0 {
    return Some(0)
  }
  let mut i = 0
  while i + needle.length() <= s.length() {
    let mut k = 0
    let mut ok = true
    while k < needle.length() {
      if s[i + k] != needle[k] {
        ok = false
        break
      }
      k = k + 1
    }
    if ok {
      return Some(i)
    }
    i = i + 1
  }
  None
}
