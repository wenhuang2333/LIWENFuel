///|
/// 带一个 i32 参数和可证明倒计时循环的模块：`run(n) = 5 + 12*n`，n ∈ [0, 8]。
fn countdown_module() -> Bytes {
  b"\x00\x61\x73\x6d\x01\x00\x00\x00\x01\x06\x01\x60\x01\x7f\x01\x7f\x03\x02\x01\x00\x07\x07\x01\x03\x72\x75\x6e\x00\x00\x0a\x1d\x01\x1b\x00\x02\x40\x03\x40\x20\x00\x45\x0d\x01\x41\x07\x1a\x20\x00\x41\x01\x6b\x21\x00\x0c\x00\x0b\x0b\x20\x00\x0b"
}

///|
fn countdown_domain() -> Array[@symbolic.ParamConstraint] {
  [{ param_index: 0, lo: 0L, hi: 8L, }]
}

///|
fn countdown_proof() -> @proof.BoundProof raise {
  @proof.prove_bound(countdown_module(), "run", countdown_domain())
}

///|
test "bound proof seals, serializes and verifies" {
  let proof = countdown_proof()
  assert_eq(proof.claim.expression, "(5 + (n0 * 12))")
  assert_eq(proof.claim.parameters.length(), 1)
  assert_eq(proof.claim.loop_proofs.length(), 1)
  let text = proof.to_json()
  let parsed = @proof.parse_bound_proof(text)
  assert_eq(parsed.proof_sha256, proof.proof_sha256)
  assert_eq(parsed.claim.export_name, "run")
  let original = countdown_module()
  let check = @proof.check_bound(parsed, original)
  assert_eq(check.result, "verified")
  assert_eq(check.checks.length(), 6)
}

///|
test "bound proof rejects a claim expression that is not the derivation" {
  let proof = countdown_proof()
  // 用一个合法但不同的规范表达式，摘要也随之更新；检查器仍应因
  // 独立推导不一致而拒绝，而不是只信任摘要。
  let fake = @symbolic.Expr::Const(6L)
  let check = @proof.check_bound(
    {
      ..proof,
      claim: {
        ..proof.claim,
        expression: fake.to_canonical(),
        expression_hash: fake.sha256(),
      },
    },
    countdown_module(),
  )
  assert_eq(check.result, "counterexample")
  assert_eq(check.code, "PR-202")
}

///|
test "bound proof rejects a widened parameter maximum" {
  let proof = countdown_proof()
  let parameters = proof.claim.parameters.copy()
  parameters[0] = { ..parameters[0], maximum: 9L, }
  let check = @proof.check_bound(
    { ..proof, claim: { ..proof.claim, parameters, }, },
    countdown_module(),
  )
  assert_eq(check.result, "counterexample")
  assert_eq(check.code, "PR-203")
}

///|
test "bound proof rejects a wrong loop iteration count" {
  let proof = countdown_proof()
  let loop_proofs = proof.claim.loop_proofs.copy()
  loop_proofs[0] = { ..loop_proofs[0], max_over_domain: 7L, }
  let check = @proof.check_bound(
    { ..proof, claim: { ..proof.claim, loop_proofs, }, },
    countdown_module(),
  )
  assert_eq(check.result, "counterexample")
  assert_eq(check.code, "PR-204")
}

///|
test "bound proof rejects mismatched original bytes" {
  let proof = countdown_proof()
  let other = b"\x00\x61\x73\x6d\x01\x00\x00\x00"
  let check = @proof.check_bound(proof, other)
  assert_eq(check.result, "counterexample")
  assert_eq(check.code, "PR-201")
}

///|
test "bound proof rejects a changed proof digest" {
  let proof = countdown_proof()
  let zeros = "0000000000000000000000000000000000000000000000000000000000000000"
  let check = @proof.check_bound(
    { ..proof, proof_sha256: zeros, },
    countdown_module(),
  )
  assert_eq(check.result, "counterexample")
  assert_eq(check.code, "PR-206")
}

