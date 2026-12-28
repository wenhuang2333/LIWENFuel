///|
fn hex_repeat(ch : String) -> String {
  let b = StringBuilder()
  for _ in 0..<64 {
    b.write_string(ch)
  }
  b.to_string()
}

///|
fn sample_job() -> @stream.StreamJob {
  {
    budget: 100L,
    outer: {
      module_path: "outer.m.wasm",
      original_path: Some("outer.wasm"),
      start_export: "start",
    },
    inner: {
      module_path: "inner.m.wasm",
      original_path: Some("inner.wasm"),
      poll_export: "poll",
    },
    max_polls: 8,
    cancel_after_pending: None,
    release: false,
    job_sha256: hex_repeat("1"),
  }
}

///|
fn sample_artifact() -> @stream.StreamArtifact {
  {
    outer_module_sha256: hex_repeat("2"),
    outer_original_sha256: Some(hex_repeat("3")),
    outer_verification: "original-bound",
    start_export: "start",
    inner_module_sha256: hex_repeat("4"),
    inner_original_sha256: Some(hex_repeat("5")),
    inner_verification: "original-bound",
    poll_export: "poll",
    job_sha256: hex_repeat("1"),
  }
}

///|
fn reading(
  role : String,
  poll_index : Int32,
  entry : Int64,
  exit : Int64,
  status : Int32?,
  trapped : Bool,
  class : String,
  poll_result : Int32?,
) -> @stream.StreamReading {
  {
    role,
    poll_index,
    entry_balance: entry,
    exit_balance: exit,
    status,
    trapped,
    class,
    poll_result,
    error: None,
  }
}

///|
fn completed_execution() -> @stream.StreamExecution {
  {
    ok: true,
    stage: None,
    error: None,
    budget: 100L,
    class: "completed",
    frames: [
      reading("start", -1, 100L, 90L, Some(0), false, "completed", None),
      reading("poll", 0, 90L, 85L, Some(0), false, "completed", Some(0)),
      reading("poll", 1, 85L, 80L, Some(0), false, "completed", Some(1)),
      reading("poll", 2, 80L, 75L, Some(0), false, "completed", Some(2)),
    ],
    waits: [{ after_frame: 1, kind: "host-wait", charged_fuel: 0L, }],
    events: [],
    engine_version: "test",
  }
}

///|
fn status_of(report : @stream.StreamReport, id : String) -> String {
  for check in report.checks {
    if check.id == id {
      return check.status
    }
  }
  "missing"
}

///|
test "settles a completed stream continuation" {
  let report = @stream.settle_stream(
    sample_job(),
    sample_artifact(),
    completed_execution(),
  )
  assert_eq(report.result, "completed")
  assert_eq(report.class, "completed")
  assert_eq(report.consumed, Some(25L))
  assert_eq(report.remaining, Some(75L))
  assert_eq(report.overrun, Some(0L))
  assert_eq(report.wait_fuel, Some(0L))
  assert_eq(report.items, Some(1))
  assert_eq(report.closed, Some(true))
  assert_eq(report.ledger, "complete")
  assert_eq(report.claim, "total-consumption")
  assert_eq(report.frames.length(), 4)
  assert_eq(report.waits.length(), 1)
  assert_eq(report.continuation_id.length(), 64)
  for check in report.checks {
    assert_eq(check.status, "pass")
  }
}

///|
test "assigns each frame to its owning module" {
  let report = @stream.settle_stream(
    sample_job(),
    sample_artifact(),
    completed_execution(),
  )
  assert_eq(report.frames[0].owner, "outer")
  assert_eq(report.frames[0].export_name, "start")
  assert_eq(report.frames[0].module_sha256, hex_repeat("2"))
  assert_eq(report.frames[1].owner, "stream")
  assert_eq(report.frames[1].export_name, "poll")
  assert_eq(report.frames[1].module_sha256, hex_repeat("4"))
  assert_eq(report.frames[1].poll_result, Some(0))
  assert_eq(report.frames[2].poll_result, Some(1))
  assert_eq(report.frames[3].poll_result, Some(2))
}

