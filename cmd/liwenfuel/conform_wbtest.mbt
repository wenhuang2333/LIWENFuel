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
    json_get_int("{\n  \"expect_status\"\t :\n\t-42,\n}", "expect_status"),
    Some(-42),
  )
  assert_eq(json_get_int("{\"expect_status\": -}", "expect_status"), None)
  assert_eq(json_get_int("{\"expect_status\": 1.5}", "expect_status"), None)
  assert_eq(json_get_int("{\"expect_status\": 12abc}", "expect_status"), None)
  assert_eq(json_get_int("{\"other\": 5}", "expect_status"), None)
}

///|
test "conform json_get_i64 handles 64-bit bounds and rejects overflow" {
  assert_eq(
    json_get_i64("{\"expect_fuel\": 9223372036854775807}", "expect_fuel"),
    Some(9223372036854775807L),
  )
  assert_eq(
    json_get_i64("{\"expect_fuel\": -9223372036854775808}", "expect_fuel"),
    Some(-9223372036854775808L),
  )
  assert_eq(
    json_get_i64("{\"expect_fuel\": 9223372036854775808}", "expect_fuel"),
    None,
  )
  assert_eq(
    json_get_i64("{\"expect_fuel\": -9223372036854775809}", "expect_fuel"),
    None,
  )
  assert_eq(
    json_get_i64("{\"expect_fuel\": 5000000000}", "expect_fuel"),
    Some(5000000000L),
  )
}

///|
test "conform json_get_string, json_get_bool, and find_substr handle edge cases" {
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
  assert_eq(find_substr_from("abc", "", 0), Some(0))
  assert_eq(find_substr_from("ab", "abc", 0), None)
  assert_eq(find_substr_from("abcabc", "bca", 0), Some(1))
  assert_eq(find_substr_from("abcabc", "abc", 1), Some(3))
  assert_eq(find_substr_from("abc", "", 3), Some(3))
  assert_eq(find_substr_from("abc", "", 4), None)
}
