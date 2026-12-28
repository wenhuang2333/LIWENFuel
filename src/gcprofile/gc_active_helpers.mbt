///|
/// 活跃 `gcprofile` 主包复用的少量读取与能力检查辅助函数。
///
/// 这些函数原先与 `gc-restricted-1` 的报告读取器放在同一文件；主包瘦身到
/// `gc-restricted-2` 后仍被 `gcreceipt` 与 `gcinst` 使用，因此保留在这里。
/// 完整的历史读取器在 `src/gcprofile_legacy`。

///|
/// 校验 JSON 对象恰好包含给定键集。
fn planr_require_keys(
  fields : Map[String, Json],
  keys : Array[String],
  what : String,
) -> Unit raise @wasm.LfError {
  if fields.length() != keys.length() {
    raise @wasm.LfError::Malformed(
      what +
      " has " +
      fields.length().to_string() +
      " fields, expected " +
      keys.length().to_string(),
      -1,
    )
  }
  for key in keys {
    if !fields.contains(key) {
      raise @wasm.LfError::Malformed(what + " is missing " + key, -1)
    }
  }
}

///|
/// 取必填字段。
fn planr_field(
  fields : Map[String, Json],
  key : String,
  what : String,
) -> Json raise @wasm.LfError {
  match fields.get(key) {
    Some(value) => value
    None => raise @wasm.LfError::Malformed(what + " is missing " + key, -1)
  }
}

///|
/// 取布尔字段。
fn planr_bool(
  fields : Map[String, Json],
  key : String,
  what : String,
) -> Bool raise @wasm.LfError {
  match planr_field(fields, key, what) {
    True => true
    False => false
    _ =>
      raise @wasm.LfError::Malformed(
        what + "." + key + " must be a boolean",
        -1,
      )
  }
}

///|
/// 拒绝 `gc-restricted-1` 不支持的 GC 指令与堆类型。
fn gc_v1_require_supported_use(
  item : @wasm.GcInstrUse,
) -> Unit raise @wasm.LfError {
  if item.subopcode < 0x14 || item.subopcode > 0x17 {
    raise @wasm.LfError::Unsupported(
      "GC instruction outside gc-restricted-1: " + item.name,
      item.offset,
    )
  }
  for imm in item.immediates {
    if imm.kind == "heaptype" && imm.value != "func" && imm.value != "extern" {
      raise @wasm.LfError::Unsupported(
        "GC heap type outside gc-restricted-1: " + imm.value,
        imm.offset,
      )
    }
  }
}
