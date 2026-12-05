/// a GC-managed struct and arrays, compiled to wasm-gc instructions.
pub struct Point {
  x : Int
  y : Int
}

pub fn make(x : Int, y : Int) -> Point {
  { x, y }
}

pub fn sum(p : Point) -> Int {
  p.x + p.y
}

pub fn array_sum() -> Int {
  let values = [1, 2, 3]
  values[0] + values[1] + values[2]
}
