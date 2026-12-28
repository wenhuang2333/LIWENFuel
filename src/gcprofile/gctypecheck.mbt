///|
/// GC 类型完整性检查（远期规划 §3.2 第一条与输入变化验收表）。
///
/// 在 `gc-type-graph` 的结构图之上检查一组可独立复算的规则：
/// 具体类型索引在界内、每个类型至多一个 supertype、supertype 与本类型
/// 种类一致、supertype 不能是 final、结构/数组字段匹配（可变字段不变、
/// 不可变字段协变）、函数签名匹配（参数逆变、结果协变），以及代码节
/// 中 GC 指令与 Core 指令的类型操作数（类型索引、堆类型与字段索引）界内
/// 且种类匹配，并检查导入、函数、表、全局、元素段与函数局部中的类型引用。
/// 栈上的运行期类型检查不在本检查范围内，报告中列出。
///
/// 本检查不改变 `gc-restricted-0` 的准入结论：含 GC 类型的模块仍由
/// `gc-admit` 返回 `LF-E002`。

///|
/// `gc-type-check-v1` 报告 schema 版本。
pub const GC_TYPE_CHECK_SCHEMA_VERSION : String = "gc-type-check-v1"

///|
/// 一条 GC 类型完整性检查问题记录。
pub(all) struct GcTypeIssue {
  code : String
  type_index : Int32
  offset : Int32
  detail : String
}

///|
/// GC 类型完整性检查报告。
pub(all) struct GcTypeCheckReport {
  schema_version : String
  profile_version : String
  status : String
  module_sha256 : String
  type_count : Int32
  supertype_edges : Int32
  concrete_refs : Int32
  runtime_type_uses : Int32
  module_type_uses : Int32
  checks : Array[String]
  not_checked : Array[String]
  admission_unchanged : Bool
  receipt_ready : Bool
  issues : Array[GcTypeIssue]
  check_sha256 : String
}

///|
/// 本检查执行的二十条规则，顺序固定。
fn gc_type_check_rules() -> Array[String] {
  [
    "type-index-bounds", "type-reference-order", "supertype-count", "supertype-kind",
    "supertype-final", "field-subtyping", "function-signature-subtyping", "gc-instruction-type-use",
    "gc-defaultable-storage-use", "field-access-compatibility", "array-copy-element-compatibility",
    "gc-segment-use", "core-instruction-type-use", "call-indirect-table-use", "ref-func-use",
    "table-defaultability", "element-segment-table-use", "module-shape-type-use",
    "limits-min-max-order", "memory-page-limit",
  ]
}

///|
/// 明确不在本检查内的规则，避免把 `valid` 读成完整合法性。
fn gc_type_check_exclusions() -> Array[String] {
  ["stack-type-validity"]
}

///|
/// 扫描渲染后的值类型文本中的 `type#N` 具体引用。
fn gc_type_refs_in(text : String) -> Array[Int32] {
  let bytes = @utf8.encode(text)
  let out : Array[Int32] = []
  let n = bytes.length()
  let mut i = 0
  while i + 5 <= n {
    if bytes[i] == b't' &&
      bytes[i + 1] == b'y' &&
      bytes[i + 2] == b'p' &&
      bytes[i + 3] == b'e' &&
      bytes[i + 4] == b'#' {
      let mut j = i + 5
      let mut value = 0
      let mut digits = 0
      while j < n && bytes[j] >= b'0' && bytes[j] <= b'9' {
        value = value * 10 + (bytes[j].to_int() - 48)
        j = j + 1
        digits = digits + 1
      }
      if digits > 0 {
        out.push(value)
      }
      i = j
    } else {
      i = i + 1
    }
  }
  out
}

///|
/// 检查一个值类型文本里的具体引用，返回引用个数。
fn gc_type_check_ref_text(
  text : String,
  label : String,
  type_def : @wasm.GcTypeDef,
  type_count : Int32,
  group_end : Int32,
  issues : Array[GcTypeIssue],
) -> Int32 {
  let refs = gc_type_refs_in(text)
  for index in refs {
    if index >= type_count {
      issues.push({
        code: "type-index-out-of-bounds",
        type_index: type_def.index,
        offset: type_def.offset,
        detail: "type " +
        type_def.index.to_string() +
        " " +
        label +
        " references type#" +
        index.to_string() +
        " but the module has " +
        type_count.to_string() +
        " types",
      })
    } else if index >= group_end {
      issues.push({
        code: "forward-type-reference",
        type_index: type_def.index,
        offset: type_def.offset,
        detail: "type " +
        type_def.index.to_string() +
        " " +
        label +
        " references type#" +
        index.to_string() +
        " but only types defined before this type or in its rec group are in scope",
      })
    }
  }
  refs.length()
}

///|
/// 解析后的值类型：基本类型或可空/非空引用。
priv enum GctValue {
  GctPrimitive(String)
  GctReference(Bool, String)
}

///|
fn gct_value(text : String) -> GctValue {
  if text.has_prefix("(ref null ") {
    GctReference(
      true,
      text.replace(old="(ref null ", new="").replace(old=")", new=""),
    )
  } else if text.has_prefix("(ref ") {
    GctReference(
      false,
      text.replace(old="(ref ", new="").replace(old=")", new=""),
    )
  } else if text == "funcref" {
    GctReference(true, "func")
  } else if text == "externref" {
    GctReference(true, "extern")
  } else {
    GctPrimitive(text)
  }
}

///|
fn gct_type_index(heap : String) -> Int32? {
  if !heap.has_prefix("type#") {
    return None
  }
  let digits = heap.replace(old="type#", new="")
  let bytes = @utf8.encode(digits)
  if bytes.length() == 0 {
    return None
  }
  let mut value = 0
  let mut i = 0
  while i < bytes.length() {
    let c = bytes[i]
    if c < b'0' || c > b'9' {
      return None
    }
    value = value * 10 + (c.to_int() - 48)
    i = i + 1
  }
  Some(value)
}

///|
/// 具体类型沿声明的 supertype 链到达目标。越界的链端点由独立规则报告，
/// 这里视为匹配，避免同一缺陷重复计错。
fn gct_concrete_sub(
  types : Array[@wasm.GcTypeDef],
  sub : Int32,
  sup : Int32,
) -> Bool {
  if sub < 0 || sup < 0 || sub >= types.length() || sup >= types.length() {
    true
  } else if sub == sup {
    true
  } else {
    let definition = types[sub]
    let mut found = false
    for parent in definition.supertypes {
      if parent == sup || gct_concrete_sub(types, parent, sup) {
        found = true
      }
    }
    found
  }
}

///|
fn gct_concrete_abstract(
  types : Array[@wasm.GcTypeDef],
  sub : Int32,
  sup : String,
) -> Bool {
  if sub < 0 || sub >= types.length() {
    return true
  }
  let kind = types[sub].kind
  if kind == "struct" {
    sup == "struct" || sup == "eq" || sup == "any"
  } else if kind == "array" {
    sup == "array" || sup == "eq" || sup == "any"
  } else if kind == "func" {
    sup == "func"
  } else {
    false
  }
}

///|
fn gct_abstract_concrete(
  types : Array[@wasm.GcTypeDef],
  sub : String,
  sup : Int32,
) -> Bool {
  if sup < 0 || sup >= types.length() {
    return true
  }
  let kind = types[sup].kind
  (sub == "none" && (kind == "struct" || kind == "array")) ||
  (sub == "nofunc" && kind == "func")
}

///|
fn gct_abstract_sub(sub : String, sup : String) -> Bool {
  if sub == sup {
    true
  } else if sub == "none" {
    sup == "any" ||
    sup == "eq" ||
    sup == "i31" ||
    sup == "struct" ||
    sup == "array"
  } else if sub == "i31" || sub == "struct" || sub == "array" {
    sup == "eq" || sup == "any"
  } else if sub == "eq" {
    sup == "any"
  } else if sub == "nofunc" {
    sup == "func"
  } else if sub == "noextern" {
    sup == "extern"
  } else if sub == "noexn" {
    sup == "exn"
  } else {
    false
  }
}

///|
fn gct_heap_sub(
  types : Array[@wasm.GcTypeDef],
  sub : String,
  sup : String,
) -> Bool {
  match (gct_type_index(sub), gct_type_index(sup)) {
    (Some(left), Some(right)) => gct_concrete_sub(types, left, right)
    (Some(left), None) => gct_concrete_abstract(types, left, sup)
    (None, Some(right)) => gct_abstract_concrete(types, sub, right)
    (None, None) => gct_abstract_sub(sub, sup)
  }
}

///|
fn gct_value_sub(
  types : Array[@wasm.GcTypeDef],
  sub : String,
  sup : String,
) -> Bool {
  match (gct_value(sub), gct_value(sup)) {
    (GctPrimitive(left), GctPrimitive(right)) => left == right
    (GctReference(sub_nullable, sub_heap), GctReference(sup_nullable, sup_heap)) =>
      (sub_nullable == sup_nullable || (!sub_nullable && sup_nullable)) &&
      gct_heap_sub(types, sub_heap, sup_heap)
    _ => false
  }
}

