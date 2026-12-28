///|
/// T5：模糊测试作为可持续执行的 CI 指标（路线图 §5 T5）。
///
/// 与 `robustness_test.mbt` 的定向突变互补：这里用**固定种子**的伪随机
/// 生成器产生结构化变异（截断、随机字节、长度前缀改写、section 头破坏、
/// 重复 section），对 Decoder / Encoder 往返 / Instrumenter / Verifier /
/// 证书解析逐一喂入。
///
/// 指标口径（与路线图一致）：
/// - **no crash**：任何输入都只能返回错误或成功，不得 panic（`moon test` 中 panic 即失败）；
/// - **no hang**：单次迭代有确定步数上限，循环不依赖输入；
/// - **bounded memory**：输入规模封顶（`MAX_INPUT_BYTES`），拒绝超大输入；
/// - **reason accounting**：被拒绝的输入都要有错误码，统计按码汇总。

///|
/// 单个模糊输入的最大字节数；超过即拒绝（不解析），对应"输入资源上限"。
const MAX_INPUT_BYTES : Int32 = 1 << 16

///|
/// 每个目标的默认迭代次数。门禁用这个值保证可复现与时长可控；
/// `LIWENFUEL_FUZZ_ITERS` 可把它提高到 20000（夜间/发布模式）。
const DEFAULT_FUZZ_ITERS : Int32 = 400

///|
/// 迭代次数：默认 400，环境变量可覆盖，上限 20000（资源有界）。
fn fuzz_iters() -> Int32 {
  match @env.get_env_var("LIWENFUEL_FUZZ_ITERS") {
    Some(s) =>
      match @engine.parse_decimal_i64(s) {
        Some(v) =>
          if v >= 1L && v <= 20000L {
            v.to_int()
          } else {
            DEFAULT_FUZZ_ITERS
          }
        None => DEFAULT_FUZZ_ITERS
      }
    None => DEFAULT_FUZZ_ITERS
  }
}

///|
/// 随机种子字节。设置了 `LIWENFUEL_FUZZ_SEED` 时以它派生，便于跨运行复现；
/// 否则使用固定的 v1 种子。种子本身打印到 `FUZZ_SEED=` 行。
fn fuzz_rng_seed(default_seed : String) -> Bytes {
  match @env.get_env_var("LIWENFUEL_FUZZ_SEED") {
    Some(s) => seed32(default_seed + ":" + s)
    None => @utf8.encode(default_seed)
  }
}

///|
/// 把任意标签压成 32 字节种子（ChaCha8 的要求）。同一标签跨平台稳定。
fn seed32(label : String) -> Bytes {
  let out : Array[Byte] = []
  let mut i = 0
  while out.length() < 32 {
    let c = if i < label.length() { label[i].to_int() } else { i }
    let v = (c * 31 + i * 17) & 0xFF
    out.push(v.to_byte())
    i = i + 1
  }
  Bytes::from_array(out)
}

///|
/// 打印本次运行的种子标签（设置了环境变量时就是它本身）。
fn fuzz_seed_label(default_seed : String) -> String {
  match @env.get_env_var("LIWENFUEL_FUZZ_SEED") {
    Some(s) => s
    None => default_seed
  }
}

///|
/// 可选的崩溃归档目录。设置后每轮迭代前把当前输入与元数据写入
/// `last.fuzz` / `last.meta`；进程在解析中 panic 时，最后一条输入仍可复现。
fn fuzz_save_input(
  dir : String,
  input : Bytes,
  iteration : Int32,
  kind : Int32,
  seed_label : String,
) -> Unit {
  let _ = try @fs.create_dir(dir) catch {
    _ => ()
  } noraise {
    _ => ()
  }
  let _ = try @fs.write_bytes_to_file(dir + "/last.fuzz", input) catch {
    _ => ()
  } noraise {
    _ => ()
  }
  let meta = "iteration=" +
    iteration.to_string() +
    "\nseed=" +
    seed_label +
    "\nkind=" +
    kind.to_string() +
    "\n"
  let _ = try
    @fs.write_bytes_to_file(dir + "/last.meta", @utf8.encode(meta))
  catch {
    _ => ()
  } noraise {
    _ => ()
  }
}

///|
/// 一个合法的种子模块：导出 `run`，返回常量 42。
fn fuzz_seed() -> Bytes {
  build_module(b"\x41\x2a\x0b", false, false, "run")
}

