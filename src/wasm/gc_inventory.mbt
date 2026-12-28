///|
/// GC 指令清单（远期规划 §3.2 第一条的解码层）。
///
/// 只扫描代码节并记录 `0xFB` 指令、子操作码、立即数与绝对偏移；不构建
/// 可执行模块，也不改变 `gc-restricted-0` 的准入结论。Core 指令仍用共享
/// 解码器跳过，保证函数体长度与偏移正确。
///
/// fail-closed：未知子操作码、无法解析的块类型或 Core 解码失败直接报错，
/// 不产生部分清单。
pub const MAX_GC_INSTRUCTIONS : Int32 = 1048576

///|
/// 一个 GC 指令立即数。`kind` 是目录中的字段形状，`value` 是数值或堆类型
/// 文本，`offset` 是立即数首字节的模块绝对偏移。
pub(all) struct GcImmUse {
  kind : String
  value : String
  offset : Int32
}

///|
/// 一条 GC 指令。`body_index` 是代码节中的函数体序号（不包含导入函数）。
pub(all) struct GcInstrUse {
  body_index : Int32
  offset : Int32
  subopcode : Int32
  name : String
  immediates : Array[GcImmUse]
}

///|
/// 一条 Core 指令记录的具体类型引用。`kind` 为 `blocktype`（块类型索引，
/// 必须是 func 类型）、`call-indirect`（间接调用类型索引，必须是 func）
/// 或 `heaptype`（引用类型中的具体堆类型索引，只检查界内）。
pub(all) struct GcCoreTypeUse {
  kind : String
  value : Int32
  offset : Int32
}

///|
/// 一条间接调用使用的表索引。`offset` 是指令操作码首字节的模块绝对偏移。
pub(all) struct GcTableUse {
  value : Int32
  offset : Int32
}

///|
/// 一条只使用表索引的引用类型指令（`table.get` / `table.set` /
/// `table.grow` / `table.size` / `table.fill`）。`kind` 是指令名，
/// `offset` 是指令操作码首字节的模块绝对偏移。
pub(all) struct GcTableIndexUse {
  kind : String
  value : Int32
  offset : Int32
}

///|
/// 一条 `table.init`：元素段索引与目标表索引。
pub(all) struct GcTableInitUse {
  table_index : Int32
  elem_index : Int32
  offset : Int32
}

///|
/// 一条 `table.copy`：目标表与源表索引。
pub(all) struct GcTableCopyUse {
  dest : Int32
  source : Int32
  offset : Int32
}

///|
/// 一条 `elem.drop` 使用的元素段索引。
pub(all) struct GcElemUse {
  value : Int32
  offset : Int32
}

///|
/// 一条直接调用的函数索引（`call` 或 `return_call`）。
pub(all) struct GcCallUse {
  kind : String
  value : Int32
  offset : Int32
}

///|
/// 一条 `global.get` / `global.set` 的全局索引。
pub(all) struct GcGlobalUse {
  kind : String
  value : Int32
  offset : Int32
}

///|
/// 一条 `memory.init` / `data.drop` 使用的数据段索引。
pub(all) struct GcDataUse {
  kind : String
  value : Int32
  offset : Int32
}

///|
/// 一条需要内存 0 的指令：加载/存储、`memory.size`/`memory.grow`、
/// `memory.init`/`memory.copy`/`memory.fill`。
pub(all) struct GcMemoryUse {
  kind : String
  offset : Int32
}

///|
/// 一条 `local.get` / `local.set` / `local.tee`：操作码名、局部索引、
/// 所在函数体序号与索引立即数的模块绝对偏移。
pub(all) struct GcLocalUse {
  kind : String
  body_index : Int32
  value : Int32
  offset : Int32
}