///|
fn gct_value_equal(
  types : Array[@wasm.GcTypeDef],
  left : String,
  right : String,
) -> Bool {
  gct_value_sub(types, left, right) && gct_value_sub(types, right, left)
}

///|
fn gct_seen_has(seen : Array[Int32], left : Int32, right : Int32) -> Bool {
  let mut found = false
  let mut i = 0
  while i + 1 < seen.length() {
    if seen[i] == left && seen[i + 1] == right {
      found = true
    }
    i = i + 2
  }
  found
}

///|
/// 两个堆类型是否结构等价。具体类型按定义逐层比较，递归对用已访问集合
/// 截断；抽象堆类型只按名称相等。这是显式 supertype 关系之外的补充，
/// 用于 `array.copy` 的元素兼容性。
fn gct_heap_equiv(
  types : Array[@wasm.GcTypeDef],
  left : String,
  right : String,
  seen : Array[Int32],
) -> Bool {
  match (gct_type_index(left), gct_type_index(right)) {
    (Some(a), Some(b)) => gct_concrete_equiv(types, a, b, seen)
    (None, None) => left == right
    _ => false
  }
}

///|
/// 两个值类型是否结构等价：基本类型同名，引用类型空性一致且堆类型等价。
fn gct_value_equiv(
  types : Array[@wasm.GcTypeDef],
  left : String,
  right : String,
  seen : Array[Int32],
) -> Bool {
  match (gct_value(left), gct_value(right)) {
    (GctPrimitive(a), GctPrimitive(b)) => a == b
    (GctReference(an, ah), GctReference(bn, bh)) =>
      an == bn && gct_heap_equiv(types, ah, bh, seen)
    _ => false
  }
}

///|
/// 具体类型所属 rec group 的起点与成员数。普通类型视为长度为 1 的隐式
/// rec group，环内引用只能在组内按相同成员位置对齐。
fn gct_group_bounds(
  types : Array[@wasm.GcTypeDef],
  index : Int32,
) -> (Int32, Int32) {
  match types[index].rec_group {
    None => (index, 1)
    Some(group) => {
      let mut start = index
      let mut moving = true
      while moving && start > 0 {
        let same = match types[start - 1].rec_group {
          Some(value) => value == group
          None => false
        }
        if same {
          start = start - 1
        } else {
          moving = false
        }
      }
      let mut end = index + 1
      let mut growing = true
      while growing && end < types.length() {
        let same = match types[end].rec_group {
          Some(value) => value == group
          None => false
        }
        if same {
          end = end + 1
        } else {
          growing = false
        }
      }
      (start, end - start)
    }
  }
}

///|
/// 单个 rec group 成员的结构比较：只比较该类型自身的 kind、参数/结果、
/// 字段可变性与存储、final 与 supertype；嵌套具体引用仍走整组等价。
fn gct_member_shape_equiv(
  types : Array[@wasm.GcTypeDef],
  left : Int32,
  right : Int32,
  seen : Array[Int32],
) -> Bool {
  let a = types[left]
  let b = types[right]
  let mut ok = true
  if a.kind != b.kind {
    ok = false
  } else if a.kind == "func" {
    if a.params.length() != b.params.length() ||
      a.results.length() != b.results.length() {
      ok = false
    } else {
      let mut i = 0
      while i < a.params.length() {
        if !gct_value_equiv(types, a.params[i], b.params[i], seen) {
          ok = false
        }
        i = i + 1
      }
      let mut r = 0
      while r < a.results.length() {
        if !gct_value_equiv(types, a.results[r], b.results[r], seen) {
          ok = false
        }
        r = r + 1
      }
    }
  } else if a.fields.length() != b.fields.length() {
    ok = false
  } else {
    let mut i = 0
    while i < a.fields.length() {
      if a.fields[i].mutable != b.fields[i].mutable ||
        !gct_value_equiv(types, a.fields[i].storage, b.fields[i].storage, seen) {
        ok = false
      }
      i = i + 1
    }
  }
  if ok {
    if a.is_final != b.is_final ||
      a.supertypes.length() != b.supertypes.length() {
      ok = false
    } else {
      let mut si = 0
      while si < a.supertypes.length() {
        if !gct_concrete_equiv(types, a.supertypes[si], b.supertypes[si], seen) {
          ok = false
        }
        si = si + 1
      }
    }
  }
  ok
}

///|
/// 两个具体类型是否结构等价。先要求双方 rec group 长度相同、成员位置
/// 相同，记录整组对齐的成员对，再逐一比较成员结构；递归引用命中已记录
/// 的成员对即视为等价，从而按互模拟截断自递归与互递归。
fn gct_concrete_equiv(
  types : Array[@wasm.GcTypeDef],
  left : Int32,
  right : Int32,
  seen : Array[Int32],
) -> Bool {
  if left == right {
    return true
  }
  if left < 0 || right < 0 || left >= types.length() || right >= types.length() {
    return true
  }
  if gct_seen_has(seen, left, right) {
    return true
  }
  let (left_start, left_len) = gct_group_bounds(types, left)
  let (right_start, right_len) = gct_group_bounds(types, right)
  if left_len != right_len || left - left_start != right - right_start {
    return false
  }
  let mark = seen.length()
  let mut pi = 0
  while pi < left_len {
    seen.push(left_start + pi)
    seen.push(right_start + pi)
    pi = pi + 1
  }
  let mut ok = true
  let mut gi = 0
  while gi < left_len && ok {
    if !gct_member_shape_equiv(types, left_start + gi, right_start + gi, seen) {
      ok = false
    }
    gi = gi + 1
  }
  if !ok {
    while seen.length() > mark {
      let _ = seen.pop()
    }
  }
  ok
}

///|
/// `br_on_cast` / `br_on_cast_fail` 的立即数兼容性：目标引用类型必须是
/// 源引用类型的子类型。具体类型先走声明的 supertype 链，再按结构等价
/// 接受同构类型；抽象堆类型走抽象层次。越界索引由独立规则报告，这里
/// 视为兼容以避免重复计错。
fn gct_cast_ok(
  types : Array[@wasm.GcTypeDef],
  src_heap : String,
  src_nullable : Bool,
  dst_heap : String,
  dst_nullable : Bool,
) -> Bool {
  if dst_nullable && !src_nullable {
    return false
  }
  match (gct_type_index(src_heap), gct_type_index(dst_heap)) {
    (Some(src), Some(dst)) =>
      if src < 0 || dst < 0 || src >= types.length() || dst >= types.length() {
        true
      } else {
        gct_concrete_sub(types, dst, src) ||
        gct_concrete_equiv(types, dst, src, [])
      }
    _ => gct_heap_sub(types, dst_heap, src_heap)
  }
}

///|
fn gct_cast_type_index(src_heap : String, dst_heap : String) -> Int32 {
  match (gct_type_index(src_heap), gct_type_index(dst_heap)) {
    (Some(src), _) => src
    (None, Some(dst)) => dst
    (None, None) => 0
  }
}

///|
fn gct_field_match(
  types : Array[@wasm.GcTypeDef],
  sub : @wasm.GcFieldDef,
  sup : @wasm.GcFieldDef,
) -> Bool {
  if sub.mutable != sup.mutable {
    false
  } else if sup.mutable {
    gct_value_equal(types, sub.storage, sup.storage)
  } else {
    gct_value_sub(types, sub.storage, sup.storage)
  }
}

///|
fn gct_fields_match(
  types : Array[@wasm.GcTypeDef],
  sub : Array[@wasm.GcFieldDef],
  sup : Array[@wasm.GcFieldDef],
) -> Bool {
  // Wasm GC struct subtyping is prefix extension: the subtype keeps every
  // supertype field in place and may append new fields. Arrays always carry
  // exactly one field, so the same prefix rule covers them.
  if sub.length() < sup.length() {
    return false
  }
  let mut i = 0
  let mut ok = true
  while i < sup.length() {
    if !gct_field_match(types, sub[i], sup[i]) {
      ok = false
    }
    i = i + 1
  }
  ok
}

///|
fn gct_func_match(
  types : Array[@wasm.GcTypeDef],
  sub : @wasm.GcTypeDef,
  sup : @wasm.GcTypeDef,
) -> Bool {
  if sub.params.length() != sup.params.length() ||
    sub.results.length() != sup.results.length() {
    return false
  }
  let mut i = 0
  let mut ok = true
  while i < sub.params.length() {
    if !gct_value_sub(types, sup.params[i], sub.params[i]) {
      ok = false
    }
    i = i + 1
  }
  let mut j = 0
  while j < sub.results.length() {
    if !gct_value_sub(types, sub.results[j], sup.results[j]) {
      ok = false
    }
    j = j + 1
  }
  ok
}

