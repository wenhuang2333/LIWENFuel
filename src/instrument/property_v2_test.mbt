///|
/// LFS-2 形式化属性测试（Doc 10 §3，Property 1 & 2 的纯核部分）。
///
/// 生成器是确定性的 32 位 xorshift PRNG：同一 seed 在 `native` / `js` /
/// `wasm-gc` / `wasm` 上给出完全相同的模块字节，因此这些断言在四个后端
/// 上跑的是同一批样本（不是四个后端各跑一批不同的随机模块）。
///
/// 生成的结构刻意覆盖：
/// - 多函数（直接调用，仅指向更高索引，调用图无环）；
/// - `block` / `if` / `loop` / `br_if` 嵌套；
/// - f32 / f64 算术与由浮点比较消费的结果（NaN 格消除候选）；
/// - `memory.grow`（触发动态成本与内存守卫）。
///
/// 每次抽样都执行 `govern` 后 `verify_v2(original, witness)`，验证：
/// `ok == true` 且 `erased_sha256 == sha256(M0)`（Property 1）；
/// 同时检查优化前后计费点单调性（Property 2 的静态部分）。

///|
/// 确定性 32 位 xorshift PRNG。
struct Pv2Rng {
  mut state : UInt32
}

///|
fn pv2_rng(seed : Int32) -> Pv2Rng {
  let s = (seed.reinterpret_as_uint() * 2654435761U) | 1U
  { state: if s == 0U { 0x9E3779B9U } else { s }, }
}

///|
fn Pv2Rng::next(self : Pv2Rng) -> UInt32 {
  let mut x = self.state
  x = x ^ (x << 13)
  x = x ^ (x >> 17)
  x = x ^ (x << 5)
  self.state = x
  x
}

///|
/// `[0, n)` 上的均匀整数。
fn Pv2Rng::below(self : Pv2Rng, n : Int32) -> Int32 {
  if n <= 0 {
    0
  } else {
    (self.next() % n.reinterpret_as_uint()).reinterpret_as_int()
  }
}

///|
fn Pv2Rng::chance(self : Pv2Rng, percent : Int32) -> Bool {
  self.below(100) < percent
}

///|
/// 构造一条无立即数指令。
fn pv2_op(op : Int32) -> @wasm.Instr {
  { opcode: op, name: @wasm.opcode_name(op), imm: @wasm.Imm::None, offset: -1, }
}

///|
/// 构造一条带 i32 立即数的指令。
fn pv2_i32(v : Int32) -> @wasm.Instr {
  { opcode: 0x41, name: "i32.const", imm: @wasm.Imm::I32(v), offset: -1, }
}

///|
/// 构造一条带 f32 原始位模式的指令。
fn pv2_f32(bits : Int32) -> @wasm.Instr {
  {
    opcode: 0x43,
    name: "f32.const",
    imm: @wasm.Imm::F32Bits(bits),
    offset: -1,
  }
}

///|
/// 构造一条带 f64 原始位模式的指令。
fn pv2_f64(bits : Int64) -> @wasm.Instr {
  {
    opcode: 0x44,
    name: "f64.const",
    imm: @wasm.Imm::F64Bits(bits),
    offset: -1,
  }
}

///|
/// 构造一条带索引立即数的指令。
fn pv2_idx(op : Int32, i : Int32) -> @wasm.Instr {
  {
    opcode: op,
    name: @wasm.opcode_name(op),
    imm: @wasm.Imm::Idx(i),
    offset: -1,
  }
}

///|
fn pv2_block(op : Int32, kind : Int32) -> @wasm.Instr {
  {
    opcode: op,
    name: @wasm.opcode_name(op),
    imm: @wasm.Imm::BlockType(kind.to_byte()),
    offset: -1,
  }
}

