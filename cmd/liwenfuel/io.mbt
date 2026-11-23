///|
/// CLI 的输入输出工程化（路线图 §3.7 / Phase 4）。
///
/// - **原子写入**：先写同目录临时文件再 `rename` 覆盖目标。中途失败不会
///   留下半截文件，也不会破坏目标路径上原有的文件。
/// - **stdin/stdout 管道**：路径 `-` 分别表示标准输入/标准输出。
/// - **批量目录**：输入为目录时逐文件处理，按最坏退出码汇总。

///|
/// 读输入：`-` 走标准输入，否则读文件。失败打印并返回 `None`。
pub async fn read_input_or_stdin(path : String) -> Bytes? {
  if path == "-" {
    let data = @asyncstdio.stdin.read_all()
    return Some(data.binary())
  }
  try @fs.read_file_to_bytes(path) catch {
    _ => {
      eprintln("cannot read " + path)
      None
    }
  } noraise {
    b => Some(b)
  }
}

///|
/// 原子写字节：临时文件 + rename。`path == "-"` 时写标准输出。
pub async fn write_output_atomic(path : String, content : Bytes) -> Bool {
  if path == "-" {
    @asyncstdio.stdout.write(content)
    return true
  }
  let tmp = path + ".lwtmp"
  // 先写临时文件；失败则清理并返回 false，目标文件保持原状。
  let ok = try {
    @fs.write_bytes_to_file(tmp, content)
    true
  } catch {
    _ => false
  }
  if !ok {
    eprintln("cannot write " + path)
    return false
  }
  // rename 原子替换目标。
  let moved = try {
    @asyncfs.rename(tmp, path, replace=true)
    true
  } catch {
    _ => false
  }
  if !moved {
    let _ = try {
      @fs.remove_file(tmp)
    } catch {
      _ => ()
    }
    eprintln("cannot replace " + path)
    return false
  }
  true
}

///|
/// 原子写字符串（用于 JSON 报告）。
pub async fn write_text_atomic(path : String, content : String) -> Bool {
  if path == "-" {
    @asyncstdio.stdout.write(content)
    return true
  }
  write_output_atomic(path, @utf8.encode(content))
}

///|
/// 判断路径是否为目录（用于批量模式）。
pub fn is_directory(path : String) -> Bool {
  try @fs.is_dir(path) catch {
    _ => false
  } noraise {
    v => v
  }
}

///|
/// 列出目录下指定后缀的文件名（升序，确定性）。
pub fn list_files_with_suffix(dir : String, suffix : String) -> Array[String] {
  let out : Array[String] = []
  let entries = try @fs.read_dir(dir) catch {
    _ => return out
  } noraise {
    e => e
  }
  for name in entries {
    if name.has_suffix(suffix) {
      out.push(name.to_string())
    }
  }
  out.sort()
  out
}

///|
/// 批量退出码汇总：全部成功为 0，否则取最大的非零码（最严重）。
pub fn aggregate_exit(codes : Array[Int]) -> Int {
  let mut worst = 0
  for c in codes {
    if c > worst {
      worst = c
    }
  }
  worst
}
