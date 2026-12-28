///|
/// Pass 1：导入能力静态门禁（Doc 03 §2.4）。
///
/// 本 Pass **只读**：不修改模块、不追加任何索引，只在插桩前做 fail-closed
/// 审计。审计摘要写入 `capability_digest`，供 `cert-v2` 与 `src/verify_v2`
/// 独立复核。
///
/// 默认非确定性导入模式来自 Doc 03 §2.4：时钟、随机数、环境变量、参数、
/// 轮询、socket 与 `fd_write` 侧信道。`reject_nondet_imports` 打开时这些
/// 模式一律拒绝；`deny_patterns` 是用户追加的同一套匹配规则。

///|
/// 默认非确定性导入模式。
///
/// 匹配规则：模式可带一个尾部 `*` 表示前缀匹配；否则对 `module`、
/// `field`、`module::field` 三者做精确或前缀匹配。
pub fn default_nondet_import_patterns() -> Array[String] {
  [
    "clock_time_get", "clock_res_get", "random_get", "environ_get", "environ_sizes_get",
    "args_get", "args_sizes_get", "poll_oneoff", "sock_*", "fd_write", "fd_read",
    "path_open", "proc_exit", "wasi:random/*", "wasi:clocks/*",
  ]
}

///|
/// 一个导入项的审计事实。
pub(all) struct CapabilityAuditResult {
  /// 导入函数数量
  imported_functions : Int32
  /// 导入全局数量
  imported_globals : Int32
  /// 导入内存数量
  imported_memories : Int32
  /// 导入表数量
  imported_tables : Int32
  /// 是否存在 start 函数
  has_start : Bool
  /// 是否含任何浮点相关指令
  has_floats : Bool
  /// 规范化导入摘要行（顺序与导入节一致）
  imports : Array[String]
  /// 摘要的 SHA-256
  capability_digest : String
}

///|
/// 导入种类名。
fn import_kind_name(kind : Byte) -> String {
  match kind.to_int() {
    0x00 => "func"
    0x01 => "table"
    0x02 => "memory"
    0x03 => "global"
    0x04 => "tag"
    _ => "unknown"
  }
}

///|
/// 导入全局是否为可变（描述符为 `valtype mutability`）。
fn imported_global_is_mutable(imp : @wasm.Import) -> Bool {
  imp.kind == 0x03 &&
  imp.desc.length() >= 2 &&
  imp.desc[imp.desc.length() - 1].to_int() == 0x01
}

///|
/// 线性通配符匹配（`*` 匹配任意长度子串）。
fn wildcard_match(pattern : String, text : String) -> Bool {
  let plen = pattern.length()
  let tlen = text.length()
  let mut pi = 0
  let mut ti = 0
  let mut star_idx = -1
  let mut match_idx = 0
  while ti < tlen {
    if pi < plen && pattern[pi] == text[ti] {
      pi = pi + 1
      ti = ti + 1
    } else if pi < plen && pattern[pi] == '*' {
      star_idx = pi
      match_idx = ti
      pi = pi + 1
    } else if star_idx != -1 {
      pi = star_idx + 1
      match_idx = match_idx + 1
      ti = match_idx
    } else {
      return false
    }
  }
  while pi < plen && pattern[pi] == '*' {
    pi = pi + 1
  }
  pi == plen
}

///|
/// 模式匹配：无 `*` 时做精确匹配，含 `*` 时做完整通配匹配。
fn pattern_matches(
  pattern : String,
  module_name : String,
  field_name : String,
) -> Bool {
  if pattern.length() == 0 {
    return false
  }
  let hay = module_name + "::" + field_name
  if pattern.contains("*") {
    wildcard_match(pattern, module_name) ||
    wildcard_match(pattern, field_name) ||
    wildcard_match(pattern, hay)
  } else {
    module_name == pattern || field_name == pattern || hay == pattern
  }
}

///|
/// 判断一个导入是否命中给定模式集合。
fn hits_patterns(
  patterns : Array[String],
  module_name : String,
  field_name : String,
) -> Bool {
  for p in patterns {
    if pattern_matches(p, module_name, field_name) {
      return true
    }
  }
  false
}

