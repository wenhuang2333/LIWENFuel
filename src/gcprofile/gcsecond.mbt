///|
/// GC 计量计划的独立第二实现与比对（远期规划 §3.2 第三条）。
///
/// 第二实现有自己的 LEB128、节遍历、值类型/块类型/堆类型与指令长度解码，
/// 不调用 `@wasm.scan_gc_instructions`、`@wasm.Reader` 或 `gc_cost_rule`。
/// 它从原始字节重建站点、检查点、规则绑定与静态预扣费，再与第一份
/// `gc-metering-plan-v1` 逐项比对。
///
/// 比对只覆盖分析层：这是一个静态计划检查，不是插桩后制品验证，也不签发
/// 收据。无法比对时 fail-closed，不返回 `verified`。

///|
pub const GC_PLAN_CHECK_SCHEMA_VERSION : String = "gc-plan-check-v1"

///|
/// 一处差异。
pub(all) struct GcPlanMismatch {
  /// 站点序号；非站点差异为 `-1`
  index : Int32
  /// 差异字段：`site`、`instruction_count`、`static_precharge_total` 等
  field : String
  expected : String
  actual : String
}

///|
/// 计划比对报告。
pub(all) struct GcPlanCheck {
  schema_version : String
  profile_version : String
  module_sha256 : String
  plan_sha256 : String
  second_sha256 : String
  status : String
  expected_sites : Int32
  actual_sites : Int32
  mismatches : Array[GcPlanMismatch]
}

///|
priv struct Gc2Reader {
  bytes : Bytes
  mut pos : Int32
}

///|
fn Gc2Reader::new(bytes : Bytes) -> Gc2Reader {
  { bytes, pos: 0, }
}

///|
fn Gc2Reader::at_end(self : Gc2Reader) -> Bool {
  self.pos >= self.bytes.length()
}

///|
fn Gc2Reader::take_byte(self : Gc2Reader) -> Int32 raise @wasm.LfError {
  if self.pos >= self.bytes.length() {
    raise @wasm.LfError::Malformed("second GC scan: unexpected end", self.pos)
  }
  let value = self.bytes[self.pos].to_int()
  self.pos = self.pos + 1
  value
}

///|
fn Gc2Reader::take_bytes(
  self : Gc2Reader,
  n : Int32,
) -> Unit raise @wasm.LfError {
  if n < 0 || self.pos + n > self.bytes.length() {
    raise @wasm.LfError::Malformed(
      "second GC scan: truncated immediate",
      self.pos,
    )
  }
  self.pos = self.pos + n
}

///|
fn Gc2Reader::take_u32(self : Gc2Reader) -> Int32 raise @wasm.LfError {
  let start = self.pos
  let mut result = 0
  let mut shift = 0
  let mut count = 0
  while true {
    let b = self.take_byte()
    if count == 4 && (b & 0xF0) != 0 {
      raise @wasm.LfError::Malformed("second GC scan: u32 LEB overflow", start)
    }
    result = result | ((b & 0x7F) << shift)
    count = count + 1
    if (b & 0x80) == 0 {
      return result
    }
    if count >= 5 {
      raise @wasm.LfError::Malformed("second GC scan: u32 LEB too long", start)
    }
    shift = shift + 7
  }
  result
}

///|
fn Gc2Reader::take_sleb(
  self : Gc2Reader,
  max_bytes : Int32,
) -> Unit raise @wasm.LfError {
  let start = self.pos
  let mut count = 0
  while true {
    let b = self.take_byte()
    count = count + 1
    if (b & 0x80) == 0 {
      return
    }
    if count >= max_bytes {
      raise @wasm.LfError::Malformed(
        "second GC scan: signed LEB too long", start,
      )
    }
  }
}

///|
/// 跳过有符号 LEB33，返回非负值；用于块类型和堆类型的类型索引。
fn Gc2Reader::take_s33(
  self : Gc2Reader,
  first : Int32,
  start : Int32,
) -> Int32 raise @wasm.LfError {
  let mut value = first & 0x7F
  let mut last = first
  let mut shift = 7
  let mut length = 1
  while (last & 0x80) != 0 {
    if length >= 5 {
      raise @wasm.LfError::Malformed("second GC scan: LEB33 too long", start)
    }
    let next = self.take_byte()
    last = next
    value = value | ((next & 0x7F) << shift)
    shift = shift + 7
    length = length + 1
  }
  if (last & 0x40) != 0 {
    value = value - (1 << shift)
  }
  if value < 0 {
    raise @wasm.LfError::Malformed("second GC scan: negative type index", start)
  }
  value
}

///|
fn gc2_is_valtype(tag : Int32) -> Bool {
  match tag {
    0x7F
    | 0x7E
    | 0x7D
    | 0x7C
    | 0x7B
    | 0x70
    | 0x6F
    | 0x69
    | 0x6A
    | 0x6B
    | 0x6C
    | 0x6D
    | 0x6E
    | 0x71
    | 0x72
    | 0x73
    | 0x74 => true
    _ => false
  }
}

///|
fn gc2_skip_heaptype(r : Gc2Reader) -> Unit raise @wasm.LfError {
  let start = r.pos
  let first = r.take_byte()
  match first {
    0x69
    | 0x6A
    | 0x6B
    | 0x6C
    | 0x6D
    | 0x6E
    | 0x6F
    | 0x70
    | 0x71
    | 0x72
    | 0x73
    | 0x74 => ()
    _ => {
      let _ = r.take_s33(first, start)
    }
  }
}

///|
fn gc2_skip_valtype(r : Gc2Reader) -> Unit raise @wasm.LfError {
  let start = r.pos
  let first = r.take_byte()
  if gc2_is_valtype(first) {
    return
  }
  if first == 0x63 || first == 0x64 {
    gc2_skip_heaptype(r)
    return
  }
  raise @wasm.LfError::Malformed("second GC scan: unknown value type", start)
}