///|
/// 代码节 GC 指令清单与 Core 指令类型引用清单。
pub(all) struct GcInventory {
  body_count : Int32
  instructions : Array[GcInstrUse]
  core_type_uses : Array[GcCoreTypeUse]
  table_uses : Array[GcTableUse]
  ref_func_uses : Array[GcRefFuncUse]
  table_index_uses : Array[GcTableIndexUse]
  table_init_uses : Array[GcTableInitUse]
  table_copy_uses : Array[GcTableCopyUse]
  elem_index_uses : Array[GcElemUse]
  call_uses : Array[GcCallUse]
  global_uses : Array[GcGlobalUse]
  data_uses : Array[GcDataUse]
  memory_uses : Array[GcMemoryUse]
  local_uses : Array[GcLocalUse]
  local_counts : Array[Int32]
}

///|
/// 扫描模块代码节中的全部 GC 指令。
pub fn scan_gc_instructions(bytes : Bytes) -> GcInventory raise LfError {
  let _ = scan_ref_func_scope(bytes)
  let _ = parse_gc_type_graph_body(bytes)
  scan_gc_instructions_body(bytes)
}

///|
/// GC 指令清单的实际扫描；不校验类型节与非代码节载荷。
fn scan_gc_instructions_body(bytes : Bytes) -> GcInventory raise LfError {
  if bytes.length() > MAX_MODULE_BYTES {
    raise LfError::LimitExceeded("module size")
  }
  let r = Reader::new(bytes)
  let magic = r.read_bytes(4)
  if magic[0] != b'\x00' ||
    magic[1] != b'\x61' ||
    magic[2] != b'\x73' ||
    magic[3] != b'\x6d' {
    raise LfError::Malformed("bad magic", 0)
  }
  let version = r.read_u32_le()
  if version == 0x0001000dU {
    raise LfError::Unsupported("component model", 4)
  }
  if version != 1U {
    raise LfError::Malformed("unsupported version", 4)
  }
  let uses : Array[GcInstrUse] = []
  let core_uses : Array[GcCoreTypeUse] = []
  let table_uses : Array[GcTableUse] = []
  let ref_func_uses : Array[GcRefFuncUse] = []
  let table_index_uses : Array[GcTableIndexUse] = []
  let table_init_uses : Array[GcTableInitUse] = []
  let table_copy_uses : Array[GcTableCopyUse] = []
  let elem_index_uses : Array[GcElemUse] = []
  let call_uses : Array[GcCallUse] = []
  let global_uses : Array[GcGlobalUse] = []
  let data_uses : Array[GcDataUse] = []
  let memory_uses : Array[GcMemoryUse] = []
  let local_uses : Array[GcLocalUse] = []
  let local_counts : Array[Int32] = []
  let mut body_count = 0
  let mut saw_code = false
  let mut last_rank = 0
  let mut data_count_declared : Int32? = None
  let mut data_count_offset = 0
  let mut data_segments = 0
  let mut data_present = false
  while !r.at_end() {
    let section_start = r.offset()
    let id = r.read_byte().to_int()
    let size = u32_index(read_uleb32(r))
    let payload_start = r.offset()
    let payload = r.read_bytes(size)
    if id == SEC_CUSTOM {
      validate_custom_section(payload, payload_start)
      continue
    }
    // 13 = tag 节，属于异常处理提案；按不支持特性拒绝（LF-E002）。
    if id == 13 {
      raise LfError::Unsupported(
        "exception handling (tag section)", section_start,
      )
    }
    if id < 1 || id > 12 {
      raise LfError::Malformed(
        "unknown section id " + id.to_string(),
        section_start,
      )
    }
    // 节序与重复检查：规范物理秩必须严格递增；秩持平或回退即重复或乱序。
    let rank = section_rank(id)
    if rank <= last_rank {
      raise LfError::Malformed(
        "section out of order: " + section_name(id),
        section_start,
      )
    }
    last_rank = rank
    if id == SEC_CODE {
      if saw_code {
        raise LfError::Malformed("duplicate code section", section_start)
      }
      saw_code = true
      body_count = scan_code_section(
        payload, payload_start, uses, core_uses, table_uses, ref_func_uses, table_index_uses,
        table_init_uses, table_copy_uses, elem_index_uses, call_uses, global_uses,
        data_uses, memory_uses, local_uses, local_counts,
      )
    } else if id == SEC_IMPORT {
      // 导入节只提供一个类型索引空间入口；结构必须合法（名称 UTF-8、
      // kind 与描述符），否则清单会把畸形模块当作可扫描输入。
      let uses : Array[GcModuleTypeUse] = []
      shape_scan_import_section(payload, payload_start, uses)
    } else if id == SEC_MEMORY {
      // 内存节不产生指令清单条目；limits 必须可解析，min > max 留给类型检查器报告。
      let _ = scan_memory_section_core(payload, payload_start, false)
    } else if id == SEC_DATA {
      data_segments = scan_data_section_layout(payload, payload_start)
      data_present = true
    } else if id == SEC_DATACOUNT {
      let pr = Reader::new(payload)
      let declared = read_u32_inv(pr, payload_start)
      if !pr.at_end() {
        raise LfError::Malformed(
          "trailing bytes in data count section",
          payload_start + pr.offset(),
        )
      }
      data_count_declared = Some(declared)
      data_count_offset = payload_start
    }
  }
  match data_count_declared {
    Some(declared) =>
      if !data_present && declared != 0 {
        raise LfError::Malformed(
          "data count is non-zero but data section is absent", data_count_offset,
        )
      } else if data_present && declared != data_segments {
        raise LfError::Malformed(
          "data count and data section length mismatch", data_count_offset,
        )
      }
    None => ()
  }
  {
    body_count,
    instructions: uses,
    core_type_uses: core_uses,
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
  }
}

