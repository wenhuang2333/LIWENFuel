///|
fn gcb_nibble(code : Int) -> Int {
  if code >= 48 && code <= 57 {
    code - 48
  } else if code >= 97 && code <= 102 {
    code - 87
  } else if code >= 65 && code <= 70 {
    code - 55
  } else {
    0
  }
}

///|
fn gcb_hex(text : String) -> Bytes {
  let out : Array[Byte] = []
  let mut i = 0
  while i + 1 < text.length() {
    out.push((gcb_nibble(text[i].to_int()) * 16 + gcb_nibble(text[i + 1].to_int())).to_byte())
    i = i + 2
  }
  Bytes::from_array(out)
}

///|
test "gc bound computes the straight-line static bound" {
  let fixed = gcb_hex(
    "0061736d010000000109025e7f006000016400030201010707010372756e00000a0e010c00410141024103fb0800030b000b046e616d65040401000161",
  )
  let report = @gcprofile_legacy.gc_bound_v2(fixed)
  assert_eq(report.kind, "straight-line-static")
  assert_eq(report.export_name, "run")
  assert_eq(report.gc_sites, 1)
  assert_eq(report.gc_cost, 6L)
  // Core 按 cost-v1 分段预扣；三条相邻 i32.const 合成一个分段。
  assert_eq(report.core_sites, 1)
  assert_eq(report.core_cost, 3L)
  assert_eq(report.bound, Some(9L))
  let zero = gcb_hex(
    "0061736d010000000108025e7f006000017f030201010707010372756e00000a0d010b0041004100fb0600fb0f0b000b046e616d65040401000161",
  )
  assert_eq(@gcprofile_legacy.gc_bound_v2(zero).bound, Some(6L))
  let i31 = gcb_hex(
    "0061736d01000000010601600001646c030201000707010372756e00000a080106004105fb1c0b",
  )
  assert_eq(@gcprofile_legacy.gc_bound_v2(i31).bound, Some(2L))
}

///|
test "gc bound accepts an acyclic branch as an upper bound" {
  // run() 在 block 内执行一次 ref.test，并用 br_if 离开；模块没有循环或调用，
  // 所以每个静态站点最多经过一次，模块成本之和仍是上界。
  let branch = gcb_hex(
    "0061736d01000000010401600000030201000707010372756e00000a0e010c000240d070fb14700d000b0b",
  )
  let report = @gcprofile_legacy.gc_bound_v2(branch)
  assert_eq(report.kind, "acyclic-static")
  assert_eq(report.reason, "acyclic-static")
  assert_eq(report.gc_sites, 1)
  assert_eq(report.bound, Some(report.gc_cost + report.core_cost))
}

///|
test "gc bound accepts an acyclic direct call" {
  // run() 调用 funcref 1；调用图无环，每个调用点按重数计入。
  let call = gcb_hex(
    "0061736d0100000001040160000003030200000707010372756e00000a09020400" +
    "10010b02000b",
  )
  let report = @gcprofile_legacy.gc_bound_v2(call)
  assert_eq(report.kind, "acyclic-static")
  assert_eq(report.reason, "acyclic-static")
  assert_eq(report.bound, Some(5L))
}

///|
test "gc bound weights a callee called twice" {
  // run() 连续两次调用 funcref 1；被调函数体成本必须计两次。
  let call = gcb_hex(
    "0061736d0100000001040160000003030200000707010372756e00000a11020600" +
    "100110010b0800d070fb14701a0b",
  )
  let report = @gcprofile_legacy.gc_bound_v2(call)
  assert_eq(report.kind, "acyclic-static")
  assert_eq(report.bound, Some(18L))
}

///|
test "gc bound refuses a recursive call" {
  let recursive = gcb_hex(
    "0061736d01000000010401600000030201000707010372756e00000a0601040010" +
    "000b",
  )
  let report = @gcprofile_legacy.gc_bound_v2(recursive)
  assert_eq(report.kind, "unbounded")
  assert_eq(report.reason, "call-cycle")
  assert_eq(report.bound, None)
}

///|
test "gc bound refuses a call to an imported function" {
  let imported = gcb_hex(
    "0061736d01000000010401600000020701016d01660000030201000707010372756e" +
    "00010a0601040010000b",
  )
  let report = @gcprofile_legacy.gc_bound_v2(imported)
  assert_eq(report.kind, "unbounded")
  assert_eq(report.reason, "import-call")
  assert_eq(report.bound, None)
}

///|
test "gc bound refuses a control-flow body" {
  let loop_module = gcb_hex(
    "0061736d01000000010401600000030201000707010372756e00000a0901070003400c000b0b",
  )
  let report = @gcprofile_legacy.gc_bound_v2(loop_module)
  assert_eq(report.kind, "unbounded")
  assert_eq(report.reason, "control-flow")
  assert_eq(report.bound, None)
}

///|
test "gc bound scans every body, including non-exported loops" {
  // 导出 funcref 0 是直线型；funcref 1 含一个回边循环。只看导出体会漏掉
  // 由 start 或其它入口重复执行的风险，因此上界必须拒绝整个模块。
  let mixed = gcb_hex(
    "0061736d0100000001040160000003030200000707010372756e00000a0c0202000b070003400c000b0b",
  )
  let report = @gcprofile_legacy.gc_bound_v2(mixed)
  assert_eq(report.kind, "unbounded")
  assert_eq(report.reason, "control-flow")
  assert_eq(report.bound, None)
}

///|
test "gc bound refuses a runtime-length site" {
  let unresolved = gcb_hex(
    "0061736d010000000109025e7f0060017f017f030201010707010372756e00000a0d010b0041002000fb0600fb0f0b0013046e616d65020601000100016e040401000161",
  )
  let report = @gcprofile_legacy.gc_bound_v2(unresolved)
  assert_eq(report.kind, "unbounded")
  assert_eq(report.reason, "runtime-length-site")
}

///|
test "gc bound reports a missing export" {
  let fixed = gcb_hex(
    "0061736d010000000109025e7f006000016400030201010707010372756e00000a0e010c00410141024103fb0800030b000b046e616d65040401000161",
  )
  let report = @gcprofile_legacy.gc_bound_v2(fixed, export_name="missing")
  assert_eq(report.kind, "unbounded")
  assert_eq(report.reason, "export-not-found")
}

///|
test "gc bound JSON keeps the schema and nullable bound" {
  let fixed = gcb_hex(
    "0061736d010000000109025e7f006000016400030201010707010372756e00000a0e010c00410141024103fb0800030b000b046e616d65040401000161",
  )
  let bounded = @gcprofile_legacy.gc_bound_v2(fixed).to_json()
  assert_true(bounded.contains("\"schema_version\": \"gc-bound-v1\""))
  assert_true(bounded.contains("\"kind\": \"straight-line-static\""))
  assert_true(bounded.contains("\"bound\": 9"))
  let unbounded = @gcprofile_legacy.gc_bound_v2(
    fixed,
    export_name="missing",
  ).to_json()
  assert_true(unbounded.contains("\"bound\": null"))
}

///|
test "gc bound counts start and export with one execution model" {
  // `start == export`：函数体执行两次（启动一次、调用一次）。
  let bytes = gcb_hex(
    "0061736d0100000001040160000003020100" +
    "0707010372756e0000" +
    "080100" +
    "0a0a010800d070fb14701a0b",
  )
  let report = @gcprofile_legacy.gc_bound_v2(bytes)
  assert_eq(report.kind, "straight-line-static")
  let per_run = report.gc_cost + report.core_cost
  assert_eq(report.bound, Some(per_run + per_run))
}
