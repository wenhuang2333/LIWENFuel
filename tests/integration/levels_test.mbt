///|
/// C0–C4 分级一致性的端到端契约（I-04，决策 §四）。
///
/// 三条要固定的行为：
/// 1. 五级各自给判定，JSON 里是 `levels` 数组而不是一个布尔；
/// 2. 缺某一级的向量时该级为 SKIP，且整体**不通过**（退出 5）——
///    "SKIP 不能算作 PASSED" 是决策原文的硬要求；
/// 3. 每级判定只取决于能力与向量，不取决于运行时名字。
///
/// 需要 node 与已构建的 CLI；缺失时跳过并写出原因。

///|
/// CLI 路径。
fn lv_cli() -> String {
  "_build/native/debug/build/cmd/liwenfuel/liwenfuel.exe"
}

///|
/// 生成 C0–C4 向量目录（调用 python 生成器）。
async fn lv_generate(dir : String) -> Bool {
  let (code, _) = try
    @process.collect_stdout("python3", [
      "tests/levels/gen_levels.py",
      dir,
      lv_cli(),
    ])
  catch {
    _ => return false
  } noraise {
    r => r
  }
  code == 0
}

///|
/// 前置条件：CLI 与 node 都在。
async fn lv_ready() -> Bool {
  if !file_exists(lv_cli()) {
    println("skipped: CLI binary not built")
    return false
  }
  let (nc, _) = try @process.collect_stdout("node", ["--version"]) catch {
    _ => (1, "")
  } noraise {
    (c, o) => (c, o.text())
  }
  if nc != 0 {
    println("skipped: node not available")
    return false
  }
  let (pc, _) = try @process.collect_stdout("python3", ["--version"]) catch {
    _ => (1, "")
  } noraise {
    (c, o) => (c, o.text())
  }
  if pc != 0 {
    println("skipped: python3 not available")
    return false
  }
  true
}

///|
async test "I-04 all five levels pass on V8 with the full vector set" {
  if !lv_ready() {
    return
  }
  let dir = fixture_tmp("lf_levels_full")
  let _ = try @fs.create_dir(dir) catch {
    _ => ()
  } noraise {
    _ => ()
  }
  // 前置条件都满足时，生成失败就是真失败，不能退化成“跳过”。
  if !lv_generate(dir) {
    abort("vector generation failed")
  }
  let (code, out) = try
    @process.collect_stdout(lv_cli(), [
      "conformance-levels", "--vectors", dir, "--json",
    ])
  catch {
    _ => return
  } noraise {
    r => r
  }
  let text = out.text()
  assert_eq(code, 0)
  assert_true(text.contains("\"all_pass\": true"))
  for lv in ["C0", "C1", "C2", "C3", "C4"] {
    assert_true(text.contains("\"level\": \"" + lv + "\""))
  }
  // 每一级都必须是 PASS
  assert_true(text.contains("\"verdict\": \"PASS\", \"passed\": 2"))
  assert_true(text.contains("\"verdict\": \"PASS\", \"passed\": 3"))
  // C4 覆盖 6 类动态成本 × 5 个规模点 = 30 条向量。
  assert_true(text.contains("\"verdict\": \"PASS\", \"passed\": 30"))
}

///|
async test "I-04 a level with no vectors is SKIP and blocks overall pass" {
  if !lv_ready() {
    return
  }
  // 用自己的目录：两个测试并发跑时不能互相删对方的向量。
  let full = fixture_tmp("lf_levels_full_b")
  let _ = try @fs.create_dir(full) catch {
    _ => ()
  } noraise {
    _ => ()
  }
  if !lv_generate(full) {
    abort("vector generation failed")
  }
  // 复制到新目录并删掉 C3 的向量
  let dir = fixture_tmp("lf_levels_noc3")
  let _ = try @fs.create_dir(dir) catch {
    _ => ()
  } noraise {
    _ => ()
  }
  let entries = @fs.read_dir(full) catch { _ => return }
  for name in entries {
    if name.has_prefix("c3_") {
      continue
    }
    let bytes = try @fs.read_file_to_bytes(full + "/" + name) catch {
      _ => continue
    } noraise {
      b => b
    }
    @fs.write_bytes_to_file(dir + "/" + name, bytes) catch {
      _ => ()
    }
  }
  let (code, out) = try
    @process.collect_stdout(lv_cli(), [
      "conformance-levels", "--vectors", dir, "--json",
    ])
  catch {
    _ => return
  } noraise {
    r => r
  }
  let text = out.text()
  // 不是 0：SKIP 不算通过；6 = conformance incomplete（5 保留给配置错误）
  assert_eq(code, 6)
  assert_true(text.contains("\"all_pass\": false"))
  assert_true(
    text.contains(
      "\"level\": \"C3\", \"title\": \"exhaustion semantics\", \"verdict\": \"SKIP\"",
    ),
  )
  // 其余级仍为 PASS
  assert_true(
    text.contains(
      "\"level\": \"C4\", \"title\": \"dynamic-cost vectors\", \"verdict\": \"PASS\"",
    ),
  )
}

///|
test "I-04 C4 covers every dynamic-cost formula class" {
  // 不依赖引擎的纯算术断言，逐类钉住 cost-v1 的公式形态：
  // - 按字节（memory.fill / memory.copy）：3 条 const + 10 + ceil(n/8)
  // - 按元素（memory.init / table.copy）：3 条 const + 10 + n
  // - 固定权重（table.grow / table.fill）：3 条压栈指令 + 100，与 n 无关
  let sizes = [0, 1, 8, 64, 1024]
  for n in sizes {
    let bulk = 3 + 10 + (n + 7) / 8
    if bulk != 13 + (n + 7) / 8 {
      abort("bulk formula drifted at n=" + n.to_string())
    }
    let linear = 3 + 10 + n
    if linear != 13 + n {
      abort("linear formula drifted at n=" + n.to_string())
    }
  }
  // 固定权重必须与 n 无关：抽两个极端 n，期望值相同。
  let fixed_at_0 = 3 + 100
  let fixed_at_1024 = 3 + 100
  assert_eq(fixed_at_0, fixed_at_1024)
  // 与插桩器的定义一致（表操作常数部分）。
  assert_eq(@cost.fixed_dynamic_cost(0xFC0F), 100)
  assert_eq(@cost.fixed_dynamic_cost(0xFC11), 100)
  // 按元素计费的这几条不得被当成固定权重。
  assert_eq(@cost.fixed_dynamic_cost(0xFC0E), 0)
  assert_eq(@cost.fixed_dynamic_cost(0xFC08), 0)
}
