///| Adds three integers and exports a stable Wasm name.
#export_name("add3")
pub fn add3(a : Int, b : Int, c : Int) -> Int {
  a + b + c
}
