///|
/// GC 类型完整性检查的独立复查（远期规划 §3.2 第三条）。
///
/// 第二实现复用 `gc-check-graph` 的独立类型节解析器，从原始字节重建类型
/// 定义、supertype 与具体类型引用，重新执行 `gc-type-check` 的九条规则，
/// 再与第一份 `gc-type-check-v1` 报告逐项比对。它不调用
/// `@wasm.parse_gc_type_graph`，也不改变准入。
///
/// 比对覆盖状态、四项计数、规则/排除项清单与 issue 的
/// `code`/`type_index`/`offset` 三元组；`detail` 文本属于第一实现的措辞，
/// 不作为一致性条件。

///|
/// `gc-type-recheck-v1` 独立复查报告 schema 版本。
pub const GC_TYPE_RECHECK_SCHEMA_VERSION : String = "gc-type-recheck-v1"

///|
/// 第二实现记录的 issue；与第一实现相同，只保留可复算的三元组。
pub(all) struct GcTypeSecondIssue {
  code : String
  type_index : Int32
  offset : Int32
}

///|
/// GC 类型完整性检查的独立复查报告。
pub(all) struct GcTypeRecheck {
  schema_version : String
  profile_version : String
  module_sha256 : String
  check_sha256 : String
  second_sha256 : String
  status : String
  expected_status : String
  actual_status : String
  expected_types : Int32
  actual_types : Int32
  expected_supertype_edges : Int32
  actual_supertype_edges : Int32
  expected_concrete_refs : Int32
  actual_concrete_refs : Int32
  expected_runtime_type_uses : Int32
  actual_runtime_type_uses : Int32
  expected_module_type_uses : Int32
  actual_module_type_uses : Int32
  expected_issues : Int32
  actual_issues : Array[GcTypeSecondIssue]
  mismatches : Array[GcPlanMismatch]
}

///|
/// 用独立解析器重建类型元数据。
fn gtsc_scan(bytes : Bytes) -> Array[Gcg2TypeMeta] raise @wasm.LfError {
  let builder : Gcg2Builder = {
    lines: [],
    first_gc: None,
    next_index: 0,
    field_count: 0,
    metas: [],
    pending_refs: [],
  }
  gcg2_parse_module(bytes, builder)
  builder.metas
}

///|
priv enum GtscValue {
  GtscPrimitive(String)
  GtscReference(Bool, String)
}

///|
fn gtsc_value(text : String) -> GtscValue {
  if text.has_prefix("(ref null ") {
    GtscReference(
      true,
      text.replace(old="(ref null ", new="").replace(old=")", new=""),
    )
  } else if text.has_prefix("(ref ") {
    GtscReference(
      false,
      text.replace(old="(ref ", new="").replace(old=")", new=""),
    )
  } else if text == "funcref" {
    GtscReference(true, "func")
  } else if text == "externref" {
    GtscReference(true, "extern")
  } else {
    GtscPrimitive(text)
  }
}

