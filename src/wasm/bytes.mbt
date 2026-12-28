///|
/// 只读字节游标。所有读取都做边界检查，越界抛 LF-E001。
///
/// 注意：MoonBit 的 `Int` 是 32 位有符号整数，因此 32 位无符号量用
/// `UInt32`、64 位量用 `Int64` / `UInt64` 承载。
///
/// 上限来自 NFR-07：模块 64 MiB、函数体 8 MiB、控制嵌套 1000 层、
/// LEB128 最长 5（32 位）或 10（64 位）字节。
pub struct Reader {
  data : Bytes
  mut pos : Int32
}

///|
/// 新建读取器，读到 `data` 末尾为止。
pub fn Reader::new(data : Bytes) -> Reader {
  { data, pos: 0, }
}

///|
/// 剩余可读字节数。
pub fn Reader::remaining(self : Reader) -> Int32 {
  self.data.length() - self.pos
}

///|
/// 当前读位置（字节偏移）。
pub fn Reader::offset(self : Reader) -> Int32 {
  self.pos
}

///|
/// 是否已读到末尾。
pub fn Reader::at_end(self : Reader) -> Bool {
  self.pos >= self.data.length()
}

///|
/// 读一个字节。
pub fn Reader::read_byte(self : Reader) -> Byte raise LfError {
  if self.pos >= self.data.length() {
    raise LfError::Malformed("unexpected end of input", self.pos)
  }
  let b = self.data[self.pos]
  self.pos = self.pos + 1
  b
}

///|
/// 读 `n` 个字节。
pub fn Reader::read_bytes(self : Reader, n : Int32) -> Bytes raise LfError {
  if n < 0 {
    raise LfError::Malformed("negative length", self.pos)
  }
  if n > self.data.length() - self.pos {
    raise LfError::Malformed("unexpected end of input", self.pos)
  }
  let out = self.data[self.pos:self.pos + n].to_owned()
  self.pos = self.pos + n
  out
}

///|
/// 窥探一个字节但不前进。
pub fn Reader::peek_byte(self : Reader) -> Byte? {
  if self.pos >= self.data.length() {
    None
  } else {
    Some(self.data[self.pos])
  }
}

///|
/// 跳过 `n` 个字节。
pub fn Reader::skip(self : Reader, n : Int32) -> Unit raise LfError {
  if n < 0 || n > self.data.length() - self.pos {
    raise LfError::Malformed("unexpected end of input", self.pos)
  }
  self.pos = self.pos + n
}

///|
/// 读 4 字节小端 u32。
pub fn Reader::read_u32_le(self : Reader) -> UInt32 raise LfError {
  let b = self.read_bytes(4)
  b[0].to_uint() |
  (b[1].to_uint() << 8) |
  (b[2].to_uint() << 16) |
  (b[3].to_uint() << 24)
}

///|
/// 读 4 字节小端 i32（按位重解释，故与 `read_u32_le` 同源）。
pub fn Reader::read_i32_le(self : Reader) -> Int32 raise LfError {
  self.read_u32_le().reinterpret_as_int()
}

///|
/// 读 8 字节小端 i64。
pub fn Reader::read_i64_le(self : Reader) -> Int64 raise LfError {
  self.read_u64_le().reinterpret_as_int64()
}

///|
/// 读 8 字节小端 u64。
pub fn Reader::read_u64_le(self : Reader) -> UInt64 raise LfError {
  let b = self.read_bytes(8)
  let mut v : UInt64 = 0UL
  let mut i = 0
  while i < 8 {
    v = v | (b[i].to_uint64() << (i * 8))
    i = i + 1
  }
  v
}

///|
/// 已读区间 `[start, end)` 的原始字节拷贝；用于保留多字节值类型的编码。
pub fn Reader::slice(self : Reader, start : Int32, end : Int32) -> Bytes {
  self.data[start:end].to_owned()
}