///|
/// Pass 1 入口。任何违规都抛 `PolicyError`，绝不放行。
pub fn audit_capability(
  mod : @wasm.Module,
  cap : @cost.CapabilityPolicy?,
  det : @cost.DeterminismPolicy?,
) -> CapabilityAuditResult raise PolicyError {
  let mut imported_functions = 0
  let mut imported_globals = 0
  let mut imported_memories = 0
  let mut imported_tables = 0
  let mut has_floats = false
  let imports : Array[String] = []
  for imp in mod.imports {
    match imp.kind.to_int() {
      0x00 => imported_functions = imported_functions + 1
      0x01 => imported_tables = imported_tables + 1
      0x02 => imported_memories = imported_memories + 1
      0x03 => imported_globals = imported_globals + 1
      _ => ()
    }
    imports.push(
      import_kind_name(imp.kind) +
      "|" +
      imp.module_name +
      "::" +
      imp.field_name +
      "|" +
      @cert.to_hex(imp.desc),
    )
    let qual = imp.module_name + "::" + imp.field_name
    let allow_denied = match cap {
      Some(c) =>
        if c.allow_modules.length() > 0 &&
          !c.allow_modules.contains(imp.module_name) {
          true
        } else {
          false
        }
      None => false
    }
    if allow_denied {
      raise PolicyError::CapabilityDenied(
        "import module '" + imp.module_name + "' is not in allow_modules",
      )
    }
    match cap {
      Some(c) =>
        if c.deny_modules.contains(imp.module_name) {
          raise PolicyError::CapabilityDenied(
            "import module '" + imp.module_name + "' is denied",
          )
        }
      None => ()
    }
    match cap {
      Some(c) =>
        if hits_patterns(c.deny_patterns, imp.module_name, imp.field_name) {
          raise PolicyError::CapabilityDenied(
            "import '" + qual + "' matches deny_patterns",
          )
        }
      None => ()
    }
    match det {
      Some(d) =>
        if d.reject_nondet_imports &&
          hits_patterns(
            default_nondet_import_patterns(),
            imp.module_name,
            imp.field_name,
          ) {
          raise PolicyError::CapabilityDenied(
            "non-deterministic import '" + qual + "' rejected",
          )
        }
      None => ()
    }
  }
  match cap {
    Some(c) =>
      if c.max_imported_functions >= 0 &&
        imported_functions > c.max_imported_functions {
        raise PolicyError::CapabilityDenied(
          "imported functions " +
          imported_functions.to_string() +
          " exceed max_imported_functions " +
          c.max_imported_functions.to_string(),
        )
      }
    None => ()
  }
  match cap {
    Some(c) =>
      if c.forbid_start_function {
        match mod.start {
          Some(_) =>
            raise PolicyError::CapabilityDenied("start function is forbidden")
          None => ()
        }
      }
    None => ()
  }
  let forbid_mutable = (match cap {
      Some(c) => c.forbid_mutable_imported_globals
      None => false
    }) ||
    (match det {
      Some(d) => d.reject_mutable_imported_globals
      None => false
    })
  if forbid_mutable {
    for imp in mod.imports {
      if imported_global_is_mutable(imp) {
        raise PolicyError::CapabilityDenied(
          "mutable imported global '" +
          imp.module_name +
          "::" +
          imp.field_name +
          "' is forbidden",
        )
      }
    }
  }
  match det {
    Some(d) =>
      if d.forbid_floats {
        let mut fi = 0
        for body in mod.codes {
          for ins in body.instrs {
            if @wasm.is_float_opcode(ins.opcode) {
              has_floats = true
              raise PolicyError::FloatForbidden(
                "float opcode " + ins.name + " in function " + fi.to_string(),
              )
            }
          }
          fi = fi + 1
        }
      }
    None => ()
  }
  let summary = capability_summary(
    imports,
    imported_functions,
    imported_globals,
    imported_memories,
    imported_tables,
    mod.start,
    has_floats,
  )
  {
    imported_functions,
    imported_globals,
    imported_memories,
    imported_tables,
    has_start: match mod.start {
      Some(_) => true
      None => false
    },
    has_floats,
    imports,
    capability_digest: @cert.sha256_hex(@utf8.encode(summary)),
  }
}

///|
/// 规范导入摘要：逐行、无排序歧义，供 `capability_digest` 使用。
fn capability_summary(
  imports : Array[String],
  imported_functions : Int32,
  imported_globals : Int32,
  imported_memories : Int32,
  imported_tables : Int32,
  start : Int32?,
  has_floats : Bool,
) -> String {
  let b = StringBuilder()
  b.write_string("capability-v1\n")
  for line in imports {
    b.write_string("import|" + line + "\n")
  }
  b.write_string("count|func|" + imported_functions.to_string() + "\n")
  b.write_string("count|global|" + imported_globals.to_string() + "\n")
  b.write_string("count|memory|" + imported_memories.to_string() + "\n")
  b.write_string("count|table|" + imported_tables.to_string() + "\n")
  b.write_string(
    "has_start|" + (if start is Some(_) { "1" } else { "0" }) + "\n",
  )
  b.write_string("has_floats|" + (if has_floats { "1" } else { "0" }) + "\n")
  b.to_string()
}
