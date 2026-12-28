///|
/// G-06：真实变异分母——按“每个语料模块 × 每个计量点 × 每个变异类”统计。
///
/// 旧口径只数 27 个 M 编号和对应测试块，不能说明验证器在真实语料上
/// 每个可变位置都能杀伤。这里对 `script/corpus.sh` 的同一组语料逐个模块：
///
/// 1. 插桩并先验证诚实产物必须通过（否则是插桩回归，直接失败）；
/// 2. 在原函数的每一条计量点（S-EAGER 或 S-LAZY 的扣费前缀）上生成三类变异：
///    - 删除整个计量片段（不健全）；
///    - 金额减 1（不健全）；
///    - 金额加 1（默认模式下等价）；
/// 3. 不健全变异体必须全部被拒，等价变异体必须被接受。
///
/// 分母是运行期枚举出来的，不是写死的数字；结果以 `CORPUS_MUT` 一行输出，
/// 由 `script/mutation.sh` 解析并写入门禁证据。

///|
/// 与 corpus.sh 相同的两个语料目录。
fn corpus_mut_dirs() -> Array[String] {
  [
    ".mooncakes/moonbitlang/wasm5/smith", ".mooncakes/moonbitlang/wasm5/test/simple",
  ]
}

///|
/// 插桩后 G_FUEL 的全局索引：定义全局里最后追加的两个是 G_FUEL、G_STATUS。
fn corpus_fuel_global(m : @wasm.Module) -> Int32 {
  m.imported_global_count() + m.globals.length() - 2
}

///|
/// 一个计量点的起点与金额。
///
/// 任何片段的共同前缀都是 `global.get G_FUEL; i64.const C; i64.sub;
/// global.set G_FUEL`。用 G_FUEL 的具体索引把原始代码里碰巧同形的算术排除掉。
fn corpus_charge_positions(
  instrs : Array[@wasm.Instr],
  fuel_global : Int32,
) -> Array[(Int32, Int64)] {
  let out : Array[(Int32, Int64)] = []
  let mut i = 0
  while i + 3 < instrs.length() {
    let a = instrs[i]
    let b = instrs[i + 1]
    let c = instrs[i + 2]
    let d = instrs[i + 3]
    if a.opcode == 0x23 &&
      b.opcode == 0x42 &&
      c.opcode == 0x7D &&
      d.opcode == 0x24 {
      match (a.imm, b.imm, d.imm) {
        (@wasm.Imm::Idx(g1), @wasm.Imm::I64(amount), @wasm.Imm::Idx(g2)) =>
          if g1 == fuel_global && g2 == fuel_global && amount > 0L {
            out.push((i, amount))
          }
        _ => ()
      }
    }
    i = i + 1
  }
  out
}

///|
/// 片段的完整长度：带检查的 S-EAGER 是 10 条，纯扣费的 S-LAZY 是 4 条。
fn corpus_fragment_len(
  instrs : Array[@wasm.Instr],
  start : Int32,
  fuel_global : Int32,
) -> Int32 {
  let n = instrs.length()
  if start + 9 < n &&
    instrs[start + 4].opcode == 0x23 &&
    instrs[start + 5].opcode == 0x42 &&
    instrs[start + 6].opcode == 0x53 &&
    instrs[start + 7].opcode == 0x04 &&
    instrs[start + 8].opcode == 0x10 &&
    instrs[start + 9].opcode == 0x0B {
    match (instrs[start + 4].imm, instrs[start + 5].imm) {
      (@wasm.Imm::Idx(g2), @wasm.Imm::I64(zero)) =>
        if g2 == fuel_global && zero == 0L {
          return 10
        }
      _ => ()
    }
  }
  4
}