///|
fn cancelled_execution() -> @stream.StreamExecution {
  {
    ok: true,
    stage: None,
    error: None,
    budget: 100L,
    class: "cancelled",
    frames: [
      reading("start", -1, 100L, 90L, Some(0), false, "completed", None),
      reading("poll", 0, 90L, 85L, Some(0), false, "completed", Some(0)),
    ],
    waits: [],
    events: [
      { after_frame: 1, kind: "cancel", charged_fuel: 0L, },
      { after_frame: 1, kind: "release", charged_fuel: 0L, },
    ],
    engine_version: "test",
  }
}

///|
test "settles a cancelled stream with one release" {
  let job = { ..sample_job(), cancel_after_pending: Some(1), release: true, }
  let report = @stream.settle_stream(
    job,
    sample_artifact(),
    cancelled_execution(),
  )
  assert_eq(report.result, "cancelled")
  assert_eq(report.class, "cancelled")
  assert_eq(report.closed, Some(false))
  assert_eq(report.cancelled, Some(true))
  assert_eq(report.released, Some(true))
  assert_eq(report.consumed, Some(15L))
  assert_eq(report.remaining, Some(85L))
  assert_eq(report.items, Some(0))
  assert_eq(report.claim, "total-consumption")
  assert_eq(report.events.length(), 2)
  for check in report.checks {
    assert_eq(check.status, "pass")
  }
}

///|
test "rejects a cancelled stream without a cancellation event" {
  let job = { ..sample_job(), cancel_after_pending: Some(1), release: true, }
  let exec = cancelled_execution()
  let events : Array[@stream.StreamEvent] = [
    { after_frame: 1, kind: "release", charged_fuel: 0L, },
  ]
  let exec = { ..exec, events, }
  let report = @stream.settle_stream(job, sample_artifact(), exec)
  assert_eq(status_of(report, "SV-606"), "fail")
  assert_eq(report.claim, "none")
}

///|
test "rejects a cancellation at the wrong poll" {
  let job = { ..sample_job(), cancel_after_pending: Some(2), release: true, }
  let exec : @stream.StreamExecution = {
    ok: true,
    stage: None,
    error: None,
    budget: 100L,
    class: "completed",
    frames: [
      reading("start", -1, 100L, 90L, Some(0), false, "completed", None),
      reading("poll", 0, 90L, 85L, Some(0), false, "completed", Some(0)),
      reading("poll", 1, 85L, 80L, Some(0), false, "completed", Some(0)),
      reading("poll", 2, 80L, 75L, Some(0), false, "completed", Some(2)),
    ],
    waits: [
      { after_frame: 1, kind: "host-wait", charged_fuel: 0L, },
      { after_frame: 2, kind: "host-wait", charged_fuel: 0L, },
    ],
    events: [],
    engine_version: "test",
  }
  let report = @stream.settle_stream(job, sample_artifact(), exec)
  assert_eq(status_of(report, "SV-606"), "fail")
  assert_eq(report.claim, "none")
}

///|
test "rejects a charged cancellation and release" {
  let job = { ..sample_job(), cancel_after_pending: Some(1), release: true, }
  let exec = cancelled_execution()
  let events : Array[@stream.StreamEvent] = [
    { after_frame: 1, kind: "cancel", charged_fuel: 1L, },
    { after_frame: 1, kind: "release", charged_fuel: 2L, },
  ]
  let exec = { ..exec, events, }
  let report = @stream.settle_stream(job, sample_artifact(), exec)
  assert_eq(status_of(report, "SV-606"), "fail")
  assert_eq(status_of(report, "SV-607"), "fail")
  assert_eq(report.claim, "none")
}

///|
test "rejects a release that is not attached to the final frame" {
  let job = { ..sample_job(), cancel_after_pending: Some(1), release: true, }
  let exec = cancelled_execution()
  let events : Array[@stream.StreamEvent] = [
    { after_frame: 1, kind: "cancel", charged_fuel: 0L, },
    { after_frame: 0, kind: "release", charged_fuel: 0L, },
  ]
  let exec = { ..exec, events, }
  let report = @stream.settle_stream(job, sample_artifact(), exec)
  assert_eq(status_of(report, "SV-607"), "fail")
}

///|
test "rejects an unrequested release event" {
  let report = @stream.settle_stream(sample_job(), sample_artifact(), {
    ..completed_execution(),
    events: [{ after_frame: 3, kind: "release", charged_fuel: 0L, }],
  })
  assert_eq(status_of(report, "SV-607"), "fail")
}