///|
fn gct_supertype_match(
  types : Array[@wasm.GcTypeDef],
  sub : @wasm.GcTypeDef,
  sup : @wasm.GcTypeDef,
) -> Bool {
  if sub.kind == "func" {
    gct_func_match(types, sub, sup)
  } else {
    gct_fields_match(types, sub.fields, sup.fields)
  }
}

///|
/// 解析十进制立即数文本。
fn gct_decimal(text : String) -> Int32? {
  let bytes = @utf8.encode(text)
  if bytes.length() == 0 {
    return None
  }
  let mut value = 0
  let mut i = 0
  while i < bytes.length() {
    let c = bytes[i]
    if c < b'0' || c > b'9' {
      return None
    }
    value = value * 10 + (c.to_int() - 48)
    i = i + 1
  }
  Some(value)
}

///|
/// GC 指令对首个类型索引操作数的种类要求。
fn gct_instr_expected_kind(name : String) -> String? {
  if name.has_prefix("struct.") {
    Some("struct")
  } else if name.has_prefix("array.") {
    Some("array")
  } else {
    None
  }
}

///|
/// 字段存储类型能否由默认值初始化：数值、向量与可空引用可以，非空引用不行。
fn gct_storage_defaultable(storage : String) -> Bool {
  if storage.has_prefix("(ref ") && !storage.has_prefix("(ref null ") {
    false
  } else {
    true
  }
}

///|
/// 首个不能默认初始化的字段索引；全部可默认时返回 `None`。
fn gct_first_non_defaultable_field(definition : @wasm.GcTypeDef) -> Int32? {
  let mut found : Int32? = None
  let mut i = 0
  while i < definition.fields.length() {
    match found {
      None =>
        if !gct_storage_defaultable(definition.fields[i].storage) {
          found = Some(i)
        }
      Some(_) => ()
    }
    i = i + 1
  }
  found
}

///|
/// packed 存储类型（i8/i16）不能用于普通读取。
fn gct_storage_packed(storage : String) -> Bool {
  storage == "i8" || storage == "i16"
}

///|
/// 检查 GC 字段访问指令与目标存储种类、可变性的匹配。
fn gct_check_field_access(
  instruction : @wasm.GcInstrUse,
  type_index : Int32,
  field_index : Int32,
  field : @wasm.GcFieldDef,
  offset : Int32,
  issues : Array[GcTypeIssue],
) -> Unit {
  let is_array = instruction.subopcode >= 0x0B && instruction.subopcode <= 0x11
  let target = if is_array {
    "element"
  } else {
    "field " + field_index.to_string()
  }
  let packed = gct_storage_packed(field.storage)
  let requires_unpacked = instruction.subopcode == 0x02 ||
    instruction.subopcode == 0x0B
  let requires_packed = instruction.subopcode == 0x03 ||
    instruction.subopcode == 0x04 ||
    instruction.subopcode == 0x0C ||
    instruction.subopcode == 0x0D
  let requires_mutable = instruction.subopcode == 0x05 ||
    instruction.subopcode == 0x0E ||
    instruction.subopcode == 0x10 ||
    instruction.subopcode == 0x11
  if requires_unpacked && packed {
    issues.push({
      code: "field-kind-mismatch",
      type_index,
      offset,
      detail: instruction.name +
      " requires an unpacked " +
      target +
      " but type#" +
      type_index.to_string() +
      " " +
      target +
      " is " +
      field.storage,
    })
  } else if requires_packed && !packed {
    issues.push({
      code: "field-kind-mismatch",
      type_index,
      offset,
      detail: instruction.name +
      " requires a packed " +
      target +
      " but type#" +
      type_index.to_string() +
      " " +
      target +
      " is " +
      field.storage,
    })
  } else if requires_mutable && !field.mutable {
    issues.push({
      code: "immutable-field",
      type_index,
      offset,
      detail: instruction.name +
      " requires a mutable " +
      target +
      " but type#" +
      type_index.to_string() +
      " " +
      target +
      " is immutable",
    })
  }
}

