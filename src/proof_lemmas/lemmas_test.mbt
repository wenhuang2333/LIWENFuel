///|
test "proof_lemmas runtime sanity: quota, linear cost, witness slack" {
  assert_true(@proof_lemmas.quota_sum_wrap_free(1L, 0xFFFF_FFFFL, 10L) == false)
  assert_true(@proof_lemmas.quota_sum_wrap_free(2L, 3L, 5L) == true)
  assert_eq(@proof_lemmas.checked_linear_cost(100L, 1L, 1024L), Some(1124L))
  assert_eq(
    @proof_lemmas.checked_linear_cost(100L, 2L, 9223372036854775807L),
    None,
  )
  assert_true(@proof_lemmas.witness_slack_sound(2L, 5L, 5L, 100L, 16L))
  assert_true(!@proof_lemmas.witness_slack_sound(2L, 20L, 20L, 100L, 16L))
  assert_true(!@proof_lemmas.witness_slack_sound(6L, 5L, 5L, 100L, 16L))
}