///|
test "bound proof rejects a missing export" {
  let proof = countdown_proof()
  let check = @proof.check_bound(
    { ..proof, claim: { ..proof.claim, export_name: "missing", }, },
    countdown_module(),
  )
  assert_eq(check.result, "counterexample")
  assert_eq(check.code, "PR-207")
}

///|
test "bound proof parser rejects an unsupported format" {
  let proof = countdown_proof()
  let text = proof.to_json().replace(old="bound-v1", new="bound-v2")
  let err = try @proof.parse_bound_proof(text) catch {
    e => e
  } noraise {
    _ => abort("expected an unsupported-format error")
  }
  match err {
    ProofUnsupported(_) => ()
    _ => abort("expected ProofUnsupported")
  }
}

///|
test "prove-bound refuses a parameter without a domain" {
  let err = try @proof.prove_bound(countdown_module(), "run", []) catch {
    e => e
  } noraise {
    _ => abort("expected prove_bound to refuse")
  }
  match err {
    ProveError(_) => ()
  }
}

///|
test "prove-bound refuses a missing export" {
  let err = try
    @proof.prove_bound(countdown_module(), "absent", countdown_domain())
  catch {
    e => e
  } noraise {
    _ => abort("expected prove_bound to refuse")
  }
  match err {
    ProveError(_) => ()
  }
}

///|
test "bound proof handles a parameter-free unconditional bound" {
  let original = module_with_body(b"\x41\x01\x41\x02\x6a\x0b")
  let proof = @proof.prove_bound(original, "run", [])
  assert_eq(proof.claim.bound_type, "unconditional")
  assert_eq(proof.claim.verification_level, "unconditional-bound")
  assert_eq(proof.claim.parameters.length(), 0)
  let check = @proof.check_bound(proof, original)
  assert_eq(check.result, "verified")
}

///|
fn calls_module() -> Bytes {
  b"\x00\x61\x73\x6d\x01\x00\x00\x00\x01\x06\x01\x60\x01\x7f\x01\x7f\x03\x03\x02\x00\x00\x07\x07\x01\x03\x72\x75\x6e\x00\x00\x0a\x10\x02\x06\x00\x20\x00\x10\x01\x0b\x07\x00\x20\x00\x41\x01\x6a\x0b"
}

///|
test "bound proof records direct call witnesses and rejects deletion" {
  let original = calls_module()
  let proof = @proof.prove_bound(original, "run", countdown_domain())
  assert_eq(proof.claim.calls.length(), 1)
  assert_eq(proof.claim.calls[0].func, 0)
  assert_eq(proof.claim.calls[0].target, 1)
  assert_eq(@proof.check_bound(proof, original).result, "verified")
  let check = @proof.check_bound(
    { ..proof, claim: { ..proof.claim, calls: [], }, },
    original,
  )
  assert_eq(check.result, "counterexample")
  assert_eq(check.code, "PR-204")
}

///|
test "bound proof rejects a wrong call target" {
  let original = calls_module()
  let proof = @proof.prove_bound(original, "run", countdown_domain())
  let calls = proof.claim.calls.copy()
  calls[0] = { ..calls[0], target: 0, }
  let check = @proof.check_bound(
    { ..proof, claim: { ..proof.claim, calls, }, },
    original,
  )
  assert_eq(check.result, "counterexample")
  assert_eq(check.code, "PR-204")
}

///|
test "bound check reports unknown when the second analyzer cannot derive" {
  let original = module_with_body(b"\x41\x01\x41\x02\x6a\x0b")
  let proof = @proof.prove_bound(original, "run", [])
  let indirect = module_with_body(b"\x41\x00\x11\x00\x00\x0b")
  let artifact = {
    ..proof.artifact,
    original_sha256: @cert.sha256_hex(indirect),
  }
  let check = @proof.check_bound({ ..proof, artifact, }, indirect)
  assert_eq(check.result, "unknown-format")
  assert_eq(check.code, "PF-004")
}