///|
fn gc2_record_heaptype(
  text : String,
  offset : Int32,
  uses : Array[Gc2CoreTypeUse],
) -> Unit {
  if text.has_prefix("type#") {
    let digits = text.replace(old="type#", new="")
    let bytes = @utf8.encode(digits)
    if bytes.length() > 0 {
      let mut value = 0
      let mut i = 0
      let mut ok = true
      while i < bytes.length() {
        let c = bytes[i]
        if c < b'0' || c > b'9' {
          ok = false
        } else {
          value = value * 10 + (c.to_int() - 48)
        }
        i = i + 1
      }
      if ok {
        uses.push({ kind: "heaptype", value, offset, })
      }
    }
  }
}

///|
fn gc2_scan_blocktype(
  r : Gc2Reader,
  uses : Array[Gc2CoreTypeUse],
) -> Unit raise @wasm.LfError {
  let start = r.pos
  let first = r.take_byte()
  if first == 0x40 {
    return
  }
  if gc2_is_valtype(first) {
    return
  }
  if first == 0x63 || first == 0x64 {
    let (text, offset) = gc2_heaptype_text(r)
    gc2_record_heaptype(text, offset, uses)
    return
  }
  let value = r.take_s33(first, start)
  uses.push({ kind: "blocktype", value, offset: start, })
}

///|
fn gc2_scan_valtype_use(
  r : Gc2Reader,
  uses : Array[Gc2CoreTypeUse],
) -> Unit raise @wasm.LfError {
  let start = r.pos
  let first = r.take_byte()
  if gc2_is_valtype(first) {
    return
  }
  if first == 0x63 || first == 0x64 {
    let (text, offset) = gc2_heaptype_text(r)
    gc2_record_heaptype(text, offset, uses)
    return
  }
  raise @wasm.LfError::Malformed("second GC scan: unknown value type", start)
}

///|
/// 第二实现的 GC 指令名表。
fn gc2_name(sub : Int32) -> String? {
  match sub {
    0x00 => Some("struct.new")
    0x01 => Some("struct.new_default")
    0x02 => Some("struct.get")
    0x03 => Some("struct.get_s")
    0x04 => Some("struct.get_u")
    0x05 => Some("struct.set")
    0x06 => Some("array.new")
    0x07 => Some("array.new_default")
    0x08 => Some("array.new_fixed")
    0x09 => Some("array.new_data")
    0x0A => Some("array.new_elem")
    0x0B => Some("array.get")
    0x0C => Some("array.get_s")
    0x0D => Some("array.get_u")
    0x0E => Some("array.set")
    0x0F => Some("array.len")
    0x10 => Some("array.fill")
    0x11 => Some("array.copy")
    0x12 => Some("array.init_data")
    0x13 => Some("array.init_elem")
    0x14 => Some("ref.test")
    0x15 => Some("ref.test null")
    0x16 => Some("ref.cast")
    0x17 => Some("ref.cast null")
    0x18 => Some("br_on_cast")
    0x19 => Some("br_on_cast_fail")
    0x1A => Some("any.convert_extern")
    0x1B => Some("extern.convert_any")
    0x1C => Some("ref.i31")
    0x1D => Some("i31.get_s")
    0x1E => Some("i31.get_u")
    _ => None
  }
}

///|
/// 第二实现的成本绑定：返回 (来源, 操作数, 基价, 增量, 单位, 是否立即数计数)。
fn gc2_cost(sub : Int32) -> (String, String, Int32, Int32, String) {
  match sub {
    0x00 | 0x01 => ("static", "-", 3, 0, "none")
    0x02 | 0x03 | 0x04 | 0x05 => ("static", "-", 1, 0, "none")
    0x0B | 0x0C | 0x0D | 0x0E => ("static", "-", 1, 0, "none")
    0x0F => ("static", "-", 1, 0, "none")
    0x14 | 0x15 | 0x16 | 0x17 => ("static", "-", 2, 0, "none")
    0x18 | 0x19 => ("static", "-", 2, 0, "none")
    0x1A | 0x1B | 0x1C | 0x1D | 0x1E => ("static", "-", 1, 0, "none")
    0x06 | 0x07 | 0x09 | 0x0A => ("operand-length", "length", 3, 1, "element")
    0x08 => ("immediate-count", "-", 3, 1, "element")
    0x10 => ("operand-length", "count", 3, 1, "element")
    0x11 | 0x12 | 0x13 => ("operand-length", "length", 3, 1, "element")
    _ => ("static", "-", 0, 0, "none")
  }
}

///|
/// 第二实现观察到的一个 GC 立即数。
priv struct Gc2Imm {
  kind : String
  value : String
  offset : Int32
}

///|
/// 第二实现观察到的一条 GC 指令。
priv struct Gc2Use {
  body_index : Int32
  offset : Int32
  subopcode : Int32
  units : Int64?
  immediates : Array[Gc2Imm]
}

///|
/// 第二实现观察到的一处 Core 指令类型引用。
priv struct Gc2CoreTypeUse {
  kind : String
  value : Int32
  offset : Int32
}

///|
/// 第二实现观察到的一处间接调用表索引。
priv struct Gc2TableUse {
  value : Int32
  offset : Int32
}

///|
/// 第二实现观察到的一条只使用表索引的引用类型指令。
priv struct Gc2TableIndexUse {
  value : Int32
  offset : Int32
}

///|
/// 第二实现观察到的一条 `table.init`。
priv struct Gc2TableInitUse {
  table_index : Int32
  elem_index : Int32
  offset : Int32
}

///|
/// 第二实现观察到的一条 `table.copy`。
priv struct Gc2TableCopyUse {
  dest : Int32
  source : Int32
  offset : Int32
}

///|
/// 第二实现观察到的一条元素段索引使用。
priv struct Gc2ElemUse {
  value : Int32
  offset : Int32
}

///|
/// 第二实现观察到的一条直接调用。
priv struct Gc2CallUse {
  value : Int32
  offset : Int32
}

///|
/// 第二实现观察到的一条全局索引使用。
priv struct Gc2GlobalUse {
  kind : String
  value : Int32
  offset : Int32
}

///|
/// 第二实现观察到的一条需要内存 0 的指令。
priv struct Gc2MemoryUse {
  offset : Int32
}

///|
/// 第二实现观察到的一条数据段索引使用。
priv struct Gc2DataUse {
  value : Int32
  offset : Int32
}

