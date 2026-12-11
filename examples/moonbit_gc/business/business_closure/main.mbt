fn main {
  let factor = 3
  let bump = fn(x) { x * factor + 1 }
  let values = [1, 2, 3, 4]
  let mapped = values.map(bump)
  let mut total = 0
  for value in mapped {
    total = total + value
  }
  println(total)
}
