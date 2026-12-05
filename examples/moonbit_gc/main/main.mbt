fn main {
  let p = @lib.make(2, 3)
  println(@lib.sum(p))
  println(@lib.array_sum())
}