///|
test "rejects a budget reset between polls" {
  let exec = completed_execution()
  exec.frames[2] = reading(
    "poll",
    1,
    86L,
    80L,
    Some(0),
    false,
    "completed",
    Some(1),
  )
  let report = @stream.settle_stream(sample_job(), sample_artifact(), exec)
  assert_eq(status_of(report, "SV-601"), "fail")
  assert_eq(report.ledger, "incomplete")
  assert_eq(report.result, "incomplete")
  assert_eq(report.claim, "none")
}

///|
test "rejects a terminal frame before the end" {
  let exec = completed_execution()
  exec.frames[2] = reading(
    "poll",
    1,
    85L,
    0L,
    Some(1),
    true,
    "fuel_exhausted",
    None,
  )
  let report = @stream.settle_stream(sample_job(), sample_artifact(), exec)
  assert_eq(status_of(report, "SV-602"), "fail")
}

///|
test "results derived from a closed poll" {
  let exec = completed_execution()
  exec.frames[1] = reading(
    "poll",
    0,
    90L,
    85L,
    Some(0),
    false,
    "completed",
    Some(2),
  )
  exec.frames[2] = reading(
    "poll",
    1,
    85L,
    80L,
    Some(0),
    false,
    "completed",
    Some(1),
  )
  exec.frames[3] = reading(
    "poll",
    2,
    80L,
    75L,
    Some(0),
    false,
    "completed",
    Some(2),
  )
  let report = @stream.settle_stream(sample_job(), sample_artifact(), exec)
  assert_eq(status_of(report, "SV-603"), "fail")
  assert_eq(report.claim, "none")
}

///|
test "rejects a completed stream without a closed poll" {
  let exec = completed_execution()
  exec.frames[3] = reading(
    "poll",
    2,
    80L,
    75L,
    Some(0),
    false,
    "completed",
    Some(1),
  )
  let report = @stream.settle_stream(sample_job(), sample_artifact(), exec)
  assert_eq(status_of(report, "SV-603"), "fail")
  assert_eq(report.items, Some(2))
  assert_eq(report.closed, None)
  assert_eq(report.claim, "none")
}

///|
test "rejects a close before the final frame" {
  let exec = completed_execution()
  exec.frames[2] = reading(
    "poll",
    1,
    85L,
    80L,
    Some(0),
    false,
    "completed",
    Some(2),
  )
  exec.frames[3] = reading(
    "poll",
    2,
    80L,
    75L,
    Some(0),
    false,
    "completed",
    Some(2),
  )
  let report = @stream.settle_stream(sample_job(), sample_artifact(), exec)
  assert_eq(status_of(report, "SV-603"), "fail")
}

///|
test "rejects a completed poll without a poll result" {
  let exec = completed_execution()
  exec.frames[1] = reading(
    "poll",
    0,
    90L,
    85L,
    Some(0),
    false,
    "completed",
    None,
  )
  let report = @stream.settle_stream(sample_job(), sample_artifact(), exec)
  assert_eq(status_of(report, "SV-602"), "fail")
}

///|
test "rejects a now-unmatched wait after an item" {
  let exec = completed_execution()
  exec.waits.push({ after_frame: 2, kind: "host-wait", charged_fuel: 0L, })
  let report = @stream.settle_stream(sample_job(), sample_artifact(), exec)
  assert_eq(status_of(report, "SV-605"), "fail")
}

///|
test "rejects a charged host wait" {
  let exec = completed_execution()
  exec.waits[0] = { after_frame: 1, kind: "host-wait", charged_fuel: 1L, }
  let report = @stream.settle_stream(sample_job(), sample_artifact(), exec)
  assert_eq(status_of(report, "SV-605"), "fail")
  assert_eq(report.wait_fuel, Some(1L))
  assert_eq(report.claim, "none")
}

///|
test "requires a wait after every pending poll" {
  let exec = completed_execution()
  let empty : Array[@stream.StreamWait] = []
  let exec = { ..exec, waits: empty, events: [], }
  let report = @stream.settle_stream(sample_job(), sample_artifact(), exec)
  assert_eq(status_of(report, "SV-605"), "fail")
}