///|
/// 第二实现观察到的一条局部变量索引使用。
priv struct Gc2LocalUse {
  body_index : Int32
  value : Int32
  offset : Int32
}

///|
/// 第二实现的一次代码节扫描结果。
priv struct Gc2Scan {
  bodies : Int32
  uses : Array[Gc2Use]
  core_uses : Array[Gc2CoreTypeUse]
  table_uses : Array[Gc2TableUse]
  ref_func_uses : Array[Gc2RefFuncUse]
  table_index_uses : Array[Gc2TableIndexUse]
  table_init_uses : Array[Gc2TableInitUse]
  table_copy_uses : Array[Gc2TableCopyUse]
  elem_index_uses : Array[Gc2ElemUse]
  call_uses : Array[Gc2CallUse]
  global_uses : Array[Gc2GlobalUse]
  data_uses : Array[Gc2DataUse]
  memory_uses : Array[Gc2MemoryUse]
  local_uses : Array[Gc2LocalUse]
  local_counts : Array[Int32]
  data_count : Int32
  element_count : Int32
}

///|
/// 独立扫描代码节并重建站点、Core 指令类型引用、间接调用表索引、
/// `ref.func` 函数索引与引用类型指令的表/元素段操作数。
fn gc2_scan(bytes : Bytes) -> Gc2Scan raise @wasm.LfError {
  if bytes.length() > @wasm.MAX_MODULE_BYTES {
    raise @wasm.LfError::LimitExceeded("module size")
  }
  let r = Gc2Reader::new(bytes)
  let magic0 = r.take_byte()
  let magic1 = r.take_byte()
  let magic2 = r.take_byte()
  let magic3 = r.take_byte()
  if magic0 != 0x00 || magic1 != 0x61 || magic2 != 0x73 || magic3 != 0x6D {
    raise @wasm.LfError::Malformed("second GC scan: bad magic", 0)
  }
  let version = r.take_byte() |
    (r.take_byte() << 8) |
    (r.take_byte() << 16) |
    (r.take_byte() << 24)
  if version != 1 {
    raise @wasm.LfError::Malformed("second GC scan: unsupported version", 4)
  }
  let uses : Array[Gc2Use] = []
  let core_uses : Array[Gc2CoreTypeUse] = []
  let table_uses : Array[Gc2TableUse] = []
  let ref_func_uses : Array[Gc2RefFuncUse] = []
  let table_index_uses : Array[Gc2TableIndexUse] = []
  let table_init_uses : Array[Gc2TableInitUse] = []
  let table_copy_uses : Array[Gc2TableCopyUse] = []
  let elem_index_uses : Array[Gc2ElemUse] = []
  let call_uses : Array[Gc2CallUse] = []
  let global_uses : Array[Gc2GlobalUse] = []
  let data_uses : Array[Gc2DataUse] = []
  let memory_uses : Array[Gc2MemoryUse] = []
  let local_uses : Array[Gc2LocalUse] = []
  let local_counts : Array[Int32] = []
  let mut bodies = 0
  let mut data_count = 0
  let mut data_declared : Int32? = None
  let mut data_count_offset = 0
  let mut data_segments = 0
  let mut data_present = false
  let mut element_count = 0
  let mut saw_code = false
  while !r.at_end() {
    let section_start = r.pos
    let id = r.take_byte()
    let size = r.take_u32()
    let payload_start = r.pos
    if id == 0 {
      r.take_bytes(size)
      continue
    }
    if id == 13 {
      raise @wasm.LfError::Unsupported(
        "exception handling (tag section)", section_start,
      )
    }
    if id < 1 || id > 12 {
      raise @wasm.LfError::Malformed(
        "second GC scan: unknown section", section_start,
      )
    }
    if id == 10 {
      if saw_code {
        raise @wasm.LfError::Malformed(
          "second GC scan: duplicate code section", section_start,
        )
      }
      saw_code = true
      bodies = gc2_scan_code(
        r, payload_start, size, uses, core_uses, table_uses, ref_func_uses, table_index_uses,
        table_init_uses, table_copy_uses, elem_index_uses, call_uses, global_uses,
        data_uses, memory_uses, local_uses, local_counts,
      )
    } else if id == 9 {
      if size < 1 {
        raise @wasm.LfError::Malformed(
          "second GC scan: empty segment count section", section_start,
        )
      }
      let count = r.take_u32()
      let consumed = r.pos - payload_start
      if consumed > size {
        raise @wasm.LfError::Malformed(
          "second GC scan: segment count exceeds section", payload_start,
        )
      }
      r.take_bytes(size - consumed)
      element_count = count
    } else if id == 11 {
      let payload_end = payload_start + size
      if size < 1 {
        raise @wasm.LfError::Malformed(
          "second GC scan: empty data section", section_start,
        )
      }
      let n = r.take_u32()
      let duses : Array[Gc2ShapeUse] = []
      let mut i = 0
      while i < n {
        let flags_at = r.pos
        let flags = r.take_u32()
        if flags == 0 {
          gc2_shape_const_expr(r, duses)
        } else if flags == 1 {
          ()
        } else if flags == 2 {
          let _ = r.take_u32()
          gc2_shape_const_expr(r, duses)
        } else {
          raise @wasm.LfError::Malformed(
            "second GC scan: bad data segment flags", flags_at,
          )
        }
        let bytes_len = r.take_u32()
        r.take_bytes(bytes_len)
        i = i + 1
      }
      if r.pos != payload_end {
        raise @wasm.LfError::Malformed(
          "second GC scan: trailing bytes in data section",
          r.pos,
        )
      }
      data_segments = n
      data_present = true
    } else if id == 12 {
      if size < 1 {
        raise @wasm.LfError::Malformed(
          "second GC scan: empty data count section", section_start,
        )
      }
      let declared = r.take_u32()
      let consumed = r.pos - payload_start
      if consumed > size {
        raise @wasm.LfError::Malformed(
          "second GC scan: data count exceeds section", payload_start,
        )
      }
      if consumed != size {
        raise @wasm.LfError::Malformed(
          "second GC scan: trailing bytes in data count section",
          payload_start + consumed,
        )
      }
      data_count = declared
      data_declared = Some(declared)
      data_count_offset = payload_start
    } else {
      r.take_bytes(size)
    }
  }
  match data_declared {
    Some(declared) =>
      if !data_present && declared != 0 {
        raise @wasm.LfError::Malformed(
          "second GC scan: data count is non-zero but data section is absent", data_count_offset,
        )
      } else if data_present && declared != data_segments {
        raise @wasm.LfError::Malformed(
          "second GC scan: data count and data section length mismatch", data_count_offset,
        )
      }
    None => ()
  }
  {
    bodies,
    uses,
    core_uses,
    table_uses,
    ref_func_uses,
    table_index_uses,
    table_init_uses,
    table_copy_uses,
    elem_index_uses,
    call_uses,
    global_uses,
    data_uses,
    memory_uses,
    local_uses,
    local_counts,
    data_count,
    element_count,
  }
}

