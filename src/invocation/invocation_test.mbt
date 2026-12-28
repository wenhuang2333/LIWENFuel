///|
fn valid_job(nested : Bool) -> String {
  if nested {
    "{\"schema_version\":\"invocation-context-v1\",\"budget\":\"100\"," +
    "\"outer\":{\"module\":\"a.wasm\",\"export\":\"run\"}," +
    "\"inner\":{\"module\":\"b.wasm\",\"export\":\"run\"," +
    "\"import_module\":\"env\",\"import_field\":\"call_b\"}}"
  } else {
    "{\"schema_version\":\"invocation-context-v1\",\"budget\":\"100\"," +
    "\"outer\":{\"module\":\"a.wasm\",\"export\":\"run\"}}"
  }
}

///|
fn parse_job_ok(text : String) -> @invocation.InvocationJob {
  try @invocation.parse_invocation_job(text) catch {
    _ => abort("job should parse")
  } noraise {
    job => job
  }
}

///|
fn job_error(text : String) -> @invocation.InvocationError? {
  try @invocation.parse_invocation_job(text) catch {
    e => Some(e)
  } noraise {
    _ => None
  }
}

///|
fn test_job(budget : Int64, nested : Bool) -> @invocation.InvocationJob {
  let inner : @invocation.InvocationNestedCall? = if nested {
    Some({
      module_path: "b.wasm",
      original_path: None,
      export_name: "run",
      args: [],
      import_module: "env",
      import_field: "call_b",
    })
  } else {
    None
  }
  {
    budget,
    outer: {
      module_path: "a.wasm",
      original_path: None,
      export_name: "run",
      args: [],
    },
    inner,
    job_sha256: "job",
  }
}

///|
fn test_artifact(nested : Bool) -> @invocation.InvocationArtifact {
  {
    outer_module_sha256: "aaaa",
    outer_original_sha256: None,
    outer_verification: "structural",
    outer_export: "run",
    inner_module_sha256: if nested {
      Some("bbbb")
    } else {
      None
    },
    inner_original_sha256: None,
    inner_verification: if nested {
      Some("structural")
    } else {
      None
    },
    inner_export: if nested {
      Some("run")
    } else {
      None
    },
    import_module: if nested {
      Some("env")
    } else {
      None
    },
    import_field: if nested {
      Some("call_b")
    } else {
      None
    },
    job_sha256: "job",
  }
}

///|
fn test_reading(
  entry : Int64,
  exit : Int64,
  status : Int32,
  trapped : Bool,
  class : String,
  boundary : Int64?,
  invocation : Int32,
) -> @invocation.InvocationReading {
  {
    entry_balance: entry,
    exit_balance: exit,
    status: Some(status),
    trapped,
    class,
    error: None,
    boundary_balance: boundary,
    invocation,
  }
}

///|
fn test_execution(
  budget : Int64,
  class : String,
  outer : @invocation.InvocationReading,
  inner : Array[@invocation.InvocationReading],
) -> @invocation.InvocationExecution {
  {
    ok: true,
    stage: None,
    error: None,
    budget,
    class,
    outer: Some(outer),
    inner_calls: inner,
    engine_version: "test",
  }
}

///|
fn status_of(report : @invocation.InvocationReport, id : String) -> String {
  for check in report.checks {
    if check.id == id {
      return check.status
    }
  }
  "missing"
}

///|
test "parses a job without a nested call" {
  let job = parse_job_ok(valid_job(false))
  assert_eq(job.budget, 100L)
  assert_eq(job.outer.module_path, "a.wasm")
  assert_eq(job.outer.export_name, "run")
  assert_eq(job.outer.args.length(), 0)
  assert_true(job.inner is None)
  assert_eq(job.job_sha256.length(), 64)
}

///|
test "parses a job with a nested import bridge" {
  let job = parse_job_ok(valid_job(true))
  match job.inner {
    Some(inner) => {
      assert_eq(inner.module_path, "b.wasm")
      assert_eq(inner.export_name, "run")
      assert_eq(inner.import_module, "env")
      assert_eq(inner.import_field, "call_b")
    }
    None => abort("nested call was dropped")
  }
}

///|
test "accepts an exact JSON integer budget" {
  let text = "{\"schema_version\":\"invocation-context-v1\",\"budget\":100," +
    "\"outer\":{\"module\":\"a.wasm\",\"export\":\"run\"}}"
  let job = parse_job_ok(text)
  assert_eq(job.budget, 100L)
}

