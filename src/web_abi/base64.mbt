///|
/// 纯 Base64 编解码（RFC 4648，标准字母表）。
///
/// 浏览器端只通过字符串传递 Wasm 字节；本文件不依赖任何宿主能力，
/// 因此 `js` 与 `wasm-gc` 后端可直接使用。

///|
/// 标准字母表中的一个字符。
fn b64_alphabet() -> String {
  "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
}

///|
/// 一个 ASCII 字符的 Base64 值；非法字符返回 -1。
fn b64_value(c : Int32) -> Int32 {
  if c >= 0x41 && c <= 0x5A {
    c - 0x41
  } else if c >= 0x61 && c <= 0x7A {
    c - 0x61 + 26
  } else if c >= 0x30 && c <= 0x39 {
    c - 0x30 + 52
  } else if c == 0x2B {
    62
  } else if c == 0x2F {
    63
  } else {
    -1
  }
}

///|
/// 把字节编码为标准 Base64（带 `=` 填充）。
pub fn base64_encode(data : Bytes) -> String {
  let src = data.to_array()
  let alphabet = b64_alphabet()
  let out : Array[Byte] = []
  let mut i = 0
  while i + 2 < src.length() {
    let n = (src[i].to_int() << 16) |
      (src[i + 1].to_int() << 8) |
      src[i + 2].to_int()
    out.push(alphabet[(n >> 18) & 0x3F].to_byte())
    out.push(alphabet[(n >> 12) & 0x3F].to_byte())
    out.push(alphabet[(n >> 6) & 0x3F].to_byte())
    out.push(alphabet[n & 0x3F].to_byte())
    i = i + 3
  }
  let rest = src.length() - i
  if rest == 1 {
    let n = src[i].to_int() << 16
    out.push(alphabet[(n >> 18) & 0x3F].to_byte())
    out.push(alphabet[(n >> 12) & 0x3F].to_byte())
    out.push(b'=')
    out.push(b'=')
  } else if rest == 2 {
    let n = (src[i].to_int() << 16) | (src[i + 1].to_int() << 8)
    out.push(alphabet[(n >> 18) & 0x3F].to_byte())
    out.push(alphabet[(n >> 12) & 0x3F].to_byte())
    out.push(alphabet[(n >> 6) & 0x3F].to_byte())
    out.push(b'=')
  }
  @utf8.decode_lossy(Bytes::from_array(out))
}

///|
/// Base64 输入长度上限（对应 64 MiB 二进制模块并预留空白余量）。
const MAX_BASE64_CHARS : Int32 = 94371840

///|
/// 解码 Base64。空白字符被忽略；非法字符、错误填充、非零填充位、超限或长度错误返回 `None`。
pub fn base64_decode(text : String) -> Bytes? {
  if text.length() > MAX_BASE64_CHARS {
    return None
  }
  let out : Array[Byte] = []
  let mut accum = 0
  let mut bits = 0
  let mut padding = 0
  let mut non_ws = 0
  let mut i = 0
  while i < text.length() {
    let c = text[i].to_int()
    if c == 0x20 || c == 0x0A || c == 0x0D || c == 0x09 {
      i = i + 1
      continue
    }
    non_ws = non_ws + 1
    if c == 0x3D {
      padding = padding + 1
      if padding > 2 {
        return None
      }
      i = i + 1
      continue
    }
    if padding > 0 {
      return None
    }
    let v = b64_value(c)
    if v < 0 {
      return None
    }
    accum = (accum << 6) | v
    bits = bits + 6
    if bits >= 8 {
      bits = bits - 8
      out.push(((accum >> bits) & 0xFF).to_byte())
      accum = accum & ((1 << bits) - 1)
    }
    i = i + 1
  }
  if non_ws == 0 {
    return Some(Bytes::from_array([]))
  }
  if non_ws % 4 != 0 {
    return None
  }
  // 禁止仅含 `=` 填充的输入，并要求填充数与剩余位数及零填充位严格匹配。
  let expected_bits = match padding {
    0 => 0
    1 => 2
    2 => 4
    _ => return None
  }
  if bits != expected_bits {
    return None
  }
  if padding > 0 && out.length() == 0 {
    return None
  }
  if bits > 0 && (accum & ((1 << bits) - 1)) != 0 {
    return None
  }
  Some(Bytes::from_array(out))
}
