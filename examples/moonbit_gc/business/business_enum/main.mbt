enum Shape {
  Circle(Int)
  Rect(Int, Int)
}

fn area(shape : Shape) -> Int {
  match shape {
    Circle(r) => 3 * r * r
    Rect(w, h) => w * h
  }
}

fn main {
  let shapes = [Circle(2), Rect(3, 4)]
  let mut total = 0
  for shape in shapes {
    total = total + area(shape)
  }
  println(total)
}
