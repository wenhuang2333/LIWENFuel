///|
/// 构造一份合法收据，供 §3.3 规范编码测试复用。
fn sample_cert() -> @cert.Certificate {
  let h = "29c4f2e4f979920a1ea6f38ee4a2006b3bbed27e9aff6fe7ecf1e13c75fd1055"
  @cert.Certificate::{
    schema_version: @cert.CERT_SCHEMA_VERSION,
    spec: "LFS-1",
    spec_version: "LFS-1",
    cost_model_id: "cost-v1",
    support_profile: "core-mvp.1",
    support_profile_sha256: h,
    abi_version: "LFS-1.abi.1",
    abi_sha256: h,
    rule_id: "29c4f2e4f979920a",
    rule_sha256: h,
    dynamic_cost_sha256: h,
    policy_sha256: h,
    ruleset_sha256: h,
    enforcement: "strict",
    policy: "eager",
    emit: "inline",
    start_fuel: 100000000L,
    max_segment_cost: 1L,
    max_overrun_fuel: 0L,
    opcode_coverage: 209L,
    charge_points: 1L,
    orig_sha256: h,
    erased_sha256: h,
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
      assert_eq(c.support_profile, "core-mvp.1")
      assert_eq(c.rule_sha256.length(), 64)
      assert_eq(c.schema_version, @cert.CERT_SCHEMA_VERSION)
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
  let tampered = @utf8.encode(
    s[0:s.length() - 1].to_owned() + ",\"injected\":1}",
  )
  assert_true(@cert.parse_certificate(tampered) is None)
}

///|
test "§3.3 invalid UTF-8 payload is rejected" {
  let bad : Bytes = b"{\"rule_id\":\"\xff\xfe\"}"
  assert_true(@cert.parse_certificate(bad) is None)
}

// ---------------------------------------------------------------------------
// R-01：严格 schema 的拒绝面。缺字段、空值、类型/范围不符、非规范编码
// 都必须拒绝，且原因要可区分（便于定位是哪一层挡住的）。
// ---------------------------------------------------------------------------

///|
/// 从样本收据里删掉一个字段（连同相邻的逗号），返回新的载荷。
fn cert_without(key : String) -> Bytes raise {
  let one = sample_cert().to_bytes()
  let s = @utf8.decode(one.exact_view())
  let quoted = "\"" + key + "\":"
  match find_sub(s, quoted) {
    Some(at) => {
      let mut start = at
      if start > 0 && s[start - 1].to_int() == 0x2C {
        start = start - 1
      }
      let mut end = at + quoted.length()
      if end < s.length() && s[end].to_int() == 0x22 {
        // 字符串值：跳到收尾引号之后再往后一位
        end = end + 1
        while end < s.length() && s[end].to_int() != 0x22 {
          end = end + 1
        }
        if end < s.length() {
          end = end + 1
        }
      } else {
        while end < s.length() &&
              s[end].to_int() != 0x2C &&
              s[end].to_int() != 0x7D {
          end = end + 1
        }
      }
      // 若后面还有分隔逗号，一并吃掉；否则前面的逗号已经吃过了
      if end < s.length() && s[end].to_int() == 0x2C {
        end = end + 1
      }
      @utf8.encode(s[0:start].to_owned() + s[end:].to_owned())
    }
    None => abort("field not present: " + key)
  }
}

///|
/// 替换一个字符串字段的值。
fn cert_with_value(key : String, value : String) -> Bytes raise {
  let one = sample_cert().to_bytes()
  let s = @utf8.decode(one.exact_view())
  let needle = "\"" + key + "\":\""
  match find_sub(s, needle) {
    Some(at) => {
      let from = at + needle.length()
      let mut end = from
      while end < s.length() && s[end].to_int() != 0x22 {
        end = end + 1
      }
      @utf8.encode(s[0:from].to_owned() + value + s[end:].to_owned())
    }
    None => abort("field not present: " + key)
  }
}

///|
/// 把某个整数字段的取值替换成任意原始文本（用于类型不符的用例）。
fn cert_with_raw_int(key : String, raw : String) -> Bytes raise {
  let one = sample_cert().to_bytes()
  let s = @utf8.decode(one.exact_view())
  let needle = "\"" + key + "\":"
  match find_sub(s, needle) {
    Some(at) => {
      let from = at + needle.length()
      let mut end = from
      while end < s.length() &&
            s[end].to_int() != 0x2C &&
            s[end].to_int() != 0x7D {
        end = end + 1
      }
      @utf8.encode(s[0:from].to_owned() + raw + s[end:].to_owned())
    }
    None => abort("field not present: " + key)
  }
}

///|
/// 把某个字符串字段的取值替换成任意原始文本（用于类型不符的用例）。
fn cert_with_raw_str(key : String, raw : String) -> Bytes raise {
  let one = sample_cert().to_bytes()
  let s = @utf8.decode(one.exact_view())
  let needle = "\"" + key + "\":\""
  match find_sub(s, needle) {
    Some(at) => {
      let from = at + needle.length()
      let mut end = from
      while end < s.length() && s[end].to_int() != 0x22 {
        end = end + 1
      }
      if end < s.length() {
        end = end + 1
      }
      @utf8.encode(
        s[0:at].to_owned() + "\"" + key + "\":" + raw + s[end:].to_owned(),
      )
    }
    None => abort("field not present: " + key)
  }
}

///|
/// R-01 类型不符：字段存在但取值类型不对，必须拒绝，且原因与“缺字段”可区分。
test "R-01 wrong JSON type is rejected as a bad field, not a missing one" {
  // 整数位置给了字符串
  let bad_int = cert_with_raw_int("start_fuel", "\"100000000\"")
  let k1 = try @cert.parse_certificate_strict(bad_int) catch {
    @cert.CertError::CertBadField(k, _) => k
    @cert.CertError::CertMissingField(k) =>
      abort("reported missing, not bad: " + k)
    _ => abort("unexpected error kind")
  } noraise {
    _ => abort("string in an integer slot should be rejected")
  }
  assert_eq(k1, "start_fuel")
  // 字符串位置给了数字
  let bad_str = cert_with_raw_str("tool", "123")
  let k2 = try @cert.parse_certificate_strict(bad_str) catch {
    @cert.CertError::CertBadField(k, _) => k
    @cert.CertError::CertMissingField(k) =>
      abort("reported missing, not bad: " + k)
    _ => abort("unexpected error kind")
  } noraise {
    _ => abort("number in a string slot should be rejected")
  }
  assert_eq(k2, "tool")
}

///|
/// 子串查找（测试内自备，避免依赖被测包的私有函数）。
fn find_sub(s : String, needle : String) -> Int32? {
  if needle.length() == 0 {
    return Some(0)
  }
  let limit = s.length() - needle.length()
  let mut i = 0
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
      return Some(i)
    }
    i = i + 1
  }
  None
}

