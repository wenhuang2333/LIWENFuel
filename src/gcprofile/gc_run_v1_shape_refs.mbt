///|
/// C65–C70：模块的函数体入口闭包前提。函数体出现间接调用（0x11、0x13）或
/// 函数引用调用（0x14、0x15）时前提失败；函数体出现 `ref.func`（0xD2）也
/// 失败。C66 起表既不导入也不导出且没有 `table.get`（0x25）时元素段保持
/// 惰性；C67 起没有元素段时表本身是惰性的，导入、导出与 `table.get` 都不再
/// 使前提失败；C68 起元素段存在且至少一张表被导出或导入时，元素段中的函数
/// 索引成为入口：宿主可经导出/导入的表读取并调用它们，模块也可用
/// `table.copy`/`table.init` 把私有表项搬进可访问表；此时 `table.get` 只读回
/// 这些元素函数或空引用，因此同样放行。C69 起元素段存在、没有可访问表但
/// 函数体执行 `table.get` 时，元素段函数索引同样成为入口：模块能读到的本
/// 模块函数引用只能是元素段目标，把全部目标设为入口即可覆盖它们经 funcref
/// 返回值或 funcref 全局的逃逸；`table.get` 读出的其余引用只能是空引用或
/// 宿主提供的引用。C70 起定义全局初始化表达式中的 `ref.func` 不再使前提
/// 失败，其目标成为入口：宿主可经导出的 funcref 全局或返回 funcref 的导出
/// 函数调用它们；全局初始化无法精确解析时仍按前提失败处理。C70 起元素表达式
/// 段接受 `global.get`，其值只能是已设为入口的全局 `ref.func` 目标、空引用或
/// 宿主提供的引用。元素段无法解析时按前提失败处理，保持全函数体扫描。
fn gc_run_has_element_section(m : @wasm.Module) -> Bool {
  for (id, payload) in m.passthrough {
    let _ = payload
    if id == 9 {
      return true
    }
  }
  false
}

///|
/// C68：至少一张表被导出（kind 0x01）或导入（kind 0x01）时，宿主持有该表，
/// 元素段写入其中的函数引用可由宿主读取并调用。
fn gc_run_table_is_host_accessible(m : @wasm.Module) -> Bool {
  for imp in m.imports {
    if imp.kind == b'\x01' {
      return true
    }
  }
  for e in m.exports {
    if e.kind == b'\x01' {
      return true
    }
  }
  false
}

///|
/// C69：任一函数体执行 `table.get`（0x25）时，模块可以读取私有表的元素
/// 函数引用。没有可访问表时，这些引用只能被丢弃、写回私有表，或经
/// funcref 返回值/全局逃逸；把元素段目标全部设为入口即可覆盖最后一种。
fn gc_run_table_reads(m : @wasm.Module) -> Bool {
  for body in m.codes {
    for ins in body.instrs {
      if ins.opcode == 0x25 {
        return true
      }
    }
  }
  false
}

///|
/// C68：元素段解析结果。`ok=false` 表示段结构不在支持下，调用方按前提
/// 失败处理；`values` 是段中出现的函数索引（含被动、声明与表达式段），
/// 重复项不合并。
priv struct GcRunElementTargets {
  ok : Bool
  values : Array[Int32]
}

///|
fn gc_run_element_uleb32(r : @wasm.Reader) -> Int32 {
  let value = @wasm.read_uleb32(r) catch { _ => return -1 }
  value.reinterpret_as_int()
}

///|
fn gc_run_skip_element_s33(r : @wasm.Reader) -> Bool {
  let mut i = 0
  while i < 5 {
    let byte = r.read_byte() catch { _ => return false }
    if (byte.to_int() & 0x80) == 0 {
      return true
    }
    i = i + 1
  }
  false
}

