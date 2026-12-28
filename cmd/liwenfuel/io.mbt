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
/// 原子写字节：同目录唯一临时文件 + rename。`path == "-"` 时写标准输出。
///
/// 临时文件不能是固定名字 `path.lwtmp`：两个进程同时写同一个目标时会
/// 互相覆盖、互相删除，最后 rename 的内容可能既不属于 A 也不属于 B。
/// 这里改用 `path.lwtmp.<时间戳>.<序号>`，并用 **CreateNew** 独占创建；
/// 命名冲突时换下一个序号重试。失败路径只删除自己创建的那个文件。
///
/// 并发写同一最终目标的语义：**最后成功完成 rename 的进程获胜**；
/// 本工具不在目标文件上加锁（锁会跨进程生命周期，CI 里难以安全回收）。
let io_tmp_seq : Array[Int32] = [0]

///|
/// 进程内混淆种子（时间戳 + 单调序号 + 参数摘要），降低同毫秒碰撞概率。
fn temp_entropy_tag(salt : String) -> String {
  let seq = io_tmp_seq[0]
  io_tmp_seq[0] = seq + 1
  let mut h : UInt64 = 14695981039346656037UL
  let mix = fn(s : String) {
    let raw = @utf8.encode(s)
    let mut k = 0
    while k < raw.length() {
      h = (h ^ raw[k].to_int().to_uint64()) * 1099511628211UL
      k = k + 1
    }
    h = (h ^ 0xFFUL) * 1099511628211UL
  }
  mix(salt)
  mix(@env.now().to_string())
  mix(seq.to_string())
  for a in @env.args() {
    mix(a)
  }
  h.to_string()
}

///|
pub async fn write_output_atomic(
  path : String,
  content : Bytes,
  permission~ : Int32 = 0o644,
) -> Bool {
  if path == "-" {
    @asyncstdio.stdout.write(content)
    return true
  }
  let mut attempt = 0
  let mut tmp = ""
  let mut fh : @asyncfs.File? = None
  let tag = temp_entropy_tag(path)
  // 64 次尝试足够覆盖同一时间戳下的高并发；冲突时序号递增。
  while attempt < 64 && fh is None {
    let cand = path +
      ".lwtmp." +
      @env.now().to_string() +
      "." +
      tag +
      "." +
      attempt.to_string()
    let f = try
      @asyncfs.create(
        cand,
        allow_existing=false,
        permission~,
        sync=@asyncfs.SyncMode::Full,
      )
    catch {
      _ => None
    } noraise {
      file => Some(file)
    }
    match f {
      Some(file) => {
        tmp = cand
        fh = Some(file)
      }
      None => attempt = attempt + 1
    }
  }
  let file = match fh {
    Some(file) => file
    None => {
      eprintln("cannot create a unique temporary file for " + path)
      return false
    }
  }
  let wrote = try {
    file.write(content)
    true
  } catch {
    _ => false
  }
  file.close()
  if !wrote {
    let _ = @asyncfs.remove(tmp) catch { _ => () }
    eprintln("cannot write " + path)
    return false
  }
  // rename 原子替换目标；失败只清理本次创建的临时文件。
  let moved = try {
    @asyncfs.rename(tmp, path, replace=true)
    true
  } catch {
    _ => false
  }
  if !moved {
    let _ = @asyncfs.remove(tmp) catch { _ => () }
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
pub fn aggregate_exit(codes : Array[Int32]) -> Int32 {
  let mut worst = 0
  for c in codes {
    if c > worst {
      worst = c
    }
  }
  worst
}
