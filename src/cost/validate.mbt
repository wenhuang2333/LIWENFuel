///|
/// 成本表合法性检查（LFS-1 §4.5 的 CT-1、CT-2、CT-3）与完备性检查（FR-03）。
///
/// - **CT-1** `br`、`br_if`、`br_table`、`call`、`call_indirect`、`return_call*`
///   的成本必须 ≥ 1，否则 T-Halt 不成立。
/// - **CT-2** 成本为非负整数且 ≤ 2^20。
/// - **CT-3** 动态公式在 i64 内不溢出。
/// - **完备性** 每个可解码操作码都有成本。
///
/// 检查失败抛 LF-E004。
pub fn validate_cost_model(m : CostModel) -> Unit raise @wasm.LfError {
  // 完备性：每个可解码操作码都必须有成本
  for info in @wasm.op_table() {
    match m.static_cost(info.opcode) {
      None => raise @wasm.LfError::CostModel("missing cost for " + info.name)
      Some(c) => {
        // CT-2：非负且不超过 2^20
        if c < 0 || c > 1048576 {
          raise @wasm.LfError::CostModel("cost out of range for " + info.name)
        }
        // CT-1：控制转移类指令成本至少为 1
        if is_ct1_opcode(info.opcode) && c < 1 {
          raise @wasm.LfError::CostModel("CT-1 violated for " + info.name)
        }
      }
    }
  }
  // CT-2：导入调用权重
  if m.import_call_cost < 0 || m.import_call_cost > 1048576 {
    raise @wasm.LfError::CostModel("import call cost out of range")
  }
  // CT-1：导入调用权重也必须 ≥ 1
  if m.import_call_cost < 1 {
    raise @wasm.LfError::CostModel("CT-1 violated for import call")
  }
  // CT-3：动态公式不得在 i64 内溢出
  // 最大 Δ 是 2^32-1 页，8192×(2^32-1)+200 远小于 2^63
  let max_delta = 4294967295L
  let grow_cost = dynamic_cost(0x40, max_delta)
  if grow_cost < 0L {
    raise @wasm.LfError::CostModel("CT-3 violated for memory.grow")
  }
  // 最大字节数同样取 u32 上界
  let bulk_cost = dynamic_cost(0xFC0B, max_delta)
  if bulk_cost < 0L {
    raise @wasm.LfError::CostModel("CT-3 violated for memory.fill")
  }
}

///|
/// CT-1 适用的操作码：控制转移类。
fn is_ct1_opcode(opcode : Int32) -> Bool {
  match opcode {
    0x0C => true // br
    0x0D => true // br_if
    0x0E => true // br_table
    0x10 => true // call
    0x11 => true // call_indirect
    0x12 => true // return_call
    0x13 => true // return_call_indirect
    0x14 => true // call_ref
    0x15 => true // return_call_ref
    0xD5 => true // br_on_null
    0xD6 => true // br_on_non_null
    _ => false
  }
}

///|
/// 成本表的规范化编码（LFS-1 §4.5）。
///
/// 规范：操作码升序、键值定长。每条为 4 字节大端操作码 + 4 字节大端成本，
/// 再接 4 字节大端的导入调用权重，最后接模型名的 UTF-8 字节。
pub fn canonical_encoding(m : CostModel) -> Bytes {
  let out = []
  let mut opcode = 0
  while opcode < 0x10000 {
    match m.static_cost(opcode) {
      Some(c) => {
        out.push(((opcode >> 24) & 0xFF).to_byte())
        out.push(((opcode >> 16) & 0xFF).to_byte())
        out.push(((opcode >> 8) & 0xFF).to_byte())
        out.push((opcode & 0xFF).to_byte())
        out.push(((c >> 24) & 0xFF).to_byte())
        out.push(((c >> 16) & 0xFF).to_byte())
        out.push(((c >> 8) & 0xFF).to_byte())
        out.push((c & 0xFF).to_byte())
      }
      None => ()
    }
    opcode = opcode + 1
  }
  let ic = m.import_call_cost
  out.push(((ic >> 24) & 0xFF).to_byte())
  out.push(((ic >> 16) & 0xFF).to_byte())
  out.push(((ic >> 8) & 0xFF).to_byte())
  out.push((ic & 0xFF).to_byte())
  for b in @utf8.encode(m.name).to_array() {
    out.push(b)
  }
  Bytes::from_array(out)
}

///|
/// 成本表的 `rule_id`：规范化编码的 SHA-256 前 16 个十六进制字符（LFS-1 §4.5）。
///
/// 同一张表得到同一 `rule_id`；`rule_id` 变化即视为不同的计量口径。
/// `rule_id` 只用于展示；绑定与比对使用完整的 `rule_sha256`。
pub fn rule_id(m : CostModel) -> String {
  let hex = rule_sha256(m)
  hex[0:16].to_owned()
}

///|
/// 成本表规范化编码的完整 SHA-256（64 个十六进制字符）。
///
/// 证书、`conform` 与验证器用它绑定“完整规则摘要”；短 `rule_id` 仅是它的前缀。
pub fn rule_sha256(m : CostModel) -> String {
  @cert.sha256_hex(canonical_encoding(m))
}
