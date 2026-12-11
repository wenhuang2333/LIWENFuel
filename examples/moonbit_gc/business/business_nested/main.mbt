struct Item {
  id : Int
  tags : Array[String]
}

fn main {
  let items = [
    { id: 1, tags: ["a", "b"] },
    { id: 2, tags: ["c"] },
  ]
  let mut total = 0
  for item in items {
    total = total + item.id + item.tags.length()
  }
  println(total)
}