///|
test "rejects unknown fields at every level" {
  let top = "{\"schema_version\":\"invocation-context-v1\",\"budget\":\"100\"," +
    "\"outer\":{\"module\":\"a.wasm\",\"export\":\"run\"},\"extra\":1}"
  assert_true(
    job_error(top) is Some(@invocation.InvocationError::InvocationMalformed(_)),
  )
  let outer = "{\"schema_version\":\"invocation-context-v1\",\"budget\":\"100\"," +
    "\"outer\":{\"module\":\"a.wasm\",\"export\":\"run\",\"extra\":1}}"
  assert_true(
    job_error(outer)
    is Some(@invocation.InvocationError::InvocationMalformed(_)),
  )
}

///|
test "rejects an unsupported job schema" {
  let text = "{\"schema_version\":\"invocation-context-v2\",\"budget\":\"100\"," +
    "\"outer\":{\"module\":\"a.wasm\",\"export\":\"run\"}}"
  assert_true(
    job_error(text)
    is Some(@invocation.InvocationError::InvocationUnsupported(_)),
  )
}

///|
test "rejects invalid budgets" {
  for value in ["-1", "0100", "4611686018427387904", "1.5", ""] {
    let text = "{\"schema_version\":\"invocation-context-v1\",\"budget\":\"" +
      value +
      "\",\"outer\":{\"module\":\"a.wasm\",\"export\":\"run\"}}"
    assert_true(
      job_error(text)
      is Some(@invocation.InvocationError::InvocationMalformed(_)),
    )
  }
  let fractional = "{\"schema_version\":\"invocation-context-v1\",\"budget\":1.5," +
    "\"outer\":{\"module\":\"a.wasm\",\"export\":\"run\"}}"
  assert_true(
    job_error(fractional)
    is Some(@invocation.InvocationError::InvocationMalformed(_)),
  )
}

///|
test "rejects duplicate keys and incomplete nested calls" {
  let duplicate = "{\"schema_version\":\"invocation-context-v1\",\"budget\":\"100\"," +
    "\"budget\":\"200\",\"outer\":{\"module\":\"a.wasm\",\"export\":\"run\"}}"
  assert_true(
    job_error(duplicate)
    is Some(@invocation.InvocationError::InvocationMalformed(_)),
  )
  let missing_import = "{\"schema_version\":\"invocation-context-v1\",\"budget\":\"100\"," +
    "\"outer\":{\"module\":\"a.wasm\",\"export\":\"run\"}," +
    "\"inner\":{\"module\":\"b.wasm\",\"export\":\"run\"}}"
  assert_true(
    job_error(missing_import)
    is Some(@invocation.InvocationError::InvocationMalformed(_)),
  )
}

///|
test "rejects malformed arguments" {
  let not_array = "{\"schema_version\":\"invocation-context-v1\",\"budget\":\"100\"," +
    "\"outer\":{\"module\":\"a.wasm\",\"export\":\"run\",\"args\":\"1\"}}"
  assert_true(
    job_error(not_array)
    is Some(@invocation.InvocationError::InvocationMalformed(_)),
  )
  let control = "{\"schema_version\":\"invocation-context-v1\",\"budget\":\"100\"," +
    "\"outer\":{\"module\":\"a.wasm\",\"export\":\"ru\\u0000n\"}}"
  assert_true(
    job_error(control)
    is Some(@invocation.InvocationError::InvocationMalformed(_)),
  )
}

///|
fn execution_text(class : String) -> String {
  "{\"engine\":\"v8\",\"engine_version\":\"test\",\"ok\":true," +
  "\"stage\":null,\"error\":null,\"budget\":\"100\",\"class\":\"" +
  class +
  "\",\"outer\":{\"entry_balance\":\"100\",\"exit_balance\":\"77\"," +
  "\"status\":0,\"trapped\":false,\"class\":\"completed\",\"error\":null}," +
  "\"inner_calls\":[{\"invocation\":0,\"entry_balance\":\"80\"," +
  "\"boundary_balance\":\"80\",\"exit_balance\":\"77\",\"status\":0," +
  "\"trapped\":false,\"class\":\"completed\",\"error\":null}]}"
}

