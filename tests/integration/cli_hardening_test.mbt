///|
/// Regression tests for CLI fuzz and security hardening fixes.

///|
fn write_bytes_file(path : String, data : Bytes) -> Unit {
  try @fs.write_bytes_to_file(path, data) catch {
    _ => abort("failed to write test fixture: " + path)
  } noraise {
    _ => ()
  }
}

///|
fn write_text_file(path : String, text : String) -> Unit {
  try @fs.write_string_to_file(path, text) catch {
    _ => abort("failed to write test fixture: " + path)
  } noraise {
    _ => ()
  }
}

///|
fn cli_replace_once(text : String, old : String, rep : String) -> String {
  if old.length() == 0 {
    return text
  }
  let limit = text.length() - old.length()
  let mut i = 0
  while i <= limit {
    let mut k = 0
    let mut matched = true
    while k < old.length() {
      if text[i + k] != old[k] {
        matched = false
        break
      }
      k = k + 1
    }
    if matched {
      let b = StringBuilder()
      b.write_string(text[0:i].to_owned())
      b.write_string(rep)
      b.write_string(text[i + old.length():].to_owned())
      return b.to_string()
    }
    i = i + 1
  }
  text
}

///|
async test "CLI hardening rejects negative bound-v2 fields in admit" {
  if !file_exists(cli_v2_bin()) {
    println("skipped: CLI binary not built")
    return
  }
  let orig = "examples/add.wasm"
  let (bc, b_out, _) = try
    @process.collect_output(cli_v2_bin(), [
      "bound", orig, "--export", "run", "--v2", "--json",
    ])
  catch {
    _ => abort("failed to run bound --v2")
  } noraise {
    r => r
  }
  assert_eq(bc, 0)
  let base_json = b_out.text()
  let neg_depth = cli_replace_once(
    base_json, "\"max_depth\": 1", "\"max_depth\": -1",
  )
  let neg_mem = cli_replace_once(
    base_json, "\"max_mem_pages\": 0", "\"max_mem_pages\": -1",
  )
  let neg_fuel = cli_replace_once(
    base_json, "\"fuel_upper\": 3", "\"fuel_upper\": -3",
  )
  for
    pair in [
      ("neg_depth", neg_depth),
      ("neg_mem", neg_mem),
      ("neg_fuel", neg_fuel),
    ] {
    let (label, content) = pair
    let bpath = fixture_tmp("liwenfuel_admit_" + label + ".json")
    write_text_file(bpath, content)
    let (rc, out, err) = try
      @process.collect_output(cli_v2_bin(), [
        "admit", "--bound", bpath, "--original", orig, "--fuel", "1000", "--depth",
        "0", "--mem-pages", "0", "--json",
      ])
    catch {
      _ => abort("failed to run admit for " + label)
    } noraise {
      r => r
    }
    assert_eq(rc, 2)
    assert_true(!out.text().contains("\"decision\": \"admit\""))
    assert_true(err.text().contains("must be non-negative"))
  }
}

///|
async test "CLI hardening rejects swallowed flags, short -z, and empty trailing args" {
  if !file_exists(cli_v2_bin()) {
    println("skipped: CLI binary not built")
    return
  }
  let orig = "examples/add.wasm"
  let out_wasm = fixture_tmp("liwenfuel_hardening_out.wasm")
  let cases : Array[Array[String]] = [
    ["govern", orig, "--witness", "--json"],
    ["govern", orig, "--cert-out", "--json"],
    ["govern", orig, "-o", "--json"],
    ["instrument", orig, "-o", "--json"],
    ["trace", "instrument", orig, "-o", "--json"],
    ["govern", orig, "-o", out_wasm, "-z", "--json"],
    ["verify", orig, "-z", "--json"],
    ["run", orig, "--invoke", "run", "-z", "--json"],
    ["bound", orig, "--export", "run", "-z", "--json"],
    ["inspect", orig, "-z", "--json"],
    ["instrument", orig, "-o", out_wasm, "-z", "--json"],
    ["trace", "instrument", orig, "-o", out_wasm, "-z", "--json"],
    ["govern", orig, "-o", out_wasm, ""],
    ["verify", orig, ""],
    ["bound", orig, "--export", "run", ""],
    ["inspect", orig, ""],
    ["instrument", orig, "-o", out_wasm, ""],
    ["trace", "instrument", orig, "-o", out_wasm, ""],
    ["run", orig, "--invoke", "run", "--mem-pages", "65537", "--json"],
  ]
  for argv in cases {
    let (rc, out, _) = try @process.collect_output(cli_v2_bin(), argv) catch {
      _ => abort("failed to invoke CLI hardening case")
    } noraise {
      r => r
    }
    assert_eq(rc, 1)
    assert_eq(out.text(), "")
  }
  // `--` terminates option parsing so `-z` is treated as a file path (exit 2).
  let (dd_rc, _, dd_err) = try
    @process.collect_output(cli_v2_bin(), ["inspect", "--", "-z"])
  catch {
    _ => abort("failed to invoke inspect -- -z")
  } noraise {
    r => r
  }
  assert_eq(dd_rc, 2)
  assert_true(dd_err.text().contains("cannot read -z"))
}

