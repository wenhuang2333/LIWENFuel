///|
test "conform json_get_int handles negatives, whitespace, and overflow" {
  assert_eq(json_get_int("{\"expect_status\": 0}", "expect_status"), Some(0))
  assert_eq(json_get_int("{\"expect_status\": -1}", "expect_status"), Some(-1))
  assert_eq(
    json_get_int("{\"expect_status\": 2147483647}", "expect_status"),
    Some(2147483647),
  )
  assert_eq(
    json_get_int("{\"expect_status\": -2147483648}", "expect_status"),
    Some(-2147483648),
  )
  assert_eq(
    json_get_int("{\"expect_status\": 2147483648}", "expect_status"),
    None,
  )
  assert_eq(
    json_get_int("{\"expect_status\": -2147483649}", "expect_status"),
    None,
  )
  assert_eq(
    json_get_int("{\"expect_status\": 999999999999999999999}", "expect_status"),
    None,
  )
  assert_eq(
    json_get_int("{\n  \"expect_status\"\t :\n\t-42\n}", "expect_status"),
    Some(-42),
  )
  assert_eq(
    json_get_int("{\n  \"expect_status\"\t :\n\t-42,\n}", "expect_status"),
    None,
  )
  assert_eq(json_get_int("{\"expect_status\": -}", "expect_status"), None)
  assert_eq(json_get_int("{\"expect_status\": 1.5}", "expect_status"), None)
  assert_eq(json_get_int("{\"expect_status\": 12abc}", "expect_status"), None)
  assert_eq(json_get_int("{\"other\": 5}", "expect_status"), None)
}

///|
fn wb_json_get_i64(s : String, key : String) -> Int64? {
  match json_parse_object(s) {
    Some(m) => json_obj_i64(m, key)
    None => None
  }
}

///|
test "conform json_get_i64 handles 64-bit bounds and rejects overflow" {
  assert_eq(
    wb_json_get_i64("{\"expect_fuel\": 9223372036854775807}", "expect_fuel"),
    Some(9223372036854775807L),
  )
  assert_eq(
    wb_json_get_i64("{\"expect_fuel\": -9223372036854775808}", "expect_fuel"),
    Some(-9223372036854775808L),
  )
  assert_eq(
    wb_json_get_i64("{\"expect_fuel\": 9223372036854775808}", "expect_fuel"),
    None,
  )
  assert_eq(
    wb_json_get_i64("{\"expect_fuel\": -9223372036854775809}", "expect_fuel"),
    None,
  )
  assert_eq(
    wb_json_get_i64("{\"expect_fuel\": 5000000000}", "expect_fuel"),
    Some(5000000000L),
  )
}

///|
test "conform json_get_string and json_get_bool handle edge cases" {
  assert_eq(
    json_get_string("{\n  \"module\" \t: \n\"a.wasm\"\n}", "module"),
    Some("a.wasm"),
  )
  assert_eq(
    json_get_string(
      "{\"note\":\"\\\"module\\\":\\\"fake\\\"\",\"module\":\"real.wasm\"}", "module",
    ),
    Some("real.wasm"),
  )
  assert_eq(
    json_get_bool("{\"expect_trap\"\t:\n true}", "expect_trap"),
    Some(true),
  )
  assert_eq(
    json_get_bool("{\"expect_trap\": false, \"x\": 1}", "expect_trap"),
    Some(false),
  )
  assert_eq(json_get_bool("{\"expect_trap\": trueish}", "expect_trap"), None)
}

///|
test "conform strict JSON parser handles escapes, unicode, nesting, and duplicate keys" {
  assert_eq(
    json_get_string("{\"module\":\"a\\\"b\\\\c\\u0041.wasm\"}", "module"),
    Some("a\"b\\cA.wasm"),
  )
  assert_eq(
    json_get_string(
      "{\"nested\":{\"module\":\"fake.wasm\"},\"ok\":\"yes\"}", "module",
    ),
    None,
  )
  assert_eq(
    json_get_string("{\"module\":\"a.wasm\",\"module\":\"b.wasm\"}", "module"),
    None,
  )
  assert_eq(json_get_string("{\"module\":\"a.wasm\"} garbage", "module"), None)
  assert_eq(
    extract_scalar("{\"error\":\"line1\\n\\\"quoted\\\"\\\\\\u0042\"}", "error"),
    "line1\n\"quoted\"\\B",
  )
  assert_eq(extract_scalar("{\"fuel\":\t\n 997}", "fuel"), "997")
  assert_eq(
    extract_scalar("{\"nested\":{\"fuel\":1},\"other\":2}", "fuel"),
    "null",
  )
  assert_eq(extract_scalar("{\"fuel\":1,\"fuel\":2}", "fuel"), "null")
  assert_eq(
    json_get_int("{\"expect\":{\"fuel_after\":99}}", "fuel_after"),
    None,
  )
  assert_eq(
    expect_int("{\"expect\":{\"fuel_after\":99}}", "fuel_after"),
    Some(99),
  )
}

///|
test "conform is_safe_vector_relpath blocks path traversal and absolute paths" {
  assert_true(is_safe_vector_relpath("add.wasm"))
  assert_true(is_safe_vector_relpath("sub/add.wasm"))
  assert_true(is_safe_vector_relpath("./add.wasm"))
  assert_true(!is_safe_vector_relpath(""))
  assert_true(!is_safe_vector_relpath("../add.wasm"))
  assert_true(!is_safe_vector_relpath("sub/../add.wasm"))
  assert_true(!is_safe_vector_relpath("/etc/passwd"))
  assert_true(!is_safe_vector_relpath("\\windows\\system32"))
  assert_true(!is_safe_vector_relpath("sub\\add.wasm"))
  assert_true(!is_safe_vector_relpath("C:/tmp/add.wasm"))
  assert_true(!is_safe_vector_relpath("sub//add.wasm"))
  assert_true(!is_safe_vector_relpath("bad\u{00}.wasm"))
}
