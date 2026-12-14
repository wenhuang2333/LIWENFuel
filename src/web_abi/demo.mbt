///|
/// 内置演示模块（Doc 08 §3.1 的 Studio v2 现场攻防样例）。
///
/// 四个模块都在本文件里用规范字节拼装，不依赖外部 `.wasm` 文件，
/// 因此浏览器核心可以独立发布；同样的模块也用于 JS ESM 冒烟测试。

///|
/// 一个十进制 ULEB32。
fn demo_uleb(out : Array[Byte], value : Int) -> Unit {
  let mut v = value
  let mut more = true
  while more {
    let b = v & 0x7F
    v = v >> 7
    if v == 0 {
      out.push(b.to_byte())
      more = false
    } else {
      out.push((b | 0x80).to_byte())
    }
  }
}

///|
/// 追加一个 section。
fn demo_section(out : Array[Byte], id : Int, payload : Array[Byte]) -> Unit {
  out.push(id.to_byte())
  demo_uleb(out, payload.length())
  for b in payload {
    out.push(b)
  }
}

///|
/// `Int` 数组转字节数组。
fn demo_ib(xs : Array[Int]) -> Array[Byte] {
  let out : Array[Byte] = []
  for x in xs {
    out.push(x.to_byte())
  }
  out
}

///|
/// 追加一段字节。
fn demo_push(out : Array[Byte], xs : Array[Byte]) -> Unit {
  for x in xs {
    out.push(x)
  }
}

///|
/// 一个函数类型条目。
fn demo_type(params : Array[Int], results : Array[Int]) -> Array[Byte] {
  let out : Array[Byte] = [0x60]
  out.push(params.length().to_byte())
  for p in params {
    out.push(p.to_byte())
  }
  out.push(results.length().to_byte())
  for r in results {
    out.push(r.to_byte())
  }
  out
}

///|
/// 一个函数体：局部变量类型 + 指令 + 末尾 `end`。
///
/// 每个局部类型编码为一个独立的声明组 `(count=1, type)`；局部声明组的
/// 数量是类型的个数，不是编码字节的长度。
fn demo_body(local_types : Array[Int], instrs : Array[Int]) -> Array[Byte] {
  let out : Array[Byte] = [local_types.length().to_byte()]
  for t in local_types {
    out.push(0x01)
    out.push(t.to_byte())
  }
  for b in demo_ib(instrs) {
    out.push(b)
  }
  out.push(0x0B)
  out
}

///|
/// 组装模块。`memory` 为真时追加 `min=1, max=16` 的线性内存。
fn demo_module(
  types : Array[Array[Byte]],
  func_types : Array[Int],
  memory : Bool,
  exports : Array[(String, Int)],
  bodies : Array[Array[Byte]],
) -> Bytes {
  let out : Array[Byte] = []
  demo_push(out, demo_ib([0x00, 0x61, 0x73, 0x6D, 0x01, 0x00, 0x00, 0x00]))
  // 类型节
  let tp : Array[Byte] = []
  demo_uleb(tp, types.length())
  for t in types {
    demo_push(tp, t)
  }
  demo_section(out, 0x01, tp)
  // 函数节
  let fp : Array[Byte] = []
  demo_uleb(fp, func_types.length())
  for t in func_types {
    demo_uleb(fp, t)
  }
  demo_section(out, 0x03, fp)
  // 内存节
  if memory {
    demo_section(out, 0x05, demo_ib([0x01, 0x01, 0x01, 0x10]))
  }
  // 导出节
  let ep : Array[Byte] = []
  demo_uleb(ep, exports.length())
  for (name, idx) in exports {
    demo_uleb(ep, name.length())
    for b in @utf8.encode(name).to_array() {
      ep.push(b)
    }
    ep.push(0x00)
    demo_uleb(ep, idx)
  }
  demo_section(out, 0x07, ep)
  // 代码节
  let cp : Array[Byte] = []
  demo_uleb(cp, bodies.length())
  for body in bodies {
    demo_uleb(cp, body.length())
    demo_push(cp, body)
  }
  demo_section(out, 0x0A, cp)
  Bytes::from_array(out)
}

