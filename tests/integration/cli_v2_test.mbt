///|
/// CLI v2 policy override forwarding (P0), subcommand `--help` (P2), and
/// `conform` unreadable-vector reporting (P2) regression tests.

///|
fn cli_v2_bin() -> String {
  "_build/native/debug/build/cmd/liwenfuel/liwenfuel.exe"
}

///|
async test "CLI run separates runtime quota caps from govern-time policy" {
  if !file_exists(cli_v2_bin()) {
    println("skipped: CLI binary not built")
    return
  }
  let (nc, _) = try @process.collect_stdout("node", ["--version"]) catch {
    _ => (1, "")
  } noraise {
    (c, o) => (c, o.text())
  }
  if nc != 0 {
    println("skipped: node not available")
    return
  }
  let orig = "examples/add.wasm"
  // 1. Default govern policy (max_pages=64) + runtime --mem-pages 16 / --depth 64.
  let def_wasm = fixture_tmp("liwenfuel_cli_v2_def.wasm")
  let def_wit = fixture_tmp("liwenfuel_cli_v2_def.wit.json")
  let (gc_def, _) = try
    @process.collect_stdout(cli_v2_bin(), [
      "govern", orig, "-o", def_wasm, "--witness", def_wit,
    ])
  catch {
    _ => abort("failed to invoke govern (default policy)")
  } noraise {
    r => r
  }
  assert_eq(gc_def, 0)
  let (vc_def, _) = try
    @process.collect_stdout(cli_v2_bin(), [
      "verify", "--v2", def_wasm, "--original", orig, "--witness", def_wit,
    ])
  catch {
    _ => abort("failed to invoke verify --v2 (default policy)")
  } noraise {
    r => r
  }
  assert_eq(vc_def, 0)
  let (rc_ok, ok_out) = try
    @process.collect_stdout(cli_v2_bin(), [
      "run", def_wasm, "--original", orig, "--witness", def_wit, "--invoke", "run",
      "--engine", "v8", "--fuel", "1000", "--depth", "64", "--mem-pages", "16", "--json",
    ])
  catch {
    _ => abort("failed to invoke run (runtime quota caps)")
  } noraise {
    r => r
  }
  assert_eq(rc_ok, 0)
  let ok_text = ok_out.text()
  assert_true(ok_text.contains("\"budget_set\": true"))
  assert_true(ok_text.contains("\"fuel_used\": 21"))
  assert_true(ok_text.contains("\"depth_limit\": 64"))
  assert_true(ok_text.contains("\"mem_pages\": 16"))
  assert_true(ok_text.contains("\"result\": \"3\""))
  // 2. Non-default govern overrides require matching flags on verify --v2.
  let ov_wasm = fixture_tmp("liwenfuel_cli_v2_ov.wasm")
  let ov_wit = fixture_tmp("liwenfuel_cli_v2_ov.wit.json")
  let (gc_ov, _) = try
    @process.collect_stdout(cli_v2_bin(), [
      "govern", orig, "-o", ov_wasm, "--mem-pages", "16", "--opt-slack", "16", "--witness",
      ov_wit,
    ])
  catch {
    _ => abort("failed to invoke govern (overrides)")
  } noraise {
    r => r
  }
  assert_eq(gc_ov, 0)
  let (vc_ov_ok, _) = try
    @process.collect_stdout(cli_v2_bin(), [
      "verify", "--v2", ov_wasm, "--original", orig, "--witness", ov_wit, "--mem-pages",
      "16", "--opt-slack", "16",
    ])
  catch {
    _ => abort("failed to invoke verify --v2 (matching overrides)")
  } noraise {
    r => r
  }
  assert_eq(vc_ov_ok, 0)
  let (vc_ov_bad, bad_out) = try
    @process.collect_stdout(cli_v2_bin(), [
      "verify", "--v2", ov_wasm, "--original", orig, "--witness", ov_wit,
    ])
  catch {
    _ => abort("failed to invoke verify --v2 (omitted overrides)")
  } noraise {
    r => r
  }
  assert_eq(vc_ov_bad, 3)
  assert_true(bad_out.text().contains("VF-101"))
  // 3. Mismatched --policy FILE on run fails closed with VF-101.
  let (rc_pol, _, pol_err) = try
    @process.collect_output(cli_v2_bin(), [
      "run", def_wasm, "--original", orig, "--witness", def_wit, "--policy", "examples/agent_sandbox_demo/policy.json",
      "--invoke", "run", "--engine", "v8", "--fuel", "1000", "--json",
    ])
  catch {
    _ => abort("failed to invoke run (mismatched --policy)")
  } noraise {
    r => r
  }
  assert_eq(rc_pol, 4)
  assert_true(pol_err.text().contains("VF-101"))
}

///|
async test "CLI subcommands and groups support --help and -h" {
  if !file_exists(cli_v2_bin()) {
    println("skipped: CLI binary not built")
    return
  }
  let cases : Array[(Array[String], String)] = [
    (["verify", "--help"], "usage: liwenfuel verify"),
    (["verify", "--v2", "--help"], "verify --v2"),
    (["govern", "--help"], "usage: liwenfuel govern"),
    (["run", "--help"], "usage: liwenfuel run"),
    (["conform", "--help"], "usage: liwenfuel conform"),
    (["bound", "-h"], "usage: liwenfuel bound"),
    (["gc", "--help"], "usage: liwenfuel gc <subcommand>"),
    (["gc", "run", "--help"], "usage: liwenfuel gc-run"),
    (["trace", "--help"], "usage: liwenfuel trace <subcommand>"),
    (["trace", "instrument", "--help"], "usage: liwenfuel trace instrument"),
    (["component", "--help"], "usage: liwenfuel component <subcommand>"),
    (["component", "inspect", "--help"], "usage: liwenfuel component-inspect"),
  ]
  for (argv, needle) in cases {
    let (code, out) = try @process.collect_stdout(cli_v2_bin(), argv) catch {
      _ => abort("failed to run subcommand help")
    } noraise {
      r => r
    }
    assert_eq(code, 0)
    assert_true(out.text().contains(needle))
  }
}

///|
async test "CLI conform reports unreadable vector instead of malformed vector" {
  if !file_exists(cli_v2_bin()) {
    println("skipped: CLI binary not built")
    return
  }
  let dir = fixture_tmp("liwenfuel_conform_io_dir")
  let bad_vec = dir + "/unreadable.json"
  @fs.create_dir(dir) catch {
    _ => ()
  }
  @fs.create_dir(bad_vec) catch {
    _ => ()
  }
  let (code, out) = try
    @process.collect_stdout(
      cli_v2_bin(),
      ["conform", "--vectors", dir, "--json"],
      extra_env={ "LIWENFUEL_WASM5": "unused-engine" },
    )
  catch {
    _ => abort("failed to invoke conform")
  } noraise {
    r => r
  }
  assert_eq(code, 3)
  assert_true(out.text().contains("cannot read vector"))
  assert_true(!out.text().contains("malformed vector"))
}
