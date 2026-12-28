///|
/// Locating the V8 executor script.
///
/// A published CLI is a single executable. The executor source is embedded at
/// build time and materialised into a per-call private directory. An explicit
/// `LIWENFUEL_V8_EXEC` may supply the same source, but its bytes are copied and
/// verified before execution; the current working directory is never trusted.

///|
async fn write_private_file(path : String, source : Bytes) -> Bool {
  let file = try
    @asyncfs.create(
      path,
      allow_existing=false,
      permission=0o600,
      sync=@asyncfs.SyncMode::Full,
    )
  catch {
    _ => return false
  } noraise {
    f => f
  }
  let wrote = try {
    file.write(source)
    true
  } catch {
    _ => false
  }
  file.close()
  if !wrote {
    return false
  }
  let actual = try @fs.read_file_to_bytes(path) catch {
    _ => return false
  } noraise {
    b => b
  }
  @cert.sha256_hex(actual) == @cert.sha256_hex(source)
}

///|
/// Return a verified executor path in `stage_dir`, or `None` on failure.
pub async fn v8_exec_script(stage_dir : String) -> String? {
  let expected = @utf8.encode(V8_EXEC_SOURCE)
  let source = match @env.get_env_var("LIWENFUEL_V8_EXEC") {
    Some(path) =>
      try @fs.read_file_to_bytes(path) catch {
        _ => return None
      } noraise {
        bytes => bytes
      }
    None => expected
  }
  if @cert.sha256_hex(source) != @cert.sha256_hex(expected) {
    return None
  }
  let path = stage_dir + "/v8_exec.mjs"
  if write_private_file(path, expected) {
    Some(path)
  } else {
    None
  }
}

///|
/// Copy a module's bytes into the caller's private staging directory.
pub async fn stage_module(
  stage_dir : String,
  label : String,
  source_path : String,
) -> String? {
  let source = try @fs.read_file_to_bytes(source_path) catch {
    _ => return None
  } noraise {
    bytes => bytes
  }
  let path = stage_dir + "/" + label + ".wasm"
  if write_private_file(path, source) {
    Some(path)
  } else {
    None
  }
}

///|
/// Create a unique staging directory with owner-only permissions.
pub async fn make_stage_dir(prefix : String) -> String {
  let dir = match @env.get_env_var("TMPDIR") {
    Some(d) if d != "" => d
    _ =>
      match @env.get_env_var("TEMP") {
        Some(d) if d != "" => d
        _ =>
          match @env.get_env_var("TMP") {
            Some(d) if d != "" => d
            _ => if is_directory("/tmp") { "/tmp" } else { return "" }
          }
      }
  }
  let mut made = ""
  let mut attempt = 0
  let tag = temp_entropy_tag(prefix)
  while attempt < 64 && made == "" {
    let cand = dir +
      "/" +
      prefix +
      "-" +
      @env.now().to_string() +
      "-" +
      tag +
      "-" +
      attempt.to_string()
    let ok = try {
      @asyncfs.mkdir(cand, permission=0o700)
      true
    } catch {
      _ => false
    } noraise {
      _ => true
    }
    if ok {
      made = cand
    } else {
      attempt = attempt + 1
    }
  }
  made
}

///|
/// Remove a file if present; used for the staged module and embedded script.
pub fn drop_file(path : String) -> Unit {
  let _ = @fs.remove_file(path) catch { _ => () }
}

///|
/// Remove this call's staged files and directory (best effort).
pub fn drop_stage_dir(dir : String) -> Unit {
  let entries = @fs.read_dir(dir) catch { _ => return }
  for entry in entries {
    drop_file(dir + "/" + entry)
  }
  let _ = @fs.remove_dir(dir) catch { _ => () }
}