///|
async test "CLI hardening emits JSON errors on unknown subcommands and checks limits" {
  if !file_exists(cli_v2_bin()) {
    println("skipped: CLI binary not built")
    return
  }
  for
    argv in [
      ["bogus-cmd", "--json"],
      ["gc", "bogus", "--json"],
      ["trace", "bogus", "--json"],
      ["component", "bogus", "--json"],
    ] {
    let (rc, out, _) = try @process.collect_output(cli_v2_bin(), argv) catch {
      _ => abort("failed to run unknown subcommand with --json")
    } noraise {
      r => r
    }
    assert_eq(rc, 1)
    let text = out.text()
    assert_true(
      text.has_prefix("{\"schema_version\":\"error-v1\",\"ok\":false"),
    )
    assert_true(!text.contains("Usage: liwenfuel"))
  }
  // --version --json and --help --json return JSON objects.
  let (vc, vout, _) = try
    @process.collect_output(cli_v2_bin(), ["--version", "--json"])
  catch {
    _ => abort("failed to run --version --json")
  } noraise {
    r => r
  }
  assert_eq(vc, 0)
  assert_true(vout.text().has_prefix("{\"schema_version\":\"version-v1\""))
  let (hc, hout, _) = try
    @process.collect_output(cli_v2_bin(), ["--help", "--json"])
  catch {
    _ => abort("failed to run --help --json")
  } noraise {
    r => r
  }
  assert_eq(hc, 0)
  assert_true(hout.text().has_prefix("{\"schema_version\":\"help-v1\""))
  // Invalid memory limits (initial=65537 pages; initial=10 > max=5) rejected consistently.
  let mem_65537 = fixture_tmp("liwenfuel_mem_65537.wasm")
  write_bytes_file(
    mem_65537, b"\x00asm\x01\x00\x00\x00\x01\x04\x01\x60\x00\x00\x03\x02\x01\x00\x05\x05\x01\x00\x81\x80\x04\x07\x05\x01\x01\x66\x00\x00\x0a\x04\x01\x02\x00\x0b",
  )
  let mem_bad_max = fixture_tmp("liwenfuel_mem_init_gt_max.wasm")
  write_bytes_file(
    mem_bad_max, b"\x00asm\x01\x00\x00\x00\x01\x04\x01\x60\x00\x00\x03\x02\x01\x00\x05\x04\x01\x01\x0a\x05\x07\x05\x01\x01\x66\x00\x00\x0a\x04\x01\x02\x00\x0b",
  )
  let tbl_huge = fixture_tmp("liwenfuel_tbl_huge.wasm")
  write_bytes_file(
    tbl_huge, b"\x00asm\x01\x00\x00\x00\x04\x08\x01\x70\x00\xff\xff\xff\xff\x0f",
  )
  for
    pair in [
      ("inspect", mem_65537),
      ("bound", mem_65537),
      ("gc-admit", mem_65537),
      ("inspect", mem_bad_max),
      ("bound", mem_bad_max),
      ("gc-admit", mem_bad_max),
      ("inspect", tbl_huge),
      ("gc-admit", tbl_huge),
    ] {
    let (cmd, path) = pair
    let (rc, _, _) = try
      @process.collect_output(cli_v2_bin(), [cmd, path, "--json"])
    catch {
      _ => abort("failed to run " + cmd + " on invalid limits")
    } noraise {
      r => r
    }
    assert_eq(rc, 2)
  }
}

///|
async test "CLI hardening verifies trace digest and blocks conform path traversal" {
  if !file_exists(cli_v2_bin()) {
    println("skipped: CLI binary not built")
    return
  }
  let orig = "examples/add.wasm"
  let out_dig = fixture_tmp("liwenfuel_trace_digest.wasm")
  let (dc, dout, _) = try
    @process.collect_output(cli_v2_bin(), [
      "trace", "instrument", orig, "-o", out_dig, "--mode", "digest", "--json",
    ])
  catch {
    _ => abort("failed to run trace instrument digest")
  } noraise {
    r => r
  }
  assert_eq(dc, 0)
  assert_true(dout.text().contains("\"ok\":true"))
  assert_true(!dout.text().contains("\"verified\""))
  let out_bm = fixture_tmp("liwenfuel_trace_bitmap.wasm")
  let (bc, _, berr) = try
    @process.collect_output(cli_v2_bin(), [
      "trace", "instrument", orig, "-o", out_bm, "--mode", "bitmap", "--json",
    ])
  catch {
    _ => abort("failed to run trace instrument bitmap")
  } noraise {
    r => r
  }
  assert_eq(bc, 2)
  assert_true(berr.text().contains("LF-V204"))
  // conform blocks path traversal in `module` field.
  let dir = fixture_tmp("liwenfuel_conform_traversal_dir")
  @fs.create_dir(dir) catch {
    _ => ()
  }
  write_text_file(
    dir + "/trav.json",
    "{\"module\":\"../examples/add.wasm\",\"invoke\":\"run\"}",
  )
  let (cc, cout, _) = try
    @process.collect_output(
      cli_v2_bin(),
      ["conform", "--vectors", dir, "--json"],
      extra_env={ "LIWENFUEL_WASM5": "unused-engine" },
    )
  catch {
    _ => abort("failed to run conform traversal test")
  } noraise {
    r => r
  }
  assert_eq(cc, 3)
  assert_true(cout.text().contains("unsafe module path"))
}