///|
/// 扫描代码节。返回函数体数量。
fn scan_code_section(
  payload : Bytes,
  base : Int32,
  uses : Array[GcInstrUse],
  core_uses : Array[GcCoreTypeUse],
  table_uses : Array[GcTableUse],
  ref_func_uses : Array[GcRefFuncUse],
  table_index_uses : Array[GcTableIndexUse],
  table_init_uses : Array[GcTableInitUse],
  table_copy_uses : Array[GcTableCopyUse],
  elem_index_uses : Array[GcElemUse],
  call_uses : Array[GcCallUse],
  global_uses : Array[GcGlobalUse],
  data_uses : Array[GcDataUse],
  memory_uses : Array[GcMemoryUse],
  local_uses : Array[GcLocalUse],
  local_counts : Array[Int32],
) -> Int32 raise LfError {
  let r = Reader::new(payload)
  let n = read_u32_inv(r, base)
  let decoder = InstrDecoder::new()
  let mut body_index = 0
  while body_index < n {
    let size = read_u32_inv(r, base)
    if size > MAX_FUNC_BODY_BYTES {
      raise LfError::LimitExceeded("function body size")
    }
    let body_abs = base + r.offset()
    let body = r.read_bytes(size)
    let br = Reader::new(body)
    let local_groups = read_u32_inv(br, body_abs)
    let mut declared_locals = 0
    let mut g = 0
    while g < local_groups {
      let count = read_u32_inv(br, body_abs)
      if count > 1000000 {
        raise LfError::LimitExceeded("local count")
      }
      declared_locals = declared_locals + count
      if declared_locals > 1000000 {
        raise LfError::LimitExceeded("local count")
      }
      let _ = skip_inventory_valtype(br, body_abs)
      g = g + 1
    }
    local_counts.push(declared_locals)
    let frames : Array[Int32] = []
    let mut closed = false
    while !br.at_end() {
      let opcode = match br.peek_byte() {
        Some(b) => b.to_int()
        None => 0x0B
      }
      if opcode == 0xFB {
        let offset = br.offset()
        let _ = br.read_byte()
        let sub = read_u32_inv(br, body_abs)
        let name = match gc_opcode_name(sub) {
          Some(value) => value
          None =>
            raise LfError::Unsupported(
              "GC unknown opcode 0xfb " + sub.to_string(),
              body_abs + offset,
            )
        }
        let immediates = parse_gc_immediates(
          br,
          body_abs,
          sub,
          Some(frames.length()),
        )
        uses.push({
          body_index,
          offset: body_abs + offset,
          subopcode: sub,
          name,
          immediates,
        })
        if uses.length() > MAX_GC_INSTRUCTIONS {
          raise LfError::LimitExceeded("GC instruction count")
        }
      } else if opcode == 0x02 || opcode == 0x03 || opcode == 0x04 {
        let _ = read_byte_inv(br, body_abs)
        scan_inventory_blocktype(br, body_abs, core_uses)
        frames.push(if opcode == 0x04 { 1 } else { 0 })
        if frames.length() > 1000 {
          raise LfError::LimitExceeded("control nesting depth")
        }
      } else if opcode == 0x05 {
        let else_offset = br.offset()
        let _ = read_byte_inv(br, body_abs)
        if frames.length() == 0 || frames[frames.length() - 1] != 1 {
          raise LfError::Malformed("else outside if", body_abs + else_offset)
        }
        frames[frames.length() - 1] = 2
      } else if opcode == 0x0B {
        let _ = read_byte_inv(br, body_abs)
        if frames.length() > 0 {
          let _ = frames.pop()
        } else {
          if !br.at_end() {
            raise LfError::Malformed(
              "trailing bytes after function end",
              body_abs + br.offset(),
            )
          }
          closed = true
        }
      } else if opcode == 0x1C {
        // select 的向量化类型立即数可能含 GC 引用类型；结果的类型向量
        // 规范要求恰好一个元素，0 个或多个都按畸形拒绝。
        let _ = read_byte_inv(br, body_abs)
        let arity_off = br.offset()
        let count = read_u32_inv(br, body_abs)
        if count != 1 {
          raise LfError::Malformed(
            "select result arity must be 1",
            body_abs + arity_off,
          )
        }
        let mut t = 0
        while t < count {
          let _ = scan_inventory_valtype_use(br, body_abs, core_uses)
          t = t + 1
        }
      } else if opcode == 0xD0 {
        // ref.null 的堆类型可能含 GC 抽象堆类型或具体类型索引。
        let _ = read_byte_inv(br, body_abs)
        let (text, text_offset) = parse_inventory_heaptype(br, body_abs)
        inventory_record_heaptype(text, text_offset, core_uses)
      } else {
        let instr = try decoder.decode_instr(br, frames.length()) catch {
          error => raise rebase_inventory_error(error, body_abs)
        } noraise {
          value => value
        }
        if instr.opcode == 0x0C ||
          instr.opcode == 0x0D ||
          instr.opcode == 0xD5 ||
          instr.opcode == 0xD6 {
          match instr.imm {
            Imm::Idx(label) =>
              check_inventory_label(
                label,
                frames.length(),
                body_abs + instr.offset,
              )
            _ => ()
          }
        } else if instr.opcode == 0x0E {
          match instr.imm {
            Imm::BrTable(targets, default) => {
              for label in targets {
                check_inventory_label(
                  label,
                  frames.length(),
                  body_abs + instr.offset,
                )
              }
              check_inventory_label(
                default,
                frames.length(),
                body_abs + instr.offset,
              )
            }
            _ => ()
          }
        } else if instr.opcode == 0x11 || instr.opcode == 0x13 {
          match instr.imm {
            Imm::CallIndirect(typeidx, tableidx) => {
              core_uses.push({
                kind: "call-indirect",
                value: typeidx,
                offset: body_abs + instr.offset + 1,
              })
              table_uses.push({
                value: tableidx,
                offset: body_abs + instr.offset,
              })
            }
            _ => ()
          }
        } else if instr.opcode == 0x14 || instr.opcode == 0x15 {
          match instr.imm {
            Imm::Idx(typeidx) =>
              core_uses.push({
                kind: "call-ref",
                value: typeidx,
                offset: body_abs + instr.offset + 1,
              })
            _ => ()
          }
        } else if instr.opcode == 0xD2 {
          match instr.imm {
            Imm::Idx(funcidx) =>
              ref_func_uses.push({
                value: funcidx,
                offset: body_abs + instr.offset,
              })
            _ => ()
          }
        } else if instr.opcode == 0x10 || instr.opcode == 0x12 {
          match instr.imm {
            Imm::Idx(funcidx) =>
              call_uses.push({
                kind: if instr.opcode == 0x10 {
                  "call"
                } else {
                  "return_call"
                },
                value: funcidx,
                offset: body_abs + instr.offset + 1,
              })
            _ => ()
          }
        } else if instr.opcode == 0x20 ||
          instr.opcode == 0x21 ||
          instr.opcode == 0x22 {
          match instr.imm {
            Imm::Idx(localidx) => {
              let kind = if instr.opcode == 0x20 {
                "local.get"
              } else if instr.opcode == 0x21 {
                "local.set"
              } else {
                "local.tee"
              }
              local_uses.push({
                kind,
                body_index,
                value: localidx,
                offset: body_abs + instr.offset + 1,
              })
            }
            _ => ()
          }
        } else if instr.opcode == 0x23 || instr.opcode == 0x24 {
          match instr.imm {
            Imm::Idx(globalidx) =>
              global_uses.push({
                kind: if instr.opcode == 0x23 {
                  "global.get"
                } else {
                  "global.set"
                },
                value: globalidx,
                offset: body_abs + instr.offset + 1,
              })
            _ => ()
          }
        } else if instr.opcode >= 0x28 && instr.opcode <= 0x3E {
          memory_uses.push({
            kind: instr.name,
            offset: body_abs + instr.offset,
          })
        } else if instr.opcode == 0x3F || instr.opcode == 0x40 {
          memory_uses.push({
            kind: if instr.opcode == 0x3F {
              "memory.size"
            } else {
              "memory.grow"
            },
            offset: body_abs + instr.offset,
          })
        } else if instr.opcode == 0xFC08 {
          match instr.imm {
            Imm::Idx2(dataidx, _) =>
              data_uses.push({
                kind: "memory.init",
                value: dataidx,
                offset: body_abs + instr.offset + 2,
              })
            _ => ()
          }
          memory_uses.push({
            kind: "memory.init",
            offset: body_abs + instr.offset,
          })
        } else if instr.opcode == 0xFC0A {
          memory_uses.push({
            kind: "memory.copy",
            offset: body_abs + instr.offset,
          })
        } else if instr.opcode == 0xFC0B {
          memory_uses.push({
            kind: "memory.fill",
            offset: body_abs + instr.offset,
          })
        } else if instr.opcode == 0xFC09 {
          match instr.imm {
            Imm::Idx(dataidx) =>
              data_uses.push({
                kind: "data.drop",
                value: dataidx,
                offset: body_abs + instr.offset + 2,
              })
            _ => ()
          }
        } else if instr.opcode == 0x25 || instr.opcode == 0x26 {
          match instr.imm {
            Imm::Idx(tableidx) =>
              table_index_uses.push({
                kind: if instr.opcode == 0x25 {
                  "table.get"
                } else {
                  "table.set"
                },
                value: tableidx,
                offset: body_abs + instr.offset,
              })
            _ => ()
          }
        } else if instr.opcode == 0xFC0C {
          match instr.imm {
            Imm::Idx2(elem, table) =>
              table_init_uses.push({
                table_index: table,
                elem_index: elem,
                offset: body_abs + instr.offset,
              })
            _ => ()
          }
        } else if instr.opcode == 0xFC0D {
          match instr.imm {
            Imm::Idx(elem) =>
              elem_index_uses.push({
                value: elem,
                offset: body_abs + instr.offset,
              })
            _ => ()
          }
        } else if instr.opcode == 0xFC0E {
          match instr.imm {
            Imm::Idx2(dest, source) =>
              table_copy_uses.push({
                dest,
                source,
                offset: body_abs + instr.offset,
              })
            _ => ()
          }
        } else if instr.opcode == 0xFC0F ||
          instr.opcode == 0xFC10 ||
          instr.opcode == 0xFC11 {
          match instr.imm {
            Imm::Idx(tableidx) =>
              table_index_uses.push({
                kind: if instr.opcode == 0xFC0F {
                  "table.grow"
                } else if instr.opcode == 0xFC10 {
                  "table.size"
                } else {
                  "table.fill"
                },
                value: tableidx,
                offset: body_abs + instr.offset,
              })
            _ => ()
          }
        }
      }
    }
    if !closed {
      raise LfError::Malformed("function body does not end with end", body_abs)
    }
    body_index = body_index + 1
  }
  if !r.at_end() {
    raise LfError::Malformed(
      "trailing bytes in code section",
      base + r.offset(),
    )
  }
  n
}