///|
fn gc2_scan_code(
  r : Gc2Reader,
  base : Int32,
  size : Int32,
  uses : Array[Gc2Use],
  core_uses : Array[Gc2CoreTypeUse],
  table_uses : Array[Gc2TableUse],
  ref_func_uses : Array[Gc2RefFuncUse],
  table_index_uses : Array[Gc2TableIndexUse],
  table_init_uses : Array[Gc2TableInitUse],
  table_copy_uses : Array[Gc2TableCopyUse],
  elem_index_uses : Array[Gc2ElemUse],
  call_uses : Array[Gc2CallUse],
  global_uses : Array[Gc2GlobalUse],
  data_uses : Array[Gc2DataUse],
  memory_uses : Array[Gc2MemoryUse],
  local_uses : Array[Gc2LocalUse],
  local_counts : Array[Int32],
) -> Int32 raise @wasm.LfError {
  let end = base + size
  let n = r.take_u32()
  let mut body_index = 0
  while body_index < n {
    let body_size = r.take_u32()
    let body_start = r.pos
    let body_end = body_start + body_size
    if body_end > end {
      raise @wasm.LfError::Malformed(
        "second GC scan: body exceeds section", body_start,
      )
    }
    let groups = r.take_u32()
    let mut declared_locals = 0
    let mut g = 0
    while g < groups {
      let count = r.take_u32()
      if count > 1000000 {
        raise @wasm.LfError::LimitExceeded("local count")
      }
      declared_locals = declared_locals + count
      if declared_locals > 1000000 {
        raise @wasm.LfError::LimitExceeded("local count")
      }
      gc2_skip_valtype(r)
      g = g + 1
    }
    local_counts.push(declared_locals)
    let frames : Array[Int32] = []
    let mut closed = false
    while r.pos < body_end {
      let op_offset = r.pos
      let opcode = r.take_byte()
      if opcode == 0xFB {
        let sub = r.take_u32()
        let imms : Array[Gc2Imm] = []
        let units = gc2_read_gc_immediates(
          r,
          sub,
          op_offset,
          imms,
          Some(frames.length()),
        )
        match gc2_name(sub) {
          Some(_) => ()
          None =>
            raise @wasm.LfError::Unsupported(
              "GC unknown opcode 0xfb " + sub.to_string(),
              op_offset,
            )
        }
        uses.push({
          body_index,
          offset: op_offset,
          subopcode: sub,
          units,
          immediates: imms,
        })
      } else if opcode == 0x02 || opcode == 0x03 || opcode == 0x04 {
        gc2_scan_blocktype(r, core_uses)
        frames.push(if opcode == 0x04 { 1 } else { 0 })
        if frames.length() > 1000 {
          raise @wasm.LfError::LimitExceeded("control nesting depth")
        }
      } else if opcode == 0x05 {
        if frames.length() == 0 || frames[frames.length() - 1] != 1 {
          raise @wasm.LfError::Malformed(
            "second GC scan: else outside if", op_offset,
          )
        }
        frames[frames.length() - 1] = 2
      } else if opcode == 0x0B {
        if frames.length() > 0 {
          let _ = frames.pop()
        } else {
          if r.pos != body_end {
            raise @wasm.LfError::Malformed(
              "second GC scan: trailing bytes after function end",
              r.pos,
            )
          }
          closed = true
        }
      } else {
        gc2_skip_core(
          r,
          opcode,
          op_offset,
          core_uses,
          table_uses,
          ref_func_uses,
          table_index_uses,
          table_init_uses,
          table_copy_uses,
          elem_index_uses,
          call_uses,
          global_uses,
          data_uses,
          memory_uses,
          local_uses,
          body_index,
          frames.length(),
        )
      }
      if r.pos > body_end {
        raise @wasm.LfError::Malformed(
          "second GC scan: instruction crosses body", op_offset,
        )
      }
    }
    if r.pos != body_end {
      raise @wasm.LfError::Malformed(
        "second GC scan: body length mismatch", body_start,
      )
    }
    if !closed {
      raise @wasm.LfError::Malformed(
        "second GC scan: function body does not end with end", body_start,
      )
    }
    body_index = body_index + 1
  }
  if r.pos != end {
    raise @wasm.LfError::Malformed("second GC scan: trailing code bytes", r.pos)
  }
  n
}

