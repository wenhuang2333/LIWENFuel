///|
/// 构造一份合法收据，供 §3.3 规范编码测试复用。
fn sample_cert() -> @cert.Certificate {
  @cert.Certificate::{
    spec: "LFS-1",
    spec_version: "LFS-1",
    cost_model_id: "cost-v1",
    support_profile: "core-mvp",
    abi_version: "LFS-1.abi.1",
    rule_id: "29c4f2e4f979920a",
    rule_sha256: "29c4f2e4f979920a1ea6f38ee4a2006b3bbed27e9aff6fe7ecf1e13c75fd1055",
    enforcement: "strict",
    policy: "eager",
    emit: "inline",
    start_fuel: 100000000L,
    max_segment_cost: 1L,
    max_overrun_fuel: 0L,
    opcode_coverage: 209L,
    charge_points: 1L,
    orig_sha256: "32e9891a0e1e1e1e1e1e1e1e1e1e1e1e1e1e1e1e1e1e1e1e1e1e1e1e1e1e1e1e",
    erased_sha256: "39d749fd0e1e1e1e1e1e1e1e1e1e1e1e1e1e1e1e1e1e1e1e1e1e1e1e1e1e1e1e",
    tool: "liwenfuel@0.1.0",
  }
}

///|
test "§3.3 receipt carries spec_version, cost_model_id and support_profile" {
  let cert = sample_cert()
  let back = @cert.parse_certificate(cert.to_bytes())
  assert_true(back is Some(_))
  match back {
    Some(c) => {
      assert_eq(c.spec_version, "LFS-1")
      assert_eq(c.cost_model_id, "cost-v1")
      assert_eq(c.support_profile, "core-mvp")
      assert_eq(c.rule_sha256.length(), 64)
    }
    None => abort("expected parse success")
  }
}

///|
test "§3.3 receipt round-trips byte-for-byte (canonical encoding)" {
  let cert = sample_cert()
  let b = cert.to_bytes()
  match @cert.parse_certificate(b) {
    Some(c2) => assert_eq(c2.to_bytes(), b)
    None => abort("expected parse success")
  }
}

///|
test "§3.3 oversized certificate payload is rejected" {
  let big = Bytes::make(@cert.CERT_MAX_BYTES + 1, b' ')
  assert_true(@cert.parse_certificate(big) is None)
}

///|
test "§3.3 duplicate key is rejected" {
  let one = sample_cert().to_bytes()
  let s = @utf8.decode(one.exact_view()) catch { _ => abort("utf8") }
  let tampered = @utf8.encode(
    s[0:s.length() - 1].to_owned() + ",\"rule_id\":\"deadbeefdeadbeef\"}",
  )
  assert_true(@cert.parse_certificate(tampered) is None)
}

///|
test "§3.3 unknown key is rejected" {
  let one = sample_cert().to_bytes()
  let s = @utf8.decode(one.exact_view()) catch { _ => abort("utf8") }
  let tampered = @utf8.encode(s[0:s.length() - 1].to_owned() + ",\"injected\":1}")
  assert_true(@cert.parse_certificate(tampered) is None)
}

///|
test "§3.3 invalid UTF-8 payload is rejected" {
  let bad : Bytes = b"{\"rule_id\":\"\xff\xfe\"}"
  assert_true(@cert.parse_certificate(bad) is None)
}
