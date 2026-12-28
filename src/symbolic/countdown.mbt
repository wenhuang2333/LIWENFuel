///|
/// Proof for an empty-signature block/loop with an unsigned i32 countdown.
pub(all) struct CountdownProof {
  counter_param : Int32
  end_index : Int32
  zero_check_cost : Int64
  iteration_cost : Int64
}

///|
/// Count writes once per function. Non-parameters are outside the invocation domain.
pub fn parameter_writes(
  instrs : Array[@wasm.Instr],
  count : Int32,
) -> Array[Int32] {
  let writes : Array[Int32] = Array::make(count, 0)
  for instr in instrs {
    if instr.opcode == 0x21 || instr.opcode == 0x22 {
      match instr.imm {
        @wasm.Imm::Idx(idx) if idx >= 0 && idx < count => writes[idx] += 1
        _ => ()
      }
    }
  }
  writes
}

///|
/// Recognize this control flow, allowing fixed-cost straight-line work in the body.
///
/// block
///   loop
///     local.get counter; i32.eqz; br_if 1
///     ...
///     local.get counter; i32.const 1; i32.sub; local.set counter; br 0
///   end
/// end
///
/// The guard prevents unsigned underflow. The unique write makes the incoming
/// argument the initial counter. Each back edge decreases it by one.
pub fn prove_countdown(
  instrs : Array[@wasm.Instr],
  loop_index : Int32,
  param_types : Array[Byte],
  writes : Array[Int32],
  cm : @cost.CostModel,
) -> CountdownProof? {
  if loop_index < 1 || loop_index >= instrs.length() - 10 {
    return None
  }
  let block_op = instrs[loop_index - 1]
  let loop_op = instrs[loop_index]
  if block_op.opcode != 0x02 ||
    !(block_op.imm is BlockType(b'\x40')) ||
    loop_op.opcode != 0x03 ||
    !(loop_op.imm is BlockType(b'\x40')) {
    return None
  }
  let head = loop_index + 1
  let counter = match instrs[head] {
    { opcode: 0x20, imm: Idx(idx), .. } if idx >= 0 &&
      idx < param_types.length() &&
      idx < writes.length() &&
      param_types[idx] == b'\x7F' &&
      writes[idx] == 1 => idx
    _ => return None
  }
  if instrs[head + 1].opcode != 0x45 ||
    !countdown_index(instrs[head + 2], 0x0D, 1) {
    return None
  }
  let mut back_edge = head + 3
  while back_edge < instrs.length() &&
        countdown_body_op(instrs[back_edge].opcode) {
    back_edge += 1
  }
  if back_edge < head + 7 ||
    back_edge >= instrs.length() - 2 ||
    !countdown_index(instrs[back_edge], 0x0C, 0) ||
    instrs[back_edge + 1].opcode != 0x0B ||
    instrs[back_edge + 2].opcode != 0x0B {
    return None
  }
  let decrement = back_edge - 4
  let one = instrs[decrement + 1]
  if !countdown_index(instrs[decrement], 0x20, counter) ||
    one.opcode != 0x41 ||
    !(one.imm is I32(1)) ||
    instrs[decrement + 2].opcode != 0x6B ||
    !countdown_index(instrs[decrement + 3], 0x21, counter) {
    return None
  }
  let mut guard_cost = 0L
  for i in head..<(head + 3) {
    guard_cost += cm.segment_cost(instrs[i].opcode).to_int64()
  }
  let mut iteration_cost = guard_cost
  for i in (head + 3)..<=back_edge {
    iteration_cost += cm.segment_cost(instrs[i].opcode).to_int64()
  }
  let exit_cost = cm.segment_cost(0x0B).to_int64()
  Some({
    counter_param: counter,
    end_index: back_edge + 2,
    zero_check_cost: cm.segment_cost(0x03).to_int64() +
    guard_cost +
    exit_cost * 2L,
    iteration_cost,
  })
}

///|
fn countdown_index(instr : @wasm.Instr, opcode : Int32, index : Int32) -> Bool {
  instr.opcode == opcode && instr.imm is Idx(target) && target == index
}

///|
fn countdown_body_op(opcode : Int32) -> Bool {
  match opcode {
    0x02..<=0x15
    | 0xD5
    | 0xD6
    | 0x40
    | 0xFC08
    | 0xFC0A
    | 0xFC0B
    | 0xFC0C
    | 0xFC0E => false
    _ => true
  }
}
