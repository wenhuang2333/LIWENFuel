///|
/// 构造一个模块：函数体由给定字节序列定义，导出 `run`。
fn module_with_body(body : Bytes) -> Bytes {
  let res : Array[Byte] = []
  for b in b"\x00\x61\x73\x6d\x01\x00\x00\x00".to_array() {
    res.push(b)
  }
  for b in b"\x01\x04\x01\x60\x00\x00".to_array() {
    res.push(b)
  }
  for b in b"\x03\x02\x01\x00".to_array() {
    res.push(b)
  }
  for b in b"\x07\x07\x01\x03\x72\x75\x6e\x00\x00".to_array() {
    res.push(b)
  }
  let fb : Array[Byte] = []
  fb.push(b'\x00')
  for b in body.to_array() {
    fb.push(b)
  }
  let payload : Array[Byte] = []
  payload.push(b'\x01')
  for b in @wasm.encode_uleb32(fb.length().reinterpret_as_uint()).to_array() {
    payload.push(b)
  }
  for b in fb {
    payload.push(b)
  }
  res.push(b'\x0a')
  for
    b in @wasm.encode_uleb32(payload.length().reinterpret_as_uint()).to_array() {
    res.push(b)
  }
  for b in payload {
    res.push(b)
  }
  Bytes::from_array(res)
}

///|
/// 原始模块与默认插桩后的模块。
fn sample_pair() -> (Bytes, Bytes) raise {
  let input = module_with_body(b"\x41\x01\x41\x02\x6a\x0b")
  let result = @instrument.instrument(input, @instrument.Config::default())
  (input, result.bytes)
}

///|
test "coverage proof seals, serializes and verifies" {
  let (original, metered) = sample_pair()
  let proof = @proof.prove_coverage(original, metered)
  assert_eq(proof.functions.length(), 1)
  assert_eq(proof.charge_points, 1)
  let text = proof.to_json()
  let parsed = @proof.parse_coverage_proof(text)
  assert_eq(parsed.proof_sha256, proof.proof_sha256)
  assert_eq(parsed.artifact.rule_id, "29c4f2e4f979920a")
  let check = @proof.check_coverage(parsed, original, metered)
  assert_eq(check.result, "verified")
  assert_eq(check.checks.length(), 6)
}

///|
test "coverage proof rejects a tampered function witness" {
  let (original, metered) = sample_pair()
  let proof = @proof.prove_coverage(original, metered)
  let functions = proof.functions.copy()
  let zeros = "0000000000000000000000000000000000000000000000000000000000000000"
  functions[0] = { ..functions[0], segments_sha256: zeros, }
  let check = @proof.check_coverage({ ..proof, functions, }, original, metered)
  assert_eq(check.result, "counterexample")
  assert_eq(check.code, "PR-105")
  assert_eq(check.func, 0)
}

///|
test "coverage proof rejects a missing function witness" {
  let (original, metered) = sample_pair()
  let proof = @proof.prove_coverage(original, metered)
  let check = @proof.check_coverage(
    { ..proof, functions: [], },
    original,
    metered,
  )
  assert_eq(check.result, "counterexample")
  assert_eq(check.code, "PR-105")
}

///|
test "coverage proof rejects a changed erased digest" {
  let (original, metered) = sample_pair()
  let proof = @proof.prove_coverage(original, metered)
  let zeros = "0000000000000000000000000000000000000000000000000000000000000000"
  let artifact = { ..proof.artifact, erased_sha256: zeros, }
  let check = @proof.check_coverage({ ..proof, artifact, }, original, metered)
  assert_eq(check.result, "counterexample")
  assert_eq(check.code, "PR-103")
}

///|
test "coverage proof rejects a changed rule identity" {
  let (original, metered) = sample_pair()
  let proof = @proof.prove_coverage(original, metered)
  let zeros = "0000000000000000000000000000000000000000000000000000000000000000"
  let artifact = { ..proof.artifact, rule_sha256: zeros, }
  let check = @proof.check_coverage({ ..proof, artifact, }, original, metered)
  assert_eq(check.result, "counterexample")
  assert_eq(check.code, "PR-104")
}

///|
test "coverage proof rejects mismatched bytes" {
  let (original, metered) = sample_pair()
  let proof = @proof.prove_coverage(original, metered)
  let check = @proof.check_coverage(proof, original, original)
  assert_eq(check.result, "counterexample")
  assert_eq(check.code, "PR-101")
}

///|
test "coverage proof rejects a changed proof digest" {
  let (original, metered) = sample_pair()
  let proof = @proof.prove_coverage(original, metered)
  let zeros = "0000000000000000000000000000000000000000000000000000000000000000"
  let check = @proof.check_coverage(
    { ..proof, proof_sha256: zeros, },
    original,
    metered,
  )
  assert_eq(check.result, "counterexample")
  assert_eq(check.code, "PR-106")
}

///|
test "proof parser rejects an unsupported schema" {
  let (original, metered) = sample_pair()
  let proof = @proof.prove_coverage(original, metered)
  let text = proof
    .to_json()
    .replace(old="liwenfuel-proof-v1", new="liwenfuel-proof-v2")
  let err = try @proof.parse_coverage_proof(text) catch {
    e => e
  } noraise {
    _ => abort("expected an unsupported-schema error")
  }
  match err {
    ProofUnsupported(_) => ()
    _ => abort("expected ProofUnsupported")
  }
}

///|
test "prove refuses an unverified module" {
  let input = module_with_body(b"\x41\x01\x0b")
  let err = try @proof.prove_coverage(input, input) catch {
    e => e
  } noraise {
    _ => abort("expected prove to refuse")
  }
  match err {
    ProveError(_) => ()
  }
}