///|
/// 检查代码节中 GC 指令的类型操作数。返回类型引用操作数个数；字段索引
/// 单独检查，除非首类型索引已在界内且为 struct。
fn gct_check_instructions(
  uses : Array[@wasm.GcInstrUse],
  types : Array[@wasm.GcTypeDef],
  type_count : Int32,
  segments : @wasm.GcSegmentCounts,
  issues : Array[GcTypeIssue],
) -> Int32 {
  let mut count = 0
  for instruction in uses {
    let mut first_type : Int32? = None
    let mut first_type_offset = -1
    let mut second_type : Int32? = None
    let mut second_type_offset = -1
    let mut field_value : Int32? = None
    let mut field_offset = -1
    let mut data_value : Int32? = None
    let mut data_offset = -1
    let mut elem_value : Int32? = None
    let mut elem_offset = -1
    let mut cast_flags : Int32? = None
    let mut cast_flags_offset = -1
    let mut cast_src : String? = None
    let mut cast_dst : String? = None
    for imm in instruction.immediates {
      if imm.kind == "typeidx" {
        match gct_decimal(imm.value) {
          Some(index) => {
            count = count + 1
            if first_type is None {
              first_type = Some(index)
              first_type_offset = imm.offset
            } else if second_type is None {
              second_type = Some(index)
              second_type_offset = imm.offset
            }
            if index >= type_count {
              issues.push({
                code: "runtime-type-index-out-of-bounds",
                type_index: index,
                offset: imm.offset,
                detail: instruction.name +
                " references type#" +
                index.to_string() +
                " but the module has " +
                type_count.to_string() +
                " types",
              })
            } else {
              match gct_instr_expected_kind(instruction.name) {
                Some(kind) =>
                  if types[index].kind != kind {
                    issues.push({
                      code: "runtime-type-kind-mismatch",
                      type_index: index,
                      offset: imm.offset,
                      detail: instruction.name +
                      " expects a " +
                      kind +
                      " type but type#" +
                      index.to_string() +
                      " is " +
                      types[index].kind,
                    })
                  } else if instruction.subopcode == 0x01 ||
                    instruction.subopcode == 0x07 {
                    match gct_first_non_defaultable_field(types[index]) {
                      Some(field_index) =>
                        issues.push({
                          code: "non-defaultable-field",
                          type_index: index,
                          offset: imm.offset,
                          detail: instruction.name +
                          " requires defaultable storage but type#" +
                          index.to_string() +
                          " field " +
                          field_index.to_string() +
                          " is " +
                          types[index].fields[field_index].storage,
                        })
                      None => ()
                    }
                  }
                None => ()
              }
            }
          }
          None => ()
        }
      } else if imm.kind == "heaptype" {
        if instruction.subopcode == 0x18 || instruction.subopcode == 0x19 {
          if cast_src is None {
            cast_src = Some(imm.value)
          } else if cast_dst is None {
            cast_dst = Some(imm.value)
          }
        }
        if imm.value.has_prefix("type#") {
          count = count + 1
          match gct_decimal(imm.value.replace(old="type#", new="")) {
            Some(index) =>
              if index >= type_count {
                issues.push({
                  code: "runtime-type-index-out-of-bounds",
                  type_index: index,
                  offset: imm.offset,
                  detail: instruction.name +
                  " references type#" +
                  index.to_string() +
                  " but the module has " +
                  type_count.to_string() +
                  " types",
                })
              }
            None => ()
          }
        }
      } else if imm.kind == "castflags" {
        match gct_decimal(imm.value) {
          Some(flags) => {
            cast_flags = Some(flags)
            cast_flags_offset = imm.offset
          }
          None => ()
        }
      } else if imm.kind == "fieldidx" {
        match gct_decimal(imm.value) {
          Some(index) => {
            field_value = Some(index)
            field_offset = imm.offset
          }
          None => ()
        }
      } else if imm.kind == "dataidx" {
        match gct_decimal(imm.value) {
          Some(index) => {
            data_value = Some(index)
            data_offset = imm.offset
          }
          None => ()
        }
      } else if imm.kind == "elemidx" {
        match gct_decimal(imm.value) {
          Some(index) => {
            elem_value = Some(index)
            elem_offset = imm.offset
          }
          None => ()
        }
      }
    }
    match (first_type, field_value) {
      (Some(type_index), Some(field_index)) =>
        if type_index >= 0 &&
          type_index < type_count &&
          types[type_index].kind == "struct" {
          if field_index >= types[type_index].fields.length() {
            issues.push({
              code: "field-index-out-of-bounds",
              type_index,
              offset: field_offset,
              detail: instruction.name +
              " references field " +
              field_index.to_string() +
              " of type#" +
              type_index.to_string() +
              " but that type has " +
              types[type_index].fields.length().to_string() +
              " fields",
            })
          } else {
            gct_check_field_access(
              instruction,
              type_index,
              field_index,
              types[type_index].fields[field_index],
              field_offset,
              issues,
            )
          }
        }
      _ => ()
    }
    match first_type {
      Some(type_index) =>
        if instruction.subopcode >= 0x0B &&
          instruction.subopcode <= 0x11 &&
          type_index >= 0 &&
          type_index < type_count &&
          types[type_index].kind == "array" &&
          types[type_index].fields.length() == 1 {
          gct_check_field_access(
            instruction,
            type_index,
            0,
            types[type_index].fields[0],
            first_type_offset,
            issues,
          )
        }
      None => ()
    }
    if instruction.subopcode == 0x11 {
      match (first_type, second_type) {
        (Some(dst), Some(src)) =>
          if dst >= 0 &&
            src >= 0 &&
            dst < type_count &&
            src < type_count &&
            types[dst].kind == "array" &&
            types[src].kind == "array" &&
            types[dst].fields.length() == 1 &&
            types[src].fields.length() == 1 {
            let dst_storage = types[dst].fields[0].storage
            let src_storage = types[src].fields[0].storage
            let mut compatible = gct_value_sub(types, src_storage, dst_storage)
            match (gct_value(src_storage), gct_value(dst_storage)) {
              (
                GctReference(src_nullable, src_heap),
                GctReference(dst_nullable, dst_heap),
              ) =>
                if (dst_nullable || !src_nullable) &&
                  gct_heap_equiv(types, src_heap, dst_heap, []) {
                  compatible = true
                }
              _ => ()
            }
            if !compatible {
              issues.push({
                code: "element-type-mismatch",
                type_index: src,
                offset: second_type_offset,
                detail: "array.copy source element " +
                src_storage +
                " of type#" +
                src.to_string() +
                " is not compatible with destination element " +
                dst_storage +
                " of type#" +
                dst.to_string(),
              })
            }
          }
        _ => ()
      }
    }
    if instruction.subopcode == 0x18 || instruction.subopcode == 0x19 {
      match (cast_flags, cast_src, cast_dst) {
        (Some(flags), Some(src_heap), Some(dst_heap)) =>
          if flags == 0 || flags == 1 || flags == 2 || flags == 3 {
            let src_nullable = (flags & 1) != 0
            let dst_nullable = (flags & 2) != 0
            if !gct_cast_ok(
                types, src_heap, src_nullable, dst_heap, dst_nullable,
              ) {
              let src_text = if src_nullable {
                "(ref null " + src_heap + ")"
              } else {
                "(ref " + src_heap + ")"
              }
              let dst_text = if dst_nullable {
                "(ref null " + dst_heap + ")"
              } else {
                "(ref " + dst_heap + ")"
              }
              issues.push({
                code: "cast-type-mismatch",
                type_index: gct_cast_type_index(src_heap, dst_heap),
                offset: cast_flags_offset,
                detail: instruction.name +
                " target " +
                dst_text +
                " is not a subtype of source " +
                src_text,
              })
            }
          }
        _ => ()
      }
    }
    if instruction.subopcode == 0x09 || instruction.subopcode == 0x12 {
      match (first_type, data_value) {
        (Some(type_index), Some(segment_index)) =>
          if type_index >= 0 &&
            type_index < type_count &&
            types[type_index].kind == "array" &&
            types[type_index].fields.length() == 1 {
            if segment_index >= segments.data_count {
              issues.push({
                code: "data-index-out-of-bounds",
                type_index,
                offset: data_offset,
                detail: instruction.name +
                " references data segment " +
                segment_index.to_string() +
                " but the module declares " +
                segments.data_count.to_string() +
                " data segments",
              })
            } else {
              match gct_value(types[type_index].fields[0].storage) {
                GctReference(_, _) =>
                  issues.push({
                    code: "segment-storage-mismatch",
                    type_index,
                    offset: data_offset,
                    detail: instruction.name +
                    " requires a numeric element storage but type#" +
                    type_index.to_string() +
                    " element is " +
                    types[type_index].fields[0].storage,
                  })
                GctPrimitive(_) => ()
              }
            }
          }
        _ => ()
      }
    }
    if instruction.subopcode == 0x0A || instruction.subopcode == 0x13 {
      match (first_type, elem_value) {
        (Some(type_index), Some(segment_index)) =>
          if type_index >= 0 &&
            type_index < type_count &&
            types[type_index].kind == "array" &&
            types[type_index].fields.length() == 1 {
            if segment_index >= segments.element_count {
              issues.push({
                code: "element-index-out-of-bounds",
                type_index,
                offset: elem_offset,
                detail: instruction.name +
                " references element segment " +
                segment_index.to_string() +
                " but the module declares " +
                segments.element_count.to_string() +
                " element segments",
              })
            } else {
              match gct_value(types[type_index].fields[0].storage) {
                GctReference(_, _) =>
                  if segment_index < segments.element_types.length() {
                    let segment_type = segments.element_types[segment_index]
                    let array_storage = types[type_index].fields[0].storage
                    if !gct_value_sub(types, segment_type, array_storage) {
                      issues.push({
                        code: "element-type-mismatch",
                        type_index,
                        offset: elem_offset,
                        detail: instruction.name +
                        " element segment " +
                        segment_index.to_string() +
                        " declares " +
                        segment_type +
                        " but type#" +
                        type_index.to_string() +
                        " element is " +
                        array_storage,
                      })
                    }
                  } else {
                    issues.push({
                      code: "element-type-mismatch",
                      type_index,
                      offset: elem_offset,
                      detail: instruction.name +
                      " element segment " +
                      segment_index.to_string() +
                      " has no scanned element type",
                    })
                  }
                GctPrimitive(_) =>
                  issues.push({
                    code: "segment-storage-mismatch",
                    type_index,
                    offset: elem_offset,
                    detail: instruction.name +
                    " requires a reference element storage but type#" +
                    type_index.to_string() +
                    " element is " +
                    types[type_index].fields[0].storage,
                  })
              }
            }
          }
        _ => ()
      }
    }
  }
  count
}

///|
/// 检查代码节中 Core 指令的类型引用，返回引用个数。块类型与间接调用
/// 必须指向 func 类型；具体引用类型中的堆类型只检查界内。
fn gct_check_core_uses(
  uses : Array[@wasm.GcCoreTypeUse],
  types : Array[@wasm.GcTypeDef],
  type_count : Int32,
  issues : Array[GcTypeIssue],
) -> Int32 {
  let mut count = 0
  for entry in uses {
    count = count + 1
    let what = if entry.kind == "blocktype" {
      "block type"
    } else if entry.kind == "call-indirect" {
      "call_indirect"
    } else if entry.kind == "call-ref" {
      "call_ref"
    } else {
      "reference type"
    }
    if entry.value >= type_count {
      issues.push({
        code: "runtime-type-index-out-of-bounds",
        type_index: entry.value,
        offset: entry.offset,
        detail: what +
        " references type#" +
        entry.value.to_string() +
        " but the module has " +
        type_count.to_string() +
        " types",
      })
    } else if entry.kind == "blocktype" ||
      entry.kind == "call-indirect" ||
      entry.kind == "call-ref" {
      if types[entry.value].kind != "func" {
        issues.push({
          code: "runtime-type-kind-mismatch",
          type_index: entry.value,
          offset: entry.offset,
          detail: what +
          " expects a func type but type#" +
          entry.value.to_string() +
          " is " +
          types[entry.value].kind,
        })
      }
    }
  }
  count
}

///|
/// 检查间接调用的表操作数：表索引必须界内，表元素类型必须是
/// `(ref null func)` 的子类型。不改变 `runtime_type_uses` 计数。
fn gct_check_table_uses(
  uses : Array[@wasm.GcTableUse],
  tables : Array[@wasm.GcTableDecl],
  types : Array[@wasm.GcTypeDef],
  issues : Array[GcTypeIssue],
) -> Unit {
  for entry in uses {
    if entry.value < 0 || entry.value >= tables.length() {
      issues.push({
        code: "table-index-out-of-bounds",
        type_index: entry.value,
        offset: entry.offset,
        detail: "indirect call references table#" +
        entry.value.to_string() +
        " but the module declares " +
        tables.length().to_string() +
        " tables",
      })
    } else if !gct_value_sub(
        types,
        tables[entry.value].element_type,
        "(ref null func)",
      ) {
      issues.push({
        code: "table-type-mismatch",
        type_index: entry.value,
        offset: entry.offset,
        detail: "indirect call table#" +
        entry.value.to_string() +
        " has element type " +
        tables[entry.value].element_type +
        "; expected a subtype of (ref null func)",
      })
    }
  }
}