///|
test "parses executor output" {
  let execution = try
    @invocation.parse_invocation_execution(execution_text("completed"))
  catch {
    _ => abort("execution should parse")
  } noraise {
    value => value
  }
  assert_true(execution.ok)
  assert_eq(execution.budget, 100L)
  assert_eq(execution.class, "completed")
  assert_eq(execution.inner_calls.length(), 1)
  assert_eq(execution.inner_calls[0].invocation, 0)
  assert_eq(execution.inner_calls[0].boundary_balance, Some(80L))
}

///|
test "preserves diagnostic control characters" {
  let text = "{\"engine\":\"v8\",\"engine_version\":\"test\",\"ok\":true," +
    "\"stage\":null,\"error\":null,\"budget\":\"100\"," +
    "\"class\":\"outer_guest_trap\",\"outer\":{\"entry_balance\":\"100\"," +
    "\"exit_balance\":\"99\",\"status\":0,\"trapped\":true," +
    "\"class\":\"guest_trap\",\"error\":\"trap\\nline\"},\"inner_calls\":[]}"
  let execution = try @invocation.parse_invocation_execution(text) catch {
    _ => abort("execution with a diagnostic newline should parse")
  } noraise {
    value => value
  }
  let outer = match execution.outer {
    Some(value) => value
    None => abort("outer frame missing")
  }
  assert_eq(outer.error, Some("trap\nline"))
  let report = @invocation.settle_invocation(
    test_job(100L, false),
    test_artifact(false),
    execution,
  )
  let json = report.to_json()
  assert_true(json.contains("trap\\nline"))
}

///|
test "rejects malformed executor output" {
  let unknown_class = execution_text("mystery")
  let result = try @invocation.parse_invocation_execution(unknown_class) catch {
    e => Some(e)
  } noraise {
    _ => None
  }
  assert_true(
    result is Some(@invocation.InvocationError::InvocationUnsupported(_)),
  )
  let bad_balance = "{\"engine\":\"v8\",\"engine_version\":\"test\",\"ok\":true," +
    "\"stage\":null,\"error\":null,\"budget\":\"100\",\"class\":\"completed\"," +
    "\"outer\":{\"entry_balance\":100,\"exit_balance\":\"77\",\"status\":0," +
    "\"trapped\":false,\"class\":\"completed\",\"error\":null},\"inner_calls\":[]}"
  let result2 = try @invocation.parse_invocation_execution(bad_balance) catch {
    e => Some(e)
  } noraise {
    _ => None
  }
  assert_true(
    result2 is Some(@invocation.InvocationError::InvocationMalformed(_)),
  )
}

///|
test "settles a completed single-frame context" {
  let job = test_job(100L, false)
  let execution = test_execution(
    100L,
    "completed",
    test_reading(100L, 90L, 0, false, "completed", None, -1),
    [],
  )
  let report = @invocation.settle_invocation(
    job,
    test_artifact(false),
    execution,
  )
  assert_eq(report.result, "completed")
  assert_eq(report.ledger, "complete")
  assert_eq(report.claim, "total-consumption")
  assert_eq(report.consumed, Some(10L))
  assert_eq(report.remaining, Some(90L))
  assert_eq(report.overrun, Some(0L))
  assert_eq(report.frames.length(), 1)
  for check in report.checks {
    assert_eq(check.status, "pass")
  }
}

///|
test "attributes inner usage once" {
  let job = test_job(100L, true)
  let execution = test_execution(
    100L,
    "completed",
    test_reading(100L, 77L, 0, false, "completed", None, -1),
    [test_reading(80L, 77L, 0, false, "completed", Some(80L), 0)],
  )
  let report = @invocation.settle_invocation(
    job,
    test_artifact(true),
    execution,
  )
  assert_eq(report.result, "completed")
  assert_eq(report.consumed, Some(23L))
  assert_eq(report.frames.length(), 2)
  assert_eq(report.frames[0].self_fuel, 20L)
  assert_eq(report.frames[1].self_fuel, 3L)
  assert_eq(status_of(report, "CT-304"), "pass")
}

///|
test "settles a nested exhaustion at the boundary" {
  let job = test_job(100L, true)
  let execution = test_execution(
    100L,
    "nested_fuel_exhausted",
    test_reading(100L, 0L, 0, true, "aborted_at_boundary", None, -1),
    [test_reading(80L, -1L, 1, true, "fuel_exhausted", Some(80L), 0)],
  )
  let report = @invocation.settle_invocation(
    job,
    test_artifact(true),
    execution,
  )
  assert_eq(report.result, "exhausted")
  assert_eq(report.ledger, "complete")
  assert_eq(report.consumed, Some(100L))
  assert_eq(report.remaining, Some(0L))
  assert_eq(report.overrun, Some(1L))
  assert_eq(report.claim, "total-consumption")
  for check in report.checks {
    assert_eq(check.status, "pass")
  }
}

