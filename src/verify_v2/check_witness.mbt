///|
/// 叶函数栈消除与帧权重的独立校验。
///
/// 权重递推与生产端同口径，但代码独立实现：验证器只读原始函数体 M0，
/// 不调用 `@policy`。

///|
/// 单函数帧权重上限。
pub const MAX_FRAME_WEIGHT_V2 : Int32 = 65536

///|
/// `WeightedFrame` 估算里一次调用的保守操作数栈增量。
const CALL_ALLOWANCE_V2 : Int32 = 8

///|
/// 估算函数体的最大操作数栈深度（保守上界）。
pub fn estimate_operand_depth_v2(body : @wasm.FuncBody) -> Int32 {
  let mut h = 0
  let mut max_h = 0
  let entries : Array[Int32] = [0]
  let instrs = body.instrs
  let mut i = 0
  while i < instrs.length() {
    let ins = instrs[i]
    let op = ins.opcode
    if op == 0x02 || op == 0x03 {
      entries.push(h)
    } else if op == 0x04 {
      h = h - 1
      if h < 0 {
        h = 0
      }
      entries.push(h)
    } else if op == 0x05 {
      h = entries[entries.length() - 1]
    } else if op == 0x0B {
      if entries.length() > 1 {
        let _ = entries.pop()
        h = entries[entries.length() - 1]
      } else {
        h = 0
      }
    } else if op == 0x0C {
      h = branch_height_v2(ins, entries)
    } else if op == 0x0D {
      h = h - 1
    } else if op == 0x0E {
      h = 0
    } else if op == 0x0F || op == 0x12 || op == 0x13 || op == 0x15 || op == 0x00 {
      h = 0
    } else if op == 0x10 || op == 0x11 || op == 0x14 {
      h = h + CALL_ALLOWANCE_V2
    } else if op == 0x1A {
      h = h - 1
    } else if op == 0x1B || op == 0x1C {
      h = h - 2
    } else if op == 0x20 || op == 0x23 {
      h = h + 1
    } else if op == 0x21 || op == 0x24 {
      h = h - 1
    } else if op == 0x22 {
      // local.tee：净零
    } else if op >= 0x25 && op <= 0x26 {
      if op == 0x26 {
        h = h - 2
      }
    } else if op >= 0x28 && op <= 0x35 {
      // 加载
    } else if op >= 0x36 && op <= 0x3E {
      h = h - 2
    } else if op == 0x3F {
      h = h + 1
    } else if op == 0x40 {
      // memory.grow
    } else if op >= 0x41 && op <= 0x44 {
      h = h + 1
    } else if op == 0x45 || op == 0x50 {
      // eqz
    } else if (op >= 0x46 && op <= 0x4F) || (op >= 0x51 && op <= 0x66) {
      h = h - 1
    } else if op == 0x67 ||
      op == 0x68 ||
      op == 0x69 ||
      op == 0x79 ||
      op == 0x7A ||
      op == 0x7B {
      // clz / ctz / popcnt
    } else if (op >= 0x6A && op <= 0x78) || (op >= 0x7C && op <= 0x8A) {
      h = h - 1
    } else if (op >= 0x8B && op <= 0x91) ||
      (op >= 0x99 && op <= 0x9F) ||
      (op >= 0xA7 && op <= 0xBF) {
      // 一元 / 转换 / 重解释
    } else if (op >= 0x92 && op <= 0x98) || (op >= 0xA0 && op <= 0xA6) {
      h = h - 1
    } else if op >= 0xC0 && op <= 0xC4 {
      // 符号扩展
    } else if op == 0xD0 || op == 0xD2 {
      h = h + 1
    } else if op == 0xD3 {
      h = h - 1
    } else if op >= 0xD1 && op <= 0xD6 {
      // ref 测试
    } else if op >= 0xFC00 && op <= 0xFC07 {
      // 饱和转换
    } else if op == 0xFC08 ||
      op == 0xFC0A ||
      op == 0xFC0B ||
      op == 0xFC0C ||
      op == 0xFC0E ||
      op == 0xFC11 {
      h = h - 3
    } else if op == 0xFC0F {
      h = h - 1
    } else if op == 0xFC10 {
      h = h + 1
    }
    if h < 0 {
      h = 0
    }
    if h > max_h {
      max_h = h
    }
    i = i + 1
  }
  max_h
}

///|
/// `br k` 目标结构入口的操作数栈高度。
fn branch_height_v2(ins : @wasm.Instr, entries : Array[Int32]) -> Int32 {
  match ins.imm {
    @wasm.Imm::Idx(k) =>
      if k >= 0 && k < entries.length() {
        entries[entries.length() - 1 - k]
      } else {
        0
      }
    _ => 0
  }
}

///|
/// 计算函数帧权重。
pub fn frame_weight_v2(
  body : @wasm.FuncBody,
  mode : @cost.StackLimitMode,
) -> Int32 {
  match mode {
    @cost.StackLimitMode::UnitDepth => 1
    @cost.StackLimitMode::WeightedFrame => {
      let locals = @wasm.func_local_count(body)
      let depth = estimate_operand_depth_v2(body)
      let raw = 1 + locals + (depth + 3) / 4
      if raw < 1 {
        1
      } else if raw > MAX_FRAME_WEIGHT_V2 {
        MAX_FRAME_WEIGHT_V2
      } else {
        raw
      }
    }
  }
}

///|
/// 检查函数体内是否含调用。
fn has_call_v2(instrs : Array[@wasm.Instr]) -> Bool {
  for ins in instrs {
    if ins.opcode >= 0x10 && ins.opcode <= 0x15 {
      return true
    }
  }
  false
}

