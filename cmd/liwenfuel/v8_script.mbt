///|
/// Locating the V8 executor script.
///
/// A published CLI is a single executable; `script/v8_exec.mjs` is not next
/// to it. The executor source is embedded at build time and materialised into
/// a per-call private directory, so `--engine v8` works outside the checkout.
///
/// Resolution order:
///   1. `LIWENFUEL_V8_EXEC` (explicit path);
///   2. `script/v8_exec.mjs` in the current directory (development checkout);
///   3. embedded source written into `stage_dir`.

///|
/// True when `path` can be read. Used instead of a stat call because the
/// Verifier and the executor both only care about readability.
fn file_readable(path : String) -> Bool {
  let ok = try {
    let _ = @fs.read_file_to_bytes(path)
    true
  } catch {
    _ => false
  } noraise {
    v => v
  }
  ok
}

///|
/// Return the executor script path for this call. `stage_dir` must already
/// exist and be private to this process; the embedded copy is written there.
pub fn v8_exec_script(stage_dir : String) -> String {
  match @env.get_env_var("LIWENFUEL_V8_EXEC") {
    Some(p) => return p
    None => ()
  }
  if file_readable("script/v8_exec.mjs") {
    return "script/v8_exec.mjs"
  }
  let p = stage_dir + "/v8_exec.mjs"
  let _ = @fs.write_string_to_file(p, V8_EXEC_SOURCE) catch {
    _ => ()
  }
  p
}

///|
/// Create a unique staging directory. Returns "" when 64 attempts all collide.
pub fn make_stage_dir(prefix : String) -> String {
  let dir = @env.get_env_var("TMPDIR").unwrap_or("/tmp")
  let mut made = ""
  let mut attempt = 0
  while attempt < 64 && made == "" {
    let cand = dir + "/" + prefix + "-" + @env.now().to_string() + "-" + attempt.to_string()
    let ok = try {
      @fs.create_dir(cand)
      true
    } catch {
      _ => false
    } noraise {
      v => v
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
  let _ = try {
    @fs.remove_file(path)
  } catch {
    _ => ()
  }
}

///|
/// Remove a staging directory if empty (best effort).
pub fn drop_stage_dir(dir : String) -> Unit {
  let _ = try {
    @fs.remove_dir(dir)
  } catch {
    _ => ()
  }
}