///|
/// 检查只使用表索引的引用类型指令：`table.get` / `table.set` /
/// `table.grow` / `table.size` / `table.fill` 的表索引必须界内。
fn gct_check_table_index_uses(
  uses : Array[@wasm.GcTableIndexUse],
  tables : Array[@wasm.GcTableDecl],
  issues : Array[GcTypeIssue],
) -> Unit {
  for entry in uses {
    if entry.value < 0 || entry.value >= tables.length() {
      issues.push({
        code: "table-index-out-of-bounds",
        type_index: entry.value,
        offset: entry.offset,
        detail: entry.kind +
        " references table#" +
        entry.value.to_string() +
        " but the module declares " +
        tables.length().to_string() +
        " tables",
      })
    }
  }
}

///|
/// 检查 `table.init`：目标表索引与元素段索引必须界内，且元素段声明
/// 类型必须是目标表元素类型的子类型。
fn gct_check_table_init_uses(
  uses : Array[@wasm.GcTableInitUse],
  tables : Array[@wasm.GcTableDecl],
  segments : @wasm.GcSegmentCounts,
  types : Array[@wasm.GcTypeDef],
  issues : Array[GcTypeIssue],
) -> Unit {
  for entry in uses {
    if entry.table_index < 0 || entry.table_index >= tables.length() {
      issues.push({
        code: "table-index-out-of-bounds",
        type_index: entry.table_index,
        offset: entry.offset,
        detail: "table.init references table#" +
        entry.table_index.to_string() +
        " but the module declares " +
        tables.length().to_string() +
        " tables",
      })
    } else if entry.elem_index < 0 || entry.elem_index >= segments.element_count {
      issues.push({
        code: "element-index-out-of-bounds",
        type_index: entry.elem_index,
        offset: entry.offset,
        detail: "table.init references element segment#" +
        entry.elem_index.to_string() +
        " but the module declares " +
        segments.element_count.to_string() +
        " element segments",
      })
    } else if !gct_value_sub(
        types,
        segments.element_types[entry.elem_index],
        tables[entry.table_index].element_type,
      ) {
      issues.push({
        code: "table-type-mismatch",
        type_index: entry.table_index,
        offset: entry.offset,
        detail: "table.init segment#" +
        entry.elem_index.to_string() +
        " declares " +
        segments.element_types[entry.elem_index] +
        " but table#" +
        entry.table_index.to_string() +
        " expects " +
        tables[entry.table_index].element_type,
      })
    }
  }
}

///|
/// 检查 `table.copy`：源表与目标表索引必须界内，且源表元素类型必须是
/// 目标表元素类型的子类型。
fn gct_check_table_copy_uses(
  uses : Array[@wasm.GcTableCopyUse],
  tables : Array[@wasm.GcTableDecl],
  types : Array[@wasm.GcTypeDef],
  issues : Array[GcTypeIssue],
) -> Unit {
  for entry in uses {
    if entry.dest < 0 || entry.dest >= tables.length() {
      issues.push({
        code: "table-index-out-of-bounds",
        type_index: entry.dest,
        offset: entry.offset,
        detail: "table.copy destination table#" +
        entry.dest.to_string() +
        " is outside the module's table index space",
      })
    } else if entry.source < 0 || entry.source >= tables.length() {
      issues.push({
        code: "table-index-out-of-bounds",
        type_index: entry.source,
        offset: entry.offset,
        detail: "table.copy source table#" +
        entry.source.to_string() +
        " is outside the module's table index space",
      })
    } else if !gct_value_sub(
        types,
        tables[entry.source].element_type,
        tables[entry.dest].element_type,
      ) {
      issues.push({
        code: "table-type-mismatch",
        type_index: entry.dest,
        offset: entry.offset,
        detail: "table.copy source table#" +
        entry.source.to_string() +
        " has element type " +
        tables[entry.source].element_type +
        "; destination table#" +
        entry.dest.to_string() +
        " expects " +
        tables[entry.dest].element_type,
      })
    }
  }
}

///|
/// 检查 `elem.drop`：元素段索引必须界内。
fn gct_check_elem_index_uses(
  uses : Array[@wasm.GcElemUse],
  element_count : Int32,
  issues : Array[GcTypeIssue],
) -> Unit {
  for entry in uses {
    if entry.value < 0 || entry.value >= element_count {
      issues.push({
        code: "element-index-out-of-bounds",
        type_index: entry.value,
        offset: entry.offset,
        detail: "elem.drop references element segment#" +
        entry.value.to_string() +
        " but the module declares " +
        element_count.to_string() +
        " element segments",
      })
    }
  }
}

///|
/// 检查定义表的元素类型可默认初始化：没有初始化表达式的表必须使用
/// 可空引用元素类型；导入表由宿主提供初始内容，不受此限制。
fn gct_check_table_defaultability(
  tables : Array[@wasm.GcTableDecl],
  issues : Array[GcTypeIssue],
) -> Unit {
  let mut index = 0
  for table in tables {
    if !table.imported &&
      !table.has_init &&
      !table.element_type.has_prefix("(ref null ") {
      issues.push({
        code: "non-defaultable-table",
        type_index: index,
        offset: table.offset,
        detail: "table#" +
        index.to_string() +
        " has non-nullable element type " +
        table.element_type +
        " but no initializer",
      })
    }
    index = index + 1
  }
}

///|
/// limits 的 min/max 是以完整 u32 位模式存入 `Int` 的值：超过 `2^31−1`
/// 时为负。比较按无符号语义进行。
fn gct_u32_gt(left : Int32, right : Int32) -> Bool {
  left.reinterpret_as_uint() > right.reinterpret_as_uint()
}

///|
/// 把 limits 的位模式渲染成无符号十进制文本。
fn gct_u32_text(value : Int32) -> String {
  let v = value.to_int64()
  let unsigned = if v < 0L { v + 4294967296L } else { v }
  unsigned.to_string()
}

///|
/// 检查表与内存 limits 的最小值与最大值顺序：声明 max 时 min 必须
/// 不大于 max；导入项与定义项使用同一规则，偏移取 limits 标志字节。
fn gct_check_limits(
  limits : Array[@wasm.GcLimitUse],
  issues : Array[GcTypeIssue],
) -> Unit {
  for entry in limits {
    match entry.max {
      Some(max) =>
        if gct_u32_gt(entry.min, max) {
          issues.push({
            code: entry.kind + "-limit-min-greater-than-max",
            type_index: 0,
            offset: entry.offset,
            detail: entry.kind +
            " limits declare minimum " +
            gct_u32_text(entry.min) +
            " greater than maximum " +
            gct_u32_text(max),
          })
        }
      None => ()
    }
  }
}

///|
/// 检查内存 limits 的页数上限：32 位内存的 min 与 max 不得超过 65536 页
/// （4 GiB）；导入与定义内存使用同一规则，偏移取 limits 标志字节。
fn gct_check_memory_pages(
  limits : Array[@wasm.GcLimitUse],
  issues : Array[GcTypeIssue],
) -> Unit {
  for entry in limits {
    if entry.kind == "memory" {
      match entry.max {
        Some(max) =>
          if gct_u32_gt(entry.min, 65536) || gct_u32_gt(max, 65536) {
            let detail = if gct_u32_gt(entry.min, 65536) &&
              gct_u32_gt(max, 65536) {
              "memory limits declare minimum " +
              gct_u32_text(entry.min) +
              " and maximum " +
              gct_u32_text(max) +
              " above the 65536-page ceiling"
            } else if gct_u32_gt(entry.min, 65536) {
              "memory limits declare minimum " +
              gct_u32_text(entry.min) +
              " above the 65536-page ceiling"
            } else {
              "memory limits declare maximum " +
              gct_u32_text(max) +
              " above the 65536-page ceiling"
            }
            issues.push({
              code: "memory-limit-too-large",
              type_index: 0,
              offset: entry.offset,
              detail,
            })
          }
        None =>
          if gct_u32_gt(entry.min, 65536) {
            issues.push({
              code: "memory-limit-too-large",
              type_index: 0,
              offset: entry.offset,
              detail: "memory limits declare minimum " +
              gct_u32_text(entry.min) +
              " above the 65536-page ceiling",
            })
          }
      }
    }
  }
}

