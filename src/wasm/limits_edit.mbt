///|
/// 内存 / 表 limits 的精确解码与收紧（LFS-2 Policy Quota，Doc 03 §2.1）。
///
/// `src/wasm` 是 TCB 的最底层，因此这里只做字节级事实提取与重编码：
/// 不解释策略、不做准入判断。`src/policy` 与 `src/verify_v2` 分别独立调用
/// 这些函数，从同一份字节得到同一组 `Limits`。

///|
/// 一条内存或表的 limits。
pub(all) struct Limits {
  /// 初始大小（内存为页数，表为元素数）
  min : Int32
  /// 最大大小；`None` 表示原模块未声明上限
  max : Int32?
  /// 是否为 memory64 / table64 编码
  is_mem64 : Bool
}

///|
/// 取某个节在透传节中的原始载荷。
fn passthrough_payload(mod : Module, id : Int32) -> Bytes? {
  for (sec_id, payload) in mod.passthrough {
    if sec_id == id {
      return Some(payload)
    }
  }
  None
}

///|
/// 跳过一个引用类型编码：单字节 `funcref`/`externref` 或
/// `0x63`/`0x64 + heaptype` 类型化引用。
fn skip_reftype(r : Reader) -> Unit raise LfError {
  let b = r.read_byte().to_int()
  if b == 0x63 || b == 0x64 {
    let _ = read_heaptype_imm(r)
  }
}

///|
/// 读取一段内存 limits（flags 为单字节字面量，与既有 `read_limits` 一致）。
fn read_memory_limits_raw(r : Reader) -> Limits raise LfError {
  let off = r.offset()
  let flags = r.read_byte().to_int()
  if flags > 7 {
    raise LfError::Unsupported(
      "unsupported limits flags " + flags.to_string(),
      off,
    )
  }
  let is_mem64 = (flags & 0x04) != 0
  let has_max = (flags & 0x01) != 0
  let min = if is_mem64 {
    read_uleb64(r).reinterpret_as_int64().to_int()
  } else {
    u32_bits(read_uleb32(r))
  }
  let max = if has_max {
    if is_mem64 {
      Some(read_uleb64(r).reinterpret_as_int64().to_int())
    } else {
      Some(u32_bits(read_uleb32(r)))
    }
  } else {
    None
  }
  { min, max, is_mem64, }
}

///|
/// 读取一段表 limits：只接受 flags 0（无 max）与 1（有 max）。
fn read_table_limits_raw(r : Reader) -> Limits raise LfError {
  let off = r.offset()
  let flags = r.read_byte().to_int()
  if flags != 0 && flags != 1 {
    raise LfError::Unsupported(
      "unsupported table limits flags " + flags.to_string(),
      off,
    )
  }
  let min = u32_bits(read_uleb32(r))
  let max = if flags == 1 { Some(u32_bits(read_uleb32(r))) } else { None }
  { min, max, is_mem64: false, }
}

///|
/// 解码模块中全部内存的 limits（导入内存在前，定义内存在后，与内存索引空间一致）。
pub fn decode_memory_limits(mod : Module) -> Array[Limits] raise LfError {
  let out : Array[Limits] = []
  for imp in mod.imports {
    if imp.kind == 0x02 {
      let r = Reader::new(imp.desc)
      out.push(read_memory_limits_raw(r))
    }
  }
  match passthrough_payload(mod, SEC_MEMORY) {
    Some(payload) => {
      let r = Reader::new(payload)
      let n = u32_index(read_uleb32(r))
      let mut i = 0
      while i < n {
        out.push(read_memory_limits_raw(r))
        i = i + 1
      }
    }
    None => ()
  }
  out
}

