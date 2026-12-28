///|
/// 四后端逐位一致黄金探针（Doc 10 §1 Layer 1）。
///
/// 内嵌一个已校验的 LFS-2 样例模块与策略，执行 govern + verify_v2 +
/// bound_v2，然后打印四个产物的 SHA-256。程序不读文件、不依赖时钟或
/// 随机数，因此 native / js / wasm-gc / wasm 四个后端必须逐字节相同。
const SAMPLE_HEX : String = "0061736d0100000001060160017f017f03030200000707010372756e00010ad001022c01017d2000b2430000c03f944300002040922201430000c8425d047f200041036c41076a05200041056b0b0ba00101037f2000100021024100210102400340200120004f0d0120014103702103200345047f200220016a052003410146047f2002200141026c6b052002200141056a6a0b0b2102200141057045047f200241036a05200241036b0b21022001410770410249047f20022001730520022001720b2102200141016a21010c000b0b2000b2430000003f94430000a03f9243000048425e047f200241016a0520020b0b002b046e616d65010c0200046c656166010372756e0216020001010174010400016e010169020361636303016d"

///|
const SAMPLE_POLICY : String = "{\"schema_version\":\"policy-v1\",\"fuel\":{\"enforcement\":\"strict\",\"start_fuel\":100000000,\"max_segment_cost\":1000},\"memory_quota\":{\"max_pages\":64,\"on_exceed\":\"trap_status\",\"enforce_static_initial\":true},\"table_quota\":{\"max_elems\":1024,\"on_exceed\":\"trap_status\"},\"stack_depth\":{\"mode\":\"unit_depth\",\"max_limit\":256,\"elide_leaf\":true},\"determinism\":{\"canonicalize_nan\":true,\"reject_nondet_imports\":true,\"reject_mutable_imported_globals\":true,\"forbid_floats\":false},\"capability\":{\"allow_modules\":[],\"deny_modules\":[],\"deny_patterns\":[],\"max_imported_functions\":1024,\"forbid_start_function\":false,\"forbid_mutable_imported_globals\":true},\"opt\":{\"coalesce\":true,\"max_coalesce_slack\":64,\"loop_consolidate\":true,\"leaf_stack_elision\":true,\"nan_lattice_elision\":true},\"trace\":{\"enabled\":false,\"mode\":\"digest\",\"include_edges\":true}}"

///|
fn hex_nibble(c : Int32) -> Int32 {
  if c >= 0x30 && c <= 0x39 {
    c - 0x30
  } else if c >= 0x61 && c <= 0x66 {
    c - 0x61 + 10
  } else {
    0
  }
}

///|
fn hex_decode(text : String) -> Bytes {
  let out : Array[Byte] = []
  let mut i = 0
  while i + 1 < text.length() {
    out.push(
      ((hex_nibble(text[i].to_int()) << 4) | hex_nibble(text[i + 1].to_int())).to_byte(),
    )
    i = i + 2
  }
  Bytes::from_array(out)
}

///|
fn sha_text(text : String) -> String {
  @cert.sha256_hex(@utf8.encode(text))
}

///|
fn main {
  let orig = hex_decode(SAMPLE_HEX)
  let policy = try @policy.parse_policy_json(SAMPLE_POLICY) catch {
    e => {
      println("FAIL policy " + e.describe())
      return
    }
  } noraise {
    p => p
  }
  let governed = try @liwenfuel.govern(orig, policy) catch {
    e => {
      println("FAIL govern " + e.describe())
      return
    }
  } noraise {
    r => r
  }
  let report = @liwenfuel.verify_v2(
    governed.bytes,
    policy,
    original=orig,
    witness=governed.witness,
  )
  if !report.ok {
    println("FAIL verify")
    return
  }
  let bound = try
    @liwenfuel.bound_v2(orig, "run", [
      @wcet.ParamConstraint::{ param_idx: 0, min: 0L, max: 1024L, },
    ])
  catch {
    _ => {
      println("FAIL bound")
      return
    }
  } noraise {
    r => r
  }
  let cert_json = @cert.encode_certificate_v2(governed.cert)
  let witness_json = @cert.encode_opt_witness(governed.witness)
  let bound_json = @wcet.encode_bound_v2_json(bound)
  println("governed_bytes " + @cert.sha256_hex(governed.bytes))
  println("cert_v2 " + sha_text(cert_json))
  println("opt_witness " + sha_text(witness_json))
  println("bound_v2 " + sha_text(bound_json))
}