///|
/// `sandbox_all`：分支 + 循环 + 浮点 + `memory.grow` + 递归。
///
/// 这个模块同时包含六种攻击需要的全部站点，供 Studio v2 一键演示。
fn demo_sandbox_all() -> Bytes {
  let func0 = demo_body(
    [0x7F],
    [
      // sum = 0
      0x41, 0x00, 0x21, 0x01,
      // block { loop { if (sum >= n) break; sum += 1 } }
      0x02, 0x40,
      0x03, 0x40,
      0x20, 0x01, 0x20, 0x00, 0x4E, 0x0D, 0x01,
      0x20, 0x01, 0x41, 0x01, 0x6A, 0x21, 0x01,
      0x0C, 0x00,
      0x0B, 0x0B,
      // 1.5f + 2.5f > 0f
      0x43, 0x00, 0x00, 0xC0, 0x3F,
      0x43, 0x00, 0x00, 0x20, 0x40,
      0x92,
      0x43, 0x00, 0x00, 0x00, 0x00,
      0x5E,
      0x04, 0x40,
      0x41, 0x01, 0x40, 0x00, 0x1A,
      0x0B,
      // recursion
      0x20, 0x00, 0x10, 0x01, 0x1A,
      // guest arithmetic
      0x20, 0x01, 0x20, 0x00, 0x6A,
    ],
  )
  let func1 = demo_body(
    [],
    [
      0x20, 0x00, 0x45,
      0x04, 0x7F,
      0x41, 0x00,
      0x05,
      0x20, 0x00, 0x41, 0x01, 0x6B, 0x10, 0x01,
      0x0B,
    ],
  )
  demo_module(
    [demo_type([0x7F], [0x7F])],
    [0, 0],
    true,
    [("run", 0)],
    [func0, func1],
  )
}

///|
/// `affine_loop`：`for (i = 0; i < n; i++)` 的标准仿射循环。
fn demo_affine_loop() -> Bytes {
  let body = demo_body(
    [0x7F],
    [
      0x41, 0x00, 0x21, 0x01,
      0x02, 0x40,
      0x03, 0x40,
      0x20, 0x01, 0x20, 0x00, 0x4F, 0x0D, 0x01,
      0x20, 0x01, 0x41, 0x01, 0x6A, 0x21, 0x01,
      0x0C, 0x00,
      0x0B, 0x0B,
      0x20, 0x01,
    ],
  )
  demo_module(
    [demo_type([0x7F], [0x7F])],
    [0],
    false,
    [("process", 0)],
    [body],
  )
}

///|
/// `tail_recursive`：`return_call` 自递归求和。
fn demo_tail_recursive() -> Bytes {
  let body = demo_body(
    [],
    [
      0x20, 0x00, 0x45,
      0x04, 0x7F,
      0x20, 0x01,
      0x05,
      0x20, 0x00, 0x41, 0x01, 0x6B,
      0x20, 0x01, 0x20, 0x00, 0x6A,
      0x12, 0x00,
      0x0B,
    ],
  )
  demo_module(
    [demo_type([0x7F, 0x7F], [0x7F])],
    [0],
    false,
    [("sum", 0)],
    [body],
  )
}