///|
/// 解码模块中全部表的 limits（导入表在前，定义表在后，与表索引空间一致）。
pub fn decode_table_limits(mod : Module) -> Array[Limits] raise LfError {
  let out : Array[Limits] = []
  for imp in mod.imports {
    if imp.kind == 0x01 {
      let r = Reader::new(imp.desc)
      skip_reftype(r)
      out.push(read_table_limits_raw(r))
    }
  }
  match passthrough_payload(mod, SEC_TABLE) {
    Some(payload) => {
      let r = Reader::new(payload)
      let n = u32_index(read_uleb32(r))
      let mut i = 0
      while i < n {
        match r.peek_byte() {
          Some(b) =>
            if b.to_int() == 0x40 {
              // 带初始化表达式的表：0x40 0x00 <reftype> <limits> <expr>
              let _ = r.read_byte()
              let _ = r.read_byte()
              skip_reftype(r)
              out.push(read_table_limits_raw(r))
              skip_const_expr_core(r, 0, false, true)
            } else {
              skip_reftype(r)
              out.push(read_table_limits_raw(r))
            }
          None =>
            raise LfError::Malformed(
              "unexpected end of table section",
              r.offset(),
            )
        }
        i = i + 1
      }
    }
    None => ()
  }
  out
}

///|
/// 把内存节载荷中每条**定义内存**的 max 收紧到 `min(orig_max, max_pages)`。
///
/// - 原模块未声明 max 时补上 `max_pages`（否则配额无法静态约束）。
/// - `min > max_pages` 时 fail-closed 抛 `LimitExceeded`：既不能收紧成
///   小于初始值的非法 limits，也不能悄悄放宽配额。
/// - memory64 不受支持，遇到即抛 `Unsupported`。
pub fn tighten_memory_section_max(
  sec_payload : Bytes,
  max_pages : Int32,
) -> Bytes raise LfError {
  let r = Reader::new(sec_payload)
  let n = u32_index(read_uleb32(r))
  let out = []
  push_uleb_into(out, n)
  let mut i = 0
  while i < n {
    let off = r.offset()
    let flags = r.read_byte().to_int()
    if (flags & 0x04) != 0 {
      raise LfError::Unsupported("memory64", off)
    }
    if flags > 7 {
      raise LfError::Unsupported(
        "unsupported limits flags " + flags.to_string(),
        off,
      )
    }
    let has_max = (flags & 0x01) != 0
    let min = u32_bits(read_uleb32(r))
    let orig_max = if has_max { Some(u32_bits(read_uleb32(r))) } else { None }
    if max_pages < 0 {
      raise LfError::LimitExceeded("negative memory quota")
    }
    let min_u = min.reinterpret_as_uint()
    let cap_u = max_pages.reinterpret_as_uint()
    if min_u > cap_u {
      raise LfError::LimitExceeded("initial memory exceeds quota")
    }
    let new_max = match orig_max {
      Some(v) => {
        let v_u = v.reinterpret_as_uint()
        if v_u < min_u {
          raise LfError::Malformed("memory limits min exceeds max", off)
        }
        if v_u < cap_u {
          v
        } else {
          max_pages
        }
      }
      None => max_pages
    }
    // 保留 shared（bit 1）等标志，并确保 bit 0 置位（现在一定有 max）。
    let new_flags = flags | 0x01
    out.push(new_flags.to_byte())
    push_uleb_into(out, min)
    push_uleb_into(out, new_max)
    i = i + 1
  }
  if !r.at_end() {
    raise LfError::Malformed("trailing bytes in memory section", r.offset())
  }
  Bytes::from_array(out)
}