///|
/// 结构化变异：从种子出发，按 `kind` 选择一种破坏方式。
fn mutate(seed : Bytes, rng : @random.Rand, kind : Int32) -> Bytes {
  let base = seed.to_array()
  match kind {
    0 => {
      // 截断到随机长度
      let n = rng.int(limit=base.length())
      Bytes::from_array(base[0:n].to_owned())
    }
    1 => {
      // 单字节改写
      let pos = rng.int(limit=base.length())
      base[pos] = (base[pos].to_int() ^ rng.int(limit=256)).to_byte()
      Bytes::from_array(base)
    }
    2 => {
      // 插入随机字节
      let n = rng.int(limit=8) + 1
      let pos = rng.int(limit=base.length() + 1)
      let out : Array[Byte] = []
      let mut i = 0
      while i < pos {
        out.push(base[i])
        i = i + 1
      }
      let mut k = 0
      while k < n {
        out.push(rng.int(limit=256).to_byte())
        k = k + 1
      }
      while i < base.length() {
        out.push(base[i])
        i = i + 1
      }
      Bytes::from_array(out)
    }
    3 => {
      // 改写 section 长度前缀为超大值
      let out = base.copy()
      if out.length() > 9 {
        out[8] = b'\xff'
        out[9] = b'\xff'
      }
      Bytes::from_array(out)
    }
    4 => {
      // 重复尾部 section 头（制造重复 section）
      let out : Array[Byte] = []
      for b in base {
        out.push(b)
      }
      let hdr : Array[Byte] = [
        b'\x01', b'\x04', b'\x01', b'\x60', b'\x00', b'\x00',
      ]
      for b in hdr {
        out.push(b)
      }
      Bytes::from_array(out)
    }
    _ => {
      // 完全随机
      let n = rng.int(limit=64)
      let out : Array[Byte] = []
      let mut i = 0
      while i < n {
        out.push(rng.int(limit=256).to_byte())
        i = i + 1
      }
      Bytes::from_array(out)
    }
  }
}

///|
/// 对一条输入跑完整管线，返回按结果归类的标记：
/// `"ok"` / `"decode"` / `"instrument"` / `"verify"` / `"too-big"`。
fn classify_input(input : Bytes) -> String {
  if input.length() > MAX_INPUT_BYTES {
    return "too-big"
  }
  let m = try @wasm.decode_module(input) catch {
    _ => return "decode"
  } noraise {
    m => m
  }
  // 解码成功则再走一遍编码往返：结果必须仍可解码。
  let reencoded = @wasm.encode_module(m)
  let _ = try @wasm.decode_module(reencoded) catch {
    _ => return "reencode"
  } noraise {
    _ => ()
  }
  let res = try
    @instrument.instrument(input, @instrument.Config::default())
  catch {
    _ => return "instrument"
  } noraise {
    r => r
  }
  let cfg = @verify.VerifyConfig::{
    exact: false,
    cost: @cost.default_cost_model(),
    prefix: "__lf_",
    check_lazy: false,
    check_points: true,
  }
  let report = @verify.verify(res.bytes, Some(input), cfg)
  if !report.ok {
    return "verify"
  }
  // 证书解析：必须返回 None 或合法证书，不得 panic。
  let cm = try @wasm.decode_module(res.bytes) catch {
    _ => return "verify"
  } noraise {
    m => m
  }
  let mut saw_cert = false
  for c in cm.customs {
    if c.name == @cert.CERT_SECTION_NAME {
      saw_cert = true
      let _ = @cert.parse_certificate(c.payload)
    }
  }
  if !saw_cert {
    return "no-cert"
  }
  "ok"
}

