fn main {
  let counts : Map[String, Int] = Map([])
  for word in ["a", "b", "a", "c", "b", "a"] {
    let old = counts.get(word).unwrap_or(0)
    counts.set(word, old + 1)
  }
  println(counts.get("a").unwrap_or(-1))
  println(counts.length())
}