///|
test "classifies a start trap" {
  let exec : @stream.StreamExecution = {
    ok: true,
    stage: None,
    error: None,
    budget: 100L,
    class: "start_guest_trap",
    frames: [
      reading("start", -1, 100L, 100L, Some(0), true, "guest_trap", None),
    ],
    waits: [],
    events: [],
    engine_version: "test",
  }
  let report = @stream.settle_stream(sample_job(), sample_artifact(), exec)
  assert_eq(report.result, "trapped")
  assert_eq(status_of(report, "SV-601"), "pass")
  assert_eq(status_of(report, "SV-603"), "pass")
  assert_eq(report.items, Some(0))
  assert_eq(report.closed, Some(false))
  assert_eq(report.claim, "total-consumption")
}

///|
test "classifies a poll exhaustion" {
  let exec : @stream.StreamExecution = {
    ok: true,
    stage: None,
    error: None,
    budget: 100L,
    class: "poll_fuel_exhausted",
    frames: [
      reading("start", -1, 100L, 90L, Some(0), false, "completed", None),
      reading("poll", 0, 90L, 0L, Some(1), true, "fuel_exhausted", None),
    ],
    waits: [],
    events: [],
    engine_version: "test",
  }
  let report = @stream.settle_stream(sample_job(), sample_artifact(), exec)
  assert_eq(report.result, "exhausted")
  assert_eq(report.consumed, Some(100L))
  assert_eq(report.items, Some(0))
  assert_eq(report.closed, Some(false))
  assert_eq(report.claim, "total-consumption")
  for check in report.checks {
    assert_eq(check.status, "pass")
  }
}

///|
test "classifies a pending poll followed by a trap" {
  let exec : @stream.StreamExecution = {
    ok: true,
    stage: None,
    error: None,
    budget: 100L,
    class: "poll_guest_trap",
    frames: [
      reading("start", -1, 100L, 90L, Some(0), false, "completed", None),
      reading("poll", 0, 90L, 85L, Some(0), false, "completed", Some(0)),
      reading("poll", 1, 85L, 85L, Some(0), true, "guest_trap", None),
    ],
    waits: [{ after_frame: 1, kind: "host-wait", charged_fuel: 0L, }],
    events: [],
    engine_version: "test",
  }
  let report = @stream.settle_stream(sample_job(), sample_artifact(), exec)
  assert_eq(report.result, "trapped")
  assert_eq(report.items, Some(0))
  assert_eq(report.wait_fuel, Some(0L))
  assert_eq(report.claim, "total-consumption")
}

///|
test "incomplete execution yields no claim" {
  let exec : @stream.StreamExecution = {
    ok: false,
    stage: Some("instantiate"),
    error: Some("boom"),
    budget: 100L,
    class: "incomplete",
    frames: [],
    waits: [],
    events: [],
    engine_version: "test",
  }
  let report = @stream.settle_stream(sample_job(), sample_artifact(), exec)
  assert_eq(report.result, "incomplete")
  assert_eq(report.consumed, None)
  assert_eq(report.remaining, None)
  assert_eq(report.items, None)
  assert_eq(report.closed, None)
  assert_eq(report.wait_fuel, None)
  assert_eq(report.claim, "none")
  for check in report.checks {
    assert_eq(check.status, "fail")
  }
}

///|
fn valid_job_text() -> String {
  "{\"schema_version\":\"stream-context-v1\",\"budget\":\"100\"," +
  "\"max_polls\":8," +
  "\"outer\":{\"module\":\"outer.m.wasm\",\"original\":\"outer.wasm\"," +
  "\"start\":\"start\"}," +
  "\"inner\":{\"module\":\"inner.m.wasm\",\"original\":\"inner.wasm\"," +
  "\"poll\":\"poll\"}}"
}

///|
fn job_error(text : String) -> @stream.StreamError? {
  try @stream.parse_stream_job(text) catch {
    e => Some(e)
  } noraise {
    _ => None
  }
}

///|
test "parses a stream job" {
  let job = try @stream.parse_stream_job(valid_job_text()) catch {
    _ => abort("job should parse")
  } noraise {
    value => value
  }
  assert_eq(job.budget, 100L)
  assert_eq(job.max_polls, 8)
  assert_eq(job.outer.start_export, "start")
  assert_eq(job.inner.poll_export, "poll")
  assert_eq(job.job_sha256.length(), 64)
  assert_true(job.cancel_after_pending is None)
  assert_eq(job.release, false)
}