///|
/// 跳过元素段偏移表达式：接受 `i32.const`、`global.get` 与 C83 起
/// 0x6A..0x6C 的 i32 add/sub/mul。元素偏移类型是 i32，i64 操作与其他
/// 操作码按解析失败返回，调用方回退为全函数体扫描。
fn gc_run_skip_element_offset(r : @wasm.Reader) -> Bool {
  while true {
    let op = r.read_byte() catch { _ => return false }
    let opcode = op.to_int()
    if opcode == 0x0B {
      return true
    } else if opcode == 0x41 {
      let _ = @wasm.read_sleb32(r) catch { _ => return false }
    } else if opcode == 0x23 {
      let _ = @wasm.read_uleb32(r) catch { _ => return false }
    } else if opcode == 0x6A || opcode == 0x6B || opcode == 0x6C {
      ()
    } else {
      return false
    }
  }
  false
}

///|
fn gc_run_skip_element_kind(r : @wasm.Reader) -> Bool {
  let kind = r.read_byte() catch { _ => return false }
  kind.to_int() == 0x00
}

///|
fn gc_run_skip_element_reftype(r : @wasm.Reader) -> Bool {
  let byte = r.read_byte() catch { _ => return false }
  let value = byte.to_int()
  if value == 0x70 || value == 0x6F {
    true
  } else if value == 0x63 || value == 0x64 {
    gc_run_skip_element_s33(r)
  } else {
    false
  }
}

///|
fn gc_run_element_funcs(
  r : @wasm.Reader,
  values : Array[Int32],
  expressions : Bool,
) -> Bool {
  let count = gc_run_element_uleb32(r)
  if count < 0 {
    return false
  }
  let mut i = 0
  while i < count {
    if expressions {
      let op = r.read_byte() catch { _ => return false }
      let opcode = op.to_int()
      if opcode == 0xD2 {
        let index = gc_run_element_uleb32(r)
        if index < 0 {
          return false
        }
        values.push(index)
      } else if opcode == 0xD0 {
        if !gc_run_skip_element_s33(r) {
          return false
        }
      } else if opcode == 0x23 {
        let index = gc_run_element_uleb32(r)
        if index < 0 {
          return false
        }
      } else {
        return false
      }
      let end = r.read_byte() catch { _ => return false }
      if end.to_int() != 0x0B {
        return false
      }
    } else {
      let index = gc_run_element_uleb32(r)
      if index < 0 {
        return false
      }
      values.push(index)
    }
    i = i + 1
  }
  true
}

///|
/// C68：扫描元素节载荷，收集全部段中的函数索引。索引式段（flags 0–3）
/// 直接读取函数索引向量；表达式段（flags 4–7）读取 `ref.func` 索引、跳过
/// `ref.null`，C70 起还接受 `global.get`（其值只能是已作为入口的全局
/// `ref.func` 目标、空引用或宿主提供的引用，因此不追加函数索引）。偏移
/// 表达式只接受 `i32.const` 与 `global.get`，元素类型接受 `funcref`、
/// `externref` 与 `ref null`/`ref` 加堆类型；其他结构按解析失败返回。
/// C96：表达式段中的 GC 构造指令（0xFB 前缀）与 GC 堆类型在模块解码层
/// 已按 LF-E002 拒绝（`skip_const_expr_abs` 与 `check_reftype_byte`），
/// 不会到达这里；解析器只接受上述三种引用构造，其余可解码表达式
/// （数值常量、`block` 等）仍按解析失败返回，入口闭包回退为全函数体
/// 扫描。逐类边界与外部校验差分由 C96 基线检查覆盖。
fn gc_run_element_targets(m : @wasm.Module) -> GcRunElementTargets {
  let values : Array[Int32] = []
  let mut payload = b""
  let mut found = false
  for (id, bytes) in m.passthrough {
    if id == 9 {
      payload = bytes
      found = true
    }
  }
  if !found {
    return { ok: true, values, }
  }
  let r = @wasm.Reader::new(payload)
  let count = gc_run_element_uleb32(r)
  if count < 0 {
    return { ok: false, values, }
  }
  let mut i = 0
  while i < count {
    let flags = gc_run_element_uleb32(r)
    if flags < 0 {
      return { ok: false, values, }
    }
    let mut ok = true
    if flags == 0 {
      ok = gc_run_skip_element_offset(r) &&
        gc_run_element_funcs(r, values, false)
    } else if flags == 1 {
      ok = gc_run_skip_element_kind(r) && gc_run_element_funcs(r, values, false)
    } else if flags == 2 {
      let table_index = gc_run_element_uleb32(r)
      ok = table_index >= 0 &&
        gc_run_skip_element_offset(r) &&
        gc_run_skip_element_kind(r) &&
        gc_run_element_funcs(r, values, false)
    } else if flags == 3 {
      ok = gc_run_skip_element_kind(r) && gc_run_element_funcs(r, values, false)
    } else if flags == 4 {
      ok = gc_run_skip_element_offset(r) &&
        gc_run_element_funcs(r, values, true)
    } else if flags == 5 {
      ok = gc_run_skip_element_reftype(r) &&
        gc_run_element_funcs(r, values, true)
    } else if flags == 6 {
      let table_index = gc_run_element_uleb32(r)
      ok = table_index >= 0 &&
        gc_run_skip_element_offset(r) &&
        gc_run_skip_element_reftype(r) &&
        gc_run_element_funcs(r, values, true)
    } else if flags == 7 {
      ok = gc_run_skip_element_reftype(r) &&
        gc_run_element_funcs(r, values, true)
    } else {
      ok = false
    }
    if !ok {
      return { ok: false, values, }
    }
    i = i + 1
  }
  if !r.at_end() {
    return { ok: false, values, }
  }
  { ok: true, values, }
}