///|
/// T5：固定种子的结构化变异不得导致 panic/hang，且拒绝都有理由。
///
/// 每条输入都被分类，统计写入 `FUZZ_*` 行供门禁采集。
test "T5 fuzz corpus: no crash, no hang, reasons accounted" {
  let seed = fuzz_seed()
  let iters = fuzz_iters()
  let seed_label = fuzz_seed_label("LIWENFUEL-FUZZ-v1-0123456789abcd")
  let rng = @random.Rand::chacha8(
    seed=fuzz_rng_seed("LIWENFUEL-FUZZ-v1-0123456789abcd"),
  )
  let save_dir = @env.get_env_var("LIWENFUEL_FUZZ_SAVE_DIR")
  let save_label = match save_dir {
    Some(d) => d
    None => "disabled"
  }
  println("FUZZ_SAVE=" + save_label)
  let counts : Map[String, Int32] = Map([])
  let mut i = 0
  while i < iters {
    let kind = rng.int(limit=6)
    let input = mutate(seed, rng, kind)
    match save_dir {
      Some(dir) => fuzz_save_input(dir, input, i, kind, seed_label)
      None => ()
    }
    let verdict = classify_input(input)
    let prev = counts.get(verdict).unwrap_or(0)
    counts[verdict] = prev + 1
    i = i + 1
  }
  let total : Int32 = iters
  println("FUZZ_ITERS=" + total.to_string())
  println("FUZZ_SEED=" + seed_label)
  let keys : Array[String] = []
  for k, _ in counts {
    keys.push(k)
  }
  keys.sort()
  for k in keys {
    println("FUZZ_REASON " + k + "=" + counts.get(k).unwrap_or(0).to_string())
  }
  // 不变量：分类总数等于迭代数（没有输入丢失，也没有未分类的崩溃）。
  let mut sum = 0
  for _, v in counts {
    sum = sum + v
  }
  assert_eq(sum, total)
}

///|
/// T5 第二目标：证书解析 Fuzzing。
///
/// 对合法收据做随机字节破坏，`parse_certificate` 必须只返回 `None` 或证书，
/// 且返回证书时重序列化结果必须可再次解析（不会因内部不一致而崩）。
test "T5 fuzz certificate parser: no crash, canonical or None" {
  let seed_mod = fuzz_seed()
  let res = try
    @instrument.instrument(seed_mod, @instrument.Config::default())
  catch {
    _ => abort("instrument of valid seed failed")
  } noraise {
    r => r
  }
  let cm = @wasm.decode_module(res.bytes) catch {
    _ => abort("decode of instrumented failed")
  }
  let mut cert_bytes : Bytes = b""
  for c in cm.customs {
    if c.name == @cert.CERT_SECTION_NAME {
      cert_bytes = c.payload
    }
  }
  assert_true(cert_bytes.length() > 0)
  let iters = fuzz_iters()
  let seed_label = fuzz_seed_label("LIWENFUEL-CERT-FUZZ-v1-012345678")
  let rng = @random.Rand::chacha8(
    seed=fuzz_rng_seed("LIWENFUEL-CERT-FUZZ-v1-012345678"),
  )
  let mut accepted = 0
  let mut rejected = 0
  let mut i = 0
  while i < iters {
    let arr = cert_bytes.to_array()
    // 1–3 处随机字节改写
    let nflip = rng.int(limit=3) + 1
    let mut k = 0
    while k < nflip {
      let pos = rng.int(limit=arr.length())
      arr[pos] = (arr[pos].to_int() ^ rng.int(limit=256)).to_byte()
      k = k + 1
    }
    let mutated = Bytes::from_array(arr)
    let parsed = @cert.parse_certificate(mutated)
    match parsed {
      None => rejected = rejected + 1
      Some(c) => {
        accepted = accepted + 1
        // 解析成功则重序列化必须稳定可再解析。
        let again = @cert.parse_certificate(c.to_bytes())
        assert_true(again is Some(_))
      }
    }
    i = i + 1
  }
  println("CERT_FUZZ_ACCEPTED=" + accepted.to_string())
  println("CERT_FUZZ_REJECTED=" + rejected.to_string())
  println("CERT_FUZZ_SEED=" + seed_label)
  assert_eq(accepted + rejected, iters)
}

///|
/// T5 复现入口：`LIWENFUEL_FUZZ_REPLAY=<file>` 时把归档输入重新跑一遍，
/// 打印分类结果。没设置时打印 `disabled`，不影响门禁。
test "T5 fuzz replay: archived input is classified" {
  match @env.get_env_var("LIWENFUEL_FUZZ_REPLAY") {
    Some(path) => {
      let input = try @fs.read_file_to_bytes(path) catch {
        _ => abort("cannot read replay input: " + path)
      } noraise {
        b => b
      }
      let verdict = classify_input(input)
      println("FUZZ_REPLAY=" + verdict)
    }
    None => println("FUZZ_REPLAY=disabled")
  }
}
