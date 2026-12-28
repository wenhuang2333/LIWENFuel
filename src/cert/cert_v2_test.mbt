///|
/// `cert-v2` / `OptWitness` 规范编解码测试（Doc 06 §1、Doc 04 §3）。
///
/// 每个测试都从“规范输出”出发，再逐字节篡改一处，确认严格解析器拒绝。

///|
/// 64 位小写十六进制摘要占位。
fn h64() -> String {
  "29c4f2e4f979920a1ea6f38ee4a2006b3bbed27e9aff6fe7ecf1e13c75fd1055"
}

///|
/// 一份合法 `cert-v2`。
fn sample_cert_v2() -> @cert.CertificateV2 {
  @cert.CertificateV2::{
    schema_version: @cert.CERT_V2_SCHEMA_VERSION,
    spec: "LFS-2",
    spec_version: "2.0.0",
    cost_model_id: "cost-v1",
    rule_sha256: h64(),
    support_profile: "core-lfs2.1",
    support_profile_sha256: h64(),
    abi_version: "lfs-abi-v2",
    abi_sha256: h64(),
    policy_sha256: h64(),
    opt_profile_sha256: h64(),
    opt_witness_sha256: h64(),
    trace_profile_sha256: h64(),
    ruleset_v2_sha256: h64(),
    enabled_passes: ["nan", "mem_quota", "stack_depth", "fuel", "opt_coalesce"],
    start_fuel: 100000L,
    max_segment_cost: 1L,
    max_overrun_fuel: 16L,
    max_coalesce_slack: 16L,
    max_stack_limit: 256,
    max_mem_pages: 64,
    max_tbl_elems: 1024,
    charge_points: 42L,
    orig_sha256: h64(),
    erased_sha256: h64(),
    tool: "liwenfuel/1.0.0",
  }
}

///|
/// 一份合法 `OptWitness`。
fn sample_witness() -> @cert.OptWitness {
  let region = @cert.CoalesceRegion::{
    start_idx: 12,
    end_idx: 29,
    hoisted_cost: 11L,
    min_cost: 9L,
    max_cost: 11L,
  }
  let site = @cert.ElidedNanSite::{
    instr_idx: 18,
    reason: "consumed_by_float_cmp",
  }
  let f = @cert.FuncOptWitness::{
    func_index: 3,
    coalesced_regions: [region],
    elided_leaf_stack: false,
    leaf_callee_margin: 1,
    elided_nan_sites: [site],
  }
  @cert.OptWitness::{
    schema_version: @cert.OPT_WITNESS_SCHEMA_VERSION,
    max_coalesce_slack: 16L,
    functions: [f],
  }
}

///|
/// 把第一处 `needle` 替换为 `repl`（仅测试用）。
fn replace_once(s : String, needle : String, repl : String) -> String {
  let mut i = 0
  let limit = s.length() - needle.length()
  while i <= limit {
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
      return s[0:i].to_owned() + repl + s[i + needle.length():].to_owned()
    }
    i = i + 1
  }
  s
}

///|
/// 严格解析是否失败。
fn cert_v2_rejects(text : String) -> Bool {
  try {
    let _ = @cert.parse_certificate_v2_strict(text)
    false
  } catch {
    _ => true
  }
}

///|
/// 严格解析 witness 是否失败。
fn witness_rejects(text : String) -> Bool {
  try {
    let _ = @cert.parse_opt_witness_strict(text)
    false
  } catch {
    _ => true
  }
}

///|
test "cert-v2: canonical round-trip" {
  let c = sample_cert_v2()
  let text = @cert.encode_certificate_v2(c)
  let back = @cert.parse_certificate_v2_strict(text)
  assert_eq(back.schema_version, "cert-v2")
  assert_eq(back.spec, "LFS-2")
  assert_eq(back.enabled_passes.length(), 5)
  assert_eq(back.start_fuel, 100000L)
  assert_eq(back.max_mem_pages, 64)
  assert_eq(@cert.encode_certificate_v2(back), text)
}

///|
test "cert-v2: duplicate key is rejected" {
  let text = @cert.encode_certificate_v2(sample_cert_v2())
  let tampered = text[0:text.length() - 1].to_owned() + ",\"tool\":\"dup\"}"
  assert_true(cert_v2_rejects(tampered))
}

///|
test "cert-v2: unknown key is rejected" {
  let text = @cert.encode_certificate_v2(sample_cert_v2())
  let tampered = text[0:text.length() - 1].to_owned() + ",\"injected\":1}"
  assert_true(cert_v2_rejects(tampered))
}

///|
test "cert-v2: trailing bytes are rejected" {
  let text = @cert.encode_certificate_v2(sample_cert_v2())
  assert_true(cert_v2_rejects(text + " "))
  assert_true(cert_v2_rejects(text + "{}"))
}

///|
test "cert-v2: non-integer and out-of-range fields are rejected" {
  let text = @cert.encode_certificate_v2(sample_cert_v2())
  assert_true(
    cert_v2_rejects(
      replace_once(text, "\"start_fuel\":100000", "\"start_fuel\":1.5"),
    ),
  )
  assert_true(
    cert_v2_rejects(
      replace_once(text, "\"max_mem_pages\":64", "\"max_mem_pages\":-1"),
    ),
  )
  assert_true(
    cert_v2_rejects(
      replace_once(text, "\"start_fuel\":100000", "\"start_fuel\":true"),
    ),
  )
}