///|
/// C70：定义全局初始化表达式中的 `ref.func` 目标。模块解码器只放行
/// `end`、`i32.const`/`i64.const`/`f32.const`/`f64.const`、`global.get`、
/// `ref.null` 与 `ref.func`，这里按同一结构精确跳过立即数并收集 `ref.func`
/// 索引。条目原始字节不含 0xD2 时无需解析；含 0xD2 但结构不符合时返回
/// `ok=false`，调用方按前提失败处理。
priv struct GcRunGlobalRefTargets {
  ok : Bool
  values : Array[Int32]
}

///|
fn gc_run_global_entry_has_d2(entry : Bytes) -> Bool {
  let mut i = 0
  while i < entry.length() {
    if entry[i].to_int() == 0xD2 {
      return true
    }
    i = i + 1
  }
  false
}

///|
fn gc_run_global_ref_targets(m : @wasm.Module) -> GcRunGlobalRefTargets {
  let values : Array[Int32] = []
  for entry in m.globals {
    if gc_run_global_entry_has_d2(entry) {
      let r = @wasm.Reader::new(entry)
      let type_byte = r.read_byte() catch { _ => return { ok: false, values, } }
      let type_code = type_byte.to_int()
      if type_code == 0x63 || type_code == 0x64 {
        if !gc_run_skip_element_s33(r) {
          return { ok: false, values, }
        }
      }
      let _ = r.read_byte() catch { _ => return { ok: false, values, } }
      let mut ended = false
      while !ended {
        let op = r.read_byte() catch { _ => return { ok: false, values, } }
        let opcode = op.to_int()
        if opcode == 0x0B {
          ended = true
        } else if opcode == 0x41 {
          let _ = @wasm.read_sleb32(r) catch {
            _ => return { ok: false, values, }
          }
        } else if opcode == 0x42 {
          let _ = @wasm.read_sleb64(r) catch {
            _ => return { ok: false, values, }
          }
        } else if opcode == 0x43 {
          let _ = r.read_bytes(4) catch { _ => return { ok: false, values, } }
        } else if opcode == 0x44 {
          let _ = r.read_bytes(8) catch { _ => return { ok: false, values, } }
        } else if opcode == 0x23 {
          let index = gc_run_element_uleb32(r)
          if index < 0 {
            return { ok: false, values, }
          }
        } else if opcode == 0xD0 {
          if !gc_run_skip_element_s33(r) {
            return { ok: false, values, }
          }
        } else if opcode == 0xD2 {
          let index = gc_run_element_uleb32(r)
          if index < 0 {
            return { ok: false, values, }
          }
          values.push(index)
        } else if opcode == 0x02 || opcode == 0x03 || opcode == 0x04 {
          let _ = r.read_byte() catch { _ => return { ok: false, values, } }
        } else {
          return { ok: false, values, }
        }
      }
      if !r.at_end() {
        return { ok: false, values, }
      }
    }
  }
  { ok: true, values, }
}

