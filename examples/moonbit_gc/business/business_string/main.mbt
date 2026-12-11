fn main {
  let text = "liwenfuel"
  let mut vowels = 0
  for i in 0..<text.length() {
    let c = text[i]
    if c == 'e' || c == 'i' {
      vowels = vowels + 1
    }
  }
  println(vowels)
}