///|
/// `branch_loop_opt`：仿射循环内多分支 `if-else` + 纯叶函数 + 浮点比较，
/// 用于 Studio v2 的 Opt Waterfall 视图展示真实的 `opt-v1` 收益。
///
/// 模块由 WAT 经 `wasm-tools parse` 编译后以 Base64 内嵌，字节与
/// `temp/phase7/variant_g.wasm`（WAT 源同目录）逐字节一致：
///
/// ```wat
/// (func $leaf (param i32) (result i32)
///   local.get 0
///   f32.convert_i32_s
///   f32.const 1.5
///   f32.mul
///   f32.const 2.5
///   f32.add            ;; 结果被下面的 f32.lt 消费 -> elided_nan_sites
///   local.tee $t
///   f32.const 100.0
///   f32.lt
///   if (result i32) ... else ... end)
/// (func $run (export "run") (param $n i32) (result i32)
///   ;; call $leaf 一次（循环外，保持循环体无调用）
///   ;; block loop { if i >= n br_if 1; 多分支 if-else; i += 1; br 0 }
///   ;; 循环外再做一段由 f32.gt 消费的浮点算术)
/// ```
///
/// 该形状让 `opt-v1` 同时命中三件事：循环体检查点合并、叶函数栈消除、
/// NaN 格消除，因此 `opt_charge_points` 相对 `orig_charge_points` 显著下降。
fn demo_branch_loop_opt() -> Bytes {
  match base64_decode(
    "AGFzbQEAAAABBgFgAX8BfwMDAgAABwcBA3J1bgABCtABAiwBAX0gALJDAADAP5RDAAAgQJIiAUMAAMhCXQR/IABBA2xBB2oFIABBBWsLC6ABAQN/IAAQACECQQAhAQJAA0AgASAATw0BIAFBA3AhAyADRQR/IAIgAWoFIANBAUYEfyACIAFBAmxrBSACIAFBBWpqCwshAiABQQVwRQR/IAJBA2oFIAJBA2sLIQIgAUEHcEECSQR/IAIgAXMFIAIgAXILIQIgAUEBaiEBDAALCyAAskMAAAA/lEMAAKA/kkMAAEhCXgR/IAJBAWoFIAILCwArBG5hbWUBDAIABGxlYWYBA3J1bgIWAgABAQF0AQQAAW4BAWkCA2FjYwMBbQ==",
  ) {
    Some(b) => b
    None => b""
  }
}

///|
/// `branch_loop_opt` 的策略：在 LFS-2 默认维度上把合并松弛放宽到 64，
/// 使循环体合并区域（最长路径 67）的 `max - min = 62` 落在界内。
fn demo_branch_loop_policy_json() -> String {
  "{\"schema_version\":\"policy-v1\",\"fuel\":{\"enforcement\":\"strict\",\"start_fuel\":1000000,\"max_segment_cost\":1000},\"memory_quota\":{\"max_pages\":64,\"on_exceed\":\"trap_status\",\"enforce_static_initial\":true},\"table_quota\":{\"max_elems\":1024,\"on_exceed\":\"trap_status\"},\"stack_depth\":{\"mode\":\"unit_depth\",\"max_limit\":256,\"elide_leaf\":true},\"determinism\":{\"canonicalize_nan\":true,\"reject_nondet_imports\":true,\"reject_mutable_imported_globals\":true,\"forbid_floats\":false},\"capability\":{\"allow_modules\":[],\"deny_modules\":[],\"deny_patterns\":[],\"max_imported_functions\":1024,\"forbid_start_function\":false,\"forbid_mutable_imported_globals\":true},\"opt\":{\"coalesce\":true,\"max_coalesce_slack\":64,\"loop_consolidate\":true,\"leaf_stack_elision\":true,\"nan_lattice_elision\":true},\"trace\":{\"enabled\":false,\"mode\":\"digest\",\"include_edges\":true}}"
}

///|
/// 演示用策略：Fuel + 内存/表配额 + 栈深 + NaN 净化 + 能力门禁，
/// 关闭优化以确保六种攻击的站点都保留在客体函数体中。
fn demo_sandbox_policy_json() -> String {
  "{\"schema_version\":\"policy-v1\",\"fuel\":{\"enforcement\":\"strict\",\"start_fuel\":1000000,\"max_segment_cost\":8},\"memory_quota\":{\"max_pages\":64,\"on_exceed\":\"trap_status\",\"enforce_static_initial\":true},\"table_quota\":{\"max_elems\":1024,\"on_exceed\":\"trap_status\"},\"stack_depth\":{\"mode\":\"unit_depth\",\"max_limit\":256,\"elide_leaf\":false},\"determinism\":{\"canonicalize_nan\":true,\"reject_nondet_imports\":true,\"reject_mutable_imported_globals\":true,\"forbid_floats\":false},\"capability\":{\"allow_modules\":[],\"deny_modules\":[],\"deny_patterns\":[],\"max_imported_functions\":1024,\"forbid_start_function\":false,\"forbid_mutable_imported_globals\":true},\"opt\":null,\"trace\":{\"enabled\":false,\"mode\":\"digest\",\"include_edges\":true}}"
}