///|
/// C91：定义表初始化表达式中的 `ref.func` 目标。带初始化表达式的表按
/// `0x40 0x00`、元素类型、limits、初始化表达式的顺序编码。这里按同一结构
/// 跳过表项与立即数并收集 `ref.func` 索引。初始化表达式里的 `global.get`
/// 只能引用导入全局（定义全局在该位置不可见），其值不可能是本模块函数，
/// 因此不追加函数索引。结构不符合时返回 `ok=false`，调用方按前提失败
/// 处理。
priv struct GcRunTableRefTargets {
  ok : Bool
  values : Array[Int32]
}

///|
/// 跳过一个常量表达式并收集其中的 `ref.func` 索引；接受集合与
/// `gc_run_global_ref_targets` 的全局初始化表达式相同。模块解码器还会
/// 跳过带块类型的 `block`/`loop`/`if` 与 0xCC，这里不接受它们：返回
/// `false` 使前提失败，回退为全函数体扫描。C96 起 GC 构造与转换操作码
/// 在常量表达式扫描处保持 LF-E002，本函数不增加类别。
fn gc_run_table_init_targets(r : @wasm.Reader, values : Array[Int32]) -> Bool {
  let mut ended = false
  while !ended {
    let op = r.read_byte() catch { _ => return false }
    let opcode = op.to_int()
    if opcode == 0x0B {
      ended = true
    } else if opcode == 0x41 {
      let _ = @wasm.read_sleb32(r) catch { _ => return false }
    } else if opcode == 0x42 {
      let _ = @wasm.read_sleb64(r) catch { _ => return false }
    } else if opcode == 0x43 {
      let _ = r.read_bytes(4) catch { _ => return false }
    } else if opcode == 0x44 {
      let _ = r.read_bytes(8) catch { _ => return false }
    } else if opcode == 0x23 {
      let index = gc_run_element_uleb32(r)
      if index < 0 {
        return false
      }
    } else if opcode == 0xD0 {
      if !gc_run_skip_element_s33(r) {
        return false
      }
    } else if opcode == 0xD2 {
      let index = gc_run_element_uleb32(r)
      if index < 0 {
        return false
      }
      values.push(index)
    } else {
      return false
    }
  }
  true
}

///|
/// 读取一个 limits（flags 单字节字面量与 min，flags 为 1 时再有 max），
/// 与模块解码器的 `read_table_limits` 使用同一结构。
fn gc_run_skip_table_limits(r : @wasm.Reader) -> Bool {
  let flags = r.read_byte() catch { _ => return false }
  let value = flags.to_int()
  if value != 0 && value != 1 {
    return false
  }
  if gc_run_element_uleb32(r) < 0 {
    return false
  }
  if value == 1 && gc_run_element_uleb32(r) < 0 {
    return false
  }
  true
}

///|
/// C91：扫描表节载荷，收集全部带初始化表达式的表中的 `ref.func` 索引。
/// 导入表没有初始化表达式，不在此列；不带初始化表达式的定义表只占
/// 表项。元素类型与 limits 的接受范围与元素段解析一致。
fn gc_run_table_ref_targets(m : @wasm.Module) -> GcRunTableRefTargets {
  let values : Array[Int32] = []
  for (id, bytes) in m.passthrough {
    if id == 4 {
      let r = @wasm.Reader::new(bytes)
      let count = gc_run_element_uleb32(r)
      if count < 0 {
        return { ok: false, values, }
      }
      let mut i = 0
      while i < count {
        // 表项结构与模块解码器的 `validate_tables` 相同：首字节为 0x40 时
        // 是带初始化表达式的表（0x40、保留字节 0x00、reftype、limits、
        // 初始化表达式），否则首字节本身就是 reftype。
        let has_init = match r.peek_byte() {
          Some(b) => b.to_int() == 0x40
          None => return { ok: false, values, }
        }
        if has_init {
          let _ = r.read_byte() catch { _ => return { ok: false, values, } }
          let reserved = r.read_byte() catch {
            _ => return { ok: false, values, }
          }
          if reserved.to_int() != 0 {
            return { ok: false, values, }
          }
        }
        if !gc_run_skip_element_reftype(r) {
          return { ok: false, values, }
        }
        if !gc_run_skip_table_limits(r) {
          return { ok: false, values, }
        }
        if has_init && !gc_run_table_init_targets(r, values) {
          return { ok: false, values, }
        }
        i = i + 1
      }
      if !r.at_end() {
        return { ok: false, values, }
      }
    }
  }
  { ok: true, values, }
}

