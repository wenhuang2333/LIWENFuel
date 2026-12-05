///|
/// 作业文件路径解析：C3 调用上下文与 C4 组件收据共用。

///|
/// 路径分隔符：`/` 或 `\`。
fn is_path_separator(code : UInt16) -> Bool {
  code == 0x2F || code == 0x5C
}

///|
/// 把作业文件路径解析为绝对或相对于作业目录的路径。
/// 识别 POSIX 绝对路径、Windows 盘符前缀与 UNC 路径。
fn job_resolve(base : String, path : String) -> String {
  if base == "" || base == "." {
    return path
  }
  if path.length() > 0 && is_path_separator(path[0]) {
    return path
  }
  if path.length() >= 2 && path[1].to_int() == 0x3A {
    return path
  }
  if is_path_separator(base[base.length() - 1]) {
    base + path
  } else {
    base + "/" + path
  }
}

///|
/// 作业文件所在目录；没有目录分量时返回当前目录。
fn job_parent_dir(path : String) -> String {
  let mut cut = -1
  for i in 0..<path.length() {
    if is_path_separator(path[i]) {
      cut = i
    }
  }
  if cut < 0 {
    "."
  } else if cut == 0 {
    "/"
  } else if cut == 2 && path[1].to_int() == 0x3A {
    path[0:3].to_owned()
  } else {
    path[0:cut].to_owned()
  }
}