///|
/// 检查 `ref.func` 的函数索引：常量表达式中的引用只需界内；代码节中的
/// 引用还必须有所在声明来源：函数导出、任一元素段，或全局/表初始化
/// 表达式中的 `ref.func`。start 入口的函数索引不算声明。函数索引空间
/// 由导入函数与函数节条目组成。
fn gct_check_ref_funcs(
  code_uses : Array[@wasm.GcRefFuncUse],
  const_uses : Array[@wasm.GcRefFuncUse],
  scope : @wasm.GcRefFuncScope,
  issues : Array[GcTypeIssue],
) -> Unit {
  for entry in const_uses {
    if entry.value < 0 || entry.value >= scope.func_count {
      issues.push({
        code: "function-index-out-of-bounds",
        type_index: entry.value,
        offset: entry.offset,
        detail: "constant expression ref.func references function#" +
        entry.value.to_string() +
        " but the module has " +
        scope.func_count.to_string() +
        " functions",
      })
    }
  }
  let declared : Map[Int32, Bool] = Map([])
  for index in scope.declared {
    declared.set(index, true)
  }
  for entry in code_uses {
    if entry.value < 0 || entry.value >= scope.func_count {
      issues.push({
        code: "function-index-out-of-bounds",
        type_index: entry.value,
        offset: entry.offset,
        detail: "ref.func references function#" +
        entry.value.to_string() +
        " but the module has " +
        scope.func_count.to_string() +
        " functions",
      })
    } else if !declared.contains(entry.value) {
      issues.push({
        code: "function-reference-undeclared",
        type_index: entry.value,
        offset: entry.offset,
        detail: "ref.func references function#" +
        entry.value.to_string() +
        " which is not declared by an export, an element segment, or a global/table initializer",
      })
    }
  }
}

///|
/// 检查索引式元素段（flags 0–3）函数索引列表的每个条目：必须在导入函数
/// 与函数节条目组成的函数索引空间内。
fn gct_check_elem_funcs(
  uses : Array[@wasm.GcRefFuncUse],
  scope : @wasm.GcRefFuncScope,
  issues : Array[GcTypeIssue],
) -> Unit {
  for entry in uses {
    if entry.value < 0 || entry.value >= scope.func_count {
      issues.push({
        code: "function-index-out-of-bounds",
        type_index: entry.value,
        offset: entry.offset,
        detail: "element segment references function#" +
        entry.value.to_string() +
        " but the module has " +
        scope.func_count.to_string() +
        " functions",
      })
    }
  }
}

///|
/// 检查直接调用（`call` / `return_call`）的函数索引：必须在导入函数与
/// 函数节条目组成的函数索引空间内。
fn gct_check_call_uses(
  uses : Array[@wasm.GcCallUse],
  scope : @wasm.GcRefFuncScope,
  issues : Array[GcTypeIssue],
) -> Unit {
  for entry in uses {
    if entry.value < 0 || entry.value >= scope.func_count {
      issues.push({
        code: "function-index-out-of-bounds",
        type_index: entry.value,
        offset: entry.offset,
        detail: entry.kind +
        " references function#" +
        entry.value.to_string() +
        " but the module has " +
        scope.func_count.to_string() +
        " functions",
      })
    }
  }
}

///|
/// 检查 `local.get` / `local.set` / `local.tee` 的局部索引：必须小于函数
/// 参数个数与该函数体声明局部数之和。类型索引无法解析时不进入比较，
/// 由模块形状规则报告。
fn gct_check_local_uses(
  uses : Array[@wasm.GcLocalUse],
  local_counts : Array[Int32],
  scope : @wasm.GcRefFuncScope,
  types : Array[@wasm.GcTypeDef],
  issues : Array[GcTypeIssue],
) -> Unit {
  let imported = scope.func_count - local_counts.length()
  for entry in uses {
    if entry.body_index < 0 || entry.body_index >= local_counts.length() {
      continue
    }
    let func_index = imported + entry.body_index
    if func_index < 0 || func_index >= scope.func_types.length() {
      continue
    }
    let type_index = scope.func_types[func_index]
    if type_index < 0 || type_index >= types.length() {
      continue
    }
    let available = types[type_index].params.length() +
      local_counts[entry.body_index]
    if entry.value < 0 || entry.value >= available {
      issues.push({
        code: "local-index-out-of-bounds",
        type_index: entry.value,
        offset: entry.offset,
        detail: entry.kind +
        " references local#" +
        entry.value.to_string() +
        " but the function has " +
        available.to_string() +
        " locals",
      })
    }
  }
}

///|
/// 检查 `global.get` / `global.set` 的全局索引：必须在导入全局与全局节
/// 条目组成的全局索引空间内。
fn gct_check_global_uses(
  uses : Array[@wasm.GcGlobalUse],
  scope : @wasm.GcRefFuncScope,
  issues : Array[GcTypeIssue],
) -> Unit {
  for entry in uses {
    if entry.value < 0 || entry.value >= scope.global_count {
      issues.push({
        code: "global-index-out-of-bounds",
        type_index: entry.value,
        offset: entry.offset,
        detail: entry.kind +
        " references global#" +
        entry.value.to_string() +
        " but the module has " +
        scope.global_count.to_string() +
        " globals",
      })
    }
  }
}

///|
/// 检查 `global.set` 的目标全局必须可变。索引越界已由全局索引检查报告，
/// 这里不重复。
fn gct_check_global_sets(
  uses : Array[@wasm.GcGlobalUse],
  scope : @wasm.GcRefFuncScope,
  issues : Array[GcTypeIssue],
) -> Unit {
  for entry in uses {
    if entry.kind != "global.set" {
      continue
    }
    if entry.value >= 0 &&
      entry.value < scope.global_count &&
      !scope.global_mutable[entry.value] {
      issues.push({
        code: "immutable-global",
        type_index: entry.value,
        offset: entry.offset,
        detail: "global.set targets immutable global#" + entry.value.to_string(),
      })
    }
  }
}

///|
/// 检查导出项的目标索引与名称：函数、表、内存与全局导出都必须在各自
/// 索引空间内；索引空间由导入项与对应定义节条目组成。导出名必须唯一，
/// 重复名报 `duplicate-export-name`；标签导出（kind 4）只参与重名检查。
fn gct_check_export_uses(
  uses : Array[@wasm.GcExportUse],
  scope : @wasm.GcRefFuncScope,
  issues : Array[GcTypeIssue],
) -> Unit {
  let seen : Map[String, Int32] = Map([])
  let mut i = 0
  while i < uses.length() {
    let entry = uses[i]
    let kind_info : (Int32, String, String)? = match entry.kind {
      "function" =>
        Some((scope.func_count, "function-index-out-of-bounds", "functions"))
      "table" =>
        Some((scope.table_count, "table-index-out-of-bounds", "tables"))
      "memory" =>
        Some((scope.memory_count, "memory-index-out-of-bounds", "memories"))
      "global" =>
        Some((scope.global_count, "global-index-out-of-bounds", "globals"))
      _ => None
    }
    match kind_info {
      Some((count, code, noun)) =>
        if entry.value < 0 || entry.value >= count {
          issues.push({
            code,
            type_index: entry.value,
            offset: entry.offset,
            detail: "export references " +
            entry.kind +
            "#" +
            entry.value.to_string() +
            " but the module has " +
            count.to_string() +
            " " +
            noun,
          })
        }
      None => ()
    }
    match seen.get(entry.name) {
      Some(first) =>
        issues.push({
          code: "duplicate-export-name",
          type_index: i,
          offset: entry.name_offset,
          detail: "export name is already used by export#" + first.to_string(),
        })
      None => seen.set(entry.name, i)
    }
    i = i + 1
  }
}

///|
/// 检查需要内存 0 的指令：模块必须至少声明或导入一个内存。多内存已在
/// 解码时拒绝，因此所有此类指令都要求内存索引空间非空。
fn gct_check_memory_uses(
  uses : Array[@wasm.GcMemoryUse],
  memory_count : Int32,
  issues : Array[GcTypeIssue],
) -> Unit {
  if memory_count > 0 {
    return
  }
  for entry in uses {
    issues.push({
      code: "memory-index-out-of-bounds",
      type_index: 0,
      offset: entry.offset,
      detail: entry.kind +
      " requires memory 0 but the module declares no memories",
    })
  }
}

///|
/// 检查活动数据段使用的内存索引：索引必须小于模块声明或导入的内存数。
fn gct_check_data_memories(
  uses : Array[@wasm.GcDataMemoryUse],
  memory_count : Int32,
  issues : Array[GcTypeIssue],
) -> Unit {
  for entry in uses {
    if entry.value >= memory_count {
      issues.push({
        code: "memory-index-out-of-bounds",
        type_index: entry.value,
        offset: entry.offset,
        detail: "data segment targets memory#" +
        entry.value.to_string() +
        " but the module declares " +
        memory_count.to_string() +
        " memories",
      })
    }
  }
}

///|
/// 检查常量表达式中的 `global.get`：索引必须在该位置可见的全局索引空间
/// 内（全局初始化只能引用导入全局与更早的定义全局，表初始化只能引用
/// 导入全局，元素与数据节可引用全部全局），且目标全局必须不可变。
fn gct_check_const_globals(
  uses : Array[@wasm.GcConstGlobalUse],
  scope : @wasm.GcRefFuncScope,
  issues : Array[GcTypeIssue],
) -> Unit {
  for entry in uses {
    if entry.value < 0 || entry.value >= entry.available {
      issues.push({
        code: "global-index-out-of-bounds",
        type_index: entry.value,
        offset: entry.offset,
        detail: "constant expression global.get references global#" +
        entry.value.to_string() +
        " but only " +
        entry.available.to_string() +
        " globals are available at this point",
      })
    } else if scope.global_mutable[entry.value] {
      issues.push({
        code: "mutable-global-reference",
        type_index: entry.value,
        offset: entry.offset,
        detail: "constant expression global.get references mutable global#" +
        entry.value.to_string(),
      })
    }
  }
}