///|
fn read_u32_inv(r : Reader, base : Int32) -> Int32 raise LfError {
  try u32_index(read_uleb32(r)) catch {
    LfError::Malformed(reason, offset) =>
      raise LfError::Malformed(reason, base + offset)
    LfError::Unsupported(reason, offset) =>
      raise LfError::Unsupported(reason, base + offset)
    error => raise error
  } noraise {
    value => value
  }
}

///|
fn read_byte_inv(r : Reader, base : Int32) -> Byte raise LfError {
  try r.read_byte() catch {
    LfError::Malformed(reason, offset) =>
      raise LfError::Malformed(reason, base + offset)
    LfError::Unsupported(reason, offset) =>
      raise LfError::Unsupported(reason, base + offset)
    error => raise error
  } noraise {
    value => value
  }
}

///|
fn rebase_inventory_error(error : LfError, base : Int32) -> LfError {
  match error {
    LfError::Malformed(reason, offset) =>
      LfError::Malformed(reason, base + offset)
    LfError::Unsupported(reason, offset) =>
      LfError::Unsupported(reason, base + offset)
    _ => error
  }
}

///|
/// 记录一个具体堆类型引用；抽象堆类型不产生引用。
fn inventory_record_heaptype(
  text : String,
  offset : Int32,
  uses : Array[GcCoreTypeUse],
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
/// 扫描块类型：空块、值类型（含 GC 引用类型）或 s33 类型索引；类型索引
/// 记录为必须指向 func 类型的类型引用。
fn scan_inventory_blocktype(
  r : Reader,
  base : Int32,
  uses : Array[GcCoreTypeUse],
) -> Unit raise LfError {
  let offset = r.offset()
  let b = read_byte_inv(r, base)
  let v = b.to_int()
  if v == 0x40 ||
    v == 0x7F ||
    v == 0x7E ||
    v == 0x7D ||
    v == 0x7C ||
    v == 0x7B ||
    v == 0x70 ||
    v == 0x6F ||
    v == 0x69 ||
    v == 0x6A ||
    v == 0x6B ||
    v == 0x6C ||
    v == 0x6D ||
    v == 0x6E ||
    v == 0x71 ||
    v == 0x72 ||
    v == 0x73 ||
    v == 0x74 {
    return
  }
  if v == 0x63 || v == 0x64 {
    let (text, text_offset) = parse_inventory_heaptype(r, base)
    inventory_record_heaptype(text, text_offset, uses)
    return
  }
  let value = parse_inventory_s33_tail(r, base, v, offset)
  uses.push({ kind: "blocktype", value, offset: base + offset, })
}

///|
/// 扫描 select 的一个值类型；块类型之外的具体引用同样记录。
fn scan_inventory_valtype_use(
  r : Reader,
  base : Int32,
  uses : Array[GcCoreTypeUse],
) -> Unit raise LfError {
  let offset = r.offset()
  let b = read_byte_inv(r, base)
  let v = b.to_int()
  if v == 0x7F ||
    v == 0x7E ||
    v == 0x7D ||
    v == 0x7C ||
    v == 0x7B ||
    v == 0x70 ||
    v == 0x6F ||
    v == 0x69 ||
    v == 0x6A ||
    v == 0x6B ||
    v == 0x6C ||
    v == 0x6D ||
    v == 0x6E ||
    v == 0x71 ||
    v == 0x72 ||
    v == 0x73 ||
    v == 0x74 {
    return
  }
  if v == 0x63 || v == 0x64 {
    let (text, text_offset) = parse_inventory_heaptype(r, base)
    inventory_record_heaptype(text, text_offset, uses)
    return
  }
  raise LfError::Malformed(
    "unknown GC value type 0x" + hex_of(v),
    base + offset,
  )
}

///|
/// 跳过局部变量值类型；支持 GC 引用类型与抽象堆类型简写。
fn skip_inventory_valtype(r : Reader, base : Int32) -> Unit raise LfError {
  let offset = r.offset()
  let b = read_byte_inv(r, base)
  let v = b.to_int()
  if v == 0x7F ||
    v == 0x7E ||
    v == 0x7D ||
    v == 0x7C ||
    v == 0x7B ||
    v == 0x70 ||
    v == 0x6F ||
    v == 0x69 ||
    v == 0x6A ||
    v == 0x6B ||
    v == 0x6C ||
    v == 0x6D ||
    v == 0x6E ||
    v == 0x71 ||
    v == 0x72 ||
    v == 0x73 ||
    v == 0x74 {
    return
  }
  if v == 0x63 || v == 0x64 {
    let _ = parse_inventory_heaptype(r, base)
    return
  }
  raise LfError::Malformed(
    "unknown GC value type 0x" + hex_of(v),
    base + offset,
  )
}

///|
/// 解析 GC 指令的立即数字段形状。
fn gc_immediate_kinds(sub : Int32) -> Array[String] {
  match sub {
    0x00 | 0x01 => ["typeidx"]
    0x02 | 0x03 | 0x04 | 0x05 => ["typeidx", "fieldidx"]
    0x06 | 0x07 | 0x0B | 0x0C | 0x0D | 0x0E | 0x10 => ["typeidx"]
    0x08 => ["typeidx", "u32"]
    0x09 | 0x12 => ["typeidx", "dataidx"]
    0x0A | 0x13 => ["typeidx", "elemidx"]
    0x11 => ["typeidx", "typeidx"]
    0x14 | 0x15 | 0x16 | 0x17 => ["heaptype"]
    0x18 | 0x19 => ["castflags", "labelidx", "heaptype", "heaptype"]
    _ => []
  }
}

///|
fn parse_gc_immediates(
  r : Reader,
  base : Int32,
  sub : Int32,
  label_limit : Int32?,
) -> Array[GcImmUse] raise LfError {
  let out : Array[GcImmUse] = []
  for kind in gc_immediate_kinds(sub) {
    let offset = r.offset()
    if kind == "heaptype" {
      let (text, text_offset) = parse_inventory_heaptype(r, base)
      out.push({ kind, value: text, offset: text_offset, })
    } else if kind == "castflags" {
      let flags = read_byte_inv(r, base).to_int()
      if flags > 3 {
        raise LfError::Malformed("invalid cast flags", base + offset)
      }
      out.push({ kind, value: flags.to_string(), offset: base + offset, })
    } else {
      let value = read_u32_inv(r, base)
      if kind == "labelidx" {
        match label_limit {
          Some(limit) =>
            if value > limit {
              raise LfError::Malformed(
                "control label index out of bounds",
                base + offset,
              )
            }
          None => ()
        }
      }
      out.push({ kind, value: value.to_string(), offset: base + offset, })
    }
  }
  out
}

///|
/// 检查分支标签索引。标签数包含函数体自身的隐含标签，因此
/// `label <= labels` 时仍在界内；超出报畸形并给出绝对偏移。
fn check_inventory_label(
  label : Int32,
  labels : Int32,
  offset : Int32,
) -> Unit raise LfError {
  if label > labels {
    raise LfError::Malformed("control label index out of bounds", offset)
  }
}

///|
/// 解析堆类型立即数，返回文本与绝对偏移。
fn parse_inventory_heaptype(
  r : Reader,
  base : Int32,
) -> (String, Int32) raise LfError {
  let offset = r.offset()
  let first = read_byte_inv(r, base)
  let v = first.to_int()
  let name = match v {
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
    _ => {
      let value = parse_inventory_s33_tail(r, base, v, offset)
      "type#" + value.to_string()
    }
  }
  (name, base + offset)
}

///|
/// 解码以 `first` 开头的有符号 LEB33；返回非负类型索引。
fn parse_inventory_s33_tail(
  r : Reader,
  base : Int32,
  first : Int32,
  offset : Int32,
) -> Int32 raise LfError {
  read_blocktype_index(r, first, base + offset)
}