///|
/// 用新的指令序列替换第 `fi` 个函数体，其余函数与各节原样保留。
fn corpus_replace_func(
  m : @wasm.Module,
  fi : Int32,
  instrs : Array[@wasm.Instr],
) -> Bytes {
  let codes : Array[@wasm.FuncBody] = []
  let mut k = 0
  while k < m.codes.length() {
    if k == fi {
      codes.push({ locals: m.codes[k].locals, instrs, })
    } else {
      codes.push(m.codes[k])
    }
    k = k + 1
  }
  @wasm.encode_module({
    types: m.types,
    imports: m.imports,
    funcs: m.funcs,
    globals: m.globals,
    exports: m.exports,
    start: m.start,
    codes,
    passthrough: m.passthrough,
    customs: m.customs,
  })
}

///|
/// 动态成本 helper 调用的位置。helper 追加在原函数之后：
/// `F_DYN_GROW = base+4`、`F_DYN_BULK8 = base+5`、`F_DYN_BULK1 = base+6`。
fn corpus_dynamic_positions(
  instrs : Array[@wasm.Instr],
  dyn_ids : Array[Int32],
) -> Array[Int32] {
  let out : Array[Int32] = []
  let mut i = 0
  while i < instrs.length() {
    if instrs[i].opcode == 0x10 {
      match instrs[i].imm {
        @wasm.Imm::Idx(t) => if dyn_ids.contains(t) { out.push(i) }
        _ => ()
      }
    }
    i = i + 1
  }
  out
}

///|
/// 删除 `[start, start+len)` 的指令。
fn corpus_without(
  instrs : Array[@wasm.Instr],
  start : Int32,
  len : Int32,
) -> Array[@wasm.Instr] {
  let out : Array[@wasm.Instr] = []
  let mut i = 0
  while i < instrs.length() {
    if i >= start && i < start + len {
      i = i + 1
      continue
    }
    out.push(instrs[i])
    i = i + 1
  }
  out
}

///|
/// 把第 `at` 条指令的 i64 立即数改成 `value`（用于金额 ±1）。
fn corpus_with_amount(
  instrs : Array[@wasm.Instr],
  at : Int32,
  value : Int64,
) -> Array[@wasm.Instr] {
  let out : Array[@wasm.Instr] = []
  let mut i = 0
  while i < instrs.length() {
    if i == at {
      let x = instrs[i]
      out.push({
        opcode: x.opcode,
        name: x.name,
        imm: @wasm.Imm::I64(value),
        offset: x.offset,
      })
    } else {
      out.push(instrs[i])
    }
    i = i + 1
  }
  out
}

///|
/// 把验证报告压成一行，便于失败时定位。
fn corpus_violation_text(r : @verify.VerifyReport) -> String {
  let codes : Array[String] = []
  for v in r.violations {
    codes.push(v.code)
  }
  codes.join(";")
}

