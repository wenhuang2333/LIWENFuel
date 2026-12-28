///|
/// SHA-256 实现（ADR-010：自实现，零第三方依赖，四后端可移植）。
///
/// 用于 LFS-1 §4.5 的 `rule_id`（成本表规范化编码的摘要）与 §4.9 证书中的
/// `orig_sha256` / `erased_sha256`。
///
/// 常量取自 FIPS 180-4。
fn k_table() -> Array[Int32] {
  [
    0x428a2f98, 0x71374491, 0xb5c0fbcf, 0xe9b5dba5, 0x3956c25b, 0x59f111f1, 0x923f82a4,
    0xab1c5ed5, 0xd807aa98, 0x12835b01, 0x243185be, 0x550c7dc3, 0x72be5d74, 0x80deb1fe,
    0x9bdc06a7, 0xc19bf174, 0xe49b69c1, 0xefbe4786, 0x0fc19dc6, 0x240ca1cc, 0x2de92c6f,
    0x4a7484aa, 0x5cb0a9dc, 0x76f988da, 0x983e5152, 0xa831c66d, 0xb00327c8, 0xbf597fc7,
    0xc6e00bf3, 0xd5a79147, 0x06ca6351, 0x14292967, 0x27b70a85, 0x2e1b2138, 0x4d2c6dfc,
    0x53380d13, 0x650a7354, 0x766a0abb, 0x81c2c92e, 0x92722c85, 0xa2bfe8a1, 0xa81a664b,
    0xc24b8b70, 0xc76c51a3, 0xd192e819, 0xd6990624, 0xf40e3585, 0x106aa070, 0x19a4c116,
    0x1e376c08, 0x2748774c, 0x34b0bcb5, 0x391c0cb3, 0x4ed8aa4a, 0x5b9cca4f, 0x682e6ff3,
    0x748f82ee, 0x78a5636f, 0x84c87814, 0x8cc70208, 0x90befffa, 0xa4506ceb, 0xbef9a3f7,
    0xc67178f2,
  ]
}

///|
/// SHA-256 摘要上下文。
pub struct Sha256 {
  /// 8 个状态字
  h : Array[Int32]
  /// 消息缓冲区（64 字节块）
  buffer : Array[Byte]
  /// 缓冲区已填字节数
  mut buffered : Int32
  /// 已处理的总字节数（64 位，避免长输入溢出）
  mut total_len : Int64
}

///|
/// 新建摘要上下文。
pub fn Sha256::new() -> Sha256 {
  {
    h: [
      0x6a09e667, 0xbb67ae85, 0x3c6ef372, 0xa54ff53a, 0x510e527f, 0x9b05688c, 0x1f83d9ab,
      0x5be0cd19,
    ],
    buffer: Array::make(64, b'\x00'),
    buffered: 0,
    total_len: 0L,
  }
}

///|
/// 32 位右旋（逻辑右移，不保留符号位）。
fn rotr(x : Int32, n : Int32) -> Int32 {
  (x.reinterpret_as_uint() >> n).reinterpret_as_int() | (x << (32 - n))
}

///|
/// 32 位逻辑右移。
fn shr(x : Int32, n : Int32) -> Int32 {
  (x.reinterpret_as_uint() >> n).reinterpret_as_int()
}

///|
/// 更新摘要，吸收 `data`。
pub fn Sha256::update(self : Sha256, data : Bytes) -> Unit {
  self.total_len = self.total_len + data.length().to_int64()
  let mut i = 0
  while i < data.length() {
    self.buffer[self.buffered] = data[i]
    self.buffered = self.buffered + 1
    if self.buffered == 64 {
      self.compress()
      self.buffered = 0
    }
    i = i + 1
  }
}