///|
test "settles an outer exhaustion before the boundary" {
  let job = test_job(19L, true)
  let execution = test_execution(
    19L,
    "outer_fuel_exhausted",
    test_reading(19L, -1L, 1, true, "fuel_exhausted", None, -1),
    [],
  )
  let report = @invocation.settle_invocation(
    job,
    test_artifact(true),
    execution,
  )
  assert_eq(report.result, "exhausted")
  assert_eq(report.consumed, Some(19L))
  assert_eq(report.overrun, Some(1L))
  assert_eq(status_of(report, "CT-303"), "pass")
  assert_eq(report.claim, "total-consumption")
}

///|
test "rejects a boundary that resets the budget" {
  let job = test_job(100L, true)
  let execution = test_execution(
    100L,
    "completed",
    test_reading(100L, 97L, 0, false, "completed", None, -1),
    [test_reading(100L, 97L, 0, false, "completed", Some(80L), 0)],
  )
  let report = @invocation.settle_invocation(
    job,
    test_artifact(true),
    execution,
  )
  assert_eq(status_of(report, "CT-301"), "fail")
  assert_eq(report.claim, "none")
  assert_eq(report.result, "completed")
}

///|
test "marks a missing outer frame as an incomplete ledger" {
  let job = test_job(100L, false)
  let execution : @invocation.InvocationExecution = {
    ok: false,
    stage: Some("instantiate"),
    error: Some("boom"),
    budget: 100L,
    class: "incomplete",
    outer: None,
    inner_calls: [],
    engine_version: "test",
  }
  let report = @invocation.settle_invocation(
    job,
    test_artifact(false),
    execution,
  )
  assert_eq(report.result, "incomplete")
  assert_eq(report.ledger, "incomplete")
  assert_eq(report.claim, "none")
  assert_eq(report.consumed, None)
  assert_eq(report.frames.length(), 0)
  assert_eq(status_of(report, "CT-305"), "fail")
}

///|
test "rejects an inner call after a terminal one" {
  let job = test_job(100L, true)
  let execution = test_execution(
    100L,
    "nested_fuel_exhausted",
    test_reading(100L, 0L, 0, true, "aborted_at_boundary", None, -1),
    [
      test_reading(80L, -1L, 1, true, "fuel_exhausted", Some(80L), 0),
      test_reading(0L, 0L, 0, false, "completed", Some(0L), 1),
    ],
  )
  let report = @invocation.settle_invocation(
    job,
    test_artifact(true),
    execution,
  )
  assert_eq(status_of(report, "CT-303"), "fail")
  assert_eq(report.result, "incomplete")
  assert_eq(report.claim, "none")
}

///|
test "rejects inner usage that exceeds the outer delta" {
  let job = test_job(100L, true)
  let execution = test_execution(
    100L,
    "completed",
    test_reading(100L, 90L, 0, false, "completed", None, -1),
    [test_reading(80L, 60L, 0, false, "completed", Some(80L), 0)],
  )
  let report = @invocation.settle_invocation(
    job,
    test_artifact(true),
    execution,
  )
  assert_eq(status_of(report, "CT-304"), "fail")
  assert_eq(report.claim, "none")
}

///|
test "an absent terminal status makes the ledger incomplete" {
  let job = test_job(100L, false)
  let outer : @invocation.InvocationReading = {
    entry_balance: 100L,
    exit_balance: 90L,
    status: None,
    trapped: false,
    class: "completed",
    error: None,
    boundary_balance: None,
    invocation: -1,
  }
  let execution = test_execution(100L, "completed", outer, [])
  let report = @invocation.settle_invocation(
    job,
    test_artifact(false),
    execution,
  )
  assert_eq(status_of(report, "CT-302"), "fail")
  assert_eq(report.result, "incomplete")
  assert_eq(report.claim, "none")
}