///|
test "parses a stream job with cancel and release" {
  let text = valid_job_text().replace(
    old="\"max_polls\":8,",
    new="\"max_polls\":8,\"cancel_after_pending\":2,\"release\":true,",
  )
  let job = try @stream.parse_stream_job(text) catch {
    _ => abort("lifecycle job should parse")
  } noraise {
    value => value
  }
  assert_true(job.cancel_after_pending is Some(2))
  assert_eq(job.release, true)
}

///|
test "rejects invalid stream lifecycle jobs" {
  let no_release = valid_job_text().replace(
    old="\"max_polls\":8,",
    new="\"max_polls\":8,\"cancel_after_pending\":2,",
  )
  assert_true(
    job_error(no_release) is Some(@stream.StreamError::StreamMalformed(_)),
  )
  let zero = valid_job_text().replace(
    old="\"max_polls\":8,",
    new="\"max_polls\":8,\"cancel_after_pending\":0,\"release\":true,",
  )
  assert_true(job_error(zero) is Some(@stream.StreamError::StreamMalformed(_)))
  let beyond = valid_job_text().replace(
    old="\"max_polls\":8,",
    new="\"max_polls\":8,\"cancel_after_pending\":9,\"release\":true,",
  )
  assert_true(
    job_error(beyond) is Some(@stream.StreamError::StreamMalformed(_)),
  )
  let bad_release = valid_job_text().replace(
    old="\"max_polls\":8,",
    new="\"max_polls\":8,\"release\":\"yes\",",
  )
  assert_true(
    job_error(bad_release) is Some(@stream.StreamError::StreamMalformed(_)),
  )
}

///|
test "rejects malformed stream jobs" {
  let missing_inner = "{\"schema_version\":\"stream-context-v1\",\"budget\":\"100\"," +
    "\"outer\":{\"module\":\"o.wasm\",\"start\":\"start\"}}"
  assert_true(
    job_error(missing_inner) is Some(@stream.StreamError::StreamMalformed(_)),
  )
  let unknown = valid_job_text().replace(
    old="\"max_polls\":8,",
    new="\"max_polls\":8,\"extra\":1,",
  )
  assert_true(
    job_error(unknown) is Some(@stream.StreamError::StreamMalformed(_)),
  )
  let unknown_schema = valid_job_text().replace(
    old="stream-context-v1",
    new="stream-context-v2",
  )
  assert_true(
    job_error(unknown_schema) is Some(@stream.StreamError::StreamUnsupported(_)),
  )
  let zero_polls = valid_job_text().replace(
    old="\"max_polls\":8",
    new="\"max_polls\":0",
  )
  assert_true(
    job_error(zero_polls) is Some(@stream.StreamError::StreamMalformed(_)),
  )
  let too_many = valid_job_text().replace(
    old="\"max_polls\":8",
    new="\"max_polls\":129",
  )
  assert_true(
    job_error(too_many) is Some(@stream.StreamError::StreamMalformed(_)),
  )
  let fractional = valid_job_text().replace(
    old="\"budget\":\"100\"",
    new="\"budget\":1.5",
  )
  assert_true(
    job_error(fractional) is Some(@stream.StreamError::StreamMalformed(_)),
  )
  let duplicate = "{\"schema_version\":\"stream-context-v1\",\"budget\":\"100\"," +
    "\"budget\":\"200\",\"outer\":{\"module\":\"o.wasm\"," +
    "\"start\":\"start\"},\"inner\":{\"module\":\"i.wasm\"," +
    "\"poll\":\"poll\"}}"
  assert_true(
    job_error(duplicate) is Some(@stream.StreamError::StreamMalformed(_)),
  )
}