///|
/// 处理一个 64 字节块。
fn Sha256::compress(self : Sha256) -> Unit {
  let w = Array::make(64, 0)
  let mut t = 0
  while t < 16 {
    w[t] = (self.buffer[t * 4].to_int() << 24) |
      (self.buffer[t * 4 + 1].to_int() << 16) |
      (self.buffer[t * 4 + 2].to_int() << 8) |
      self.buffer[t * 4 + 3].to_int()
    t = t + 1
  }
  let mut t = 16
  while t < 64 {
    let s0 = rotr(w[t - 15], 7) ^ rotr(w[t - 15], 18) ^ shr(w[t - 15], 3)
    let s1 = rotr(w[t - 2], 17) ^ rotr(w[t - 2], 19) ^ shr(w[t - 2], 10)
    w[t] = w[t - 16] + s0 + w[t - 7] + s1
    t = t + 1
  }
  let k = k_table()
  let mut a = self.h[0]
  let mut b = self.h[1]
  let mut c = self.h[2]
  let mut d = self.h[3]
  let mut e = self.h[4]
  let mut f = self.h[5]
  let mut g = self.h[6]
  let mut hh = self.h[7]
  let mut i = 0
  while i < 64 {
    let s1 = rotr(e, 6) ^ rotr(e, 11) ^ rotr(e, 25)
    let ch = (e & f) ^ (e.lnot() & g)
    let temp1 = hh + s1 + ch + k[i] + w[i]
    let s0 = rotr(a, 2) ^ rotr(a, 13) ^ rotr(a, 22)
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
    i = i + 1
  }
  self.h[0] = self.h[0] + a
  self.h[1] = self.h[1] + b
  self.h[2] = self.h[2] + c
  self.h[3] = self.h[3] + d
  self.h[4] = self.h[4] + e
  self.h[5] = self.h[5] + f
  self.h[6] = self.h[6] + g
  self.h[7] = self.h[7] + hh
}

///|
/// 收尾并返回 32 字节摘要。
pub fn Sha256::finalize(self : Sha256) -> Bytes {
  let bit_len = self.total_len * 8L
  // 追加 0x80，补零到 56 mod 64，再写 8 字节大端长度
  self.buffer[self.buffered] = b'\x80'
  self.buffered = self.buffered + 1
  if self.buffered > 56 {
    while self.buffered < 64 {
      self.buffer[self.buffered] = b'\x00'
      self.buffered = self.buffered + 1
    }
    self.compress()
    self.buffered = 0
  }
  while self.buffered < 56 {
    self.buffer[self.buffered] = b'\x00'
    self.buffered = self.buffered + 1
  }
  // 长度是 64 位大端，写在块的 56..64 字节。
  // 注意：bit_len 是正数，但 `>>` 是算术右移，故先用无符号右移取字节。
  let bl = bit_len.reinterpret_as_uint64()
  let mut i = 0
  while i < 8 {
    self.buffer[56 + i] = ((bl >> (56 - i * 8)) & 0xFFUL).to_byte()
    i = i + 1
  }
  self.compress()
  let out = []
  let mut j = 0
  while j < 8 {
    let v = self.h[j]
    out.push(shr(v, 24).to_byte())
    out.push(shr(v, 16).to_byte())
    out.push(shr(v, 8).to_byte())
    out.push((v & 0xFF).to_byte())
    j = j + 1
  }
  Bytes::from_array(out)
}

///|
/// 计算字节串的 SHA-256 摘要。
pub fn sha256(data : Bytes) -> Bytes {
  let ctx = Sha256::new()
  ctx.update(data)
  ctx.finalize()
}

///|
/// 计算字节串的 SHA-256 摘要，返回小写十六进制字符串。
pub fn sha256_hex(data : Bytes) -> String {
  to_hex(sha256(data))
}

///|
/// 把字节串写成小写十六进制字符串。
pub fn to_hex(data : Bytes) -> String {
  let chars : Array[Char] = [
    '0', '1', '2', '3', '4', '5', '6', '7', '8', '9', 'a', 'b', 'c', 'd', 'e', 'f',
  ]
  let out = StringBuilder()
  for b in data.to_array() {
    let v = b.to_int()
    out.write_char(chars[v / 16])
    out.write_char(chars[v % 16])
  }
  out.to_string()
}

///|
/// 对字节串做 SHA-256 并返回完整十六进制摘要（`orig_sha256` / `erased_sha256` 用）。
pub fn digest_hex(data : Bytes) -> String {
  sha256_hex(data)
}
