///|
/// 无符号 LEB128 编码解码（32 位）。
///
/// 按 NFR-07，单个 LEB128 最长 5 字节（32 位）或 10 字节（64 位）；
/// 超出即视为畸形输入并抛 LF-E001。
///
/// 编码必须是最短形式：非最短编码（例如 `0x80 0x00` 表示 0）判为畸形。
///
/// 32 位无符号量用 `UInt32` 承载，因为 MoonBit 的 `Int` 是 32 位有符号数。
pub fn read_uleb32(r : Reader) -> UInt32 raise LfError {
  let mut acc : UInt32 = 0U
  let mut shift : Int = 0
  let mut count : Int = 0
  let start = r.offset()
  while true {
    if count >= 5 {
      raise LfError::Malformed("u32 LEB128 too long", start)
    }
    let b = r.read_byte()
    count = count + 1
    let payload = b.to_int() & 0x7F
    // 第 5 字节只能携带剩余 4 位
    if count == 5 && payload > 0x0F {
      raise LfError::Malformed("u32 LEB128 overflow", start)
    }
    acc = acc | (payload.reinterpret_as_uint() << shift)
    shift = shift + 7
    if ((b.to_int()) & 0x80) == 0 {
      // 最短性检查：末字节为 0 且不是单字节编码时，多余
      if count > 1 && payload == 0 {
        raise LfError::Malformed("non-canonical u32 LEB128", start)
      }
      break
    }
  }
  acc
}

///|
/// 有符号 LEB128 解码（32 位）。
pub fn read_sleb32(r : Reader) -> Int raise LfError {
  let mut acc : UInt32 = 0U
  let mut shift : Int = 0
  let mut count : Int = 0
  let mut prev_payload : Int = -1
  let start = r.offset()
  while true {
    if count >= 5 {
      raise LfError::Malformed("i32 LEB128 too long", start)
    }
    let b = r.read_byte()
    count = count + 1
    let payload = b.to_int() & 0x7F
    if count == 5 {
      // 第 5 字节覆盖值位 28..34；位 32..34 必须与符号位一致
      if ((payload & 0x78) != 0) && ((payload & 0x78) != 0x78) {
        raise LfError::Malformed("i32 LEB128 overflow", start)
      }
      acc = acc | ((payload & 0x0F).reinterpret_as_uint() << 28)
    } else {
      acc = acc | (payload.reinterpret_as_uint() << shift)
    }
    shift = shift + 7
    if ((b.to_int()) & 0x80) == 0 {
      if count < 5 {
        // 符号扩展：末字节位 6 为 1 时把高位补 1
        if ((b.to_int()) & 0x40) != 0 {
          acc = acc | (4294967295U << shift)
        }
        // 最短性检查：末字节 0x00 而前字节符号位为 0，或末字节 0x7F 而前字节符号位为 1
        if count > 1 {
          let prev_sign = (prev_payload & 0x40) != 0
          if payload == 0x00 && !prev_sign {
            raise LfError::Malformed("non-canonical i32 LEB128", start)
          }
          if payload == 0x7F && prev_sign {
            raise LfError::Malformed("non-canonical i32 LEB128", start)
          }
        }
      }
      break
    }
    prev_payload = payload
  }
  acc.reinterpret_as_int()
}

///|
/// 无符号 LEB128 编码（32 位），输出最短形式。
pub fn encode_uleb32(value : UInt32) -> Bytes {
  let out = []
  let mut v = value
  while true {
    let b = (v & 0x7FU).reinterpret_as_int()
    v = v >> 7
    if v == 0U {
      out.push(b.to_byte())
      break
    } else {
      out.push((b | 0x80).to_byte())
    }
  }
  Bytes::from_array(out)
}