///|
/// 追加一条栈中性语句。`next_func` 为可调用的更高索引函数；
/// `-1` 表示本函数不能发起调用。
fn pv2_statement(
  rng : Pv2Rng,
  out : Array[@wasm.Instr],
  next_func : Int32,
) -> Unit {
  match rng.below(9) {
    0 => {
      // acc += i
      out.push(pv2_idx(0x20, 1))
      out.push(pv2_idx(0x20, 2))
      out.push(pv2_op(0x6A))
      out.push(pv2_idx(0x21, 1))
    }
    1 => {
      // acc ^= k
      out.push(pv2_idx(0x20, 1))
      out.push(pv2_i32(rng.below(64)))
      out.push(pv2_op(0x73))
      out.push(pv2_idx(0x21, 1))
    }
    2 => {
      // f32 算术 + 比较（比较消费结果 -> NaN 格消除候选）
      out.push(pv2_f32(0x3FC00000 | rng.below(16))) // 1.5 + small
      out.push(pv2_f32(0x40000000))
      out.push(pv2_op(0x92)) // f32.add
      out.push(pv2_f32(0x42C80000)) // 100.0
      out.push(pv2_op(0x5E)) // f32.ge
      out.push(pv2_op(0x1A)) // drop
    }
    3 => {
      // f64 除法 + 比较
      out.push(pv2_f64(0x3FF0000000000000L))
      out.push(pv2_f64(0x4000000000000000L))
      out.push(pv2_op(0xA3)) // f64.div
      out.push(pv2_f64(0x3FE0000000000000L))
      out.push(pv2_op(0x64)) // f64.gt
      out.push(pv2_op(0x1A))
    }
    4 => {
      // 嵌套 block + if
      out.push(pv2_block(0x02, 0x40))
      out.push(pv2_idx(0x20, 2))
      out.push(pv2_i32(1))
      out.push(pv2_op(0x71)) // i32.and
      out.push(pv2_block(0x04, 0x40))
      out.push(pv2_idx(0x20, 1))
      out.push(pv2_i32(rng.below(32)))
      out.push(pv2_op(0x6A))
      out.push(pv2_idx(0x21, 1))
      out.push(pv2_op(0x0B)) // end if
      out.push(pv2_op(0x0B)) // end block
    }
    5 => {
      // 纯浮点算术，结果写入局部（强制规范化）
      out.push(pv2_f32(0x3F800000 | rng.below(0x100)))
      out.push(pv2_f32(0x40400000))
      out.push(pv2_op(0x94)) // f32.mul
      out.push(pv2_idx(0x21, 3)) // local.set f32
    }
    6 => {
      // 取模并丢弃
      out.push(pv2_idx(0x20, 2))
      out.push(pv2_i32(5))
      out.push(pv2_op(0x70)) // i32.rem_u
      out.push(pv2_op(0x1A))
    }
    7 =>
      if next_func >= 0 {
        out.push(pv2_idx(0x20, 1))
        out.push(pv2_idx(0x10, next_func))
        out.push(pv2_idx(0x21, 1))
      } else {
        out.push(pv2_idx(0x20, 1))
        out.push(pv2_i32(rng.below(7)))
        out.push(pv2_op(0x6A))
        out.push(pv2_idx(0x21, 1))
      }
    _ => {
      // 纯算术链
      out.push(pv2_idx(0x20, 1))
      out.push(pv2_i32(rng.below(16)))
      out.push(pv2_op(0x74)) // i32.shl
      out.push(pv2_i32(3))
      out.push(pv2_op(0x76)) // i32.shr_u
      out.push(pv2_idx(0x21, 1))
    }
  }
}

///|
/// 生成一个 `(i32) -> (i32)` 函数体。
fn pv2_func_body(
  rng : Pv2Rng,
  func_index : Int32,
  n_funcs : Int32,
  with_memory : Bool,
) -> @wasm.FuncBody {
  let next_func = if func_index + 1 < n_funcs { func_index + 1 } else { -1 }
  let instrs : Array[@wasm.Instr] = []
  // 局部：0 参数；1 i32 acc；2 i32 i；3 f32；4 f64
  instrs.push(pv2_idx(0x20, 0))
  instrs.push(pv2_idx(0x21, 1))
  instrs.push(pv2_i32(0))
  instrs.push(pv2_idx(0x21, 2))
  instrs.push(pv2_f32(0x3F800000))
  instrs.push(pv2_idx(0x21, 3))
  instrs.push(pv2_f64(0x3FF0000000000000L))
  instrs.push(pv2_idx(0x21, 4))
  // 直线语句。
  let straight = 2 + rng.below(5)
  let mut s = 0
  while s < straight {
    pv2_statement(rng, instrs, next_func)
    s = s + 1
  }
  // 有界仿射循环（可选）。
  if rng.chance(60) {
    instrs.push(pv2_block(0x02, 0x40)) // block
    instrs.push(pv2_block(0x03, 0x40)) // loop
    instrs.push(pv2_idx(0x20, 2))
    instrs.push(pv2_idx(0x20, 0))
    instrs.push(pv2_op(0x4F)) // i32.ge_u
    instrs.push(pv2_idx(0x0D, 1)) // br_if 1 -> block end
    let inside = 1 + rng.below(4)
    let mut k = 0
    while k < inside {
      pv2_statement(rng, instrs, next_func)
      k = k + 1
    }
    instrs.push(pv2_idx(0x20, 2))
    instrs.push(pv2_i32(1))
    instrs.push(pv2_op(0x6A))
    instrs.push(pv2_idx(0x21, 2))
    instrs.push(pv2_idx(0x0C, 0)) // br 0
    instrs.push(pv2_op(0x0B)) // end loop
    instrs.push(pv2_op(0x0B)) // end block
  }
  // memory.grow 只为触发 Pass 3 的重写与动态成本。
  if with_memory && rng.chance(50) {
    instrs.push(pv2_i32(0))
    instrs.push({
      opcode: 0x40,
      name: "memory.grow",
      imm: @wasm.Imm::U32(0),
      offset: -1,
    })
    instrs.push(pv2_op(0x1A)) // drop
  }
  instrs.push(pv2_idx(0x20, 1))
  instrs.push(pv2_op(0x0B))
  {
    locals: [
      { count: 2, valtype: b"\x7f", }, // i32 acc / i
      { count: 1, valtype: b"\x7d", }, // f32
      { count: 1, valtype: b"\x7c", }, // f64
    ],
    instrs,
  }
}