///|
fn gc2_read_gc_immediates(
  r : Gc2Reader,
  sub : Int32,
  abs : Int32,
  imms : Array[Gc2Imm],
  label_limit : Int32?,
) -> Int64? raise @wasm.LfError {
  match sub {
    0x00 | 0x01 | 0x06 | 0x07 | 0x0B | 0x0C | 0x0D | 0x0E | 0x10 => {
      gc2_push_u32(r, "typeidx", imms)
      None
    }
    0x02 | 0x03 | 0x04 | 0x05 => {
      gc2_push_u32(r, "typeidx", imms)
      gc2_push_u32(r, "fieldidx", imms)
      None
    }
    0x08 => {
      gc2_push_u32(r, "typeidx", imms)
      let at = r.pos
      let count = r.take_u32().to_int64()
      imms.push({ kind: "u32", value: count.to_string(), offset: at, })
      Some(count)
    }
    0x09 | 0x12 => {
      gc2_push_u32(r, "typeidx", imms)
      gc2_push_u32(r, "dataidx", imms)
      None
    }
    0x0A | 0x13 => {
      gc2_push_u32(r, "typeidx", imms)
      gc2_push_u32(r, "elemidx", imms)
      None
    }
    0x11 => {
      gc2_push_u32(r, "typeidx", imms)
      gc2_push_u32(r, "typeidx", imms)
      None
    }
    0x14 | 0x15 | 0x16 | 0x17 => {
      let (text, offset) = gc2_heaptype_text(r)
      imms.push({ kind: "heaptype", value: text, offset, })
      None
    }
    0x18 | 0x19 => {
      let flags_offset = r.pos
      let flags = r.take_byte()
      if flags > 3 {
        raise @wasm.LfError::Malformed("invalid cast flags", flags_offset)
      }
      imms.push({
        kind: "castflags",
        value: flags.to_string(),
        offset: flags_offset,
      })
      let label_at = r.pos
      let label = r.take_u32()
      match label_limit {
        Some(limit) =>
          if label > limit {
            raise @wasm.LfError::Malformed(
              "control label index out of bounds", label_at,
            )
          }
        None => ()
      }
      imms.push({
        kind: "labelidx",
        value: label.to_string(),
        offset: label_at,
      })
      let (text1, offset1) = gc2_heaptype_text(r)
      imms.push({ kind: "heaptype", value: text1, offset: offset1, })
      let (text2, offset2) = gc2_heaptype_text(r)
      imms.push({ kind: "heaptype", value: text2, offset: offset2, })
      None
    }
    0x0F | 0x1A | 0x1B | 0x1C | 0x1D | 0x1E => None
    _ =>
      raise @wasm.LfError::Unsupported(
        "GC unknown opcode 0xfb " + sub.to_string(),
        abs,
      )
  }
}

///|
/// 读一个 u32 立即数并记录其种类、文本值与绝对偏移。
fn gc2_push_u32(
  r : Gc2Reader,
  kind : String,
  imms : Array[Gc2Imm],
) -> Unit raise @wasm.LfError {
  let at = r.pos
  let value = r.take_u32()
  imms.push({ kind, value: value.to_string(), offset: at, })
}

///|
/// 读一个堆类型并返回与清单一致的文本和绝对偏移。
fn gc2_heaptype_text(r : Gc2Reader) -> (String, Int32) raise @wasm.LfError {
  let start = r.pos
  let first = r.take_byte()
  let name = match first {
    0x70 => "func"
    0x6F => "extern"
    0x69 => "exn"
    0x6A => "array"
    0x6B => "struct"
    0x6C => "i31"
    0x6D => "eq"
    0x6E => "any"
    0x71 => "none"
    0x72 => "noextern"
    0x73 => "nofunc"
    0x74 => "noexn"
    _ => "type#" + r.take_s33(first, start).to_string()
  }
  (name, start)
}

///|
fn gc2_skip_core(
  r : Gc2Reader,
  opcode : Int32,
  offset : Int32,
  core_uses : Array[Gc2CoreTypeUse],
  table_uses : Array[Gc2TableUse],
  ref_func_uses : Array[Gc2RefFuncUse],
  table_index_uses : Array[Gc2TableIndexUse],
  table_init_uses : Array[Gc2TableInitUse],
  table_copy_uses : Array[Gc2TableCopyUse],
  elem_index_uses : Array[Gc2ElemUse],
  call_uses : Array[Gc2CallUse],
  global_uses : Array[Gc2GlobalUse],
  data_uses : Array[Gc2DataUse],
  memory_uses : Array[Gc2MemoryUse],
  local_uses : Array[Gc2LocalUse],
  body_index : Int32,
  labels : Int32,
) -> Unit raise @wasm.LfError {
  match opcode {
    0x00 | 0x01 | 0x05 | 0x0B | 0x0F | 0x1A | 0x1B | 0xD1 | 0xD3 | 0xD4 => ()
    0x02 | 0x03 | 0x04 => gc2_scan_blocktype(r, core_uses)
    0x0C | 0x0D | 0xD5 | 0xD6 => {
      let at = r.pos
      let label = r.take_u32()
      if label > labels {
        raise @wasm.LfError::Malformed(
          "second GC scan: control label index out of bounds", at,
        )
      }
    }
    0x10 | 0x12 => {
      let at = r.pos
      let value = r.take_u32()
      call_uses.push({ value, offset: at, })
    }
    0x20 | 0x21 | 0x22 => {
      let at = r.pos
      let value = r.take_u32()
      local_uses.push({ body_index, value, offset: at, })
    }
    0x23 | 0x24 => {
      let at = r.pos
      let value = r.take_u32()
      global_uses.push({
        kind: if opcode == 0x23 {
          "global.get"
        } else {
          "global.set"
        },
        value,
        offset: at,
      })
    }
    0x25 | 0x26 => {
      let table_index = r.take_u32()
      table_index_uses.push({ value: table_index, offset, })
    }
    0xD2 => {
      let value = r.take_u32()
      ref_func_uses.push({ value, offset, })
    }
    0x14 | 0x15 => {
      let at = r.pos
      let type_index = r.take_u32()
      core_uses.push({ kind: "call-ref", value: type_index, offset: at, })
    }
    0x0E => {
      let n = r.take_u32()
      let mut i = 0
      while i <= n {
        let at = r.pos
        let label = r.take_u32()
        if label > labels {
          raise @wasm.LfError::Malformed(
            "second GC scan: control label index out of bounds", at,
          )
        }
        i = i + 1
      }
    }
    0x11 | 0x13 => {
      let at = r.pos
      let type_index = r.take_u32()
      let table_index = r.take_u32()
      core_uses.push({ kind: "call-indirect", value: type_index, offset: at, })
      table_uses.push({ value: table_index, offset, })
    }
    0x1C => {
      let n = r.take_u32()
      let mut i = 0
      while i < n {
        gc2_scan_valtype_use(r, core_uses)
        i = i + 1
      }
    }
    0x28
    | 0x29
    | 0x2A
    | 0x2B
    | 0x2C
    | 0x2D
    | 0x2E
    | 0x2F
    | 0x30
    | 0x31
    | 0x32
    | 0x33
    | 0x34
    | 0x35
    | 0x36
    | 0x37
    | 0x38
    | 0x39
    | 0x3A
    | 0x3B
    | 0x3C
    | 0x3D
    | 0x3E => {
      let _ = r.take_u32()
      let _ = r.take_u32()
      memory_uses.push({ offset, })
    }
    0x3F | 0x40 => {
      let _ = r.take_byte()
      memory_uses.push({ offset, })
    }
    0x41 => r.take_sleb(5)
    0x42 => r.take_sleb(10)
    0x43 => r.take_bytes(4)
    0x44 => r.take_bytes(8)
    0xD0 => {
      let (text, heaptype_offset) = gc2_heaptype_text(r)
      gc2_record_heaptype(text, heaptype_offset, core_uses)
    }
    0xFC => {
      let sub = r.take_u32()
      gc2_skip_fc(
        r, sub, offset, table_index_uses, table_init_uses, table_copy_uses, elem_index_uses,
        data_uses, memory_uses,
      )
    }
    _ =>
      if opcode >= 0x45 && opcode <= 0xC4 {
        ()
      } else {
        raise @wasm.LfError::Unsupported(
          "second GC scan: unsupported opcode 0x" + gc2_hex(opcode),
          offset,
        )
      }
  }
}