///|
/// 有符号 LEB128 编码（32 位），输出最短形式。
pub fn encode_sleb32(value : Int) -> Bytes {
  let out = []
  let mut v = value
  while true {
    let b = v & 0x7F
    v = v >> 7
    let sign_bit_set = (b & 0x40) != 0
    if (v == 0 && !sign_bit_set) || (v == -1 && sign_bit_set) {
      out.push(b.to_byte())
      break
    } else {
      out.push((b | 0x80).to_byte())
    }
  }
  Bytes::from_array(out)
}

///|
/// 无符号 LEB128 解码（64 位）。
pub fn read_uleb64(r : Reader) -> UInt64 raise LfError {
  let mut acc : UInt64 = 0UL
  let mut shift : Int = 0
  let mut count : Int = 0
  let start = r.offset()
  while true {
    if count >= 10 {
      raise LfError::Malformed("u64 LEB128 too long", start)
    }
    let b = r.read_byte()
    count = count + 1
    let payload = b.to_int() & 0x7F
    if count == 10 && payload > 0x01 {
      raise LfError::Malformed("u64 LEB128 overflow", start)
    }
    acc = acc | ((b.to_uint64() & 0x7FUL) << shift)
    shift = shift + 7
    if ((b.to_int()) & 0x80) == 0 {
      if count > 1 && payload == 0 {
        raise LfError::Malformed("non-canonical u64 LEB128", start)
      }
      break
    }
  }
  acc
}

///|
/// 有符号 LEB128 解码（64 位）。
pub fn read_sleb64(r : Reader) -> Int64 raise LfError {
  let mut acc : UInt64 = 0UL
  let mut shift : Int = 0
  let mut count : Int = 0
  let start = r.offset()
  while true {
    if count >= 10 {
      raise LfError::Malformed("i64 LEB128 too long", start)
    }
    let b = r.read_byte()
    count = count + 1
    let payload = b.to_int() & 0x7F
    if count == 10 {
      // 第 10 字节覆盖值位 63..69；位 64..69 必须与符号位一致
      if payload != 0x00 && payload != 0x01 && payload != 0x7F {
        raise LfError::Malformed("i64 LEB128 overflow", start)
      }
      if payload == 0x7F {
        acc = acc | (0x8000000000000000UL)
      } else {
        acc = acc | (UInt64::extend_uint(payload.reinterpret_as_uint()) << 63)
      }
    } else {
      acc = acc | ((b.to_uint64() & 0x7FUL) << shift)
    }
    shift = shift + 7
    if ((b.to_int()) & 0x80) == 0 {
      if count < 10 && ((b.to_int()) & 0x40) != 0 {
        acc = acc | (0xFFFFFFFFFFFFFFFFUL << shift)
      }
      break
    }
  }
  acc.reinterpret_as_int64()
}

///|
/// 有符号 LEB128 编码（64 位）。
pub fn encode_sleb64(value : Int64) -> Bytes {
  let out = []
  let mut v = value
  while true {
    let b = (v & 0x7FL).to_int()
    v = v >> 7
    let sign_bit_set = (b & 0x40) != 0
    if (v == 0L && !sign_bit_set) || (v == -1L && sign_bit_set) {
      out.push(b.to_byte())
      break
    } else {
      out.push((b | 0x80).to_byte())
    }
  }
  Bytes::from_array(out)
}

///|
/// 无符号 LEB128 编码（64 位）。
pub fn encode_uleb64(value : UInt64) -> Bytes {
  let out = []
  let mut v = value
  while true {
    let b = (v & 0x7FUL).to_int()
    v = v >> 7
    if v == 0UL {
      out.push(b.to_byte())
      break
    } else {
      out.push((b | 0x80).to_byte())
    }
  }
  Bytes::from_array(out)
}

///|
/// 把 `UInt32` 转为可用作索引的 `Int`，超出 `Int` 正数范围时视为畸形。
pub fn u32_index(v : UInt32) -> Int raise LfError {
  if v > 2147483647U {
    raise LfError::Malformed("u32 value exceeds addressable range", -1)
  }
  v.reinterpret_as_int()
}
