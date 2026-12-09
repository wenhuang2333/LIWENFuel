/// a runtime-length array and a nested struct, compiled to wasm-gc.

pub fn fill(n : Int, v : Int) -> Int {
  let values = Array::make(n, v)
  let mut total = 0
  for i in 0..<n {
    total = total + values[i]
  }
  total
}

pub struct Pair {
  left : Int
  right : Int
}

pub fn swap(pair : Pair) -> Pair {
  { left: pair.right, right: pair.left }
}

pub fn pair(left : Int, right : Int) -> Pair {
  { left, right }
}