///|
/// 生成一个完整模块。`with_memory` 决定是否带 `min=1, max=16` 的线性内存。
fn pv2_module(rng : Pv2Rng, sample : Int32) -> Bytes {
  let n_funcs = 1 + rng.below(4)
  let with_memory = rng.chance(60)
  let types : Array[Bytes] = [@policy.func_type_entry([0x7F], [0x7F])]
  let funcs : Array[Int32] = []
  let codes : Array[@wasm.FuncBody] = []
  let mut i = 0
  while i < n_funcs {
    funcs.push(0)
    codes.push(pv2_func_body(rng, i, n_funcs, with_memory))
    i = i + 1
  }
  let passthrough : Array[(Int32, Bytes)] = []
  if with_memory {
    passthrough.push((0x05, b"\x01\x01\x01\x10"))
  }
  let _ = sample
  @wasm.encode_module({
    types,
    imports: [],
    funcs,
    globals: [],
    exports: [{ name: "run", kind: 0x00, index: 0, }],
    start: None,
    codes,
    passthrough,
    customs: [],
  })
}

///|
/// 随机策略子集。始终启用 Fuel（优化与计费的载体），其余维度独立抽样。
fn pv2_policy(rng : Pv2Rng) -> @cost.PolicyIdentity {
  let nan = rng.chance(70)
  let stack = rng.chance(60)
  let mem = rng.chance(50)
  let opt = rng.chance(70)
  let trace = rng.chance(40)
  let slack = if rng.chance(50) { 16L } else { 64L }
  let start_fuel = 100000000L
  {
    schema_version: @cost.POLICY_V1_SCHEMA_VERSION,
    fuel: Some({ enforcement: "strict", start_fuel, max_segment_cost: 1000L, }),
    memory_quota: if mem {
      Some({
        max_pages: 64,
        on_exceed: @cost.QuotaExceedAction::TrapStatus,
        enforce_static_initial: true,
      })
    } else {
      None
    },
    table_quota: None,
    stack_depth: if stack {
      Some({
        mode: @cost.StackLimitMode::UnitDepth,
        max_limit: 256,
        elide_leaf: rng.chance(60),
      })
    } else {
      None
    },
    determinism: Some({
      canonicalize_nan: nan,
      reject_nondet_imports: true,
      reject_mutable_imported_globals: true,
      forbid_floats: false,
    }),
    capability: Some({
      allow_modules: [],
      deny_modules: [],
      deny_patterns: [],
      max_imported_functions: 16,
      forbid_start_function: false,
      forbid_mutable_imported_globals: true,
    }),
    opt: if opt {
      Some({
        coalesce: true,
        max_coalesce_slack: slack,
        loop_consolidate: rng.chance(70),
        leaf_stack_elision: rng.chance(70),
        nan_lattice_elision: rng.chance(70),
      })
    } else {
      None
    },
    trace: if trace {
      Some({ enabled: true, mode: "digest", include_edges: true, })
    } else {
      None
    },
  }
}

///|
/// Property 1（和 Property 2 的静态部分）：治理后逆序擦除恒等。
test "property 1: multi-pass reverse erasure identity over 220 random modules" {
  let mut sample = 0
  let mut governed_ok = 0
  let mut total_regions = 0
  let mut total_samples = 0
  while sample < 220 {
    let rng = pv2_rng(0x5EED_0000 + sample)
    let orig = pv2_module(rng, sample)
    let policy = pv2_policy(rng)
    let result = try @instrument.instrument_v2(orig, policy) catch {
      e =>
        abort("seed " + sample.to_string() + ": govern failed: " + e.describe())
    } noraise {
      r => r
    }
    let report = @verify_v2.verify_v2(
      result.bytes,
      Some(orig),
      policy,
      Some(result.witness),
      false,
    )
    if !report.ok {
      let codes : Array[String] = []
      for v in report.violations {
        codes.push(v.code)
      }
      abort(
        "seed " + sample.to_string() + ": verify failed: " + codes.join(","),
      )
    }
    assert_eq(report.erased_sha256, @cert.sha256_hex(orig))
    // Property 2（静态）：优化不会增加计费点，且合并区域数一致。
    assert_true(
      result.stats.opt_charge_points <= result.stats.orig_charge_points,
    )
    let mut region_count = 0
    for f in result.witness.functions {
      region_count = region_count + f.coalesced_regions.length()
    }
    assert_eq(result.stats.coalesced_regions, region_count)
    total_regions = total_regions + result.stats.coalesced_regions
    total_samples = total_samples + result.stats.orig_charge_points
    governed_ok = governed_ok + 1
    sample = sample + 1
  }
  assert_eq(governed_ok, 220)
  assert_true(total_regions >= 0)
  let _ = total_samples
}