///|
fn gc2_skip_fc(
  r : Gc2Reader,
  sub : Int32,
  offset : Int32,
  table_index_uses : Array[Gc2TableIndexUse],
  table_init_uses : Array[Gc2TableInitUse],
  table_copy_uses : Array[Gc2TableCopyUse],
  elem_index_uses : Array[Gc2ElemUse],
  data_uses : Array[Gc2DataUse],
  memory_uses : Array[Gc2MemoryUse],
) -> Unit raise @wasm.LfError {
  match sub {
    0x00 | 0x01 | 0x02 | 0x03 | 0x04 | 0x05 | 0x06 | 0x07 => ()
    0x08 => {
      let at = r.pos
      let value = r.take_u32()
      data_uses.push({ value, offset: at, })
      let _ = r.take_byte()
      memory_uses.push({ offset, })
    }
    0x09 => {
      let at = r.pos
      let value = r.take_u32()
      data_uses.push({ value, offset: at, })
    }
    0x0A => {
      let _ = r.take_byte()
      let _ = r.take_byte()
      memory_uses.push({ offset, })
    }
    0x0B => {
      let _ = r.take_byte()
      memory_uses.push({ offset, })
    }
    0x0C => {
      let elem_index = r.take_u32()
      let table_index = r.take_u32()
      table_init_uses.push({ table_index, elem_index, offset, })
    }
    0x0D => {
      let elem_index = r.take_u32()
      elem_index_uses.push({ value: elem_index, offset, })
    }
    0x0E => {
      let dest = r.take_u32()
      let source = r.take_u32()
      table_copy_uses.push({ dest, source, offset, })
    }
    0x0F | 0x10 | 0x11 => {
      let table_index = r.take_u32()
      table_index_uses.push({ value: table_index, offset, })
    }
    _ =>
      raise @wasm.LfError::Unsupported(
        "second GC scan: unsupported 0xfc subopcode " + sub.to_string(),
        offset,
      )
  }
}

///|
fn gc2_hex(value : Int32) -> String {
  let chars = "0123456789abcdef"
  let hi = (value >> 4) & 0x0F
  let lo = value & 0x0F
  let b = StringBuilder()
  b.write_char(chars[hi].to_int().unsafe_to_char())
  b.write_char(chars[lo].to_int().unsafe_to_char())
  b.to_string()
}

///|
/// 第二实现重建的站点规范行与汇总。
fn gc2_site_lines(
  uses : Array[Gc2Use],
) -> (Array[String], Int32, Int32, Int32, Int64, Bool) {
  let lines : Array[String] = []
  let mut static_sites = 0
  let mut immediate_sites = 0
  let mut dynamic_sites = 0
  let mut total : Int64 = 0L
  for item in uses {
    let (source, operand, base, per, unit) = gc2_cost(item.subopcode)
    let name = match gc2_name(item.subopcode) {
      Some(value) => value
      None => "unknown"
    }
    let (checkpoint, units_text, cost_text, operand_text) = if source ==
      "static" {
      static_sites = static_sites + 1
      ("precharge", "-", base.to_int64().to_string(), "-")
    } else if source == "immediate-count" {
      immediate_sites = immediate_sites + 1
      let count = match item.units {
        Some(value) => value
        None => 0L
      }
      let cost = base.to_int64() + per.to_int64() * count
      ("precharge", count.to_string(), cost.to_string(), "-")
    } else {
      dynamic_sites = dynamic_sites + 1
      ("runtime-charge", "-", "-", operand)
    }
    match (source == "static", source == "immediate-count") {
      (true, _) => total = total + base.to_int64()
      (_, true) => {
        let count = match item.units {
          Some(value) => value
          None => 0L
        }
        total = total + base.to_int64() + per.to_int64() * count
      }
      _ => ()
    }
    lines.push(
      "site|" +
      item.body_index.to_string() +
      "|" +
      item.offset.to_string() +
      "|" +
      item.subopcode.to_string() +
      "|" +
      name +
      "|" +
      source +
      "|" +
      checkpoint +
      "|" +
      base.to_string() +
      "|" +
      per.to_string() +
      "|" +
      unit +
      "|" +
      units_text +
      "|" +
      cost_text +
      "|" +
      operand_text +
      "|false",
    )
  }
  (
    lines,
    static_sites,
    immediate_sites,
    dynamic_sites,
    total,
    dynamic_sites == 0,
  )
}

