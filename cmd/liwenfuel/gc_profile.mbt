///|
/// `gc-profile` 与 `gc-admit`：Phase A 受限 Wasm-GC 子集的关闭 Profile。
///
/// `gc-profile` 发布版本化目录：全部标准 GC 指令与类型形式、当前支持集
/// （为空）和模块形状。`gc-admit` 把一次 Core 解码的观察结果映射成准入
/// 报告；任何 GC 构造都返回 `rejected` 与错误码 LF-E002，不产生部分
/// 计量模块。
///
/// 退出码：`gc-profile` 0 成功、1 用法、2 写文件失败；`gc-admit` 0 未
/// 观察到 GC、3 拒绝（LF-E002）、2 畸形或资源上限、1 用法。

///|
async fn cmd_gc_profile(argv : Array[String]) -> Int32 {
  let opts = parse_opts(argv, 2) catch {
    e => {
      eprintln(describe_usage(e))
      return 1
    }
  }
  if opts.positional.length() != 0 {
    eprintln(
      "usage: liwenfuel gc-profile [--profile VERSION] [--json] [-o FILE]",
    )
    return 1
  }
  let profile = match opts.profile {
    None => @gcprofile.gc_profile()
    Some("gc-restricted-0") => @gcprofile.gc_profile()
    Some("gc-restricted-1") => @gcprofile.gc_profile_v1()
    Some("gc-restricted-2") => @gcprofile.gc_profile_v2()
    Some(other) => {
      eprintln("unknown GC profile: " + other)
      return 1
    }
  }
  let text = profile.to_json() + "\n"
  match opts.output {
    Some(path) if path != "-" => {
      if !write_text_atomic(path, text) {
        eprintln("cannot write the GC profile report")
        return 2
      }
      if opts.json {
        println(text)
      } else {
        print_gc_profile_summary(profile)
      }
    }
    _ =>
      if opts.json {
        println(text)
      } else {
        print_gc_profile_summary(profile)
      }
  }
  0
}

///|
async fn cmd_gc_admit(argv : Array[String]) -> Int32 {
  let opts = parse_opts(argv, 2) catch {
    e => {
      eprintln(describe_usage(e))
      return 1
    }
  }
  if opts.positional.length() != 1 {
    eprintln(
      "usage: liwenfuel gc-admit <module.wasm> [--profile VERSION] [--json] [-o FILE]",
    )
    return 1
  }
  let bytes = match read_input_or_stdin(opts.positional[0]) {
    Some(value) => value
    None => return 2
  }
  match
    (try @wasm.decode_module(bytes) catch {
      _ => None
    } noraise {
      m => Some(m)
    }) {
    Some(m) =>
      match validate_module_limits(m) {
        Some(msg) => {
          eprintln(msg)
          return 2
        }
        None => ()
      }
    None => ()
  }
  let admission = match opts.profile {
    None => @gcprofile.admit_gc(bytes)
    Some("gc-restricted-0") => @gcprofile.admit_gc(bytes)
    Some("gc-restricted-1") => @gcprofile.admit_gc_v1(bytes)
    Some("gc-restricted-2") => @gcprofile.admit_gc_v2(bytes)
    Some(other) => {
      eprintln("unknown GC profile: " + other)
      return 1
    }
  }
  let text = admission.to_json() + "\n"
  match opts.output {
    Some(path) if path != "-" => {
      if !write_text_atomic(path, text) {
        eprintln("cannot write the GC admission report")
        return 2
      }
      if opts.json {
        println(text)
      } else {
        print_gc_admission_summary(admission)
      }
    }
    _ =>
      if opts.json {
        println(text)
      } else {
        print_gc_admission_summary(admission)
      }
  }
  @gcprofile.gc_admission_exit_code(admission.status)
}

///|
fn print_gc_profile_summary(profile : @gcprofile.GcProfile) -> Unit {
  println(
    "gc-profile: " + profile.profile_version + " (" + profile.status + ")",
  )
  println(
    "  cost_model=" + profile.cost_model + " gc_cost=" + profile.cost_status,
  )
  println(
    "  instructions=" +
    profile.instructions.length().to_string() +
    " supported=" +
    profile.supported_instructions.length().to_string() +
    " types=" +
    profile.type_forms.length().to_string() +
    " supported=" +
    profile.supported_types.length().to_string(),
  )
  println("  profile_sha256=" + profile.profile_sha256)
  for line in profile.module_shape {
    println("  shape=" + line)
  }
}

///|
fn print_gc_admission_summary(admission : @gcprofile.GcAdmission) -> Unit {
  println(
    "gc-admit: " + admission.status + " (" + admission.profile_version + ")",
  )
  println("  module_sha256=" + admission.module_sha256)
  println("  profile_sha256=" + admission.profile_sha256)
  if admission.code is Some(code) {
    println("  code=" + code)
  }
  if admission.feature is Some(feature) {
    println("  feature=" + feature)
  }
  println("  offset=" + int_text_int(admission.offset))
  println("  " + admission.reason)
}

///|
fn int_text_int(value : Int32?) -> String {
  match value {
    Some(value) => value.to_string()
    None => "-"
  }
}