///|
/// 把表节载荷中每条**定义表**的 max 收紧到 `min(orig_max, max_elems)`，
/// 语义与 [`tighten_memory_section_max`] 相同：保留 reftype 与初始化表达式
/// 原始字节，只重写 limits。
pub fn tighten_table_section_max(
  sec_payload : Bytes,
  max_elems : Int32,
) -> Bytes raise LfError {
  let r = Reader::new(sec_payload)
  let n = u32_index(read_uleb32(r))
  let out = []
  push_uleb_into(out, n)
  let mut i = 0
  while i < n {
    match r.peek_byte() {
      Some(b) =>
        if b.to_int() == 0x40 {
          out.push(b'\x40')
          out.push(b'\x00')
          // peek 不前进：手工消费两个字节后再读 reftype。
          let _ = r.read_byte()
          let _ = r.read_byte()
          let rt_from = r.offset()
          skip_reftype(r)
          let rt = r.slice(rt_from, r.offset())
          push_bytes_into(out, rt)
          let limits = read_table_limits_raw(r)
          if max_elems < 0 {
            raise LfError::LimitExceeded("negative table quota")
          }
          let min_u = limits.min.reinterpret_as_uint()
          let cap_u = max_elems.reinterpret_as_uint()
          if min_u > cap_u {
            raise LfError::LimitExceeded("initial table exceeds quota")
          }
          let new_max = match limits.max {
            Some(v) => {
              let v_u = v.reinterpret_as_uint()
              if v_u < min_u {
                raise LfError::Malformed(
                  "table limits min exceeds max",
                  r.offset(),
                )
              }
              if v_u < cap_u {
                v
              } else {
                max_elems
              }
            }
            None => max_elems
          }
          out.push(b'\x01')
          push_uleb_into(out, limits.min)
          push_uleb_into(out, new_max)
          let expr_from = r.offset()
          skip_const_expr_core(r, 0, false, true)
          push_bytes_into(out, r.slice(expr_from, r.offset()))
        } else {
          let rt_from = r.offset()
          skip_reftype(r)
          push_bytes_into(out, r.slice(rt_from, r.offset()))
          let limits = read_table_limits_raw(r)
          if max_elems < 0 {
            raise LfError::LimitExceeded("negative table quota")
          }
          let min_u = limits.min.reinterpret_as_uint()
          let cap_u = max_elems.reinterpret_as_uint()
          if min_u > cap_u {
            raise LfError::LimitExceeded("initial table exceeds quota")
          }
          let new_max = match limits.max {
            Some(v) => {
              let v_u = v.reinterpret_as_uint()
              if v_u < min_u {
                raise LfError::Malformed(
                  "table limits min exceeds max",
                  r.offset(),
                )
              }
              if v_u < cap_u {
                v
              } else {
                max_elems
              }
            }
            None => max_elems
          }
          out.push(b'\x01')
          push_uleb_into(out, limits.min)
          push_uleb_into(out, new_max)
        }
      None =>
        raise LfError::Malformed("unexpected end of table section", r.offset())
    }
    i = i + 1
  }
  if !r.at_end() {
    raise LfError::Malformed("trailing bytes in table section", r.offset())
  }
  Bytes::from_array(out)
}

///|
/// 追加一个 u32（最短 uLEB128）到字节数组。
fn push_uleb_into(out : Array[Byte], value : Int32) -> Unit {
  for b in encode_uleb32(value.reinterpret_as_uint()).to_array() {
    out.push(b)
  }
}

///|
/// 追加一段原始字节。
fn push_bytes_into(out : Array[Byte], bytes : Bytes) -> Unit {
  for b in bytes.to_array() {
    out.push(b)
  }
}

///|
/// 一个函数类型：参数与结果的原始值类型首字节。
pub(all) struct FuncType {
  /// 参数值类型
  params : Array[Byte]
  /// 结果值类型
  results : Array[Byte]
}

///|
/// 读一个值类型并返回其首字节；`0x63`/`0x64` 类型化引用会跳过堆类型。
fn read_valtype_first(r : Reader) -> Byte raise LfError {
  let b = r.read_byte()
  let v = b.to_int()
  if v == 0x63 || v == 0x64 {
    let _ = read_heaptype_imm(r)
  }
  b
}

