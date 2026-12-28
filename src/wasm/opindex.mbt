///|
/// 操作码表索引。按规范操作码查 `OpInfo`。
///
/// 规范操作码：单字节指令为其值；0xFC 前缀指令为 `0xFC00 + 子操作码`。
pub struct OpIndex {
  /// 按规范操作码索引的表，长度 0x10000
  table : Array[OpInfo?]
}

///|
/// 建立索引。
pub fn OpIndex::new() -> OpIndex {
  let t : Array[OpInfo?] = Array::make(0x10000, None)
  for info in op_table() {
    t[info.opcode] = Some(info)
  }
  { table: t, }
}

///|
/// 按规范操作码查表；未登记的操作码返回 `None`。
pub fn OpIndex::get(self : OpIndex, opcode : Int32) -> OpInfo? {
  if opcode < 0 || opcode >= 0x10000 {
    None
  } else {
    self.table[opcode]
  }
}

///|
/// 表中登记的操作码总数。
pub fn OpIndex::size(self : OpIndex) -> Int32 {
  let mut n = 0
  for x in self.table {
    if x is Some(_) {
      n = n + 1
    }
  }
  n
}

///|
/// 被 fail-closed 拒绝的前缀与特性名（LFS-1 §4.10）。
///
/// 返回 `None` 表示该操作码字节本身不构成被拒特性，应按“未知操作码”处理。
pub fn rejected_feature(opcode : Int32) -> String? {
  if opcode == 0xFD {
    Some("SIMD")
  } else if opcode == 0xFE {
    Some("atomics")
  } else if opcode == 0xFB {
    Some("GC")
  } else if opcode == 0x06 ||
    opcode == 0x07 ||
    opcode == 0x08 ||
    opcode == 0x09 ||
    opcode == 0x0A {
    Some("exception handling")
  } else {
    None
  }
}

///|
/// 由操作码字节推导规范操作码，并识别被拒特性。
///
/// 对 0xFC 前缀需读取子操作码，因此调用方需先读子码；此处只处理单字节部分。
pub fn classify_prefix(b : Byte) -> String? {
  rejected_feature(b.to_int())
}
