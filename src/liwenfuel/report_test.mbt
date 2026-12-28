///|
test "violation JSON preserves local positions" {
  let value = @liwenfuel.violation_json("VF-301", 2, 42, "instruction mismatch")
  assert_eq(
    value, "    { \"code\": \"VF-301\", \"func\": 2, \"offset\": 42, \"message\": \"instruction mismatch\" }",
  )
}

///|
test "violation JSON encodes unavailable positions as null" {
  let value = @liwenfuel.violation_json(
    "VF-401", -1, -1, "certificate mismatch",
  )
  assert_eq(
    value, "    { \"code\": \"VF-401\", \"func\": null, \"offset\": null, \"message\": \"certificate mismatch\" }",
  )
  let partial = @liwenfuel.violation_json(
    "VF-102", 0, -1, "helper body mismatch",
  )
  assert_true(partial.contains("\"func\": 0"))
  assert_true(partial.contains("\"offset\": null"))
}