///|
fn gc_run_function_entries_are_closed(m : @wasm.Module) -> Bool {
  let has_elements = gc_run_has_element_section(m)
  let accessible = gc_run_table_is_host_accessible(m)
  let element_entries = has_elements && (accessible || gc_run_table_reads(m))
  let table_entries = accessible || gc_run_table_reads(m)
  for body in m.codes {
    for ins in body.instrs {
      let op = ins.opcode
      if op == 0x11 || op == 0x13 || op == 0x14 || op == 0x15 || op == 0xD2 {
        return false
      }
    }
  }
  if !gc_run_global_ref_targets(m).ok {
    return false
  }
  if element_entries && !gc_run_element_targets(m).ok {
    return false
  }
  if table_entries && !gc_run_table_ref_targets(m).ok {
    return false
  }
  true
}

///|
/// C65：定义函数体是否可能执行的闭包。入口是全部函数导出（kind 0x00）与
/// start；C68 起，元素段存在且至少一张表被导出或导入时，元素段中的函数
/// 索引也是入口；C69 起，没有可访问表但函数体执行 `table.get` 时，元素段
/// 函数索引同样是入口；C70 起，定义全局初始化表达式中的 `ref.func` 目标
/// 也是入口（宿主可经导出的 funcref 全局或返回 funcref 的导出函数调用
/// 它们）；C91 起，表初始化表达式中的 `ref.func` 目标在同样的表可访问或
/// 被 `table.get` 读取的条件下也是入口，与元素段目标同等对待。从入口沿
/// 直接 `call`（0x10）与直接 `return_call`（0x12）的目标
/// 继续扩展。返回值按代码节下标（即定义函数下标减去导入函数数）排列；
/// `gc_run_function_entries_are_closed` 不成立时全部为 true，保持全函数
/// 扫描。未进入闭包的定义函数体不会执行，其 `global.set` 不阻止全局。
fn gc_run_reachable_functions(m : @wasm.Module) -> Array[Bool] {
  let imported = m.imported_func_count()
  let bodies = m.codes.length()
  let closed = gc_run_function_entries_are_closed(m)
  let reachable : Array[Bool] = []
  let mut i = 0
  while i < bodies {
    reachable.push(!closed)
    i = i + 1
  }
  if !closed {
    return reachable
  }
  let total = imported + bodies
  for e in m.exports {
    if e.kind == b'\x00' && e.index >= imported && e.index < total {
      reachable[e.index - imported] = true
    }
  }
  match m.start {
    Some(index) =>
      if index >= imported && index < total {
        reachable[index - imported] = true
      }
    None => ()
  }
  if gc_run_has_element_section(m) &&
    (gc_run_table_is_host_accessible(m) || gc_run_table_reads(m)) {
    let targets = gc_run_element_targets(m)
    for target in targets.values {
      if target >= imported && target < total {
        reachable[target - imported] = true
      }
    }
  }
  // C91：表初始化表达式放入定义表的函数引用与元素段目标同等对待。表被
  // 导出或导入时宿主持有该表，可以读取并调用该引用；私有表被 `table.get`
  // 读取时引用可能经 funcref 返回值或全局逃逸。
  if gc_run_table_is_host_accessible(m) || gc_run_table_reads(m) {
    let init_targets = gc_run_table_ref_targets(m)
    for target in init_targets.values {
      if target >= imported && target < total {
        reachable[target - imported] = true
      }
    }
  }
  let global_refs = gc_run_global_ref_targets(m)
  for target in global_refs.values {
    if target >= imported && target < total {
      reachable[target - imported] = true
    }
  }
  let mut changed = true
  while changed {
    changed = false
    let mut c = 0
    while c < bodies {
      if reachable[c] {
        for ins in m.codes[c].instrs {
          if ins.opcode == 0x10 || ins.opcode == 0x12 {
            match ins.imm {
              @wasm.Imm::Idx(target) =>
                if target >= imported &&
                  target < total &&
                  !reachable[target - imported] {
                  reachable[target - imported] = true
                  changed = true
                }
              _ => ()
            }
          }
        }
      }
      c = c + 1
    }
  }
  reachable
}