///|
/// 第一份计划的站点规范行。
fn first_site_lines(plan : GcMeteringPlan) -> Array[String] {
  let lines : Array[String] = []
  for site in plan.sites {
    let units_text = match site.units {
      Some(value) => value.to_string()
      None => "-"
    }
    let cost_text = match site.static_cost {
      Some(value) => value.to_string()
      None => "-"
    }
    let operand_text = match site.runtime_operand {
      Some(value) => value
      None => "-"
    }
    lines.push(
      "site|" +
      site.body_index.to_string() +
      "|" +
      site.offset.to_string() +
      "|" +
      site.subopcode.to_string() +
      "|" +
      site.name +
      "|" +
      site.source +
      "|" +
      site.checkpoint +
      "|" +
      site.base.to_string() +
      "|" +
      site.per_unit.to_string() +
      "|" +
      site.unit +
      "|" +
      units_text +
      "|" +
      cost_text +
      "|" +
      operand_text +
      "|false",
    )
  }
  lines
}

///|
/// 用第二实现重建并比对一份计划。
pub fn gc_plan_check(
  bytes : Bytes,
  plan : GcMeteringPlan,
) -> GcPlanCheck raise @wasm.LfError {
  gc_plan_check_for(bytes, plan, GC_PROFILE_VERSION)
}

///|
/// 用第二实现重建并比对指定 Profile 的计划。
pub fn gc_plan_check_for(
  bytes : Bytes,
  plan : GcMeteringPlan,
  profile_version : String,
) -> GcPlanCheck raise @wasm.LfError {
  if profile_version != GC_PROFILE_VERSION &&
    profile_version != GC_PROFILE_V1_VERSION {
    raise @wasm.LfError::Unsupported(
      "unknown GC profile: " + profile_version,
      -1,
    )
  }
  let module_sha = @cert.sha256_hex(bytes)
  let scan = gc2_scan(bytes)
  let bodies = scan.bodies
  let uses = scan.uses
  let (
    second_lines,
    static_sites,
    immediate_sites,
    dynamic_sites,
    total,
    complete,
  ) = gc2_site_lines(uses)
  let status = if second_lines.length() == 0 {
    "no-gc-instructions"
  } else if dynamic_sites > 0 {
    "planned-incomplete"
  } else {
    "planned-static-complete"
  }
  let mismatches : Array[GcPlanMismatch] = []
  if profile_version == GC_PROFILE_V1_VERSION {
    for item in uses {
      if item.subopcode < 0x14 || item.subopcode > 0x17 {
        mismatches.push({
          index: -1,
          field: "profile-instruction",
          expected: "GC instruction outside gc-restricted-1",
          actual: item.subopcode.to_string(),
        })
      }
    }
  }
  let first_lines = first_site_lines(plan)
  let n = first_lines.length()
  let m = second_lines.length()
  let mut i = 0
  while i < n || i < m {
    let expected = if i < n { first_lines[i] } else { "-" }
    let actual = if i < m { second_lines[i] } else { "-" }
    if expected != actual {
      mismatches.push({ index: i, field: "site", expected, actual, })
    }
    i = i + 1
  }
  if plan.body_count != bodies {
    mismatches.push({
      index: -1,
      field: "body_count",
      expected: plan.body_count.to_string(),
      actual: bodies.to_string(),
    })
  }
  if plan.status != status {
    mismatches.push({
      index: -1,
      field: "status",
      expected: plan.status,
      actual: status,
    })
  }
  if plan.static_sites != static_sites {
    mismatches.push({
      index: -1,
      field: "static_sites",
      expected: plan.static_sites.to_string(),
      actual: static_sites.to_string(),
    })
  }
  if plan.immediate_sites != immediate_sites {
    mismatches.push({
      index: -1,
      field: "immediate_sites",
      expected: plan.immediate_sites.to_string(),
      actual: immediate_sites.to_string(),
    })
  }
  if plan.dynamic_sites != dynamic_sites {
    mismatches.push({
      index: -1,
      field: "dynamic_sites",
      expected: plan.dynamic_sites.to_string(),
      actual: dynamic_sites.to_string(),
    })
  }
  if plan.static_precharge_total != total {
    mismatches.push({
      index: -1,
      field: "static_precharge_total",
      expected: plan.static_precharge_total.to_string(),
      actual: total.to_string(),
    })
  }
  if plan.static_complete != complete {
    mismatches.push({
      index: -1,
      field: "static_complete",
      expected: if plan.static_complete {
        "true"
      } else {
        "false"
      },
      actual: if complete {
        "true"
      } else {
        "false"
      },
    })
  }
  if plan.instruction_count != m {
    mismatches.push({
      index: -1,
      field: "instruction_count",
      expected: plan.instruction_count.to_string(),
      actual: m.to_string(),
    })
  }
  if plan.receipt_ready {
    mismatches.push({
      index: -1,
      field: "receipt_ready",
      expected: "true",
      actual: "false",
    })
  }
  let second_canonical = "gc-second-plan-v1\n" +
    module_sha +
    "\n" +
    second_lines.join("\n")
  {
    schema_version: GC_PLAN_CHECK_SCHEMA_VERSION,
    profile_version,
    module_sha256: module_sha,
    plan_sha256: plan.plan_sha256,
    second_sha256: @cert.sha256_hex(@utf8.encode(second_canonical)),
    status: if mismatches.length() == 0 {
      "verified"
    } else {
      "mismatch"
    },
    expected_sites: n,
    actual_sites: m,
    mismatches,
  }
}

///|
/// 计划比对报告的规范 JSON。
pub fn GcPlanCheck::to_json(self : GcPlanCheck) -> String {
  let b = StringBuilder()
  b.write_string("{\n")
  b.write_string("  \"schema_version\": " + json_q(self.schema_version) + ",\n")
  b.write_string(
    "  \"profile_version\": " + json_q(self.profile_version) + ",\n",
  )
  b.write_string("  \"module_sha256\": " + json_q(self.module_sha256) + ",\n")
  b.write_string("  \"plan_sha256\": " + json_q(self.plan_sha256) + ",\n")
  b.write_string("  \"second_sha256\": " + json_q(self.second_sha256) + ",\n")
  b.write_string("  \"status\": " + json_q(self.status) + ",\n")
  b.write_string(
    "  \"expected_sites\": " + self.expected_sites.to_string() + ",\n",
  )
  b.write_string("  \"actual_sites\": " + self.actual_sites.to_string() + ",\n")
  b.write_string("  \"mismatches\": [")
  let mut i = 0
  for item in self.mismatches {
    if i > 0 {
      b.write_string(",")
    }
    b.write_string(
      "\n    { \"index\": " +
      item.index.to_string() +
      ", \"field\": " +
      json_q(item.field) +
      ", \"expected\": " +
      json_q(item.expected) +
      ", \"actual\": " +
      json_q(item.actual) +
      " }",
    )
    i = i + 1
  }
  b.write_string("\n  ]\n")
  b.write_string("}\n")
  b.to_string()
}