///|
fn valid_execution_text() -> String {
  "{\"engine\":\"v8\",\"engine_version\":\"test\",\"ok\":true,\"stage\":null," +
  "\"error\":null,\"budget\":\"100\",\"class\":\"completed\"," +
  "\"frames\":[" +
  "{\"frame\":0,\"role\":\"start\",\"poll\":-1,\"entry_balance\":\"100\"," +
  "\"exit_balance\":\"90\",\"status\":0,\"trapped\":false,\"class\":\"completed\"," +
  "\"poll_result\":null,\"error\":null}," +
  "{\"frame\":1,\"role\":\"poll\",\"poll\":0,\"entry_balance\":\"90\"," +
  "\"exit_balance\":\"85\",\"status\":0,\"trapped\":false,\"class\":\"completed\"," +
  "\"poll_result\":0,\"error\":null}," +
  "{\"frame\":2,\"role\":\"poll\",\"poll\":1,\"entry_balance\":\"85\"," +
  "\"exit_balance\":\"80\",\"status\":0,\"trapped\":false,\"class\":\"completed\"," +
  "\"poll_result\":1,\"error\":null}," +
  "{\"frame\":3,\"role\":\"poll\",\"poll\":2,\"entry_balance\":\"80\"," +
  "\"exit_balance\":\"75\",\"status\":0,\"trapped\":false,\"class\":\"completed\"," +
  "\"poll_result\":2,\"error\":null}]," +
  "\"waits\":[{\"after_frame\":1,\"kind\":\"host-wait\",\"charged_fuel\":0}]," +
  "\"events\":[]}"
}

///|
fn exec_error(text : String) -> @stream.StreamError? {
  try @stream.parse_stream_execution(text) catch {
    e => Some(e)
  } noraise {
    _ => None
  }
}

///|
test "parses executor output" {
  let exec = try @stream.parse_stream_execution(valid_execution_text()) catch {
    _ => abort("execution should parse")
  } noraise {
    value => value
  }
  assert_eq(exec.ok, true)
  assert_eq(exec.class, "completed")
  assert_eq(exec.frames.length(), 4)
  assert_eq(exec.frames[1].poll_result, Some(0))
  assert_eq(exec.frames[2].poll_result, Some(1))
  assert_eq(exec.frames[3].poll_result, Some(2))
  assert_eq(exec.waits.length(), 1)
  let report = @stream.settle_stream(sample_job(), sample_artifact(), exec)
  assert_eq(report.claim, "total-consumption")
}

///|
test "parses lifecycle events in executor output" {
  let text = valid_execution_text().replace(
    old="\"events\":[]",
    new="\"events\":[{\"after_frame\":1,\"kind\":\"cancel\",\"charged_fuel\":0}," +
      "{\"after_frame\":1,\"kind\":\"release\",\"charged_fuel\":0}]",
  )
  let exec = try @stream.parse_stream_execution(text) catch {
    @stream.StreamError::StreamMalformed(message) =>
      abort("malformed: " + message)
    @stream.StreamError::StreamUnsupported(message) =>
      abort("unsupported: " + message)
    @stream.StreamError::StreamResourceLimit(message) =>
      abort("limit: " + message)
  } noraise {
    value => value
  }
  assert_eq(exec.events.length(), 2)
  assert_eq(exec.events[0].kind, "cancel")
  assert_eq(exec.events[1].kind, "release")
  let bad_kind = valid_execution_text().replace(
    old="\"events\":[]",
    new="\"events\":[{\"after_frame\":1,\"kind\":\"abort\",\"charged_fuel\":0}]",
  )
  assert_true(
    exec_error(bad_kind) is Some(@stream.StreamError::StreamUnsupported(_)),
  )
  let missing = valid_execution_text().replace(old=",\"events\":[]", new="")
  assert_true(
    exec_error(missing) is Some(@stream.StreamError::StreamMalformed(_)),
  )
}