///|
/// 全局索引空间中不能按常量初始值使用的定义全局。C51 起，可变全局只要
/// 没有被任何函数体的 `global.set`（0x24）写入、也没有以全局导出
/// （kind 0x03）暴露给宿主，就仍是常量。C52 起，紧邻 `global.set` 之前的
/// 常量写入者若与初始化常量同值同类型，该写入不阻止全局；C53 起该写入者
/// 可以是折叠出同值的纯常量算术表达式；C54 起写入窗口的 `local.get` 叶子
/// 还可以读取同一直线段内最近一次 `local.set`/`local.tee` 写入的折叠值，
/// 或入口直线段内最早一次且全部写入同值的同类写入，C57 起写入窗口的
/// `global.get` 还可读取常量初始化的不可变定义全局。
/// C58 起，未被导出的定义可变全局先按初始化值假定为常量，再按最大不动点
/// 逐轮移除写入不能折叠回初始化值的条目：读取其他假定常量的可变全局可以
/// 继续成立，自引用与同值互引用在每一处写入都写回初始化值时保持常量；
/// 被移除的条目立即变为未知，后续轮次的写入判定据此失效。写入值不同或
/// 无法确认时仍阻止。C59 起写入扫描跳过函数体内确定不可达的指令（见
/// `gc_run_reachable_instrs`），C60 起字面常量条件的未执行 `if` 臂同样跳过，
/// C61 起字面非 0 条件的 `br_if` 之后的同层指令也跳过；C64 起条件窗口的
/// `global.get` 叶子可读取不可变、字面初始化定义全局的已知值（条件数组在
/// 不动点之前固定，不随可变全局的假定常量变化）；C65 起，入口闭包（全部
/// 函数导出、start 与直接调用闭包）之外的定义函数体的写入也不计入扫描，
/// 表、元素段、导入表、间接调用或 `ref.func` 存在时仍按全函数扫描；其余
/// 写入仍全部覆盖；导出项一律阻止；导入全局没有初始化表达式，由调用方
/// 直接记为未知。C72 起条件窗口的 `local.get` 还可读取本函数的入口常量
/// 局部（见 `gc_run_stable_local_values`）。C72 至 C80 条件数组按语法写入
/// 扫描排除被写过的可变全局；C81 起改为外层最大不动点：未被导出的常量
/// 初始化可变定义全局先以折叠初始常量进入条件数组，每轮用当前 blocked 集
/// 重建已知与条件数组并重算各函数体的可达图，内层写入不动点只增 blocked；
/// 条件收窄因而可以排除针对自身或其他假定常量全局的写入，任一收窄后仍
/// 可达的异值写入都会阻止该全局并在下一轮把它逐出条件数组，blocked 不再
/// 增长时得到的常量假设自洽。
fn gc_run_blocked_globals(
  graph : @wasm.GcTypeGraph,
  m : @wasm.Module,
) -> Array[Bool] {
  let total = m.imported_global_count() + m.globals.length()
  let blocked : Array[Bool] = []
  let mut i = 0
  while i < total {
    blocked.push(false)
    i = i + 1
  }
  for e in m.exports {
    if e.kind == b'\x03' && e.index >= 0 && e.index < total {
      blocked[e.index] = true
    }
  }
  let reachable_functions = gc_run_reachable_functions(m)
  let imported = m.imported_global_count()
  let constant_i64_results = gc_run_constant_i64_results(
    graph,
    m,
    m.imported_func_count(),
    m.codes.length(),
  )
  let calls = gc_run_call_context(graph, m)
  let mut changed = true
  while changed {
    changed = false
    let known_i32 : Array[Int64] = []
    let known_i64 : Array[Int64] = []
    let condition_i32 : Array[Int64] = []
    let condition_i64 : Array[Int64] = []
    let mut g = 0
    while g < total {
      known_i32.push(-1L)
      known_i64.push(-1L)
      condition_i32.push(-1L)
      condition_i64.push(-1L)
      g = g + 1
    }
    let mut d = 0
    while d < m.globals.length() {
      let entry = m.globals[d]
      let index = imported + d
      if entry.length() >= 2 && entry[1].to_int() == 0x00 {
        let i32_value = gc_run_global_entry_value(entry, false)
        let i64_value = gc_run_i64_global_entry_value(entry, false)
        known_i32[index] = i32_value
        known_i64[index] = i64_value
        condition_i32[index] = i32_value
        condition_i64[index] = i64_value
      } else if entry.length() >= 2 &&
        entry[1].to_int() == 0x01 &&
        index >= 0 &&
        index < blocked.length() &&
        !blocked[index] {
        known_i32[index] = gc_run_global_entry_value(entry, true)
        known_i64[index] = gc_run_i64_global_entry_value(entry, true)
        condition_i32[index] = known_i32[index]
        condition_i64[index] = known_i64[index]
      }
      d = d + 1
    }
    let reachable_codes : Array[Array[Bool]] = []
    let no_stable_i32 : Array[Int64] = []
    let no_stable_i64 : Array[Int64] = []
    let mut r = 0
    while r < m.codes.length() {
      let instrs = m.codes[r].instrs
      let param_count = gc_run_param_count(graph, m, r)
      let local_kinds = if param_count >= 0 {
        gc_run_local_kinds(graph, m, r)
      } else {
        []
      }
      let seed_param_count = if param_count >= 0 { param_count } else { 0 }
      let first_at = gc_run_first_control_index(instrs)
      let (entry_i32, entry_i64) = gc_run_entry_local_values(
        instrs, condition_i32, condition_i64, local_kinds, seed_param_count, constant_i64_results,
        calls,
      )
      let condition_reach = gc_run_reachable_instrs_at(
        instrs, no_stable_i32, no_stable_i64, condition_i32, condition_i64, first_at,
        entry_i32, entry_i64, constant_i64_results, calls,
      )
      let (stable_i32, stable_i64) = gc_run_stable_local_values(
        instrs, condition_i32, condition_i64, entry_i32, entry_i64, condition_reach,
        local_kinds, seed_param_count, constant_i64_results, calls,
      )
      reachable_codes.push(
        gc_run_reachable_instrs_at(
          instrs, stable_i32, stable_i64, condition_i32, condition_i64, first_at,
          entry_i32, entry_i64, constant_i64_results, calls,
        ),
      )
      r = r + 1
    }
    let mut round_changed = true
    while round_changed {
      round_changed = false
      let mut c = 0
      while c < m.codes.length() {
        let instrs = m.codes[c].instrs
        let reachable = reachable_codes[c]
        let body_reachable = c >= 0 &&
          c < reachable_functions.length() &&
          reachable_functions[c]
        let mut j = 0
        while j < instrs.length() {
          let ins = instrs[j]
          if body_reachable && ins.opcode == 0x24 && reachable[j] {
            match ins.imm {
              @wasm.Imm::Idx(value) =>
                if value >= imported && value < total && !blocked[value] {
                  let entry = m.globals[value - imported]
                  let mutable = entry.length() >= 2 && entry[1].to_int() == 0x01
                  if mutable {
                    let same = j > 0 &&
                      gc_run_global_write_keeps_constant(
                        instrs,
                        j - 1,
                        entry,
                        known_i32,
                        known_i64,
                        constant_i64_results,
                      )
                    if !same {
                      blocked[value] = true
                      known_i32[value] = -1L
                      known_i64[value] = -1L
                      changed = true
                      round_changed = true
                    }
                  }
                }
              _ => ()
            }
          }
          j = j + 1
        }
        c = c + 1
      }
    }
  }
  blocked
}