///|
test "R-01 every required field, when removed, is rejected" {
  let required = [
    "schema_version", "abi_sha256", "abi_version", "charge_points", "cost_model_id",
    "dynamic_cost_sha256", "emit", "enforcement", "erased_sha256", "max_overrun_fuel",
    "max_segment_cost", "opcode_coverage", "orig_sha256", "policy", "policy_sha256",
    "rule_id", "rule_sha256", "ruleset_sha256", "spec", "spec_version", "start_fuel",
    "support_profile", "support_profile_sha256", "tool",
  ]
  for key in required {
    let b = cert_without(key)
    assert_true(@cert.parse_certificate(b) is None)
  }
}

///|
test "R-01 empty required field is rejected, not defaulted" {
  for
    key in [
      "schema_version", "spec_version", "cost_model_id", "support_profile", "abi_version",
      "enforcement", "policy", "emit", "rule_sha256", "support_profile_sha256", "abi_sha256",
      "dynamic_cost_sha256", "policy_sha256", "ruleset_sha256", "orig_sha256", "erased_sha256",
      "tool",
    ] {
    let b = cert_with_value(key, "")
    assert_true(@cert.parse_certificate(b) is None)
  }
}

///|
test "R-01 malformed digest length is rejected" {
  let short = cert_with_value(
    "rule_sha256", "29c4f2e4f979920a1ea6f38ee4a2006b3bbed27e9aff6fe7ecf1e13c75fd105",
  )
  assert_true(@cert.parse_certificate(short) is None)
  let upper = cert_with_value(
    "rule_sha256", "29C4F2E4F979920A1EA6F38EE4A2006B3BBED27E9AFF6FE7ECF1E13C75FD1055",
  )
  assert_true(@cert.parse_certificate(upper) is None)
}

///|
test "R-01 unknown enum value is rejected" {
  assert_true(
    @cert.parse_certificate(cert_with_value("enforcement", "best_effort"))
    is None,
  )
  assert_true(
    @cert.parse_certificate(cert_with_value("policy", "sometimes")) is None,
  )
  assert_true(@cert.parse_certificate(cert_with_value("emit", "magic")) is None)
  // schema_version 是合法字符串，语法层接受；它是“本验证器是否支持”的
  // 语义判断，由 V4 拒绝（见 integration 的 R-01 用例）。
  match @cert.parse_certificate(cert_with_value("schema_version", "cert-v99")) {
    Some(c) => assert_eq(c.schema_version, "cert-v99")
    None => abort("syntactically valid schema_version should parse")
  }
}

///|
/// P3 回归：cert-v1 非负整数字段必须拒绝负数。
test "p3: cert-v1 rejects negative counts and fuel fields" {
  for
    key in [
      "start_fuel", "max_segment_cost", "max_overrun_fuel", "opcode_coverage", "charge_points",
    ] {
    let bad = cert_with_raw_int(key, "-1")
    let rejected = try {
      let _ = @cert.parse_certificate_strict(bad)
      false
    } catch {
      @cert.CertError::CertBadField(k, _) => k == key
      _ => false
    } noraise {
      x => x
    }
    assert_true(rejected)
  }
}

///|
/// P3 回归：json_escape 保留合法代理对，不向 unsafe_to_char 传递孤立代理项。
test "p3: json_escape handles emoji surrogate pair cleanly" {
  assert_eq(@cert.json_escape("a😀b"), "a😀b")
}