///|
/// 检查常量表达式的结果类型：表达式必须恰好产生一个值，且该值必须是
/// 位置期望类型的子类型。位置包括全局初始化、表初始化、元素段偏移与
/// 元素表达式项、数据段偏移。含 GC 构造指令的表达式不进入类型比较。
fn gct_check_const_types(
  uses : Array[@wasm.GcConstTypeUse],
  types : Array[@wasm.GcTypeDef],
  issues : Array[GcTypeIssue],
) -> Unit {
  for entry in uses {
    if !entry.known {
      continue
    }
    if entry.pushed != 1 {
      issues.push({
        code: "constant-expression-type-mismatch",
        type_index: 0,
        offset: entry.offset,
        detail: entry.position +
        " produces " +
        entry.pushed.to_string() +
        " values but requires exactly one",
      })
    } else if !gct_value_sub(types, entry.actual, entry.expected) {
      issues.push({
        code: "constant-expression-type-mismatch",
        type_index: 0,
        offset: entry.offset,
        detail: entry.position +
        " has type " +
        entry.actual +
        " but requires " +
        entry.expected,
      })
    }
  }
}

///|
/// 检查 `memory.init` / `data.drop` 的数据段索引：必须在数据计数节声明
/// 的数据段索引空间内。缺少数据计数节时索引空间为零。
fn gct_check_data_uses(
  uses : Array[@wasm.GcDataUse],
  data_count : Int32,
  issues : Array[GcTypeIssue],
) -> Unit {
  for entry in uses {
    if entry.value < 0 || entry.value >= data_count {
      issues.push({
        code: "data-index-out-of-bounds",
        type_index: entry.value,
        offset: entry.offset,
        detail: entry.kind +
        " references data segment " +
        entry.value.to_string() +
        " but the module declares " +
        data_count.to_string() +
        " data segments",
      })
    }
  }
}

///|
/// 检查 start 节入口：函数索引必须在函数索引空间内，入口函数的类型必须
/// 存在且为 `[] -> []`。函数类型索引越界已由模块类型使用检查报告，这里
/// 不再重复。
fn gct_check_start(
  scope : @wasm.GcRefFuncScope,
  types : Array[@wasm.GcTypeDef],
  type_count : Int32,
  issues : Array[GcTypeIssue],
) -> Unit {
  match scope.start_index {
    None => ()
    Some(index) =>
      if index < 0 || index >= scope.func_count {
        issues.push({
          code: "function-index-out-of-bounds",
          type_index: index,
          offset: scope.start_offset,
          detail: "start section references function#" +
          index.to_string() +
          " but the module has " +
          scope.func_count.to_string() +
          " functions",
        })
      } else {
        let type_index = scope.func_types[index]
        if type_index >= 0 && type_index < type_count {
          let type_def = types[type_index]
          if type_def.kind == "func" &&
            (type_def.params.length() != 0 || type_def.results.length() != 0) {
            issues.push({
              code: "function-signature-mismatch",
              type_index,
              offset: scope.start_offset,
              detail: "start function#" +
              index.to_string() +
              " has type " +
              type_index.to_string() +
              " with " +
              type_def.params.length().to_string() +
              " parameter(s) and " +
              type_def.results.length().to_string() +
              " result(s); start requires [] -> []",
            })
          }
        }
      }
  }
}

///|
/// 检查活动元素段的目标表与声明类型：目标表索引必须在导入表与定义表
/// 组成的表索引空间内，且段声明的元素类型必须是表元素类型的子类型。
/// 索引式段（flags 0–3）按非空 `(ref func)`，表达式段（flags 4）按
/// 可空 `(ref null func)`，显式 reftype 段（flags 5–7）按声明的 reftype。
/// 被动与声明段不初始化表，不参与检查。
fn gct_check_element_tables(
  elements : Array[@wasm.GcElementDecl],
  tables : Array[@wasm.GcTableDecl],
  types : Array[@wasm.GcTypeDef],
  issues : Array[GcTypeIssue],
) -> Unit {
  for element in elements {
    if element.table_index < 0 || element.table_index >= tables.length() {
      issues.push({
        code: "table-index-out-of-bounds",
        type_index: element.table_index,
        offset: element.offset,
        detail: "element segment references table#" +
        element.table_index.to_string() +
        " but the module declares " +
        tables.length().to_string() +
        " tables",
      })
    } else if !gct_value_sub(
        types,
        element.element_type,
        tables[element.table_index].element_type,
      ) {
      issues.push({
        code: "table-type-mismatch",
        type_index: element.table_index,
        offset: element.offset,
        detail: "element segment declares " +
        element.element_type +
        " but table#" +
        element.table_index.to_string() +
        " expects " +
        tables[element.table_index].element_type,
      })
    }
  }
}

///|
/// 检查模块形状中的类型引用，返回引用个数。导入函数与函数节中的
/// 类型索引必须指向 func 类型；表、全局、元素段与函数局部中的堆类型
/// 和其余类型索引只检查界内。
fn gct_check_module_uses(
  uses : Array[@wasm.GcModuleTypeUse],
  types : Array[@wasm.GcTypeDef],
  type_count : Int32,
  issues : Array[GcTypeIssue],
) -> Int32 {
  let mut count = 0
  for entry in uses {
    count = count + 1
    if entry.value >= type_count {
      issues.push({
        code: "runtime-type-index-out-of-bounds",
        type_index: entry.value,
        offset: entry.offset,
        detail: entry.position +
        " references type#" +
        entry.value.to_string() +
        " but the module has " +
        type_count.to_string() +
        " types",
      })
    } else if entry.kind == "typeidx-func" {
      if types[entry.value].kind != "func" {
        issues.push({
          code: "runtime-type-kind-mismatch",
          type_index: entry.value,
          offset: entry.offset,
          detail: entry.position +
          " expects a func type but type#" +
          entry.value.to_string() +
          " is " +
          types[entry.value].kind,
        })
      }
    }
  }
  count
}