///|
/// 解析一个函数类型体（`0x60` 已消费）。
fn read_func_type_body(r : Reader) -> FuncType raise LfError {
  let params : Array[Byte] = []
  let np = u32_index(read_uleb32(r))
  let mut i = 0
  while i < np {
    params.push(read_valtype_first(r))
    i = i + 1
  }
  let results : Array[Byte] = []
  let nr = u32_index(read_uleb32(r))
  let mut j = 0
  while j < nr {
    results.push(read_valtype_first(r))
    j = j + 1
  }
  { params, results, }
}

///|
/// 解析一个复合类型条目（`0x50`/`0x4F` 包装后必须是 `0x60`），
/// 非函数类型返回 `None`。
fn read_comptype_entry(r : Reader, tag : Int32) -> FuncType? raise LfError {
  let mut t = tag
  if t == 0x50 || t == 0x4F {
    // subtype / final subtype：vec(supertype idx) + comptype
    let n = u32_index(read_uleb32(r))
    let mut i = 0
    while i < n {
      let _ = read_uleb32(r)
      i = i + 1
    }
    t = r.read_byte().to_int()
  }
  if t == 0x60 {
    Some(read_func_type_body(r))
  } else {
    // struct / array：跳过其内容。类型索引空间仍占一个位置，因此返回 None。
    if t == 0x5F {
      // struct: vec(fieldtype)
      let n = u32_index(read_uleb32(r))
      let mut i = 0
      while i < n {
        let _ = read_valtype_first(r)
        let _ = r.read_byte() // mutability
        i = i + 1
      }
    } else if t == 0x5E {
      // array: fieldtype
      let _ = read_valtype_first(r)
      let _ = r.read_byte() // mutability
    } else {
      raise LfError::Unsupported("non-function GC type", r.offset())
    }
    None
  }
}

///|
/// 按类型索引返回模块中的函数类型；非函数类型（struct/array）返回 `None`。
///
/// 返回数组与类型索引空间一一对应（rec group 会展开为组内 subtype 个数）。
pub fn module_all_func_types(mod : Module) -> Array[FuncType?] raise LfError {
  let out : Array[FuncType?] = []
  for entry in mod.types {
    let r = Reader::new(entry)
    let tag = r.read_byte().to_int()
    if tag == 0x4E {
      // rec group：vec(subtype)
      let n = u32_index(read_uleb32(r))
      let mut i = 0
      while i < n {
        let sub_tag = r.read_byte().to_int()
        out.push(read_comptype_entry(r, sub_tag))
        i = i + 1
      }
    } else {
      out.push(read_comptype_entry(r, tag))
    }
  }
  out
}

///|
/// 取一个函数索引（含导入函数）的类型；索引越界或非函数类型返回 `None`。
pub fn func_type_of(
  mod : Module,
  func_index : Int32,
) -> FuncType? raise LfError {
  let types = module_all_func_types(mod)
  let imported = mod.imported_func_count()
  if func_index < 0 {
    return None
  }
  if func_index < imported {
    let mut pos = 0
    for imp in mod.imports {
      if imp.kind == 0x00 {
        if pos == func_index {
          match imp.func_type_index() {
            Some(ti) =>
              if ti >= 0 && ti < types.length() {
                return types[ti]
              } else {
                return None
              }
            None => return None
          }
        }
        pos = pos + 1
      }
    }
    None
  } else {
    let def_idx = func_index - imported
    if def_idx >= mod.funcs.length() {
      return None
    }
    let ti = mod.funcs[def_idx]
    if ti >= 0 && ti < types.length() {
      types[ti]
    } else {
      None
    }
  }
}

///|
/// 函数体局部变量槽位总数（各 `LocalDecl.count` 之和）。
pub fn func_local_count(body : FuncBody) -> Int32 {
  let mut n = 0L
  for l in body.locals {
    if l.count < 0 {
      return 2147483647
    }
    n = n + l.count.to_int64()
    if n > 2147483647L {
      return 2147483647
    }
  }
  n.to_int()
}
