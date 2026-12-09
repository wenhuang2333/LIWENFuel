///|
/// Phase B 解码回归：真实 MoonBit wasm-gc 产物在 `gc-restricted-2`
/// 的解码路径下逐字节往返，默认路径仍按 Phase A 拒绝。
///
/// 文件不存在时跳过并写出原因；不把跳过写成通过。
test "gc-restricted-2 decodes probe and re-encodes byte-exactly" {
  let path = "examples/moonbit_gc/probe.wasm"
  let bytes = try @fs.read_file_to_bytes(path) catch {
    _ => {
      println("skipped: " + path + " missing")
      return
    }
  } noraise {
    value => value
  }
  let m = @wasm.decode_module_gc_v2(bytes)
  assert_eq(@wasm.encode_module(m), bytes)
  assert_eq(m.type_index_count(), 22)
  assert_eq(m.codes.length(), 17)
  let mut gc_instrs = 0
  for body in m.codes {
    for instr in body.instrs {
      if instr.opcode >= 0xFB00 && instr.opcode <= 0xFB1E {
        gc_instrs = gc_instrs + 1
      }
    }
  }
  assert_eq(gc_instrs, 36)
  // 默认解码器仍停在类型节第一个 GC 类型形式。
  let rejected = try @wasm.decode_module(bytes) catch {
    @wasm.LfError::Unsupported(_, offset) => offset
    _ => -1
  } noraise {
    _ => -2
  }
  assert_eq(rejected, 11)
}