///|
test "T4 G-06: every charge position in every corpus module is mutation-tested" {
  let cfg = @instrument.Config::default()
  let vcfg = @verify.VerifyConfig::default()
  let dirs = corpus_mut_dirs()
  let mut modules_ok = 0
  let mut modules_skipped = 0
  let mut positions = 0
  let mut dynamic_sites = 0
  let mut unsound = 0
  let mut killed = 0
  let mut equivalent = 0
  let mut equiv_accepted = 0
  for dir in dirs {
    let entries = try @fs.read_dir(dir) catch {
      _ => abort("corpus directory missing: " + dir)
    } noraise {
      e => e
    }
    let names : Array[String] = []
    for name in entries {
      if name.has_suffix(".wasm") {
        names.push(name.to_string())
      }
    }
    names.sort()
    for name in names {
      let path = dir + "/" + name
      let input = try @fs.read_file_to_bytes(path) catch {
        _ => abort("cannot read corpus module: " + path)
      } noraise {
        b => b
      }
      let instrumented = try Some(@instrument.instrument(input, cfg)) catch {
        _ => None
      } noraise {
        r => r
      }
      let out = match instrumented {
        Some(r) => r
        None => {
          // 语料里声明不支持的模块由 corpus.sh 单独分类。这里只统计
          // 可插桩模块的分母，并把跳过数一并输出。
          modules_skipped = modules_skipped + 1
          continue
        }
      }
      // 诚实产物必须先通过；否则后面的“杀伤”没有意义。
      let honest = @verify.verify(out.bytes, Some(input), vcfg)
      if !honest.ok {
        abort(
          "honest instrumented output fails verification: " +
          name +
          " [" +
          corpus_violation_text(honest) +
          "]",
        )
      }
      modules_ok = modules_ok + 1
      let m = @wasm.decode_module(out.bytes)
      let fuel_global = corpus_fuel_global(m)
      let dyn_base = m.imported_func_count() + out.input_functions
      let dyn_ids : Array[Int32] = [dyn_base + 4, dyn_base + 5, dyn_base + 6]
      let mut fi = 0
      while fi < out.input_functions {
        let instrs = m.codes[fi].instrs
        // 动态指令位置：删除 helper 调用是不健全的（V2 / VF-205）。
        let dyn_sites = corpus_dynamic_positions(instrs, dyn_ids)
        for at in dyn_sites {
          positions = positions + 1
          dynamic_sites = dynamic_sites + 1
          unsound = unsound + 1
          let stripped = corpus_replace_func(
            m,
            fi,
            corpus_without(instrs, at, 1),
          )
          let r_dyn = @verify.verify(stripped, Some(input), vcfg)
          if r_dyn.ok {
            abort(
              "unsound mutant survived: delete dynamic helper call " +
              name +
              " func=" +
              fi.to_string() +
              " at=" +
              at.to_string(),
            )
          }
          killed = killed + 1
        }
        let found = corpus_charge_positions(instrs, fuel_global)
        for (start, amount) in found {
          positions = positions + 1
          // 1) 删除整个片段。
          let len = corpus_fragment_len(instrs, start, fuel_global)
          let deleted = corpus_replace_func(
            m,
            fi,
            corpus_without(instrs, start, len),
          )
          unsound = unsound + 1
          let r_del = @verify.verify(deleted, Some(input), vcfg)
          if r_del.ok {
            abort(
              "unsound mutant survived: delete fragment " +
              name +
              " func=" +
              fi.to_string() +
              " at=" +
              start.to_string(),
            )
          }
          killed = killed + 1
          // 2) 金额减 1。
          let lowered = corpus_replace_func(
            m,
            fi,
            corpus_with_amount(instrs, start + 1, amount - 1L),
          )
          unsound = unsound + 1
          let r_low = @verify.verify(lowered, Some(input), vcfg)
          if r_low.ok {
            abort(
              "unsound mutant survived: charge-1 " +
              name +
              " func=" +
              fi.to_string() +
              " at=" +
              start.to_string(),
            )
          }
          killed = killed + 1
          // 3) 金额加 1：默认模式下等价，必须被接受。
          let raised = corpus_replace_func(
            m,
            fi,
            corpus_with_amount(instrs, start + 1, amount + 1L),
          )
          equivalent = equivalent + 1
          let r_high = @verify.verify(raised, Some(input), vcfg)
          if !r_high.ok {
            abort(
              "equivalent mutant (charge+1) was rejected: " +
              name +
              " func=" +
              fi.to_string() +
              " at=" +
              start.to_string() +
              " [" +
              corpus_violation_text(r_high) +
              "]",
            )
          }
          equiv_accepted = equiv_accepted + 1
        }
        fi = fi + 1
      }
    }
  }
  // 分母为空等于没跑，按失败处理（与 corpus.sh 的 fail-closed 一致）。
  if modules_ok == 0 || positions == 0 || unsound == 0 {
    abort(
      "empty mutation denominator: modules=" +
      modules_ok.to_string() +
      " positions=" +
      positions.to_string() +
      " unsound=" +
      unsound.to_string(),
    )
  }
  assert_eq(killed, unsound)
  assert_eq(equiv_accepted, equivalent)
  println(
    "CORPUS_MUT modules=" +
    modules_ok.to_string() +
    " skipped=" +
    modules_skipped.to_string() +
    " positions=" +
    positions.to_string() +
    " dynamic=" +
    dynamic_sites.to_string() +
    " unsound=" +
    unsound.to_string() +
    " killed=" +
    killed.to_string() +
    " equivalent=" +
    equivalent.to_string() +
    " accepted=" +
    equiv_accepted.to_string(),
  )
}
