///|
test "FR-14 certificate is emitted and self-consistent" {
  let input = build_module(b"\x41\x01\x41\x02\x6a\x0b", false, false, "run")
  let out = @instrument.instrument(input, @instrument.Config::default())
  let m = @wasm.decode_module(out.bytes)
  let mut found = false
  for c in m.customs {
    if c.name == "liwenfuel.cert" {
      found = true
      match @cert.parse_certificate(c.payload) {
        Some(cert) => {
          assert_eq(cert.spec, "LFS-1")
          assert_eq(cert.policy, "eager")
          assert_eq(cert.emit, "inline")
          assert_eq(cert.start_fuel, 100000000L)
          assert_eq(cert.orig_sha256, @cert.sha256_hex(input))
        }
        None => abort("certificate should parse")
      }
    }
  }
  assert_true(found)
  // 验证器接受该证书（V4 通过）
  let r = @verify.verify(
    out.bytes,
    Some(input),
    @verify.VerifyConfig::default(),
  )
  assert_true(r.ok)
}

///|
test "FR-14 tampered certificate is rejected (VF-401)" {
  let input = build_module(b"\x41\x01\x41\x02\x6a\x0b", false, false, "run")
  let out = @instrument.instrument(input, @instrument.Config::default())
  let m = @wasm.decode_module(out.bytes)
  // 篡改证书中的 rule_id
  let customs : Array[@wasm.Custom] = []
  for c in m.customs {
    if c.name == "liwenfuel.cert" {
      // 篡改第一个字节以外的某个字节，破坏 JSON 中的某个值
      let arr : Array[Byte] = c.payload.to_array()
      let mut k = 0
      while k < arr.length() {
        if arr[k] == b'e' {
          arr[k] = b'x'
          break
        }
        k = k + 1
      }
      customs.push({ name: c.name, payload: Bytes::from_array(arr), })
    } else {
      customs.push(c)
    }
  }
  let mutated = @wasm.encode_module({
    types: m.types,
    imports: m.imports,
    funcs: m.funcs,
    globals: m.globals,
    exports: m.exports,
    start: m.start,
    codes: m.codes,
    passthrough: m.passthrough,
    customs,
  })
  let r = @verify.verify(mutated, Some(input), @verify.VerifyConfig::default())
  assert_false(r.ok)
  let mut has_401 = false
  for v in r.violations {
    if v.code == "VF-401" {
      has_401 = true
    }
  }
  assert_true(has_401)
}

///|
test "FR-14 cert off means no certificate section" {
  let input = build_module(b"\x41\x01\x0b", false, false, "run")
  let cfg = @instrument.Config::{
    policy: @instrument.Policy::Strict,
    emit: @instrument.Emit::Inline,
    start_fuel: 100000000L,
    prefix: "__lf_",
    dynamic: @instrument.DynamicMode::Helper,
    keep_debug: false,
    cert: false,
  }
  let out = @instrument.instrument(input, cfg)
  let m = @wasm.decode_module(out.bytes)
  let mut has_cert = false
  for c in m.customs {
    if c.name == "liwenfuel.cert" {
      has_cert = true
    }
  }
  assert_false(has_cert)
}