///|
/// 读一个元素段声明类型（reftype）并渲染为文本。
fn gc2_reftype_text(r : Gc2Reader) -> String raise @wasm.LfError {
  let start = r.pos
  let first = r.take_byte()
  if first == 0x63 || first == 0x64 {
    let (text, _) = gc2_heaptype_text(r)
    if first == 0x63 {
      "(ref null " + text + ")"
    } else {
      "(ref " + text + ")"
    }
  } else {
    match first {
      0x70 => "(ref null func)"
      0x6F => "(ref null extern)"
      0x69 => "(ref null exn)"
      0x6A => "(ref null array)"
      0x6B => "(ref null struct)"
      0x6C => "(ref null i31)"
      0x6D => "(ref null eq)"
      0x6E => "(ref null any)"
      0x71 => "(ref null none)"
      0x72 => "(ref null noextern)"
      0x73 => "(ref null nofunc)"
      0x74 => "(ref null noexn)"
      _ =>
        raise @wasm.LfError::Malformed(
          "second GC scan: bad reftype 0x" + gc2_hex(first),
          start,
        )
    }
  }
}

///|
/// 独立读取 Element 节的逐段元素类型与活动段声明。只使用第二实现
/// 自己的节遍历与常量表达式扫描，不调用第一实现。
fn gc2_scan_element_types(
  bytes : Bytes,
) -> (Array[String], Array[Gc2ElementDecl]) raise @wasm.LfError {
  if bytes.length() > @wasm.MAX_MODULE_BYTES {
    raise @wasm.LfError::LimitExceeded("module size")
  }
  let r = Gc2Reader::new(bytes)
  let m0 = r.take_byte()
  let m1 = r.take_byte()
  let m2 = r.take_byte()
  let m3 = r.take_byte()
  if m0 != 0x00 || m1 != 0x61 || m2 != 0x73 || m3 != 0x6D {
    raise @wasm.LfError::Malformed("second GC scan: bad magic", 0)
  }
  let version = r.take_byte() |
    (r.take_byte() << 8) |
    (r.take_byte() << 16) |
    (r.take_byte() << 24)
  if version != 1 {
    raise @wasm.LfError::Malformed("second GC scan: unsupported version", 4)
  }
  let mut element_types : Array[String] = []
  let mut element_decls : Array[Gc2ElementDecl] = []
  while !r.at_end() {
    let section_start = r.pos
    let id = r.take_byte()
    let size = r.take_u32()
    let payload_start = r.pos
    if id == 0 {
      r.take_bytes(size)
      continue
    }
    if id == 13 {
      raise @wasm.LfError::Unsupported(
        "exception handling (tag section)", section_start,
      )
    }
    if id < 1 || id > 12 {
      raise @wasm.LfError::Malformed(
        "second GC scan: unknown section", section_start,
      )
    }
    if id == 9 {
      let payload_end = payload_start + size
      if payload_end > bytes.length() {
        raise @wasm.LfError::Malformed(
          "second GC scan: element section exceeds module", payload_start,
        )
      }
      let n = r.take_u32()
      let uses : Array[Gc2ShapeUse] = []
      let types : Array[String] = []
      let decls : Array[Gc2ElementDecl] = []
      let mut i = 0
      while i < n {
        let flags_start = r.pos
        let flags = r.take_u32()
        if flags == 0 {
          gc2_shape_const_expr(r, uses)
          gc2_shape_funcidx_vec(r)
          types.push("(ref func)")
          decls.push({
            table_index: 0,
            element_type: "(ref func)",
            offset: flags_start,
          })
        } else if flags == 1 {
          gc2_shape_elemkind(r)
          gc2_shape_funcidx_vec(r)
          types.push("(ref func)")
        } else if flags == 2 {
          let table_off = r.pos
          let table_index = r.take_u32()
          gc2_shape_const_expr(r, uses)
          gc2_shape_elemkind(r)
          gc2_shape_funcidx_vec(r)
          types.push("(ref func)")
          decls.push({
            table_index,
            element_type: "(ref func)",
            offset: table_off,
          })
        } else if flags == 3 {
          gc2_shape_elemkind(r)
          gc2_shape_funcidx_vec(r)
          types.push("(ref func)")
        } else if flags == 4 {
          gc2_shape_const_expr(r, uses)
          gc2_shape_expr_vec(r, uses)
          types.push("(ref null func)")
          decls.push({
            table_index: 0,
            element_type: "(ref null func)",
            offset: flags_start,
          })
        } else if flags == 5 {
          let text = gc2_reftype_text(r)
          gc2_shape_expr_vec(r, uses)
          types.push(text)
        } else if flags == 6 {
          let table_off = r.pos
          let table_index = r.take_u32()
          gc2_shape_const_expr(r, uses)
          let text = gc2_reftype_text(r)
          gc2_shape_expr_vec(r, uses)
          types.push(text)
          decls.push({ table_index, element_type: text, offset: table_off, })
        } else if flags == 7 {
          let text = gc2_reftype_text(r)
          gc2_shape_expr_vec(r, uses)
          types.push(text)
        } else {
          raise @wasm.LfError::Malformed(
            "second GC scan: bad element flags", flags_start,
          )
        }
        i = i + 1
      }
      if r.pos > payload_end {
        raise @wasm.LfError::Malformed(
          "second GC scan: element section overrun", payload_start,
        )
      }
      r.pos = payload_end
      element_types = types
      element_decls = decls
    } else {
      r.take_bytes(size)
    }
  }
  (element_types, element_decls)
}
