///|
/// 独立第二 SHA-256（Proof 检查用的摘要实现）。
///
/// 证明的制品绑定、擦除摘要、表达式/约束摘要和 `proof_sha256` 都由检查器
/// 重算。这里按 FIPS 180-4 独立实现，不调用 `@cert.sha256`、
/// `@cert.sha256_hex` 或 `@cert.digest_hex`；检查端只把字节交给它，结果
/// 与证明声明逐字符比较。

///|
fn second_sha256_k() -> Array[UInt32] {
  [
    0x428a2f98U, 0x71374491U, 0xb5c0fbcfU, 0xe9b5dba5U, 0x3956c25bU,
    0x59f111f1U, 0x923f82a4U, 0xab1c5ed5U, 0xd807aa98U, 0x12835b01U,
    0x243185beU, 0x550c7dc3U, 0x72be5d74U, 0x80deb1feU, 0x9bdc06a7U,
    0xc19bf174U, 0xe49b69c1U, 0xefbe4786U, 0x0fc19dc6U, 0x240ca1ccU,
    0x2de92c6fU, 0x4a7484aaU, 0x5cb0a9dcU, 0x76f988daU, 0x983e5152U,
    0xa831c66dU, 0xb00327c8U, 0xbf597fc7U, 0xc6e00bf3U, 0xd5a79147U,
    0x06ca6351U, 0x14292967U, 0x27b70a85U, 0x2e1b2138U, 0x4d2c6dfcU,
    0x53380d13U, 0x650a7354U, 0x766a0abbU, 0x81c2c92eU, 0x92722c85U,
    0xa2bfe8a1U, 0xa81a664bU, 0xc24b8b70U, 0xc76c51a3U, 0xd192e819U,
    0xd6990624U, 0xf40e3585U, 0x106aa070U, 0x19a4c116U, 0x1e376c08U,
    0x2748774cU, 0x34b0bcb5U, 0x391c0cb3U, 0x4ed8aa4aU, 0x5b9cca4fU,
    0x682e6ff3U, 0x748f82eeU, 0x78a5636fU, 0x84c87814U, 0x8cc70208U,
    0x90befffaU, 0xa4506cebU, 0xbef9a3f7U, 0xc67178f2U,
  ]
}

///|
fn second_sha256_rotr(x : UInt32, n : Int) -> UInt32 {
  (x >> n) | (x << (32 - n))
}

///|
fn second_sha256_read_u32(bytes : Bytes, at : Int) -> UInt32 {
  (bytes[at].to_int().reinterpret_as_uint() << 24) |
  (bytes[at + 1].to_int().reinterpret_as_uint() << 16) |
  (bytes[at + 2].to_int().reinterpret_as_uint() << 8) |
  bytes[at + 3].to_int().reinterpret_as_uint()
}

///|
fn second_sha256_compress(h : Array[UInt32], block : Bytes, at : Int) -> Unit {
  let w : Array[UInt32] = Array::make(64, 0U)
  let mut t = 0
  while t < 16 {
    w[t] = second_sha256_read_u32(block, at + t * 4)
    t = t + 1
  }
  t = 16
  while t < 64 {
    let x = w[t - 15]
    let y = w[t - 2]
    let s0 = second_sha256_rotr(x, 7) ^ second_sha256_rotr(x, 18) ^ (x >> 3)
    let s1 = second_sha256_rotr(y, 17) ^ second_sha256_rotr(y, 19) ^ (y >> 10)
    w[t] = w[t - 16] + s0 + w[t - 7] + s1
    t = t + 1
  }
  let k = second_sha256_k()
  let mut a = h[0]
  let mut b = h[1]
  let mut c = h[2]
  let mut d = h[3]
  let mut e = h[4]
  let mut f = h[5]
  let mut g = h[6]
  let mut hh = h[7]
  t = 0
  while t < 64 {
    let s1 = second_sha256_rotr(e, 6) ^ second_sha256_rotr(e, 11) ^
      second_sha256_rotr(e, 25)
    let ch = (e & f) ^ ((e ^ 0xFFFFFFFFU) & g)
    let temp1 = hh + s1 + ch + k[t] + w[t]
    let s0 = second_sha256_rotr(a, 2) ^ second_sha256_rotr(a, 13) ^
      second_sha256_rotr(a, 22)
    let maj = (a & b) ^ (a & c) ^ (b & c)
    let temp2 = s0 + maj
    hh = g
    g = f
    f = e
    e = d + temp1
    d = c
    c = b
    b = a
    a = temp1 + temp2
    t = t + 1
  }
  h[0] = h[0] + a
  h[1] = h[1] + b
  h[2] = h[2] + c
  h[3] = h[3] + d
  h[4] = h[4] + e
  h[5] = h[5] + f
  h[6] = h[6] + g
  h[7] = h[7] + hh
}

///|
/// 计算 SHA-256 摘要，返回 32 字节。
fn second_sha256(data : Bytes) -> Bytes {
  let h : Array[UInt32] = [
    0x6a09e667U, 0xbb67ae85U, 0x3c6ef372U, 0xa54ff53aU, 0x510e527fU,
    0x9b05688cU, 0x1f83d9abU, 0x5be0cd19U,
  ]
  let mut offset = 0
  while data.length() - offset >= 64 {
    second_sha256_compress(h, data, offset)
    offset = offset + 64
  }
  let rem = data.length() - offset
  let tail_len = if rem < 56 {
    64
  } else {
    128
  }
  let tail : Array[Byte] = Array::make(tail_len, b'\x00')
  let mut i = 0
  while i < rem {
    tail[i] = data[offset + i]
    i = i + 1
  }
  tail[rem] = b'\x80'
  let bit_len = data.length().to_int64() * 8L
  let mut sh = 56
  while sh >= 0 {
    tail[tail_len - 8 + (7 - sh / 8)] = ((bit_len >> sh) & 0xFFL).to_byte()
    sh = sh - 8
  }
  second_sha256_compress(h, Bytes::from_array(tail), 0)
  if tail_len == 128 {
    second_sha256_compress(h, Bytes::from_array(tail), 64)
  }
  let out : Array[Byte] = []
  let mut w = 0
  while w < 8 {
    out.push((h[w] >> 24).to_byte())
    out.push((h[w] >> 16).to_byte())
    out.push((h[w] >> 8).to_byte())
    out.push(h[w].to_byte())
    w = w + 1
  }
  Bytes::from_array(out)
}

///|
/// 小写十六进制的 SHA-256 摘要。
fn second_sha256_hex(data : Bytes) -> String {
  let digest = second_sha256(data)
  let digits : Array[Char] = [
    '0', '1', '2', '3', '4', '5', '6', '7', '8', '9', 'a', 'b', 'c', 'd',
    'e', 'f',
  ]
  let out = StringBuilder()
  for b in digest.to_array() {
    let v = b.to_int()
    out.write_char(digits[v / 16])
    out.write_char(digits[v % 16])
  }
  out.to_string()
}