///|
/// 收集函数体内直接调用的目标。
fn call_targets_v2(instrs : Array[@wasm.Instr]) -> Array[Int32] {
  let out : Array[Int32] = []
  for ins in instrs {
    if ins.opcode == 0x10 || ins.opcode == 0x12 {
      match ins.imm {
        @wasm.Imm::Idx(t) => if !out.contains(t) { out.push(t) }
        _ => ()
      }
    }
  }
  out
}

///|
/// 独立校验叶函数栈消除与调用方检查权重。
pub fn check_leaf_stack_v2(
  m0_bodies : Array[@wasm.FuncBody],
  abi : AbiV2,
  metered_bytes : Bytes,
  witness : @cert.OptWitness,
  flags : PolicyFlags,
  stack_infos : Array[StackInfoV2?],
  policy : @cost.PolicyIdentity,
  violations : Array[ViolationV2],
) -> Unit {
  if !flags.has_stack {
    for fw in witness.functions {
      if fw.elided_leaf_stack {
        push_violation(
          violations,
          VF_605,
          fw.func_index,
          -1,
          "未启用栈深策略却声明叶函数栈消除",
        )
      }
    }
    return
  }
  let mode = match policy.stack_depth {
    Some(s) => s.mode
    None => @cost.StackLimitMode::UnitDepth
  }
  let total = abi.n_imp_f + abi.orig_def_funcs
  let weights : Array[Int32] = Array::make(total, 0)
  let mut wi = 0
  while wi < abi.orig_def_funcs {
    weights[abi.n_imp_f + wi] = frame_weight_v2(m0_bodies[wi], mode)
    wi = wi + 1
  }
  let elided : Array[Bool] = Array::make(total, false)
  let witness_by_abs : Map[Int32, @cert.FuncOptWitness] = Map([])
  for fw in witness.functions {
    witness_by_abs.set(fw.func_index, fw)
    if fw.func_index >= 0 && fw.func_index < total {
      elided[fw.func_index] = fw.elided_leaf_stack
    }
  }
  // 调用方需要预留的直接叶被调余量。
  let margins : Array[Int32] = Array::make(total, 0)
  let mut gi = 0
  while gi < abi.orig_def_funcs {
    let abs_caller = abi.n_imp_f + gi
    for t in call_targets_v2(m0_bodies[gi].instrs) {
      if t >= 0 && t < total && elided[t] && weights[t] > margins[abs_caller] {
        margins[abs_caller] = weights[t]
      }
    }
    gi = gi + 1
  }
  // 函数声明集合（导出、元素段与 start）。
  let scope = try @wasm.scan_ref_func_scope(metered_bytes) catch {
    _ => {
      push_violation(
        violations,
        VF_605,
        -1,
        -1,
        "无法解析函数声明集合，叶消除不可证明",
      )
      return
    }
  } noraise {
    v => v
  }
  for fw in witness.functions {
    let abs = fw.func_index
    if abs < abi.n_imp_f || abs >= total {
      push_violation(
        violations,
        VF_605,
        abs,
        -1,
        "见证函数索引不在定义函数范围内",
      )
      continue
    }
    if fw.leaf_callee_margin != margins[abs] {
      push_violation(
        violations,
        VF_605,
        abs,
        -1,
        "leaf_callee_margin 与独立重算不一致",
      )
    }
    let body = m0_bodies[abs - abi.n_imp_f]
    if fw.elided_leaf_stack {
      if !flags.elide_leaf {
        push_violation(
          violations,
          VF_605,
          abs,
          -1,
          "策略未启用叶函数栈消除，见证却声明已消除",
        )
      }
      if has_call_v2(body.instrs) {
        push_violation(
          violations,
          VF_605,
          abs,
          -1,
          "声明消除的叶函数含调用指令",
        )
      }
      let mut exported = false
      for e in scope.export_uses {
        if e.kind == "func" && e.value == abs {
          exported = true
        }
      }
      if exported {
        push_violation(
          violations,
          VF_605,
          abs,
          -1,
          "声明消除的函数被导出",
        )
      }
      match scope.start_index {
        Some(s) =>
          if s == abs {
            push_violation(
              violations,
              VF_605,
              abs,
              -1,
              "声明消除的函数是 start 入口",
            )
          }
        None => ()
      }
      if scope.declared.contains(abs) {
        push_violation(
          violations,
          VF_605,
          abs,
          -1,
          "声明消除的函数被元素段或 ref.func 声明",
        )
      }
      for u in scope.elem_func_uses {
        if u.value == abs {
          push_violation(
            violations,
            VF_605,
            abs,
            -1,
            "声明消除的函数出现在元素段",
          )
        }
      }
      for ins in body.instrs {
        if ins.opcode == 0xD2 {
          match ins.imm {
            @wasm.Imm::Idx(t) =>
              if t == abs {
                push_violation(
                  violations,
                  VF_605,
                  abs,
                  -1,
                  "声明消除的函数被 ref.func 引用",
                )
              }
            _ => ()
          }
        }
      }
      match stack_infos[abs] {
        Some(_) =>
          push_violation(
            violations,
            VF_605,
            abs,
            -1,
            "声明消除的函数仍带栈守卫",
          )
        None => ()
      }
    } else {
      match stack_infos[abs] {
        Some(info) => {
          if info.commit_weight != weights[abs] {
            push_violation(
              violations,
              VF_605,
              abs,
              -1,
              "提交权重与独立重算的本帧权重不一致",
            )
          }
          let need = weights[abs] + margins[abs]
          if info.check_weight < need {
            push_violation(
              violations,
              VF_605,
              abs,
              -1,
              "检查权重小于本帧权重加直接叶被调余量",
            )
          }
        }
        None => ()
      }
    }
  }
}