///|
test "cert-v2: missing field is rejected" {
  let text = @cert.encode_certificate_v2(sample_cert_v2())
  assert_true(
    cert_v2_rejects(replace_once(text, ",\"tool\":\"liwenfuel/1.0.0\"", "")),
  )
}

///|
test "cert-v2: wrong schema and non-canonical key order are rejected" {
  let text = @cert.encode_certificate_v2(sample_cert_v2())
  assert_true(
    cert_v2_rejects(
      replace_once(
        text, "\"schema_version\":\"cert-v2\"", "\"schema_version\":\"cert-v1\"",
      ),
    ),
  )
  // 把 tool 移到最前面：键序不再规范。
  let reordered = "{\"tool\":\"liwenfuel/1.0.0\"," + text[1:].to_owned()
  assert_true(cert_v2_rejects(reordered))
}

///|
test "opt-witness: canonical round-trip and deterministic digest" {
  let w = sample_witness()
  let text = @cert.encode_opt_witness(w)
  let back = @cert.parse_opt_witness_strict(text)
  assert_eq(back.schema_version, "opt-witness-v1")
  assert_eq(back.functions.length(), 1)
  assert_eq(back.functions[0].coalesced_regions.length(), 1)
  assert_eq(back.functions[0].coalesced_regions[0].hoisted_cost, 11L)
  assert_eq(
    back.functions[0].elided_nan_sites[0].reason,
    "consumed_by_float_cmp",
  )
  assert_eq(@cert.encode_opt_witness(back), text)
  assert_eq(@cert.opt_witness_sha256(back), @cert.opt_witness_sha256(w))
  assert_eq(@cert.opt_witness_sha256(w).length(), 64)
}

///|
test "opt-witness: changed slack changes the digest" {
  let w = sample_witness()
  let altered = { ..w, max_coalesce_slack: 15L, }
  assert_true(@cert.opt_witness_sha256(w) != @cert.opt_witness_sha256(altered))
}

///|
test "opt-witness: strict parser rejects unknown keys and bad schema" {
  let text = @cert.encode_opt_witness(sample_witness())
  assert_true(
    witness_rejects(text[0:text.length() - 1].to_owned() + ",\"extra\":1}"),
  )
  assert_true(
    witness_rejects(
      replace_once(
        text, "\"schema_version\":\"opt-witness-v1\"", "\"schema_version\":\"v2\"",
      ),
    ),
  )
  assert_true(witness_rejects(text + " "))
}

///|
test "ruleset-v2 hash is deterministic and domain-separated" {
  let a = @cert.compute_ruleset_v2_sha256(
    h64(),
    h64(),
    h64(),
    h64(),
    h64(),
    h64(),
  )
  let b = @cert.compute_ruleset_v2_sha256(
    h64(),
    h64(),
    h64(),
    h64(),
    h64(),
    h64(),
  )
  assert_eq(a, b)
  assert_eq(a.length(), 64)
  let c = @cert.compute_ruleset_v2_sha256(
    h64(),
    h64(),
    h64(),
    h64(),
    h64(),
    "00",
  )
  assert_true(a != c)
}

///|
/// P3 回归：cert-v2 输入上限按 UTF-8 字节数校验（而非 UTF-16 码元数）。
test "p3: cert-v2 parser enforces UTF-8 byte size limit" {
  // 12000 个 '中'：UTF-16 长度 12000 <= 32768，但 UTF-8 字节数 36000 > 32768。
  let big = String::make(12000, '中')
  let rejected = try {
    let _ = @cert.parse_certificate_v2_strict(big)
    false
  } catch {
    @cert.CertError::CertTooLarge => true
    _ => false
  } noraise {
    x => x
  }
  assert_true(rejected)
}

///|
/// P3 回归：OptWitness JSON 正确解码 UTF-16 代理对，并拒绝孤立代理项。
test "p3: opt-witness codec decodes surrogate pairs and rejects lone surrogates" {
  let base = @cert.encode_opt_witness(sample_witness())
  let literal_emoji = replace_once(
    base, "\"consumed_by_float_cmp\"", "\"😀\"",
  )
  let parsed = @cert.parse_opt_witness_strict(literal_emoji)
  assert_eq(parsed.functions[0].elided_nan_sites[0].reason, "😀")
  // 转义代理对会被正确解码为 U+1F600，只在规范性对比时以 CertNotCanonical 拒绝（非语法错误）。
  let paired = replace_once(
    base, "\"consumed_by_float_cmp\"", "\"\\uD83D\\uDE00\"",
  )
  let paired_not_canon = try {
    let _ = @cert.parse_opt_witness_strict(paired)
    false
  } catch {
    @cert.CertError::CertNotCanonical(_) => true
    _ => false
  } noraise {
    x => x
  }
  assert_true(paired_not_canon)
  // 孤立代理项必须在 JSON 解码层直接拒绝，不得进入规范性对比。
  for lone in ["\"\\uD83D\"", "\"\\uDE00\""] {
    let bad = replace_once(base, "\"consumed_by_float_cmp\"", lone)
    let bad_syntax = try {
      let _ = @cert.parse_opt_witness_strict(bad)
      false
    } catch {
      @cert.CertError::CertNotCanonical(_) => false
      _ => true
    } noraise {
      x => x
    }
    assert_true(bad_syntax)
  }
}