///|
fn gtsc_type_index(heap : String) -> Int32? {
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
fn gtsc_concrete_sub(
  metas : Array[Gcg2TypeMeta],
  sub : Int32,
  sup : Int32,
) -> Bool {
  if sub < 0 || sup < 0 || sub >= metas.length() || sup >= metas.length() {
    true
  } else if sub == sup {
    true
  } else {
    let meta = metas[sub]
    let mut found = false
    for parent in meta.supertypes {
      if parent == sup || gtsc_concrete_sub(metas, parent, sup) {
        found = true
      }
    }
    found
  }
}

///|
fn gtsc_concrete_abstract(
  metas : Array[Gcg2TypeMeta],
  sub : Int32,
  sup : String,
) -> Bool {
  if sub < 0 || sub >= metas.length() {
    return true
  }
  let kind = metas[sub].kind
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
fn gtsc_abstract_concrete(
  metas : Array[Gcg2TypeMeta],
  sub : String,
  sup : Int32,
) -> Bool {
  if sup < 0 || sup >= metas.length() {
    return true
  }
  let kind = metas[sup].kind
  (sub == "none" && (kind == "struct" || kind == "array")) ||
  (sub == "nofunc" && kind == "func")
}

///|
fn gtsc_abstract_sub(sub : String, sup : String) -> Bool {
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
fn gtsc_heap_sub(
  metas : Array[Gcg2TypeMeta],
  sub : String,
  sup : String,
) -> Bool {
  match (gtsc_type_index(sub), gtsc_type_index(sup)) {
    (Some(left), Some(right)) => gtsc_concrete_sub(metas, left, right)
    (Some(left), None) => gtsc_concrete_abstract(metas, left, sup)
    (None, Some(right)) => gtsc_abstract_concrete(metas, sub, right)
    (None, None) => gtsc_abstract_sub(sub, sup)
  }
}

///|
fn gtsc_value_sub(
  metas : Array[Gcg2TypeMeta],
  sub : String,
  sup : String,
) -> Bool {
  match (gtsc_value(sub), gtsc_value(sup)) {
    (GtscPrimitive(left), GtscPrimitive(right)) => left == right
    (
      GtscReference(sub_nullable, sub_heap),
      GtscReference(sup_nullable, sup_heap),
    ) =>
      (sub_nullable == sup_nullable || (!sub_nullable && sup_nullable)) &&
      gtsc_heap_sub(metas, sub_heap, sup_heap)
    _ => false
  }
}

///|
fn gtsc_value_equal(
  metas : Array[Gcg2TypeMeta],
  left : String,
  right : String,
) -> Bool {
  gtsc_value_sub(metas, left, right) && gtsc_value_sub(metas, right, left)
}

///|
fn gtsc_seen_has(seen : Array[Int32], left : Int32, right : Int32) -> Bool {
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
fn gtsc_heap_equiv(
  metas : Array[Gcg2TypeMeta],
  left : String,
  right : String,
  seen : Array[Int32],
) -> Bool {
  match (gtsc_type_index(left), gtsc_type_index(right)) {
    (Some(a), Some(b)) => gtsc_concrete_equiv(metas, a, b, seen)
    (None, None) => left == right
    _ => false
  }
}

///|
fn gtsc_value_equiv(
  metas : Array[Gcg2TypeMeta],
  left : String,
  right : String,
  seen : Array[Int32],
) -> Bool {
  match (gtsc_value(left), gtsc_value(right)) {
    (GtscPrimitive(a), GtscPrimitive(b)) => a == b
    (GtscReference(an, ah), GtscReference(bn, bh)) =>
      an == bn && gtsc_heap_equiv(metas, ah, bh, seen)
    _ => false
  }
}

///|
/// 第二实现的 rec group 边界：普通类型视为长度为 1 的隐式 rec group。
fn gtsc_group_bounds(
  metas : Array[Gcg2TypeMeta],
  index : Int32,
) -> (Int32, Int32) {
  match metas[index].rec_group {
    None => (index, 1)
    Some(group) => {
      let mut start = index
      let mut moving = true
      while moving && start > 0 {
        let same = match metas[start - 1].rec_group {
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
      while growing && end < metas.length() {
        let same = match metas[end].rec_group {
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
/// 第二实现的单成员结构比较：只比较 kind、参数/结果、字段可变性与存储、
/// final 与 supertype；嵌套具体引用仍走整组等价。
fn gtsc_member_shape_equiv(
  metas : Array[Gcg2TypeMeta],
  left : Int32,
  right : Int32,
  seen : Array[Int32],
) -> Bool {
  let a = metas[left]
  let b = metas[right]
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
        if !gtsc_value_equiv(metas, a.params[i], b.params[i], seen) {
          ok = false
        }
        i = i + 1
      }
      let mut r = 0
      while r < a.results.length() {
        if !gtsc_value_equiv(metas, a.results[r], b.results[r], seen) {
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
        !gtsc_value_equiv(metas, a.fields[i].storage, b.fields[i].storage, seen) {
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
        if !gtsc_concrete_equiv(metas, a.supertypes[si], b.supertypes[si], seen) {
          ok = false
        }
        si = si + 1
      }
    }
  }
  ok
}

///|
/// 第二实现的具体类型结构等价：先核对 rec group 长度与成员位置，记录
/// 整组对齐的成员对，再逐一比较成员结构；递归引用命中已记录的成员对
/// 即视为等价，按互模拟截断。
fn gtsc_concrete_equiv(
  metas : Array[Gcg2TypeMeta],
  left : Int32,
  right : Int32,
  seen : Array[Int32],
) -> Bool {
  if left == right {
    return true
  }
  if left < 0 || right < 0 || left >= metas.length() || right >= metas.length() {
    return true
  }
  if gtsc_seen_has(seen, left, right) {
    return true
  }
  let (left_start, left_len) = gtsc_group_bounds(metas, left)
  let (right_start, right_len) = gtsc_group_bounds(metas, right)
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
    if !gtsc_member_shape_equiv(metas, left_start + gi, right_start + gi, seen) {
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
/// 第二实现的 `br_on_cast` / `br_on_cast_fail` 兼容性：目标引用类型必须
/// 是源引用类型的子类型；具体类型按声明链或结构等价，抽象堆类型按层次。
fn gtsc_cast_ok(
  metas : Array[Gcg2TypeMeta],
  src_heap : String,
  src_nullable : Bool,
  dst_heap : String,
  dst_nullable : Bool,
) -> Bool {
  if dst_nullable && !src_nullable {
    return false
  }
  match (gtsc_type_index(src_heap), gtsc_type_index(dst_heap)) {
    (Some(src), Some(dst)) =>
      if src < 0 || dst < 0 || src >= metas.length() || dst >= metas.length() {
        true
      } else {
        gtsc_concrete_sub(metas, dst, src) ||
        gtsc_concrete_equiv(metas, dst, src, [])
      }
    _ => gtsc_heap_sub(metas, dst_heap, src_heap)
  }
}

///|
fn gtsc_cast_type_index(src_heap : String, dst_heap : String) -> Int32 {
  match (gtsc_type_index(src_heap), gtsc_type_index(dst_heap)) {
    (Some(src), _) => src
    (None, Some(dst)) => dst
    (None, None) => 0
  }
}

///|
fn gtsc_field_match(
  metas : Array[Gcg2TypeMeta],
  sub : Gcg2FieldMeta,
  sup : Gcg2FieldMeta,
) -> Bool {
  if sub.mutable != sup.mutable {
    false
  } else if sup.mutable {
    gtsc_value_equal(metas, sub.storage, sup.storage)
  } else {
    gtsc_value_sub(metas, sub.storage, sup.storage)
  }
}

///|
fn gtsc_fields_match(
  metas : Array[Gcg2TypeMeta],
  sub : Array[Gcg2FieldMeta],
  sup : Array[Gcg2FieldMeta],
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
    if !gtsc_field_match(metas, sub[i], sup[i]) {
      ok = false
    }
    i = i + 1
  }
  ok
}

///|
fn gtsc_func_match(
  metas : Array[Gcg2TypeMeta],
  sub : Gcg2TypeMeta,
  sup : Gcg2TypeMeta,
) -> Bool {
  if sub.params.length() != sup.params.length() ||
    sub.results.length() != sup.results.length() {
    return false
  }
  let mut i = 0
  let mut ok = true
  while i < sub.params.length() {
    if !gtsc_value_sub(metas, sup.params[i], sub.params[i]) {
      ok = false
    }
    i = i + 1
  }
  let mut j = 0
  while j < sub.results.length() {
    if !gtsc_value_sub(metas, sub.results[j], sup.results[j]) {
      ok = false
    }
    j = j + 1
  }
  ok
}

///|
fn gtsc_supertype_match(
  metas : Array[Gcg2TypeMeta],
  sub : Gcg2TypeMeta,
  sup : Gcg2TypeMeta,
) -> Bool {
  if sub.kind == "func" {
    gtsc_func_match(metas, sub, sup)
  } else {
    gtsc_fields_match(metas, sub.fields, sup.fields)
  }
}

///|
/// 第二实现的类型节规则。返回顺序与第一实现一致：按类型顺序，先
/// supertype 数量，再逐个 supertype 的界/种类/final/匹配，最后参数、
/// 结果与字段中的具体引用（界内与 rec group 内作用域），随后是代码节
/// GC 指令、Core 指令与模块形状中的类型引用。
fn gtsc_issues(
  metas : Array[Gcg2TypeMeta],
  type_count : Int32,
) -> Array[GcTypeSecondIssue] {
  let issues : Array[GcTypeSecondIssue] = []
  for meta in metas {
    if meta.supertypes.length() > 1 {
      issues.push({
        code: "multiple-supertypes",
        type_index: meta.index,
        offset: meta.offset,
      })
    }
    for supertype in meta.supertypes {
      if supertype < 0 || supertype >= type_count {
        issues.push({
          code: "supertype-index-out-of-bounds",
          type_index: meta.index,
          offset: meta.offset,
        })
      } else {
        let super_meta = metas[supertype]
        if super_meta.kind != meta.kind {
          issues.push({
            code: "supertype-kind-mismatch",
            type_index: meta.index,
            offset: meta.offset,
          })
        }
        if super_meta.is_final {
          issues.push({
            code: "final-supertype",
            type_index: meta.index,
            offset: meta.offset,
          })
        }
        if super_meta.kind == meta.kind &&
          !gtsc_supertype_match(metas, meta, super_meta) {
          issues.push({
            code: if meta.kind == "func" {
              "function-signature-mismatch"
            } else {
              "field-subtyping-mismatch"
            },
            type_index: meta.index,
            offset: meta.offset,
          })
        }
      }
    }
    let (group_start, group_len) = gtsc_group_bounds(metas, meta.index)
    let group_end = group_start + group_len
    for reference in meta.refs {
      if reference.type_index >= type_count {
        issues.push({
          code: "type-index-out-of-bounds",
          type_index: meta.index,
          offset: meta.offset,
        })
      } else if reference.type_index >= group_end {
        issues.push({
          code: "forward-type-reference",
          type_index: meta.index,
          offset: meta.offset,
        })
      }
    }
  }
  issues
}

///|
fn gtsc_decimal(text : String) -> Int32? {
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
fn gtsc_instr_expected_kind(sub : Int32) -> String? {
  if sub >= 0x00 && sub <= 0x05 {
    Some("struct")
  } else if sub >= 0x06 && sub <= 0x13 {
    Some("array")
  } else {
    None
  }
}

///|
/// 字段存储类型能否由默认值初始化：数值、向量与可空引用可以，非空引用不行。
fn gtsc_storage_defaultable(storage : String) -> Bool {
  if storage.has_prefix("(ref ") && !storage.has_prefix("(ref null ") {
    false
  } else {
    true
  }
}

///|
/// 首个不能默认初始化的字段索引；全部可默认时返回 `None`。
fn gtsc_first_non_defaultable_field(definition : Gcg2TypeMeta) -> Int32? {
  let mut found : Int32? = None
  let mut i = 0
  while i < definition.fields.length() {
    match found {
      None =>
        if !gtsc_storage_defaultable(definition.fields[i].storage) {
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
fn gtsc_storage_packed(storage : String) -> Bool {
  storage == "i8" || storage == "i16"
}

///|
/// 第二实现检查 GC 字段访问指令与目标存储种类、可变性的匹配。
fn gtsc_check_field_access(
  instruction : Gc2Use,
  type_index : Int32,
  field : Gcg2FieldMeta,
  offset : Int32,
  issues : Array[GcTypeSecondIssue],
) -> Unit {
  let packed = gtsc_storage_packed(field.storage)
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
    issues.push({ code: "field-kind-mismatch", type_index, offset, })
  } else if requires_packed && !packed {
    issues.push({ code: "field-kind-mismatch", type_index, offset, })
  } else if requires_mutable && !field.mutable {
    issues.push({ code: "immutable-field", type_index, offset, })
  }
}

///|
/// 第二实现检查代码节中 GC 指令的类型操作数，返回类型引用个数。
fn gtsc_check_instructions(
  uses : Array[Gc2Use],
  metas : Array[Gcg2TypeMeta],
  type_count : Int32,
  data_count : Int32,
  element_count : Int32,
  element_types : Array[String],
  issues : Array[GcTypeSecondIssue],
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
        match gtsc_decimal(imm.value) {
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
              })
            } else {
              match gtsc_instr_expected_kind(instruction.subopcode) {
                Some(kind) =>
                  if metas[index].kind != kind {
                    issues.push({
                      code: "runtime-type-kind-mismatch",
                      type_index: index,
                      offset: imm.offset,
                    })
                  } else if instruction.subopcode == 0x01 ||
                    instruction.subopcode == 0x07 {
                    match gtsc_first_non_defaultable_field(metas[index]) {
                      Some(_) =>
                        issues.push({
                          code: "non-defaultable-field",
                          type_index: index,
                          offset: imm.offset,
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
          match gtsc_decimal(imm.value.replace(old="type#", new="")) {
            Some(index) =>
              if index >= type_count {
                issues.push({
                  code: "runtime-type-index-out-of-bounds",
                  type_index: index,
                  offset: imm.offset,
                })
              }
            None => ()
          }
        }
      } else if imm.kind == "castflags" {
        match gtsc_decimal(imm.value) {
          Some(flags) => {
            cast_flags = Some(flags)
            cast_flags_offset = imm.offset
          }
          None => ()
        }
      } else if imm.kind == "fieldidx" {
        match gtsc_decimal(imm.value) {
          Some(index) => {
            field_value = Some(index)
            field_offset = imm.offset
          }
          None => ()
        }
      } else if imm.kind == "dataidx" {
        match gtsc_decimal(imm.value) {
          Some(index) => {
            data_value = Some(index)
            data_offset = imm.offset
          }
          None => ()
        }
      } else if imm.kind == "elemidx" {
        match gtsc_decimal(imm.value) {
          Some(index) => {
            elem_value = Some(index)
            elem_offset = imm.offset
          }
          None => ()
        }
      }
    }
    if instruction.subopcode == 0x18 || instruction.subopcode == 0x19 {
      match (cast_flags, cast_src, cast_dst) {
        (Some(flags), Some(src_heap), Some(dst_heap)) =>
          if flags == 0 || flags == 1 || flags == 2 || flags == 3 {
            let src_nullable = (flags & 1) != 0
            let dst_nullable = (flags & 2) != 0
            if !gtsc_cast_ok(
                metas, src_heap, src_nullable, dst_heap, dst_nullable,
              ) {
              issues.push({
                code: "cast-type-mismatch",
                type_index: gtsc_cast_type_index(src_heap, dst_heap),
                offset: cast_flags_offset,
              })
            }
          }
        _ => ()
      }
    }
    match (first_type, field_value) {
      (Some(type_index), Some(field_index)) =>
        if type_index >= 0 &&
          type_index < type_count &&
          metas[type_index].kind == "struct" {
          if field_index >= metas[type_index].fields.length() {
            issues.push({
              code: "field-index-out-of-bounds",
              type_index,
              offset: field_offset,
            })
          } else {
            gtsc_check_field_access(
              instruction,
              type_index,
              metas[type_index].fields[field_index],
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
          metas[type_index].kind == "array" &&
          metas[type_index].fields.length() == 1 {
          gtsc_check_field_access(
            instruction,
            type_index,
            metas[type_index].fields[0],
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
            metas[dst].kind == "array" &&
            metas[src].kind == "array" &&
            metas[dst].fields.length() == 1 &&
            metas[src].fields.length() == 1 {
            let dst_storage = metas[dst].fields[0].storage
            let src_storage = metas[src].fields[0].storage
            let mut compatible = gtsc_value_sub(metas, src_storage, dst_storage)
            match (gtsc_value(src_storage), gtsc_value(dst_storage)) {
              (
                GtscReference(src_nullable, src_heap),
                GtscReference(dst_nullable, dst_heap),
              ) =>
                if (dst_nullable || !src_nullable) &&
                  gtsc_heap_equiv(metas, src_heap, dst_heap, []) {
                  compatible = true
                }
              _ => ()
            }
            if !compatible {
              issues.push({
                code: "element-type-mismatch",
                type_index: src,
                offset: second_type_offset,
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
            metas[type_index].kind == "array" &&
            metas[type_index].fields.length() == 1 {
            if segment_index >= data_count {
              issues.push({
                code: "data-index-out-of-bounds",
                type_index,
                offset: data_offset,
              })
            } else {
              match gtsc_value(metas[type_index].fields[0].storage) {
                GtscReference(_, _) =>
                  issues.push({
                    code: "segment-storage-mismatch",
                    type_index,
                    offset: data_offset,
                  })
                GtscPrimitive(_) => ()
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
            metas[type_index].kind == "array" &&
            metas[type_index].fields.length() == 1 {
            if segment_index >= element_count {
              issues.push({
                code: "element-index-out-of-bounds",
                type_index,
                offset: elem_offset,
              })
            } else {
              match gtsc_value(metas[type_index].fields[0].storage) {
                GtscReference(_, _) =>
                  if segment_index < element_types.length() {
                    let segment_type = element_types[segment_index]
                    if !gtsc_value_sub(
                        metas,
                        segment_type,
                        metas[type_index].fields[0].storage,
                      ) {
                      issues.push({
                        code: "element-type-mismatch",
                        type_index,
                        offset: elem_offset,
                      })
                    }
                  } else {
                    issues.push({
                      code: "element-type-mismatch",
                      type_index,
                      offset: elem_offset,
                    })
                  }
                GtscPrimitive(_) =>
                  issues.push({
                    code: "segment-storage-mismatch",
                    type_index,
                    offset: elem_offset,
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
/// 第二实现检查代码节中 Core 指令的类型引用，返回引用个数。
fn gtsc_check_core_uses(
  uses : Array[Gc2CoreTypeUse],
  metas : Array[Gcg2TypeMeta],
  type_count : Int32,
  issues : Array[GcTypeSecondIssue],
) -> Int32 {
  let mut count = 0
  for entry in uses {
    count = count + 1
    if entry.value >= type_count {
      issues.push({
        code: "runtime-type-index-out-of-bounds",
        type_index: entry.value,
        offset: entry.offset,
      })
    } else if entry.kind == "blocktype" ||
      entry.kind == "call-indirect" ||
      entry.kind == "call-ref" {
      if metas[entry.value].kind != "func" {
        issues.push({
          code: "runtime-type-kind-mismatch",
          type_index: entry.value,
          offset: entry.offset,
        })
      }
    }
  }
  count
}

///|
/// 第二实现检查间接调用的表操作数：表索引界内且元素类型为
/// `(ref null func)` 的子类型。
fn gtsc_check_table_uses(
  uses : Array[Gc2TableUse],
  tables : Array[Gc2TableDecl],
  metas : Array[Gcg2TypeMeta],
  issues : Array[GcTypeSecondIssue],
) -> Unit {
  for entry in uses {
    if entry.value < 0 || entry.value >= tables.length() {
      issues.push({
        code: "table-index-out-of-bounds",
        type_index: entry.value,
        offset: entry.offset,
      })
    } else if !gtsc_value_sub(
        metas,
        tables[entry.value].element_type,
        "(ref null func)",
      ) {
      issues.push({
        code: "table-type-mismatch",
        type_index: entry.value,
        offset: entry.offset,
      })
    }
  }
}

///|
/// 第二实现检查只使用表索引的引用类型指令：表索引必须界内。
fn gtsc_check_table_index_uses(
  uses : Array[Gc2TableIndexUse],
  tables : Array[Gc2TableDecl],
  issues : Array[GcTypeSecondIssue],
) -> Unit {
  for entry in uses {
    if entry.value < 0 || entry.value >= tables.length() {
      issues.push({
        code: "table-index-out-of-bounds",
        type_index: entry.value,
        offset: entry.offset,
      })
    }
  }
}

///|
/// 第二实现检查 `table.init`：表索引与元素段索引界内，段声明类型是
/// 目标表元素类型的子类型。
fn gtsc_check_table_init_uses(
  uses : Array[Gc2TableInitUse],
  tables : Array[Gc2TableDecl],
  element_types : Array[String],
  element_count : Int32,
  metas : Array[Gcg2TypeMeta],
  issues : Array[GcTypeSecondIssue],
) -> Unit {
  for entry in uses {
    if entry.table_index < 0 || entry.table_index >= tables.length() {
      issues.push({
        code: "table-index-out-of-bounds",
        type_index: entry.table_index,
        offset: entry.offset,
      })
    } else if entry.elem_index < 0 || entry.elem_index >= element_count {
      issues.push({
        code: "element-index-out-of-bounds",
        type_index: entry.elem_index,
        offset: entry.offset,
      })
    } else if !gtsc_value_sub(
        metas,
        element_types[entry.elem_index],
        tables[entry.table_index].element_type,
      ) {
      issues.push({
        code: "table-type-mismatch",
        type_index: entry.table_index,
        offset: entry.offset,
      })
    }
  }
}

///|
/// 第二实现检查 `table.copy`：两侧表索引界内且源表元素类型是目标表
/// 元素类型的子类型。
fn gtsc_check_table_copy_uses(
  uses : Array[Gc2TableCopyUse],
  tables : Array[Gc2TableDecl],
  metas : Array[Gcg2TypeMeta],
  issues : Array[GcTypeSecondIssue],
) -> Unit {
  for entry in uses {
    if entry.dest < 0 || entry.dest >= tables.length() {
      issues.push({
        code: "table-index-out-of-bounds",
        type_index: entry.dest,
        offset: entry.offset,
      })
    } else if entry.source < 0 || entry.source >= tables.length() {
      issues.push({
        code: "table-index-out-of-bounds",
        type_index: entry.source,
        offset: entry.offset,
      })
    } else if !gtsc_value_sub(
        metas,
        tables[entry.source].element_type,
        tables[entry.dest].element_type,
      ) {
      issues.push({
        code: "table-type-mismatch",
        type_index: entry.dest,
        offset: entry.offset,
      })
    }
  }
}

///|
/// 第二实现检查 `elem.drop` 的元素段索引界内。
fn gtsc_check_elem_index_uses(
  uses : Array[Gc2ElemUse],
  element_count : Int32,
  issues : Array[GcTypeSecondIssue],
) -> Unit {
  for entry in uses {
    if entry.value < 0 || entry.value >= element_count {
      issues.push({
        code: "element-index-out-of-bounds",
        type_index: entry.value,
        offset: entry.offset,
      })
    }
  }
}

///|
/// 第二实现检查定义表的元素类型可默认初始化：没有初始化表达式的表
/// 必须使用可空引用元素类型；导入表不受此限制。
fn gtsc_check_table_defaultability(
  tables : Array[Gc2TableDecl],
  issues : Array[GcTypeSecondIssue],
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
      })
    }
    index = index + 1
  }
}

///|
/// 第二实现：limits 的 min/max 以完整 u32 位模式存入 `Int`，超过
/// `2^31−1` 时为负；比较按无符号语义进行。
fn gtsc_u32_gt(left : Int32, right : Int32) -> Bool {
  left.reinterpret_as_uint() > right.reinterpret_as_uint()
}

///|
/// 第二实现检查表与内存 limits 的最小值与最大值顺序：声明 max 时
/// min 必须不大于 max，导入项与定义项使用同一规则。
fn gtsc_check_limits(
  limits : Array[Gc2LimitUse],
  issues : Array[GcTypeSecondIssue],
) -> Unit {
  for entry in limits {
    match entry.max {
      Some(max) =>
        if gtsc_u32_gt(entry.min, max) {
          issues.push({
            code: entry.kind + "-limit-min-greater-than-max",
            type_index: 0,
            offset: entry.offset,
          })
        }
      None => ()
    }
  }
}

///|
/// 第二实现检查内存 limits 的页数上限：32 位内存的 min 与 max 不得超过
/// 65536 页，导入与定义内存使用同一规则。
fn gtsc_check_memory_pages(
  limits : Array[Gc2LimitUse],
  issues : Array[GcTypeSecondIssue],
) -> Unit {
  for entry in limits {
    if entry.kind == "memory" {
      match entry.max {
        Some(max) =>
          if gtsc_u32_gt(entry.min, 65536) || gtsc_u32_gt(max, 65536) {
            issues.push({
              code: "memory-limit-too-large",
              type_index: 0,
              offset: entry.offset,
            })
          }
        None =>
          if gtsc_u32_gt(entry.min, 65536) {
            issues.push({
              code: "memory-limit-too-large",
              type_index: 0,
              offset: entry.offset,
            })
          }
      }
    }
  }
}

///|
/// 第二实现检查 `ref.func`：常量表达式中的索引界内；代码节中的索引
/// 界内且已由导出、元素段或全局/表初始化声明（start 不算声明）。
fn gtsc_check_ref_funcs(
  code_uses : Array[Gc2RefFuncUse],
  scope : Gc2RefFuncScope,
  issues : Array[GcTypeSecondIssue],
) -> Unit {
  for entry in scope.const_uses {
    if entry.value < 0 || entry.value >= scope.func_count {
      issues.push({
        code: "function-index-out-of-bounds",
        type_index: entry.value,
        offset: entry.offset,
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
      })
    } else if !declared.contains(entry.value) {
      issues.push({
        code: "function-reference-undeclared",
        type_index: entry.value,
        offset: entry.offset,
      })
    }
  }
}

///|
/// 第二实现检查索引式元素段函数索引列表的每个条目界内。
fn gtsc_check_elem_funcs(
  uses : Array[Gc2RefFuncUse],
  scope : Gc2RefFuncScope,
  issues : Array[GcTypeSecondIssue],
) -> Unit {
  for entry in uses {
    if entry.value < 0 || entry.value >= scope.func_count {
      issues.push({
        code: "function-index-out-of-bounds",
        type_index: entry.value,
        offset: entry.offset,
      })
    }
  }
}

///|
/// 第二实现检查 `call` / `return_call` 的函数索引界内。
fn gtsc_check_call_uses(
  uses : Array[Gc2CallUse],
  scope : Gc2RefFuncScope,
  issues : Array[GcTypeSecondIssue],
) -> Unit {
  for entry in uses {
    if entry.value < 0 || entry.value >= scope.func_count {
      issues.push({
        code: "function-index-out-of-bounds",
        type_index: entry.value,
        offset: entry.offset,
      })
    }
  }
}

///|
/// 第二实现检查 `global.get` / `global.set` 的全局索引界内。
fn gtsc_check_global_uses(
  uses : Array[Gc2GlobalUse],
  scope : Gc2RefFuncScope,
  issues : Array[GcTypeSecondIssue],
) -> Unit {
  for entry in uses {
    if entry.value < 0 || entry.value >= scope.global_count {
      issues.push({
        code: "global-index-out-of-bounds",
        type_index: entry.value,
        offset: entry.offset,
      })
    }
  }
}

///|
/// 第二实现检查 `global.set` 的目标全局必须可变。
fn gtsc_check_global_sets(
  uses : Array[Gc2GlobalUse],
  scope : Gc2RefFuncScope,
  issues : Array[GcTypeSecondIssue],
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
      })
    }
  }
}

///|
/// 第二实现检查局部变量索引界内：必须小于函数参数个数与该函数体声明
/// 局部数之和。类型索引无法解析时不进入比较。
fn gtsc_check_local_uses(
  uses : Array[Gc2LocalUse],
  local_counts : Array[Int32],
  scope : Gc2RefFuncScope,
  metas : Array[Gcg2TypeMeta],
  issues : Array[GcTypeSecondIssue],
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
    if type_index < 0 || type_index >= metas.length() {
      continue
    }
    let available = metas[type_index].params.length() +
      local_counts[entry.body_index]
    if entry.value < 0 || entry.value >= available {
      issues.push({
        code: "local-index-out-of-bounds",
        type_index: entry.value,
        offset: entry.offset,
      })
    }
  }
}

///|
/// 第二实现检查导出项的目标索引与名称：函数、表、内存与全局导出都
/// 必须在各自索引空间内，导出名必须唯一；标签导出只参与重名检查。
fn gtsc_check_export_uses(
  uses : Array[Gc2ExportUse],
  scope : Gc2RefFuncScope,
  issues : Array[GcTypeSecondIssue],
) -> Unit {
  let seen : Map[String, Int32] = Map([])
  let mut i = 0
  while i < uses.length() {
    let entry = uses[i]
    let kind_info : (Int32, String)? = match entry.kind {
      "function" => Some((scope.func_count, "function-index-out-of-bounds"))
      "table" => Some((scope.table_count, "table-index-out-of-bounds"))
      "memory" => Some((scope.memory_count, "memory-index-out-of-bounds"))
      "global" => Some((scope.global_count, "global-index-out-of-bounds"))
      _ => None
    }
    match kind_info {
      Some((count, code)) =>
        if entry.value < 0 || entry.value >= count {
          issues.push({ code, type_index: entry.value, offset: entry.offset, })
        }
      None => ()
    }
    match seen.get(entry.name) {
      Some(_) =>
        issues.push({
          code: "duplicate-export-name",
          type_index: i,
          offset: entry.name_offset,
        })
      None => seen.set(entry.name, i)
    }
    i = i + 1
  }
}

///|
/// 第二实现检查需要内存 0 的指令：模块必须至少声明或导入一个内存。
fn gtsc_check_memory_uses(
  uses : Array[Gc2MemoryUse],
  memory_count : Int32,
  issues : Array[GcTypeSecondIssue],
) -> Unit {
  if memory_count > 0 {
    return
  }
  for entry in uses {
    issues.push({
      code: "memory-index-out-of-bounds",
      type_index: 0,
      offset: entry.offset,
    })
  }
}

///|
/// 第二实现检查活动数据段使用的内存索引：索引必须小于模块声明或导入
/// 的内存数。
fn gtsc_check_data_memories(
  uses : Array[Gc2DataMemoryUse],
  memory_count : Int32,
  issues : Array[GcTypeSecondIssue],
) -> Unit {
  for entry in uses {
    if entry.value >= memory_count {
      issues.push({
        code: "memory-index-out-of-bounds",
        type_index: entry.value,
        offset: entry.offset,
      })
    }
  }
}

///|
/// 第二实现检查常量表达式中的 `global.get`：索引在该位置可见的全局
/// 索引空间内，且目标全局不可变。
fn gtsc_check_const_globals(
  uses : Array[Gc2ConstGlobalUse],
  scope : Gc2RefFuncScope,
  issues : Array[GcTypeSecondIssue],
) -> Unit {
  for entry in uses {
    if entry.value < 0 || entry.value >= entry.available {
      issues.push({
        code: "global-index-out-of-bounds",
        type_index: entry.value,
        offset: entry.offset,
      })
    } else if scope.global_mutable[entry.value] {
      issues.push({
        code: "mutable-global-reference",
        type_index: entry.value,
        offset: entry.offset,
      })
    }
  }
}

///|
/// 第二实现检查常量表达式的结果类型：恰好一个值，且是位置期望类型的
/// 子类型。含 GC 构造指令的表达式不进入比较。
fn gtsc_check_const_types(
  uses : Array[Gc2ConstTypeUse],
  metas : Array[Gcg2TypeMeta],
  issues : Array[GcTypeSecondIssue],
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
      })
    } else if !gtsc_value_sub(metas, entry.actual, entry.expected) {
      issues.push({
        code: "constant-expression-type-mismatch",
        type_index: 0,
        offset: entry.offset,
      })
    }
  }
}

///|
/// 第二实现检查 `memory.init` / `data.drop` 的数据段索引界内。
fn gtsc_check_data_uses(
  uses : Array[Gc2DataUse],
  data_count : Int32,
  issues : Array[GcTypeSecondIssue],
) -> Unit {
  for entry in uses {
    if entry.value < 0 || entry.value >= data_count {
      issues.push({
        code: "data-index-out-of-bounds",
        type_index: entry.value,
        offset: entry.offset,
      })
    }
  }
}

///|
/// 第二实现检查 start 节入口：函数索引界内，入口函数类型存在且为
/// `[] -> []`。
fn gtsc_check_start(
  scope : Gc2RefFuncScope,
  metas : Array[Gcg2TypeMeta],
  type_count : Int32,
  issues : Array[GcTypeSecondIssue],
) -> Unit {
  match scope.start_index {
    None => ()
    Some(index) =>
      if index < 0 || index >= scope.func_count {
        issues.push({
          code: "function-index-out-of-bounds",
          type_index: index,
          offset: scope.start_offset,
        })
      } else {
        let type_index = scope.func_types[index]
        if type_index >= 0 && type_index < type_count {
          let meta = metas[type_index]
          if meta.kind == "func" &&
            (meta.params.length() != 0 || meta.results.length() != 0) {
            issues.push({
              code: "function-signature-mismatch",
              type_index,
              offset: scope.start_offset,
            })
          }
        }
      }
  }
}

///|
/// 第二实现检查活动元素段的目标表与声明类型：表索引界内且段声明类型
/// 是表元素类型的子类型。
fn gtsc_check_element_tables(
  elements : Array[Gc2ElementDecl],
  tables : Array[Gc2TableDecl],
  metas : Array[Gcg2TypeMeta],
  issues : Array[GcTypeSecondIssue],
) -> Unit {
  for element in elements {
    if element.table_index < 0 || element.table_index >= tables.length() {
      issues.push({
        code: "table-index-out-of-bounds",
        type_index: element.table_index,
        offset: element.offset,
      })
    } else if !gtsc_value_sub(
        metas,
        element.element_type,
        tables[element.table_index].element_type,
      ) {
      issues.push({
        code: "table-type-mismatch",
        type_index: element.table_index,
        offset: element.offset,
      })
    }
  }
}

///|
/// 第二实现检查模块形状中的类型引用，返回引用个数。
fn gtsc_check_module_uses(
  uses : Array[Gc2ShapeUse],
  metas : Array[Gcg2TypeMeta],
  type_count : Int32,
  issues : Array[GcTypeSecondIssue],
) -> Int32 {
  let mut count = 0
  for entry in uses {
    count = count + 1
    if entry.value >= type_count {
      issues.push({
        code: "runtime-type-index-out-of-bounds",
        type_index: entry.value,
        offset: entry.offset,
      })
    } else if entry.kind == "typeidx-func" {
      if metas[entry.value].kind != "func" {
        issues.push({
          code: "runtime-type-kind-mismatch",
          type_index: entry.value,
          offset: entry.offset,
        })
      }
    }
  }
  count
}

///|
fn gtsc_first_issue_text(issue : GcTypeIssue) -> String {
  issue.code +
  ":" +
  issue.type_index.to_string() +
  ":" +
  issue.offset.to_string()
}

///|
fn gtsc_second_issue_text(issue : GcTypeSecondIssue) -> String {
  issue.code +
  ":" +
  issue.type_index.to_string() +
  ":" +
  issue.offset.to_string()
}

///|
/// 从模块字节独立复查第一份类型检查报告。
pub fn gc_type_recheck(
  bytes : Bytes,
  report : GcTypeCheckReport,
) -> GcTypeRecheck raise @wasm.LfError {
  let metas = gtsc_scan(bytes)
  let type_count = metas.length()
  let mut supertype_edges = 0
  let mut concrete_refs = 0
  for meta in metas {
    supertype_edges = supertype_edges + meta.supertypes.length()
    concrete_refs = concrete_refs + meta.refs.length()
  }
  let actual_issues = gtsc_issues(metas, type_count)
  let scan = gc2_scan(bytes)
  let uses = scan.uses
  let core_uses = scan.core_uses
  let table_uses = scan.table_uses
  let ref_func_uses = scan.ref_func_uses
  let data_count = scan.data_count
  let element_count = scan.element_count
  let (element_types, element_decls) = gc2_scan_element_types(bytes)
  let gc_type_uses = gtsc_check_instructions(
    uses, metas, type_count, data_count, element_count, element_types, actual_issues,
  )
  let core_type_uses = gtsc_check_core_uses(
    core_uses, metas, type_count, actual_issues,
  )
  let table_decls = gc2_scan_table_decls(bytes)
  gtsc_check_table_uses(table_uses, table_decls, metas, actual_issues)
  gtsc_check_table_index_uses(scan.table_index_uses, table_decls, actual_issues)
  gtsc_check_table_init_uses(
    scan.table_init_uses,
    table_decls,
    element_types,
    element_count,
    metas,
    actual_issues,
  )
  gtsc_check_table_copy_uses(
    scan.table_copy_uses,
    table_decls,
    metas,
    actual_issues,
  )
  gtsc_check_elem_index_uses(scan.elem_index_uses, element_count, actual_issues)
  let ref_scope = gc2_scan_ref_func_scope(bytes)
  gtsc_check_ref_funcs(ref_func_uses, ref_scope, actual_issues)
  gtsc_check_elem_funcs(ref_scope.elem_func_uses, ref_scope, actual_issues)
  gtsc_check_call_uses(scan.call_uses, ref_scope, actual_issues)
  gtsc_check_global_uses(scan.global_uses, ref_scope, actual_issues)
  gtsc_check_global_sets(scan.global_uses, ref_scope, actual_issues)
  gtsc_check_local_uses(
    scan.local_uses,
    scan.local_counts,
    ref_scope,
    metas,
    actual_issues,
  )
  gtsc_check_const_globals(
    ref_scope.const_global_uses,
    ref_scope,
    actual_issues,
  )
  gtsc_check_const_types(ref_scope.const_type_uses, metas, actual_issues)
  gtsc_check_data_uses(scan.data_uses, data_count, actual_issues)
  gtsc_check_memory_uses(
    scan.memory_uses,
    ref_scope.memory_count,
    actual_issues,
  )
  gtsc_check_data_memories(
    ref_scope.data_memories,
    ref_scope.memory_count,
    actual_issues,
  )
  gtsc_check_export_uses(ref_scope.export_uses, ref_scope, actual_issues)
  gtsc_check_start(ref_scope, metas, type_count, actual_issues)
  gtsc_check_table_defaultability(table_decls, actual_issues)
  gtsc_check_limits(ref_scope.limits, actual_issues)
  gtsc_check_memory_pages(ref_scope.limits, actual_issues)
  gtsc_check_element_tables(element_decls, table_decls, metas, actual_issues)
  let module_type_uses = gtsc_check_module_uses(
    gc2_shape_scan(bytes),
    metas,
    type_count,
    actual_issues,
  )
  let runtime_type_uses = gc_type_uses + core_type_uses
  let actual_status = if actual_issues.length() == 0 {
    "valid"
  } else {
    "invalid"
  }
  let module_sha = @cert.sha256_hex(bytes)
  let mismatches : Array[GcPlanMismatch] = []
  if report.schema_version != GC_TYPE_CHECK_SCHEMA_VERSION {
    mismatches.push({
      index: -1,
      field: "schema_version",
      expected: report.schema_version,
      actual: GC_TYPE_CHECK_SCHEMA_VERSION,
    })
  }
  if report.profile_version != GC_PROFILE_VERSION {
    mismatches.push({
      index: -1,
      field: "profile_version",
      expected: report.profile_version,
      actual: GC_PROFILE_VERSION,
    })
  }
  if report.module_sha256 != module_sha {
    mismatches.push({
      index: -1,
      field: "module_sha256",
      expected: report.module_sha256,
      actual: module_sha,
    })
  }
  if report.status != actual_status {
    mismatches.push({
      index: -1,
      field: "status",
      expected: report.status,
      actual: actual_status,
    })
  }
  if report.type_count != type_count {
    mismatches.push({
      index: -1,
      field: "type_count",
      expected: report.type_count.to_string(),
      actual: type_count.to_string(),
    })
  }
  if report.supertype_edges != supertype_edges {
    mismatches.push({
      index: -1,
      field: "supertype_edges",
      expected: report.supertype_edges.to_string(),
      actual: supertype_edges.to_string(),
    })
  }
  if report.concrete_refs != concrete_refs {
    mismatches.push({
      index: -1,
      field: "concrete_refs",
      expected: report.concrete_refs.to_string(),
      actual: concrete_refs.to_string(),
    })
  }
  if report.runtime_type_uses != runtime_type_uses {
    mismatches.push({
      index: -1,
      field: "runtime_type_uses",
      expected: report.runtime_type_uses.to_string(),
      actual: runtime_type_uses.to_string(),
    })
  }
  if report.module_type_uses != module_type_uses {
    mismatches.push({
      index: -1,
      field: "module_type_uses",
      expected: report.module_type_uses.to_string(),
      actual: module_type_uses.to_string(),
    })
  }
  let rules = gc_type_check_rules().join(",")
  if report.checks.join(",") != rules {
    mismatches.push({
      index: -1,
      field: "checks",
      expected: report.checks.join(","),
      actual: rules,
    })
  }
  let exclusions = gc_type_check_exclusions().join(",")
  if report.not_checked.join(",") != exclusions {
    mismatches.push({
      index: -1,
      field: "not_checked",
      expected: report.not_checked.join(","),
      actual: exclusions,
    })
  }
  let limit = if report.issues.length() < actual_issues.length() {
    report.issues.length()
  } else {
    actual_issues.length()
  }
  for i in 0..<limit {
    let expected = gtsc_first_issue_text(report.issues[i])
    let actual = gtsc_second_issue_text(actual_issues[i])
    if expected != actual {
      mismatches.push({ index: i, field: "issue", expected, actual, })
    }
  }
  for i in limit..<report.issues.length() {
    mismatches.push({
      index: i,
      field: "issue",
      expected: gtsc_first_issue_text(report.issues[i]),
      actual: "",
    })
  }
  for i in limit..<actual_issues.length() {
    mismatches.push({
      index: i,
      field: "issue",
      expected: "",
      actual: gtsc_second_issue_text(actual_issues[i]),
    })
  }
  let report_view : GcTypeRecheck = {
    schema_version: GC_TYPE_RECHECK_SCHEMA_VERSION,
    profile_version: GC_PROFILE_VERSION,
    module_sha256: module_sha,
    check_sha256: report.check_sha256,
    second_sha256: "",
    status: if mismatches.length() == 0 {
      "verified"
    } else {
      "mismatch"
    },
    expected_status: report.status,
    actual_status,
    expected_types: report.type_count,
    actual_types: type_count,
    expected_supertype_edges: report.supertype_edges,
    actual_supertype_edges: supertype_edges,
    expected_concrete_refs: report.concrete_refs,
    actual_concrete_refs: concrete_refs,
    expected_runtime_type_uses: report.runtime_type_uses,
    actual_runtime_type_uses: runtime_type_uses,
    expected_module_type_uses: report.module_type_uses,
    actual_module_type_uses: module_type_uses,
    expected_issues: report.issues.length(),
    actual_issues,
    mismatches,
  }
  {
    ..report_view,
    second_sha256: @cert.sha256_hex(
      @utf8.encode(report_view.second_canonical()),
    ),
  }
}

///|
/// 第二实现结果的规范文本；`second_sha256` 不在文本内，避免自引用。
pub fn GcTypeRecheck::second_canonical(self : GcTypeRecheck) -> String {
  let b = StringBuilder()
  b.write_string(GC_TYPE_RECHECK_SCHEMA_VERSION + "\n")
  b.write_string("profile_version=" + GC_PROFILE_VERSION + "\n")
  b.write_string("status=" + self.status + "\n")
  b.write_string("module_sha256=" + self.module_sha256 + "\n")
  b.write_string("check_sha256=" + self.check_sha256 + "\n")
  b.write_string("expected_status=" + self.expected_status + "\n")
  b.write_string("actual_status=" + self.actual_status + "\n")
  b.write_string("expected_types=" + self.expected_types.to_string() + "\n")
  b.write_string("actual_types=" + self.actual_types.to_string() + "\n")
  b.write_string(
    "expected_supertype_edges=" +
    self.expected_supertype_edges.to_string() +
    "\n",
  )
  b.write_string(
    "actual_supertype_edges=" + self.actual_supertype_edges.to_string() + "\n",
  )
  b.write_string(
    "expected_concrete_refs=" + self.expected_concrete_refs.to_string() + "\n",
  )
  b.write_string(
    "actual_concrete_refs=" + self.actual_concrete_refs.to_string() + "\n",
  )
  b.write_string(
    "expected_runtime_type_uses=" +
    self.expected_runtime_type_uses.to_string() +
    "\n",
  )
  b.write_string(
    "actual_runtime_type_uses=" +
    self.actual_runtime_type_uses.to_string() +
    "\n",
  )
  b.write_string(
    "expected_module_type_uses=" +
    self.expected_module_type_uses.to_string() +
    "\n",
  )
  b.write_string(
    "actual_module_type_uses=" + self.actual_module_type_uses.to_string() + "\n",
  )
  b.write_string("expected_issues=" + self.expected_issues.to_string() + "\n")
  for issue in self.actual_issues {
    b.write_string(
      "issue|" +
      issue.code +
      "|" +
      issue.type_index.to_string() +
      "|" +
      issue.offset.to_string() +
      "\n",
    )
  }
  b.to_string()
}

///|
/// 复查报告的规范 JSON。
pub fn GcTypeRecheck::to_json(self : GcTypeRecheck) -> String {
  let b = StringBuilder()
  b.write_string("{\n")
  b.write_string("  \"schema_version\": " + json_q(self.schema_version) + ",\n")
  b.write_string(
    "  \"profile_version\": " + json_q(self.profile_version) + ",\n",
  )
  b.write_string("  \"module_sha256\": " + json_q(self.module_sha256) + ",\n")
  b.write_string("  \"check_sha256\": " + json_q(self.check_sha256) + ",\n")
  b.write_string("  \"second_sha256\": " + json_q(self.second_sha256) + ",\n")
  b.write_string("  \"status\": " + json_q(self.status) + ",\n")
  b.write_string(
    "  \"expected_status\": " + json_q(self.expected_status) + ",\n",
  )
  b.write_string("  \"actual_status\": " + json_q(self.actual_status) + ",\n")
  b.write_string(
    "  \"expected_types\": " + self.expected_types.to_string() + ",\n",
  )
  b.write_string("  \"actual_types\": " + self.actual_types.to_string() + ",\n")
  b.write_string(
    "  \"expected_supertype_edges\": " +
    self.expected_supertype_edges.to_string() +
    ",\n",
  )
  b.write_string(
    "  \"actual_supertype_edges\": " +
    self.actual_supertype_edges.to_string() +
    ",\n",
  )
  b.write_string(
    "  \"expected_concrete_refs\": " +
    self.expected_concrete_refs.to_string() +
    ",\n",
  )
  b.write_string(
    "  \"actual_concrete_refs\": " +
    self.actual_concrete_refs.to_string() +
    ",\n",
  )
  b.write_string(
    "  \"expected_runtime_type_uses\": " +
    self.expected_runtime_type_uses.to_string() +
    ",\n",
  )
  b.write_string(
    "  \"actual_runtime_type_uses\": " +
    self.actual_runtime_type_uses.to_string() +
    ",\n",
  )
  b.write_string(
    "  \"expected_module_type_uses\": " +
    self.expected_module_type_uses.to_string() +
    ",\n",
  )
  b.write_string(
    "  \"actual_module_type_uses\": " +
    self.actual_module_type_uses.to_string() +
    ",\n",
  )
  b.write_string(
    "  \"expected_issues\": " + self.expected_issues.to_string() + ",\n",
  )
  b.write_string("  \"actual_issues\": [")
  let mut i = 0
  for issue in self.actual_issues {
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
      " }",
    )
    i = i + 1
  }
  if i > 0 {
    b.write_string("\n  ")
  }
  b.write_string("],\n")
  b.write_string("  \"mismatches\": [")
  let mut j = 0
  for item in self.mismatches {
    if j > 0 {
      b.write_string(",")
    }
    b.write_string(
      "\n    { \"index\": " +
      item.index.to_string() +
      ", \"field\": " +
      json_q(item.field) +
      ", \"expected\": " +
      json_q(item.expected) +
      ", \"actual\": " +
      json_q(item.actual) +
      " }",
    )
    j = j + 1
  }
  if j > 0 {
    b.write_string("\n  ")
  }
  b.write_string("]\n")
  b.write_string("}")
  b.to_string()
}
