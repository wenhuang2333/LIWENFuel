///|
test "coverage proof records the checker assumption set" {
  let (original, metered) = sample_pair()
  let proof = @proof.prove_coverage(original, metered)
  let expected = @proof.coverage_assumptions()
  assert_eq(proof.assumptions.parser, expected.parser)
  assert_eq(proof.assumptions.integer_arithmetic, expected.integer_arithmetic)
  assert_eq(proof.assumptions.host, expected.host)
  let parsed = @proof.parse_coverage_proof(proof.to_json())
  assert_eq(parsed.assumptions.host, expected.host)
}

///|
test "proof digest covers the recorded assumptions" {
  let (original, metered) = sample_pair()
  let proof = @proof.prove_coverage(original, metered)
  let assumptions : @proof.ProofAssumptions = {
    parser: ["other-parser"],
    integer_arithmetic: proof.assumptions.integer_arithmetic,
    host: proof.assumptions.host,
  }
  let altered = { ..proof, assumptions }
  let altered = altered.seal()
  if altered.proof_sha256 == proof.proof_sha256 {
    abort("proof digest did not change with the assumptions")
  }
}

///|
test "proof parser rejects changed checker assumptions" {
  let (original, metered) = sample_pair()
  let proof = @proof.prove_coverage(original, metered)
  let text = proof.to_json().replace(
    old="strict-uleb128-width",
    new="lax-uleb128-width",
  )
  let err = try @proof.parse_coverage_proof(text) catch {
    e => e
  } noraise {
    _ => abort("expected an unsupported-assumptions error")
  }
  match err {
    ProofUnsupported(_) => ()
    _ => abort("expected ProofUnsupported")
  }
}

///|
test "proof parser rejects a renamed assumptions block" {
  let (original, metered) = sample_pair()
  let proof = @proof.prove_coverage(original, metered)
  let text = proof.to_json().replace(
    old="\"assumptions\":",
    new="\"assumptions_v2\":",
  )
  let err = try @proof.parse_coverage_proof(text) catch {
    e => e
  } noraise {
    _ => abort("expected a malformed-proof error")
  }
  match err {
    ProofMalformed(_) => ()
    _ => abort("expected ProofMalformed")
  }
}

///|
test "proof parser rejects an empty assumption token" {
  let (original, metered) = sample_pair()
  let proof = @proof.prove_coverage(original, metered)
  let text = proof.to_json().replace(
    old="\"strict-uleb128-width\"",
    new="\"\"",
  )
  let err = try @proof.parse_coverage_proof(text) catch {
    e => e
  } noraise {
    _ => abort("expected a malformed-proof error")
  }
  match err {
    ProofMalformed(_) => ()
    _ => abort("expected ProofMalformed")
  }
}

///|
test "bound proof records the checker assumption set" {
  let proof = countdown_proof()
  let expected = @proof.bound_assumptions()
  assert_eq(proof.assumptions.parser, expected.parser)
  assert_eq(proof.assumptions.integer_arithmetic, expected.integer_arithmetic)
  assert_eq(proof.assumptions.host, expected.host)
  let parsed = @proof.parse_bound_proof(proof.to_json())
  assert_eq(parsed.assumptions.integer_arithmetic, expected.integer_arithmetic)
}

///|
test "bound proof parser rejects changed integer assumptions" {
  let proof = countdown_proof()
  let text = proof.to_json().replace(
    old="i64-expression-evaluation",
    new="i32-expression-evaluation",
  )
  let err = try @proof.parse_bound_proof(text) catch {
    e => e
  } noraise {
    _ => abort("expected an unsupported-assumptions error")
  }
  match err {
    ProofUnsupported(_) => ()
    _ => abort("expected ProofUnsupported")
  }
}
