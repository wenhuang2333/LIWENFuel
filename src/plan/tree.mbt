///|
/// 指令树。plan 把平铺指令先建成树，再递归切段（DOC-06 §6.2）。
///
/// verify 用的是平铺扫描（DOC-06 §6.4）。两套实现刻意不同，
/// 以避免共模错误（ADR-008）。
pub(all) enum Tree {
  /// 普通指令
  Plain(@wasm.Instr)
  /// 结构块：block / loop，带分支体
  Block(@wasm.Instr, Array[Tree])
  /// if，带 then 与 else 两个分支
  If(@wasm.Instr, Array[Tree], Array[Tree])
  /// 函数末尾的 `end`
  End(@wasm.Instr)
}

///|
/// 构建结果：序列、新的读位置、是否遇到 `end`。
pub(all) struct Built {
  /// 序列
  items : Array[Tree]
  /// 新的读位置
  pos : Int
  /// 是否遇到匹配的 `end`
  saw_end : Bool
}

///|
/// 把平铺指令序列建成树。
///
/// 嵌套深度上限 1000 层（NFR-07）。
pub fn build_tree(instrs : Array[@wasm.Instr]) -> Array[Tree] raise @wasm.LfError {
  let r = build_seq(instrs, 0, 0, false)
  r.items
}

///|
/// 从 `pos` 开始构建一段序列。
///
/// `stop_at_end` 为真时，遇到匹配的 `end` 即返回并由调用方消费该 `end`；
/// 为假时（函数体顶层）遇到的 `end` 保留为 `Tree::End`。
fn build_seq(
  instrs : Array[@wasm.Instr],
  start_pos : Int,
  depth : Int,
  stop_at_end : Bool,
) -> Built raise @wasm.LfError {
  if depth > 1000 {
    raise @wasm.LfError::LimitExceeded("control nesting depth")
  }
  let out : Array[Tree] = []
  let mut pos = start_pos
  while pos < instrs.length() {
    let instr = instrs[pos]
    if instr.opcode == 0x0B {
      // end
      if stop_at_end {
        return { items: out, pos: pos + 1, saw_end: true }
      } else {
        out.push(Tree::End(instr))
        pos = pos + 1
      }
    } else if instr.opcode == 0x02 || instr.opcode == 0x03 {
      // block / loop
      pos = pos + 1
      let body = build_seq(instrs, pos, depth + 1, true)
      pos = body.pos
      out.push(Tree::Block(instr, body.items))
    } else if instr.opcode == 0x04 {
      // if
      pos = pos + 1
      let then_body = build_seq(instrs, pos, depth + 1, true)
      pos = then_body.pos
      let else_body : Array[Tree] = []
      if pos < instrs.length() && instrs[pos].opcode == 0x05 {
        // else
        pos = pos + 1
        let eb = build_seq(instrs, pos, depth + 1, true)
        pos = eb.pos
        for x in eb.items {
          else_body.push(x)
        }
      }
      out.push(Tree::If(instr, then_body.items, else_body))
    } else {
      out.push(Tree::Plain(instr))
      pos = pos + 1
    }
  }
  { items: out, pos, saw_end: false }
}