///|
/// 检查类型节与代码节并生成报告。解析错误仍抛 `@wasm.LfError`（退出码 2）；
/// 结构可解析但违反规则时返回 `status=\"invalid\"`。
pub fn gc_type_check_report(
  bytes : Bytes,
) -> GcTypeCheckReport raise @wasm.LfError {
  let graph = @wasm.parse_gc_type_graph(bytes)
  let type_count = graph.types.length()
  let issues : Array[GcTypeIssue] = []
  let mut supertype_edges = 0
  let mut concrete_refs = 0
  for type_def in graph.types {
    let (group_start, group_len) = gct_group_bounds(graph.types, type_def.index)
    let group_end = group_start + group_len
    supertype_edges = supertype_edges + type_def.supertypes.length()
    if type_def.supertypes.length() > 1 {
      issues.push({
        code: "multiple-supertypes",
        type_index: type_def.index,
        offset: type_def.offset,
        detail: "type " +
        type_def.index.to_string() +
        " declares " +
        type_def.supertypes.length().to_string() +
        " supertypes; at most one is allowed",
      })
    }
    for supertype in type_def.supertypes {
      if supertype < 0 || supertype >= type_count {
        issues.push({
          code: "supertype-index-out-of-bounds",
          type_index: type_def.index,
          offset: type_def.offset,
          detail: "type " +
          type_def.index.to_string() +
          " lists supertype " +
          supertype.to_string() +
          " but the module has " +
          type_count.to_string() +
          " types",
        })
      } else {
        let super_def = graph.types[supertype]
        if super_def.kind != type_def.kind {
          issues.push({
            code: "supertype-kind-mismatch",
            type_index: type_def.index,
            offset: type_def.offset,
            detail: "type " +
            type_def.index.to_string() +
            " (" +
            type_def.kind +
            ") extends type " +
            supertype.to_string() +
            " (" +
            super_def.kind +
            ")",
          })
        }
        if super_def.is_final {
          issues.push({
            code: "final-supertype",
            type_index: type_def.index,
            offset: type_def.offset,
            detail: "type " +
            type_def.index.to_string() +
            " extends final type " +
            supertype.to_string(),
          })
        }
        if super_def.kind == type_def.kind &&
          !gct_supertype_match(graph.types, type_def, super_def) {
          let code = if type_def.kind == "func" {
            "function-signature-mismatch"
          } else {
            "field-subtyping-mismatch"
          }
          let what = if type_def.kind == "func" {
            "function signature"
          } else {
            "fields"
          }
          issues.push({
            code,
            type_index: type_def.index,
            offset: type_def.offset,
            detail: "type " +
            type_def.index.to_string() +
            " " +
            what +
            " do not match supertype " +
            supertype.to_string(),
          })
        }
      }
    }
    let mut pi = 0
    for param in type_def.params {
      concrete_refs = concrete_refs +
        gc_type_check_ref_text(
          param,
          "param " + pi.to_string(),
          type_def,
          type_count,
          group_end,
          issues,
        )
      pi = pi + 1
    }
    let mut ri = 0
    for result in type_def.results {
      concrete_refs = concrete_refs +
        gc_type_check_ref_text(
          result,
          "result " + ri.to_string(),
          type_def,
          type_count,
          group_end,
          issues,
        )
      ri = ri + 1
    }
    let mut fi = 0
    for field in type_def.fields {
      concrete_refs = concrete_refs +
        gc_type_check_ref_text(
          field.storage,
          "field " + fi.to_string(),
          type_def,
          type_count,
          group_end,
          issues,
        )
      fi = fi + 1
    }
  }
  let inventory = @wasm.scan_gc_instructions(bytes)
  let segments = @wasm.scan_segment_counts(bytes)
  let gc_type_uses = gct_check_instructions(
    inventory.instructions,
    graph.types,
    type_count,
    segments,
    issues,
  )
  let core_type_uses = gct_check_core_uses(
    inventory.core_type_uses,
    graph.types,
    type_count,
    issues,
  )
  let table_decls = @wasm.scan_table_decls(bytes)
  gct_check_table_uses(inventory.table_uses, table_decls, graph.types, issues)
  gct_check_table_index_uses(inventory.table_index_uses, table_decls, issues)
  gct_check_table_init_uses(
    inventory.table_init_uses,
    table_decls,
    segments,
    graph.types,
    issues,
  )
  gct_check_table_copy_uses(
    inventory.table_copy_uses,
    table_decls,
    graph.types,
    issues,
  )
  gct_check_elem_index_uses(
    inventory.elem_index_uses,
    segments.element_count,
    issues,
  )
  let ref_scope = @wasm.scan_ref_func_scope(bytes)
  gct_check_ref_funcs(
    inventory.ref_func_uses,
    ref_scope.const_uses,
    ref_scope,
    issues,
  )
  gct_check_elem_funcs(ref_scope.elem_func_uses, ref_scope, issues)
  gct_check_call_uses(inventory.call_uses, ref_scope, issues)
  gct_check_global_uses(inventory.global_uses, ref_scope, issues)
  gct_check_global_sets(inventory.global_uses, ref_scope, issues)
  gct_check_local_uses(
    inventory.local_uses,
    inventory.local_counts,
    ref_scope,
    graph.types,
    issues,
  )
  gct_check_const_globals(ref_scope.const_global_uses, ref_scope, issues)
  gct_check_const_types(ref_scope.const_type_uses, graph.types, issues)
  gct_check_data_uses(inventory.data_uses, segments.data_count, issues)
  gct_check_memory_uses(inventory.memory_uses, ref_scope.memory_count, issues)
  gct_check_data_memories(
    ref_scope.data_memories,
    ref_scope.memory_count,
    issues,
  )
  gct_check_export_uses(ref_scope.export_uses, ref_scope, issues)
  gct_check_start(ref_scope, graph.types, type_count, issues)
  gct_check_table_defaultability(table_decls, issues)
  gct_check_limits(ref_scope.limits, issues)
  gct_check_memory_pages(ref_scope.limits, issues)
  gct_check_element_tables(
    @wasm.scan_element_decls(bytes),
    table_decls,
    graph.types,
    issues,
  )
  let module_type_uses = gct_check_module_uses(
    @wasm.scan_module_type_uses(bytes),
    graph.types,
    type_count,
    issues,
  )
  let runtime_type_uses = gc_type_uses + core_type_uses
  let status = if issues.length() == 0 { "valid" } else { "invalid" }
  let report : GcTypeCheckReport = {
    schema_version: GC_TYPE_CHECK_SCHEMA_VERSION,
    profile_version: GC_PROFILE_VERSION,
    status,
    module_sha256: @cert.sha256_hex(bytes),
    type_count,
    supertype_edges,
    concrete_refs,
    runtime_type_uses,
    module_type_uses,
    checks: gc_type_check_rules(),
    not_checked: gc_type_check_exclusions(),
    admission_unchanged: true,
    receipt_ready: false,
    issues,
    check_sha256: "",
  }
  {
    ..report,
    check_sha256: @cert.sha256_hex(@utf8.encode(report.canonical())),
  }
}

///|
/// 报告的规范文本。`check_sha256` 不在文本内，避免自引用。
fn gc_type_check_canonical(
  status : String,
  module_sha : String,
  type_count : Int32,
  supertype_edges : Int32,
  concrete_refs : Int32,
  runtime_type_uses : Int32,
  module_type_uses : Int32,
  checks : Array[String],
  not_checked : Array[String],
  issues : Array[GcTypeIssue],
) -> String {
  let b = StringBuilder()
  b.write_string(GC_TYPE_CHECK_SCHEMA_VERSION + "\n")
  b.write_string("profile_version=" + GC_PROFILE_VERSION + "\n")
  b.write_string("status=" + status + "\n")
  b.write_string("module_sha256=" + module_sha + "\n")
  b.write_string("type_count=" + type_count.to_string() + "\n")
  b.write_string("supertype_edges=" + supertype_edges.to_string() + "\n")
  b.write_string("concrete_refs=" + concrete_refs.to_string() + "\n")
  b.write_string("runtime_type_uses=" + runtime_type_uses.to_string() + "\n")
  b.write_string("module_type_uses=" + module_type_uses.to_string() + "\n")
  b.write_string("admission_unchanged=true\n")
  b.write_string("receipt_ready=false\n")
  for name in checks {
    b.write_string("check|" + name + "\n")
  }
  for name in not_checked {
    b.write_string("not-checked|" + name + "\n")
  }
  for issue in issues {
    b.write_string(
      "issue|" +
      issue.code +
      "|" +
      issue.type_index.to_string() +
      "|" +
      issue.offset.to_string() +
      "|" +
      issue.detail +
      "\n",
    )
  }
  b.to_string()
}

///|
/// 报告规范文本的公开入口；第三方可据此重算 `check_sha256`。
pub fn GcTypeCheckReport::canonical(self : GcTypeCheckReport) -> String {
  gc_type_check_canonical(
    self.status,
    self.module_sha256,
    self.type_count,
    self.supertype_edges,
    self.concrete_refs,
    self.runtime_type_uses,
    self.module_type_uses,
    self.checks,
    self.not_checked,
    self.issues,
  )
}

///|
/// 报告的规范 JSON。
pub fn GcTypeCheckReport::to_json(self : GcTypeCheckReport) -> String {
  let b = StringBuilder()
  b.write_string("{\n")
  b.write_string("  \"schema_version\": " + json_q(self.schema_version) + ",\n")
  b.write_string(
    "  \"profile_version\": " + json_q(self.profile_version) + ",\n",
  )
  b.write_string("  \"status\": " + json_q(self.status) + ",\n")
  b.write_string("  \"module_sha256\": " + json_q(self.module_sha256) + ",\n")
  b.write_string("  \"type_count\": " + self.type_count.to_string() + ",\n")
  b.write_string(
    "  \"supertype_edges\": " + self.supertype_edges.to_string() + ",\n",
  )
  b.write_string(
    "  \"concrete_refs\": " + self.concrete_refs.to_string() + ",\n",
  )
  b.write_string(
    "  \"runtime_type_uses\": " + self.runtime_type_uses.to_string() + ",\n",
  )
  b.write_string(
    "  \"module_type_uses\": " + self.module_type_uses.to_string() + ",\n",
  )
  b.write_string("  \"checks\": [")
  write_string_array(b, self.checks)
  b.write_string("],\n")
  b.write_string("  \"not_checked\": [")
  write_string_array(b, self.not_checked)
  b.write_string("],\n")
  b.write_string(
    "  \"admission_unchanged\": " + bool_text(self.admission_unchanged) + ",\n",
  )
  b.write_string(
    "  \"receipt_ready\": " + bool_text(self.receipt_ready) + ",\n",
  )
  b.write_string("  \"issues\": [")
  let mut i = 0
  for issue in self.issues {
    if i > 0 {
      b.write_string(",")
    }
    b.write_string(
      "\n    { \"code\": " +
      json_q(issue.code) +
      ", \"type_index\": " +
      issue.type_index.to_string() +
      ", \"offset\": " +
      issue.offset.to_string() +
      ", \"detail\": " +
      json_q(issue.detail) +
      " }",
    )
    i = i + 1
  }
  if i > 0 {
    b.write_string("\n  ")
  }
  b.write_string("],\n")
  b.write_string("  \"check_sha256\": " + json_q(self.check_sha256) + "\n")
  b.write_string("}")
  b.to_string()
}