///|
test "rejects invalid executor readings" {
  let bad_role = valid_execution_text().replace(
    old="\"role\":\"start\"",
    new="\"role\":\"resume\"",
  )
  assert_true(
    exec_error(bad_role) is Some(@stream.StreamError::StreamUnsupported(_)),
  )
  let bad_class = valid_execution_text().replace(
    old="\"class\":\"completed\"",
    new="\"class\":\"aborted\"",
  )
  assert_true(
    exec_error(bad_class) is Some(@stream.StreamError::StreamUnsupported(_)),
  )
  let result_on_start = valid_execution_text().replace(
    old="\"role\":\"start\",\"poll\":-1,\"entry_balance\":\"100\"," +
      "\"exit_balance\":\"90\",\"status\":0,\"trapped\":false,\"class\":\"completed\"," +
      "\"poll_result\":null",
    new="\"role\":\"start\",\"poll\":-1,\"entry_balance\":\"100\"," +
      "\"exit_balance\":\"90\",\"status\":0,\"trapped\":false,\"class\":\"completed\"," +
      "\"poll_result\":1",
  )
  assert_true(
    exec_error(result_on_start) is Some(@stream.StreamError::StreamMalformed(_)),
  )
  let bad_result = valid_execution_text().replace(
    old="\"poll_result\":1",
    new="\"poll_result\":3",
  )
  assert_true(
    exec_error(bad_result) is Some(@stream.StreamError::StreamUnsupported(_)),
  )
  let wrong_position = valid_execution_text().replace(
    old="{\"frame\":2,\"role\":\"poll\",\"poll\":1",
    new="{\"frame\":9,\"role\":\"poll\",\"poll\":1",
  )
  assert_true(
    exec_error(wrong_position) is Some(@stream.StreamError::StreamMalformed(_)),
  )
  let negative_poll = valid_execution_text().replace(
    old="{\"frame\":1,\"role\":\"poll\",\"poll\":0",
    new="{\"frame\":1,\"role\":\"poll\",\"poll\":-2",
  )
  assert_true(
    exec_error(negative_poll) is Some(@stream.StreamError::StreamMalformed(_)),
  )
}

///|
test "context and continuation ids are deterministic" {
  let report = @stream.settle_stream(
    sample_job(),
    sample_artifact(),
    completed_execution(),
  )
  let again = @stream.settle_stream(
    sample_job(),
    sample_artifact(),
    completed_execution(),
  )
  assert_eq(report.context_id, again.context_id)
  assert_eq(report.continuation_id, again.continuation_id)
  let other = { ..sample_job(), budget: 200L, }
  let changed = @stream.settle_stream(
    other,
    sample_artifact(),
    completed_execution(),
  )
  assert_true(report.context_id != changed.context_id)
}

///|
test "report JSON carries the proposition" {
  let report = @stream.settle_stream(
    sample_job(),
    sample_artifact(),
    completed_execution(),
  )
  let text = report.to_json()
  assert_true(text.contains("\"schema_version\": \"stream-context-report-v1\""))
  assert_true(text.contains("\"proposition\": \"stream-continuation-budget\""))
  assert_true(text.contains("\"continuation_id\""))
  assert_true(text.contains("\"items\": 1"))
  assert_true(text.contains("\"cancelled\": false"))
  assert_true(text.contains("\"released\": false"))
  assert_true(text.contains("\"events\": []"))
  let _ = try @json.parse(text, reject_duplicate_keys=true) catch {
    _ => abort("report should be valid JSON")
  } noraise {
    _ => ()
  }
}

///|
test "rejects exit above entry and max_polls overflow (MS-03/MS-09)" {
  let inflating : @stream.StreamExecution = {
    ..completed_execution(),
    frames: [
      reading("start", -1, 100L, 1000L, Some(0), false, "completed", None),
      reading("poll", 0, 1000L, 50L, Some(0), false, "completed", Some(2)),
    ],
    waits: [],
  }
  let r1 = @stream.settle_stream(sample_job(), sample_artifact(), inflating)
  assert_eq(status_of(r1, "SV-602"), "fail")
  assert_eq(status_of(r1, "SV-604"), "fail")
  assert_eq(r1.claim, "none")

  let small_job = { ..sample_job(), max_polls: 2, }
  let r2 = @stream.settle_stream(
    small_job,
    sample_artifact(),
    completed_execution(),
  )
  assert_eq(status_of(r2, "SV-603"), "fail")
  assert_eq(r2.closed, None)
  assert_eq(r2.claim, "none")

  let dup_events : @stream.StreamExecution = {
    ..completed_execution(),
    events: [
      { after_frame: 3, kind: "release", charged_fuel: 0L, },
      { after_frame: 3, kind: "release", charged_fuel: 0L, },
    ],
  }
  let r3 = @stream.settle_stream(
    { ..sample_job(), release: true, },
    sample_artifact(),
    dup_events,
  )
  assert_eq(status_of(r3, "SV-607"), "fail")
  assert_eq(r3.released, None)

  let bad_sha = @stream.settle_stream(
    sample_job(),
    { ..sample_artifact(), job_sha256: hex_repeat("9"), },
    completed_execution(),
  )
  assert_eq(status_of(bad_sha, "SV-601"), "fail")
  assert_eq(bad_sha.claim, "none")
}
