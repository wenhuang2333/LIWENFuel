///|
test "has_shared_memory distinguishes malformed memory section from shared memory" {
  let truncated_mod : @wasm.Module = {
    types: [],
    imports: [],
    funcs: [],
    globals: [],
    exports: [],
    start: None,
    codes: [],
    passthrough: [(@wasm.SEC_MEMORY, b"\x01")],
    customs: [],
  }
  match has_shared_memory(truncated_mod) {
    SharedMemCheck::Malformed(msg) => assert_true(msg.contains("truncated"))
    SharedMemCheck::HasShared =>
      abort("malformed memory section must not be mislabeled as shared memory")
    SharedMemCheck::NoShared =>
      abort("malformed memory section must fail closed")
  }
  let shared_mod : @wasm.Module = {
    types: [],
    imports: [],
    funcs: [],
    globals: [],
    exports: [],
    start: None,
    codes: [],
    passthrough: [(@wasm.SEC_MEMORY, b"\x01\x03\x01\x02")],
    customs: [],
  }
  match has_shared_memory(shared_mod) {
    SharedMemCheck::HasShared => ()
    _ => abort("expected HasShared for flags=3 memory section")
  }
}