///|
test "context id binds the budget and module identity" {
  let execution = test_execution(
    100L,
    "completed",
    test_reading(100L, 90L, 0, false, "completed", None, -1),
    [],
  )
  let first = @invocation.settle_invocation(
    test_job(100L, false),
    test_artifact(false),
    execution,
  )
  let second = @invocation.settle_invocation(
    test_job(99L, false),
    test_artifact(false),
    execution,
  )
  assert_true(first.context_id != second.context_id)
  let other_artifact = test_artifact(false)
  let changed : @invocation.InvocationArtifact = {
    outer_module_sha256: "cccc",
    outer_original_sha256: other_artifact.outer_original_sha256,
    outer_verification: other_artifact.outer_verification,
    outer_export: other_artifact.outer_export,
    inner_module_sha256: other_artifact.inner_module_sha256,
    inner_original_sha256: other_artifact.inner_original_sha256,
    inner_verification: other_artifact.inner_verification,
    inner_export: other_artifact.inner_export,
    import_module: other_artifact.import_module,
    import_field: other_artifact.import_field,
    job_sha256: other_artifact.job_sha256,
  }
  let third = @invocation.settle_invocation(
    second_job(100L),
    changed,
    execution,
  )
  assert_true(first.context_id != third.context_id)
}

///|
fn second_job(budget : Int64) -> @invocation.InvocationJob {
  test_job(budget, false)
}

///|
test "report json exposes fixed fields and nulls" {
  let job = test_job(100L, false)
  let execution : @invocation.InvocationExecution = {
    ok: false,
    stage: Some("instantiate"),
    error: Some("boom"),
    budget: 100L,
    class: "incomplete",
    outer: None,
    inner_calls: [],
    engine_version: "test",
  }
  let report = @invocation.settle_invocation(
    job,
    test_artifact(false),
    execution,
  )
  let text = report.to_json()
  assert_true(
    text.contains("\"schema_version\": \"invocation-context-report-v1\""),
  )
  assert_true(text.contains("\"result\": \"incomplete\""))
  assert_true(text.contains("\"class\": \"incomplete\""))
  assert_true(text.contains("\"consumed\": null"))
  assert_true(text.contains("\"claim\": \"none\""))
  assert_true(text.contains("\"frames\": []"))
  assert_true(text.contains("\"id\": \"CT-305\", \"status\": \"fail\""))
}

///|
test "rejects negative fuel_used and Int64 wraparound exploit (MS-02)" {
  let job = test_job(4L, true)
  let big : Int64 = 4611686018427387903L // 2^62 - 1
  let execution = test_execution(
    4L,
    "completed",
    test_reading(4L, 0L, 0, false, "completed", None, -1),
    [
      test_reading(0L, big, 0, false, "completed", Some(0L), 0),
      test_reading(0L, big, 0, false, "completed", Some(0L), 1),
      test_reading(0L, big, 0, false, "completed", Some(0L), 2),
      test_reading(0L, big, 0, false, "completed", Some(0L), 3),
    ],
  )
  let report = @invocation.settle_invocation(
    job,
    test_artifact(true),
    execution,
  )
  assert_eq(status_of(report, "CT-302"), "fail")
  assert_eq(status_of(report, "CT-304"), "fail")
  assert_eq(report.claim, "none")
}

///|
test "rejects outer settled above last inner and unexpected inner (MS-02/MS-10)" {
  let job = test_job(100L, true)
  let minted = test_execution(
    100L,
    "completed",
    test_reading(100L, 90L, 0, false, "completed", None, -1),
    [test_reading(80L, 70L, 0, false, "completed", Some(80L), 0)],
  )
  let r1 = @invocation.settle_invocation(job, test_artifact(true), minted)
  assert_eq(status_of(r1, "CT-301"), "fail")
  assert_eq(r1.claim, "none")

  let no_inner_job = test_job(100L, false)
  let bad_inner = test_execution(
    100L,
    "completed",
    test_reading(100L, 77L, 0, false, "completed", None, -1),
    [test_reading(80L, 77L, 0, false, "completed", Some(80L), 0)],
  )
  let r2 = @invocation.settle_invocation(
    no_inner_job,
    test_artifact(false),
    bad_inner,
  )
  assert_eq(status_of(r2, "CT-301"), "fail")
  assert_eq(r2.claim, "none")

  let bad_sha = @invocation.settle_invocation(
    job,
    { ..test_artifact(true), job_sha256: "other", },
    test_execution(
      100L,
      "completed",
      test_reading(100L, 77L, 0, false, "completed", None, -1),
      [test_reading(80L, 77L, 0, false, "completed", Some(80L), 0)],
    ),
  )
  assert_eq(status_of(bad_sha, "CT-301"), "fail")
  assert_eq(bad_sha.claim, "none")
}