///|
/// 演示用默认策略（优化全开）。
fn demo_opt_policy_json() -> String {
  "{\"schema_version\":\"policy-v1\",\"fuel\":{\"enforcement\":\"strict\",\"start_fuel\":1000000,\"max_segment_cost\":8},\"memory_quota\":{\"max_pages\":64,\"on_exceed\":\"trap_status\",\"enforce_static_initial\":true},\"table_quota\":{\"max_elems\":1024,\"on_exceed\":\"trap_status\"},\"stack_depth\":{\"mode\":\"unit_depth\",\"max_limit\":256,\"elide_leaf\":true},\"determinism\":{\"canonicalize_nan\":true,\"reject_nondet_imports\":true,\"reject_mutable_imported_globals\":true,\"forbid_floats\":false},\"capability\":{\"allow_modules\":[],\"deny_modules\":[],\"deny_patterns\":[],\"max_imported_functions\":1024,\"forbid_start_function\":false,\"forbid_mutable_imported_globals\":true},\"opt\":{\"coalesce\":true,\"max_coalesce_slack\":16,\"loop_consolidate\":true,\"leaf_stack_elision\":true,\"nan_lattice_elision\":true},\"trace\":{\"enabled\":false,\"mode\":\"digest\",\"include_edges\":true}}"
}

///|
/// 返回四个内置演示模块的 JSON 数组。
///
/// 每个元素：`{ id, title, description, wasm_base64, policy_json }`。
#export_name("web_demo_samples")
pub fn web_demo_samples() -> String {
  let b = StringBuilder()
  b.write_string("[")
  b.write_string("{\"id\":\"sandbox_all\"")
  b.write_string(
    ",\"title\":" + json_quote("Sandbox All"),
  )
  b.write_string(
    ",\"description\":" +
    json_quote("分支 + 循环 + 浮点 + memory.grow + 递归；六种攻击的站点全部保留"),
  )
  b.write_string(
    ",\"wasm_base64\":" + json_quote(base64_encode(demo_sandbox_all())),
  )
  b.write_string(
    ",\"policy_json\":" + json_quote(demo_sandbox_policy_json()) + "}",
  )
  b.write_string(",{\"id\":\"affine_loop\"")
  b.write_string(",\"title\":" + json_quote("Affine Loop"))
  b.write_string(
    ",\"description\":" +
    json_quote("标准仿射计数循环，用于 bound-v2 的参数化上界"),
  )
  b.write_string(
    ",\"wasm_base64\":" + json_quote(base64_encode(demo_affine_loop())),
  )
  b.write_string(",\"policy_json\":" + json_quote(demo_opt_policy_json()) + "}")
  b.write_string(",{\"id\":\"tail_recursive\"")
  b.write_string(",\"title\":" + json_quote("Tail Recursive"))
  b.write_string(
    ",\"description\":" +
    json_quote("return_call 自递归，演示尾调用栈守卫与优化合并"),
  )
  b.write_string(
    ",\"wasm_base64\":" + json_quote(base64_encode(demo_tail_recursive())),
  )
  b.write_string(",\"policy_json\":" + json_quote(demo_opt_policy_json()) + "}")
  b.write_string(",{\"id\":\"branch_loop_opt\"")
  b.write_string(",\"title\":" + json_quote("Branch Loop Opt"))
  b.write_string(
    ",\"description\":" +
    json_quote("仿射循环内多分支 if-else + 纯叶函数 + 浮点比较；opt-v1 合并循环体、消除叶栈守卫与 NaN 规范化"),
  )
  b.write_string(
    ",\"wasm_base64\":" + json_quote(base64_encode(demo_branch_loop_opt())),
  )
  b.write_string(
    ",\"policy_json\":" + json_quote(demo_branch_loop_policy_json()) + "}")
  b.write_string("]")
  b.to_string()
}
