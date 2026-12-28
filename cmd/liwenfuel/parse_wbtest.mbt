///|
test "parse_i64_checked enforces exact signed 64-bit bounds (TR-01/TR-03)" {
  assert_eq(parse_i64_checked("0"), Some(0L))
  assert_eq(parse_i64_checked("4611686018427387903"), Some(FUEL_MAX))
  assert_eq(
    parse_i64_checked("9223372036854775807"),
    Some(9223372036854775807L),
  )
  assert_eq(
    parse_i64_checked("-9223372036854775808"),
    Some(-9223372036854775808L),
  )
  assert_eq(parse_i64_checked("9223372036854775808"), None)
  assert_eq(parse_i64_checked("-9223372036854775809"), None)
  assert_eq(parse_i64_checked("18446744073709551617"), None)
  assert_eq(parse_i64_checked("99999999999999999999999999"), None)
  assert_eq(parse_i64_checked(""), None)
  assert_eq(parse_i64_checked("-"), None)
  assert_eq(parse_i64_checked("12x"), None)
}

///|
test "parse_i32 and parse_bounded_i64 reject overflow and negatives" {
  let ok_max = try
    parse_bounded_i64("4611686018427387903", "--fuel", 0L, FUEL_MAX)
  catch {
    _ => -1L
  } noraise {
    v => v
  }
  assert_eq(ok_max, FUEL_MAX)
  let over_fuel = try
    parse_bounded_i64("4611686018427387904", "--fuel", 0L, FUEL_MAX)
  catch {
    _ => -1L
  } noraise {
    v => v
  }
  assert_eq(over_fuel, -1L)
  let neg_fuel = try parse_bounded_i64("-1", "--fuel", 0L, FUEL_MAX) catch {
    _ => -1L
  } noraise {
    v => v
  }
  assert_eq(neg_fuel, -1L)
  let i32_wrap = try parse_i32("4294967296") catch {
    _ => -1
  } noraise {
    v => v
  }
  assert_eq(i32_wrap, -1)
  let i32_neg_wrap = try parse_i32("-2147483649") catch {
    _ => -1
  } noraise {
    v => v
  }
  assert_eq(i32_neg_wrap, -1)
  let slack_ok = try
    parse_bounded_i64("1000000", "--opt-slack", 0L, MAX_COALESCE_SLACK)
  catch {
    _ => -1L
  } noraise {
    v => v
  }
  assert_eq(slack_ok, 1000000L)
  let slack_over = try
    parse_bounded_i64("1000001", "--opt-slack", 0L, MAX_COALESCE_SLACK)
  catch {
    _ => -1L
  } noraise {
    v => v
  }
  assert_eq(slack_over, -1L)
}

///|
fn parse_opts_fails(argv : Array[String]) -> Bool {
  try {
    let _ = parse_opts(argv, 2)
    false
  } catch {
    _ => true
  }
}

///|
test "parse_opts rejects swallowed next-flags, unknown short flags, empty args, and >65536 mem-pages" {
  assert_true(
    parse_opts_fails(["liwenfuel", "govern", "a.wasm", "-o", "--json"]),
  )
  assert_true(
    parse_opts_fails(["liwenfuel", "govern", "a.wasm", "--witness", "--json"]),
  )
  assert_true(
    parse_opts_fails(["liwenfuel", "govern", "a.wasm", "--cert-out", "--json"]),
  )
  assert_true(
    parse_opts_fails(["liwenfuel", "govern", "a.wasm", "--policy", "--json"]),
  )
  assert_true(parse_opts_fails(["liwenfuel", "run", "a.wasm", "--invoke", ""]))
  assert_true(parse_opts_fails(["liwenfuel", "govern", "a.wasm", "-z"]))
  assert_true(parse_opts_fails(["liwenfuel", "inspect", "a.wasm", ""]))
  assert_true(
    parse_opts_fails(["liwenfuel", "govern", "a.wasm", "--mem-pages", "65537"]),
  )
  // Valid stdin/stdout `-`, `--` end-of-options, negative `--arg`, and max 65536 pages.
  let ok_stdin = try
    parse_opts(["liwenfuel", "govern", "-", "-o", "-"], 2)
  catch {
    _ => abort("expected stdin/stdout dash to parse")
  } noraise {
    o => o
  }
  assert_eq(ok_stdin.positional, ["-"])
  assert_eq(ok_stdin.output, Some("-"))
  let ok_dd = try parse_opts(["liwenfuel", "inspect", "--", "-z"], 2) catch {
    _ => abort("expected -- to end option parsing")
  } noraise {
    o => o
  }
  assert_eq(ok_dd.positional, ["-z"])
  let ok_arg = try
    parse_opts(
      ["liwenfuel", "run", "a.wasm", "--invoke", "f", "--arg", "-5"],
      2,
    )
  catch {
    _ => abort("expected negative --arg to parse")
  } noraise {
    o => o
  }
  assert_eq(ok_arg.args, ["-5"])
  let ok_mem = try
    parse_opts(["liwenfuel", "govern", "a.wasm", "--mem-pages", "65536"], 2)
  catch {
    _ => abort("expected 65536 mem-pages to parse")
  } noraise {
    o => o
  }
  assert_eq(ok_mem.mem_pages, Some(65536L))
}
