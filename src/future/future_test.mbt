///|
fn hex_repeat(ch : String) -> String {
  let b = StringBuilder()
  for _ in 0..<64 {
    b.write_string(ch)
  }
  b.to_string()
}

///|
fn sample_job() -> @future.FutureJob {
  {
    budget: 100L,
    outer: {
      module_path: "outer.m.wasm",
      original_path: Some("outer.wasm"),
      start_export: "start",
      resume_export: "resume",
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
fn sample_artifact() -> @future.FutureArtifact {
  {
    outer_module_sha256: hex_repeat("2"),
    outer_original_sha256: Some(hex_repeat("3")),
    outer_verification: "original-bound",
    start_export: "start",
    resume_export: "resume",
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
  ready : Int32?,
) -> @future.FutureReading {
  {
    role,
    poll_index,
    entry_balance: entry,
    exit_balance: exit,
    status,
    trapped,
    class,
    ready,
    error: None,
  }
}

///|
fn completed_execution() -> @future.FutureExecution {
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
      reading("resume", -1, 80L, 75L, Some(0), false, "completed", None),
    ],
    waits: [{ after_frame: 1, kind: "host-wait", charged_fuel: 0L, }],
    events: [],
    engine_version: "test",
  }
}

///|
fn status_of(report : @future.FutureReport, id : String) -> String {
  for check in report.checks {
    if check.id == id {
      return check.status
    }
  }
  "missing"
}

///|
test "settles a completed future continuation" {
  let report = @future.settle_future(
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
fn cancelled_execution() -> @future.FutureExecution {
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
test "settles a cancelled future with one release" {
  let job = { ..sample_job(), cancel_after_pending: Some(1), release: true, }
  let report = @future.settle_future(
    job,
    sample_artifact(),
    cancelled_execution(),
  )
  assert_eq(report.result, "cancelled")
  assert_eq(report.class, "cancelled")
  assert_eq(report.cancelled, Some(true))
  assert_eq(report.released, Some(true))
  assert_eq(report.consumed, Some(15L))
  assert_eq(report.remaining, Some(85L))
  assert_eq(report.claim, "total-consumption")
  assert_eq(report.events.length(), 2)
  for check in report.checks {
    assert_eq(check.status, "pass")
  }
}

///|
test "rejects a cancelled future without a cancellation event" {
  let job = { ..sample_job(), cancel_after_pending: Some(1), release: true, }
  let exec = cancelled_execution()
  let events : Array[@future.FutureEvent] = [
    { after_frame: 1, kind: "release", charged_fuel: 0L, },
  ]
  let exec = { ..exec, events, }
  let report = @future.settle_future(job, sample_artifact(), exec)
  assert_eq(status_of(report, "CV-506"), "fail")
  assert_eq(report.claim, "none")
}

///|
test "rejects a requested cancellation that did not happen" {
  let job = { ..sample_job(), cancel_after_pending: Some(1), release: true, }
  let report = @future.settle_future(
    job,
    sample_artifact(),
    completed_execution(),
  )
  assert_eq(status_of(report, "CV-506"), "fail")
  assert_eq(report.claim, "none")
}

///|
test "rejects a charged cancellation and release" {
  let job = { ..sample_job(), cancel_after_pending: Some(1), release: true, }
  let exec = cancelled_execution()
  let events : Array[@future.FutureEvent] = [
    { after_frame: 1, kind: "cancel", charged_fuel: 1L, },
    { after_frame: 1, kind: "release", charged_fuel: 2L, },
  ]
  let exec = { ..exec, events, }
  let report = @future.settle_future(job, sample_artifact(), exec)
  assert_eq(status_of(report, "CV-506"), "fail")
  assert_eq(status_of(report, "CV-507"), "fail")
  assert_eq(report.claim, "none")
}

///|
test "rejects a release that is not attached to the final frame" {
  let job = { ..sample_job(), cancel_after_pending: Some(1), release: true, }
  let exec = cancelled_execution()
  let events : Array[@future.FutureEvent] = [
    { after_frame: 1, kind: "cancel", charged_fuel: 0L, },
    { after_frame: 0, kind: "release", charged_fuel: 0L, },
  ]
  let exec = { ..exec, events, }
  let report = @future.settle_future(job, sample_artifact(), exec)
  assert_eq(status_of(report, "CV-507"), "fail")
}

///|
test "rejects an unrequested release event" {
  let report = @future.settle_future(sample_job(), sample_artifact(), {
    ..completed_execution(),
    events: [{ after_frame: 3, kind: "release", charged_fuel: 0L, }],
  })
  assert_eq(status_of(report, "CV-507"), "fail")
}

///|
test "assigns each frame to its owning module" {
  let report = @future.settle_future(
    sample_job(),
    sample_artifact(),
    completed_execution(),
  )
  assert_eq(report.frames[0].owner, "outer")
  assert_eq(report.frames[0].export_name, "start")
  assert_eq(report.frames[0].module_sha256, hex_repeat("2"))
  assert_eq(report.frames[1].owner, "future")
  assert_eq(report.frames[1].export_name, "poll")
  assert_eq(report.frames[1].module_sha256, hex_repeat("4"))
  assert_eq(report.frames[3].export_name, "resume")
}

///|
test "rejects a budget reset between frames" {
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
  let report = @future.settle_future(sample_job(), sample_artifact(), exec)
  assert_eq(status_of(report, "CV-501"), "fail")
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
  let report = @future.settle_future(sample_job(), sample_artifact(), exec)
  assert_eq(status_of(report, "CV-502"), "fail")
}

///|
test "requires exactly one ready poll" {
  let exec = completed_execution()
  exec.frames[2] = reading(
    "poll",
    1,
    85L,
    80L,
    Some(0),
    false,
    "completed",
    Some(0),
  )
  exec.waits.push({ after_frame: 2, kind: "host-wait", charged_fuel: 0L, })
  let report = @future.settle_future(sample_job(), sample_artifact(), exec)
  assert_eq(status_of(report, "CV-503"), "fail")
}

///|
test "rejects duplicate ready polls" {
  let exec = completed_execution()
  exec.frames[1] = reading(
    "poll",
    0,
    90L,
    85L,
    Some(0),
    false,
    "completed",
    Some(1),
  )
  let report = @future.settle_future(sample_job(), sample_artifact(), exec)
  assert_eq(status_of(report, "CV-503"), "fail")
  assert_eq(report.claim, "none")
}

///|
test "rejects a second resume" {
  let exec = completed_execution()
  exec.frames.push(
    reading("resume", -1, 75L, 70L, Some(0), false, "completed", None),
  )
  let report = @future.settle_future(sample_job(), sample_artifact(), exec)
  assert_eq(status_of(report, "CV-503"), "fail")
}

///|
test "rejects a resume before the ready poll" {
  let exec = completed_execution()
  exec.frames[2] = reading(
    "resume",
    -1,
    85L,
    80L,
    Some(0),
    false,
    "completed",
    None,
  )
  exec.frames[3] = reading(
    "poll",
    1,
    80L,
    75L,
    Some(0),
    false,
    "completed",
    Some(1),
  )
  let report = @future.settle_future(sample_job(), sample_artifact(), exec)
  assert_eq(status_of(report, "CV-503"), "fail")
}

///|
test "rejects a charged host wait" {
  let exec = completed_execution()
  exec.waits[0] = { after_frame: 1, kind: "host-wait", charged_fuel: 1L, }
  let report = @future.settle_future(sample_job(), sample_artifact(), exec)
  assert_eq(status_of(report, "CV-505"), "fail")
  assert_eq(report.wait_fuel, Some(1L))
  assert_eq(report.claim, "none")
}

///|
test "requires a wait after every pending poll" {
  let exec = completed_execution()
  let empty : Array[@future.FutureWait] = []
  let exec = { ..exec, waits: empty, events: [], }
  let report = @future.settle_future(sample_job(), sample_artifact(), exec)
  assert_eq(status_of(report, "CV-505"), "fail")
}

///|
test "rejects a completed poll without a ready value" {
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
  let report = @future.settle_future(sample_job(), sample_artifact(), exec)
  assert_eq(status_of(report, "CV-502"), "fail")
}

///|
test "classifies a start trap" {
  let exec : @future.FutureExecution = {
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
  let report = @future.settle_future(sample_job(), sample_artifact(), exec)
  assert_eq(report.result, "trapped")
  assert_eq(status_of(report, "CV-501"), "pass")
  assert_eq(status_of(report, "CV-503"), "pass")
  assert_eq(report.claim, "total-consumption")
}

///|
test "classifies a poll exhaustion" {
  let exec : @future.FutureExecution = {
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
  let report = @future.settle_future(sample_job(), sample_artifact(), exec)
  assert_eq(report.result, "exhausted")
  assert_eq(report.consumed, Some(100L))
  assert_eq(report.claim, "total-consumption")
  for check in report.checks {
    assert_eq(check.status, "pass")
  }
}

///|
test "classifies a resume exhaustion" {
  let exec = completed_execution()
  exec.frames[3] = reading(
    "resume",
    -1,
    80L,
    0L,
    Some(1),
    true,
    "fuel_exhausted",
    None,
  )
  let exec = { ..exec, class: "resume_fuel_exhausted", }
  let report = @future.settle_future(sample_job(), sample_artifact(), exec)
  assert_eq(report.result, "exhausted")
  assert_eq(report.consumed, Some(100L))
  assert_eq(status_of(report, "CV-503"), "pass")
  assert_eq(report.claim, "total-consumption")
}

///|
test "incomplete execution yields no claim" {
  let exec : @future.FutureExecution = {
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
  let report = @future.settle_future(sample_job(), sample_artifact(), exec)
  assert_eq(report.result, "incomplete")
  assert_eq(report.consumed, None)
  assert_eq(report.remaining, None)
  assert_eq(report.wait_fuel, None)
  assert_eq(report.claim, "none")
  for check in report.checks {
    assert_eq(check.status, "fail")
  }
}

///|
fn valid_job_text() -> String {
  "{\"schema_version\":\"future-context-v1\",\"budget\":\"100\"," +
  "\"max_polls\":8," +
  "\"outer\":{\"module\":\"outer.m.wasm\",\"original\":\"outer.wasm\"," +
  "\"start\":\"start\",\"resume\":\"resume\"}," +
  "\"inner\":{\"module\":\"inner.m.wasm\",\"original\":\"inner.wasm\"," +
  "\"poll\":\"poll\"}}"
}

///|
fn job_error(text : String) -> @future.FutureError? {
  try @future.parse_future_job(text) catch {
    e => Some(e)
  } noraise {
    _ => None
  }
}

///|
test "parses a future job" {
  let job = try @future.parse_future_job(valid_job_text()) catch {
    _ => abort("job should parse")
  } noraise {
    value => value
  }
  assert_eq(job.budget, 100L)
  assert_eq(job.max_polls, 8)
  assert_eq(job.outer.start_export, "start")
  assert_eq(job.outer.resume_export, "resume")
  assert_eq(job.inner.poll_export, "poll")
  assert_eq(job.job_sha256.length(), 64)
}

///|
test "parses a lifecycle future job" {
  let text = valid_job_text().replace(
    old="\"max_polls\":8,",
    new="\"max_polls\":8,\"release\":true,\"cancel_after_pending\":2,",
  )
  let job = try @future.parse_future_job(text) catch {
    _ => abort("lifecycle job should parse")
  } noraise {
    value => value
  }
  assert_eq(job.release, true)
  assert_eq(job.cancel_after_pending, Some(2))
}

///|
test "rejects invalid lifecycle jobs" {
  let cancel_without_release = valid_job_text().replace(
    old="\"max_polls\":8,",
    new="\"max_polls\":8,\"cancel_after_pending\":1,",
  )
  assert_true(
    job_error(cancel_without_release)
    is Some(@future.FutureError::FutureMalformed(_)),
  )
  let zero_cancel = valid_job_text().replace(
    old="\"max_polls\":8,",
    new="\"max_polls\":8,\"release\":true,\"cancel_after_pending\":0,",
  )
  assert_true(
    job_error(zero_cancel) is Some(@future.FutureError::FutureMalformed(_)),
  )
  let beyond_cancel = valid_job_text().replace(
    old="\"max_polls\":8,",
    new="\"max_polls\":8,\"release\":true,\"cancel_after_pending\":9,",
  )
  assert_true(
    job_error(beyond_cancel) is Some(@future.FutureError::FutureMalformed(_)),
  )
  let bad_release = valid_job_text().replace(
    old="\"max_polls\":8,",
    new="\"max_polls\":8,\"release\":\"yes\",",
  )
  assert_true(
    job_error(bad_release) is Some(@future.FutureError::FutureMalformed(_)),
  )
}

///|
test "rejects malformed jobs" {
  let missing_inner = "{\"schema_version\":\"future-context-v1\",\"budget\":\"100\"," +
    "\"outer\":{\"module\":\"o.wasm\",\"start\":\"start\",\"resume\":\"resume\"}}"
  assert_true(
    job_error(missing_inner) is Some(@future.FutureError::FutureMalformed(_)),
  )
  let unknown = valid_job_text().replace(
    old="\"max_polls\":8,",
    new="\"max_polls\":8,\"extra\":1,",
  )
  assert_true(
    job_error(unknown) is Some(@future.FutureError::FutureMalformed(_)),
  )
  let unknown_schema = valid_job_text().replace(
    old="future-context-v1",
    new="future-context-v2",
  )
  assert_true(
    job_error(unknown_schema) is Some(@future.FutureError::FutureUnsupported(_)),
  )
  let zero_polls = valid_job_text().replace(
    old="\"max_polls\":8",
    new="\"max_polls\":0",
  )
  assert_true(
    job_error(zero_polls) is Some(@future.FutureError::FutureMalformed(_)),
  )
  let fractional = valid_job_text().replace(
    old="\"budget\":\"100\"",
    new="\"budget\":1.5",
  )
  assert_true(
    job_error(fractional) is Some(@future.FutureError::FutureMalformed(_)),
  )
  let duplicate = "{\"schema_version\":\"future-context-v1\",\"budget\":\"100\"," +
    "\"budget\":\"200\",\"outer\":{\"module\":\"o.wasm\"," +
    "\"start\":\"start\",\"resume\":\"resume\"},\"inner\":{\"module\":\"i.wasm\"," +
    "\"poll\":\"poll\"}}"
  assert_true(
    job_error(duplicate) is Some(@future.FutureError::FutureMalformed(_)),
  )
}

///|
fn valid_execution_text() -> String {
  "{\"engine\":\"v8\",\"engine_version\":\"test\",\"ok\":true,\"stage\":null," +
  "\"error\":null,\"budget\":\"100\",\"class\":\"completed\"," +
  "\"frames\":[" +
  "{\"frame\":0,\"role\":\"start\",\"poll\":-1,\"entry_balance\":\"100\"," +
  "\"exit_balance\":\"90\",\"status\":0,\"trapped\":false,\"class\":\"completed\"," +
  "\"ready\":null,\"error\":null}," +
  "{\"frame\":1,\"role\":\"poll\",\"poll\":0,\"entry_balance\":\"90\"," +
  "\"exit_balance\":\"85\",\"status\":0,\"trapped\":false,\"class\":\"completed\"," +
  "\"ready\":0,\"error\":null}," +
  "{\"frame\":2,\"role\":\"poll\",\"poll\":1,\"entry_balance\":\"85\"," +
  "\"exit_balance\":\"80\",\"status\":0,\"trapped\":false,\"class\":\"completed\"," +
  "\"ready\":1,\"error\":null}," +
  "{\"frame\":3,\"role\":\"resume\",\"poll\":-1,\"entry_balance\":\"80\"," +
  "\"exit_balance\":\"75\",\"status\":0,\"trapped\":false,\"class\":\"completed\"," +
  "\"ready\":null,\"error\":null}]," +
  "\"waits\":[{\"after_frame\":1,\"kind\":\"host-wait\",\"charged_fuel\":0}]," +
  "\"events\":[]}"
}

///|
fn exec_error(text : String) -> @future.FutureError? {
  try @future.parse_future_execution(text) catch {
    e => Some(e)
  } noraise {
    _ => None
  }
}

///|
test "parses executor output" {
  let exec = try @future.parse_future_execution(valid_execution_text()) catch {
    _ => abort("execution should parse")
  } noraise {
    value => value
  }
  assert_eq(exec.ok, true)
  assert_eq(exec.class, "completed")
  assert_eq(exec.frames.length(), 4)
  assert_eq(exec.frames[1].ready, Some(0))
  assert_eq(exec.frames[2].ready, Some(1))
  assert_eq(exec.waits.length(), 1)
  let report = @future.settle_future(sample_job(), sample_artifact(), exec)
  assert_eq(report.claim, "total-consumption")
}

///|
test "parses executor lifecycle events" {
  let text = valid_execution_text().replace(
    old="\"events\":[]",
    new="\"events\":[{\"after_frame\":1,\"kind\":\"cancel\",\"charged_fuel\":0}," +
      "{\"after_frame\":1,\"kind\":\"release\",\"charged_fuel\":0}]",
  )
  let exec = try @future.parse_future_execution(text) catch {
    _ => abort("execution with events should parse")
  } noraise {
    value => value
  }
  assert_eq(exec.events.length(), 2)
  assert_eq(exec.events[0].kind, "cancel")
  assert_eq(exec.events[1].after_frame, 1)
}

///|
test "rejects invalid executor events" {
  let bad_kind = valid_execution_text().replace(
    old="\"events\":[]",
    new="\"events\":[{\"after_frame\":1,\"kind\":\"resume\",\"charged_fuel\":0}]",
  )
  assert_true(
    exec_error(bad_kind) is Some(@future.FutureError::FutureUnsupported(_)),
  )
  let negative_frame = valid_execution_text().replace(
    old="\"events\":[]",
    new="\"events\":[{\"after_frame\":-1,\"kind\":\"cancel\",\"charged_fuel\":0}]",
  )
  assert_true(
    exec_error(negative_frame) is Some(@future.FutureError::FutureMalformed(_)),
  )
}

///|
test "rejects invalid executor readings" {
  let bad_role = valid_execution_text().replace(
    old="\"role\":\"start\"",
    new="\"role\":\"wake\"",
  )
  assert_true(
    exec_error(bad_role) is Some(@future.FutureError::FutureUnsupported(_)),
  )
  let bad_class = valid_execution_text().replace(
    old="\"class\":\"completed\"",
    new="\"class\":\"aborted\"",
  )
  assert_true(
    exec_error(bad_class) is Some(@future.FutureError::FutureUnsupported(_)),
  )
  let ready_on_start = valid_execution_text().replace(
    old="\"role\":\"start\",\"poll\":-1,\"entry_balance\":\"100\"," +
      "\"exit_balance\":\"90\",\"status\":0,\"trapped\":false,\"class\":\"completed\"," +
      "\"ready\":null",
    new="\"role\":\"start\",\"poll\":-1,\"entry_balance\":\"100\"," +
      "\"exit_balance\":\"90\",\"status\":0,\"trapped\":false,\"class\":\"completed\"," +
      "\"ready\":1",
  )
  assert_true(
    exec_error(ready_on_start) is Some(@future.FutureError::FutureMalformed(_)),
  )
  let wrong_position = valid_execution_text().replace(
    old="{\"frame\":2,\"role\":\"poll\",\"poll\":1",
    new="{\"frame\":9,\"role\":\"poll\",\"poll\":1",
  )
  assert_true(
    exec_error(wrong_position) is Some(@future.FutureError::FutureMalformed(_)),
  )
}

///|
test "context and continuation ids are deterministic" {
  let report = @future.settle_future(
    sample_job(),
    sample_artifact(),
    completed_execution(),
  )
  let again = @future.settle_future(
    sample_job(),
    sample_artifact(),
    completed_execution(),
  )
  assert_eq(report.context_id, again.context_id)
  assert_eq(report.continuation_id, again.continuation_id)
  let other = { ..sample_job(), budget: 200L, }
  let changed = @future.settle_future(
    other,
    sample_artifact(),
    completed_execution(),
  )
  assert_true(report.context_id != changed.context_id)
}

///|
test "report JSON carries the proposition" {
  let report = @future.settle_future(
    sample_job(),
    sample_artifact(),
    completed_execution(),
  )
  let text = report.to_json()
  assert_true(text.contains("\"schema_version\": \"future-context-report-v1\""))
  assert_true(text.contains("\"proposition\": \"future-continuation-budget\""))
  assert_true(text.contains("\"continuation_id\""))
  let _ = try @json.parse(text, reject_duplicate_keys=true) catch {
    _ => abort("report should be valid JSON")
  } noraise {
    _ => ()
  }
}

///|
test "cancelled report JSON carries lifecycle fields" {
  let job = { ..sample_job(), cancel_after_pending: Some(1), release: true, }
  let report = @future.settle_future(
    job,
    sample_artifact(),
    cancelled_execution(),
  )
  let text = report.to_json()
  assert_true(text.contains("\"cancelled\": true"))
  assert_true(text.contains("\"released\": true"))
  assert_true(text.contains("\"kind\": \"cancel\""))
  assert_true(text.contains("\"kind\": \"release\""))
  let _ = try @json.parse(text, reject_duplicate_keys=true) catch {
    _ => abort("cancelled report should be valid JSON")
  } noraise {
    _ => ()
  }
}

///|
/// CV-21 回归：exit_balance > entry_balance（负耗尽/燃料增发）必须使 CV-501/CV-504 失败。
test "cv21: settle_future rejects negative fuel usage (exit_balance > entry_balance)" {
  let bad_exec : @future.FutureExecution = {
    ..completed_execution(),
    frames: [
      reading("start", -1, 100L, 500L, Some(0), false, "completed", None),
      reading("poll", 0, 500L, 200L, Some(0), false, "completed", Some(1)),
      reading("resume", -1, 200L, 200L, Some(0), false, "completed", None),
    ],
    waits: [],
  }
  let report = @future.settle_future(sample_job(), sample_artifact(), bad_exec)
  assert_eq(report.claim, "none")
  assert_eq(status_of(report, "CV-501"), "fail")
  assert_eq(status_of(report, "CV-504"), "fail")
}
