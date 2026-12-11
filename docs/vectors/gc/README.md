# GC Phase A 向量包

`vector-pack-v1.json` 是 `gc-restricted-0` 的可重放向量：每个案例绑定模块字节、模块摘要，以及准入、类型节结构图、类型完整性检查（含 GC/Core 指令类型操作数、结构化控制流与模块形状类型引用）、类型检查独立复查、GC 指令清单、计量计划与四项独立检查的状态、计数和摘要。向量只记录当前关闭 Profile 的 fail-closed 行为，不表示任何 GC 指令或类型已受支持。

## 复放

在仓库根执行：

```sh
python3 script/gc_vector_test.py \
  --cli _build/native/debug/build/cmd/liwenfuel/liwenfuel.exe
```

脚本只在临时目录写入模块副本，逐案例运行 `gc-admit`、`gc-type-graph`、`gc-type-check`、`gc-check-type`、`gc-inventory`、`gc-metering-plan`、`gc-check-graph`、`gc-check-inventory`、`gc-check-plan`，并核对固定值。摘要由 CLI 重算后与向量比对；任一状态、计数或摘要漂移即退出 1。向量自身也校验模块 SHA-256、字段集合、十六进制与相对路径边界。

## 案例

| 案例 | 模块 | 断言边界 |
| --- | --- | --- |
| `core-function-type` | 一个 Core 函数类型 | 非 GC 模块仍为 `not-gc`；三份分析报告为空计划 |
| `struct-get` | 单条 `struct.get` | `LF-E002` 与绝对偏移；两个立即数；静态预扣 1；类型检查 `invalid`（`typeidx` 指向 func 类型，1 条 kind mismatch issue），独立复查 `verified` |
| `array-new-fixed` | 单条 `array.new_fixed` | 立即数计数规则；静态预扣 6；类型检查 `invalid`（`typeidx` 指向 func 类型，1 条 kind mismatch issue），独立复查 `verified` |
| `unknown-subopcode` | `0xfb 0x7f` | 准入与结构图仍可报告；类型检查、清单和计划在未知子操作码处 fail-closed |
| `rec-group` | rec group、struct、array 类型 | 类型节结构图 2 类型 / 2 字段 / 偏移 11；结构图不判定子类型合法性；类型检查报 `invalid` 与 2 条 issue（kind mismatch、final supertype），独立复查 `verified` |
| `real-moonbit-gc` | `examples/moonbit_gc/probe.wasm` | 22 类型 / 8 字段；类型检查 `valid`（0 条 supertype 边、13 个具体引用、43 个指令类型操作数：35 条 GC 指令与 8 条 Core 指令、28 个模块形状类型引用），独立复查 `verified`；17 函数体 / 36 条指令 / 41 个立即数；31 静态 + 1 立即数 + 4 运行期站点 |
| `module-shape-local-oob` | 函数局部声明 `ref null` 指向越界类型索引 | `LF-E002`（`GC (ref null type)`）与偏移 24；类型检查 `invalid`（1 条 `runtime-type-index-out-of-bounds`，2 个模块形状引用），独立复查 `verified`；结构图 `no-gc-types` |
| `call-ref-valid` | `call_ref` 指向合法 func 类型 | 准入 `not-gc`；类型检查 `valid`（1 个指令类型操作数、2 个模块形状引用），独立复查 `verified`；清单与计划 `no-gc-instructions` |
| `call-ref-kind-mismatch` | `call_ref` 指向 struct 类型 | `LF-E002`（`GC (struct type)`）与偏移 11；类型检查 `invalid`（1 条 `runtime-type-kind-mismatch`），独立复查 `verified`；结构图 `parsed-unsupported`，2 类型 / 1 字段 |
| `struct-new-default-non-defaultable` | `struct.new_default` 的目标 struct 含非空引用字段 | `LF-E002`（`GC (struct type)`）与偏移 14；类型检查 `invalid`（1 条 `non-defaultable-field`，1 个指令类型操作数），独立复查 `verified`；结构图 `parsed-unsupported`，2 类型 / 1 字段；计划 1 静态站点、预扣 3 |
| `struct-set-immutable-field` | `struct.set` 写入不可变字段 | `LF-E002`（`GC (struct type)`）与偏移 14；类型检查 `invalid`（1 条 `immutable-field`，1 个指令类型操作数、1 个模块形状类型引用），独立复查 `verified`；结构图 `parsed-unsupported`，2 类型 / 1 字段；计划 1 静态站点、预扣 1 |
| `array-copy-immutable-destination` | `array.copy` 的目标数组元素不可变 | `LF-E002`（`GC (array type)`）与偏移 14；类型检查 `invalid`（1 条 `immutable-field`，2 个指令类型操作数、1 个模块形状类型引用），独立复查 `verified`；结构图 `parsed-unsupported`，3 类型 / 2 字段；计划 1 个运行期站点、静态预扣 0 |
| `br-on-cast-valid` | 单条 `br_on_cast`，`castflags=0` | `LF-E002`（`GC br_on_cast`）与偏移 26；类型检查 `valid`（0 个指令类型操作数、1 个模块形状类型引用），独立复查 `verified`；清单 1 条指令 / 4 个立即数；计划 1 个静态站点、预扣 2 |
| `array-new-data-valid` | 单条 `array.new_data`，DataCount 与数据段各 1 | `LF-E002`（`GC (array type)`）与偏移 14；类型检查 `valid`（1 个指令类型操作数、1 个模块形状类型引用），独立复查 `verified`；结构图 `parsed-unsupported`，2 类型 / 1 字段；清单 1 条指令 / 2 个立即数；计划 1 个运行期站点、静态预扣 0 |
| `array-copy-structurally-identical` | `array.copy` 的源/目标数组元素是两个结构相同但索引不同的 struct | `LF-E002`（`GC (struct type)`）与偏移 14；类型检查 `valid`（5 类型、0 条 supertype 边、2 个具体引用、2 个指令类型操作数、1 个模块形状类型引用），独立复查 `verified`；结构图 `parsed-unsupported`，5 类型 / 4 字段；清单 1 条指令 / 2 个立即数；计划 1 个运行期站点、静态预扣 0 |
| `array-new-elem-type-mismatch` | `array.new_elem` 的数组元素是 `(ref null any)`，元素段索引式声明 `(ref func)` | `LF-E002`（`GC (array type)`）与偏移 14；类型检查 `invalid`（2 类型、0 个具体引用、1 个指令类型操作数、1 个模块形状类型引用、1 条 `element-type-mismatch`），独立复查 `verified`；结构图 `parsed-unsupported`，2 类型 / 1 字段；清单 1 条指令 / 2 个立即数；计划 1 个运行期站点、静态预扣 0 |
| `br-on-cast-declared-supertype` | `br_on_cast` 的源是声明子类型 `(ref null $b)`、目标是 supertype `(ref null $a)` | `LF-E002`（`GC (sub type)`）与偏移 14；类型检查 `invalid`（3 类型、1 条 supertype 边、0 个具体引用、2 个指令类型操作数、1 个模块形状类型引用、1 条 `cast-type-mismatch`），独立复查 `verified`；结构图 `parsed-unsupported`，3 类型 / 2 字段；清单 1 条指令 / 4 个立即数；计划 1 个静态站点、预扣 2 |
| `structured-control-label-oob` | 函数体顶层 `br 1`，只有函数体隐含标签 0 | 准入 `malformed`（`LF-E001`，偏移 23）；结构图 `no-gc-types`（1 类型 / 0 字段）；类型检查、清单与计划均在标签越界处 `LF-E001` 退出 2；独立复查中结构图 `verified`，类型复查、清单复查与计划复查均 `LF-E001` |
| `br-on-cast-rec-group-mismatch` | `br_on_cast` 的源是两成员 rec group 的成员 0，目标是同构但独立的普通 struct | `LF-E002`（`GC (rec group)`）与偏移 14；类型检查 `invalid`（4 类型、0 条 supertype 边、0 个具体引用、2 个指令类型操作数、1 个模块形状类型引用、1 条 `cast-type-mismatch`），独立复查 `verified`；结构图 `parsed-unsupported`，4 类型 / 2 字段；清单 1 条指令 / 4 个立即数；计划 1 个静态站点、预扣 2 |
| `call-indirect-extern-table` | `call_indirect` 经 `externref` 表调用 | 准入 `not-gc`；类型检查 `invalid`（1 类型、0 条 supertype 边、0 个具体引用、1 个指令类型操作数、1 个模块形状类型引用、1 条 `table-type-mismatch`），独立复查 `verified`；结构图 `no-gc-types`，1 类型 / 0 字段；清单与计划 `no-gc-instructions` |
| `non-defaultable-table` | 定义表 `(ref func)`，元素类型不可空且无初始化表达式 | `LF-E002`（`GC (ref type)`）与偏移 21；类型检查 `invalid`（1 类型、0 条 supertype 边、0 个具体引用、0 个指令类型操作数、1 个模块形状类型引用、1 条 `non-defaultable-table`），独立复查 `verified`；结构图 `no-gc-types`，1 类型 / 0 字段；清单与计划 `no-gc-instructions` |
| `forward-type-reference` | 类型 0 的 struct 字段引用仅在其后定义的普通类型 1 | `LF-E002`（`GC (struct type)`）与偏移 11；类型检查 `invalid`（2 类型、0 条 supertype 边、1 个具体引用、0 个指令类型操作数、0 个模块形状类型引用、1 条 `forward-type-reference`），独立复查 `verified`；结构图 `parsed-unsupported`，2 类型 / 1 字段；清单与计划 `no-gc-instructions` |
| `struct-field-prefix-extension` | 结构体子类型在 supertype 的 `i32` 字段之后追加一个 `i64` 字段 | `LF-E002`（`GC (sub type)`）与偏移 11；类型检查 `valid`（2 类型、1 条 supertype 边、0 个具体引用、0 个指令类型操作数、0 个模块形状类型引用），独立复查 `verified`；结构图 `parsed-unsupported`，2 类型 / 3 字段；清单与计划 `no-gc-instructions` |
| `element-segment-table-mismatch` | 表 0 为 `externref`，索引式元素段（flags 0）声明 `(ref func)` | 准入 `not-gc`；类型检查 `invalid`（1 类型、0 条 supertype 边、0 个具体引用、0 个指令类型操作数、1 个模块形状类型引用、1 条 `table-type-mismatch`），独立复查 `verified`；结构图 `no-gc-types`，1 类型 / 0 字段；清单与计划 `no-gc-instructions` |
| `ref-func-undeclared` | 函数体内 `ref.func 0`，函数 0 未被导出或任何元素段声明 | 准入 `not-gc`；类型检查 `invalid`（1 类型、0 条 supertype 边、0 个具体引用、0 个指令类型操作数、1 个模块形状类型引用、1 条 `function-reference-undeclared`），独立复查 `verified`；结构图 `no-gc-types`，1 类型 / 0 字段；清单与计划 `no-gc-instructions` |
| `ref-func-global-init-declares` | 函数 0 未被导出或元素段声明，全局初始化表达式 `ref.func 0` 声明它，函数体使用 `ref.func 0` | 准入 `not-gc`；类型检查 `valid`（1 类型、0 条 supertype 边、0 个具体引用、0 个指令类型操作数、1 个模块形状类型引用），独立复查 `verified`；结构图 `no-gc-types`，1 类型 / 0 字段；清单与计划 `no-gc-instructions` |
| `ref-func-table-init-declares` | funcref 表使用 `0x40` 初始化表达式 `ref.func 0` 声明函数 0，函数体使用 `ref.func 0` | 准入 `not-gc`；类型检查 `valid`（1 类型、0 条 supertype 边、0 个具体引用、0 个指令类型操作数、1 个模块形状类型引用），独立复查 `verified`；结构图 `no-gc-types`，1 类型 / 0 字段；清单与计划 `no-gc-instructions` |
| `ref-func-start-undeclared` | 两个函数，start 指向函数 0，函数 1 使用 `ref.func 0`；函数 0 未被导出、元素段、全局或表初始化声明 | 准入 `not-gc`；类型检查 `invalid`（1 类型、0 条 supertype 边、0 个具体引用、0 个指令类型操作数、2 个模块形状类型引用、1 条 `function-reference-undeclared`，偏移 30），独立复查 `verified`；结构图 `no-gc-types`，1 类型 / 0 字段；清单与计划 `no-gc-instructions` |
| `table-init-type-mismatch` | `table.init` 把声明 `(ref null extern)` 的被动表达式段写入 funcref 表 | 准入 `not-gc`；类型检查 `invalid`（1 类型、0 条 supertype 边、0 个具体引用、0 个指令类型操作数、1 个模块形状类型引用、1 条 `table-type-mismatch`），独立复查 `verified`；结构图 `no-gc-types`，1 类型 / 0 字段；清单与计划 `no-gc-instructions` |
| `start-signature-mismatch` | start 节入口函数带一个 `i32` 参数，不是 `[] -> []` | 准入 `not-gc`；类型检查 `invalid`（1 类型、0 条 supertype 边、0 个具体引用、0 个指令类型操作数、1 个模块形状类型引用、1 条 `function-signature-mismatch`），独立复查 `verified`；结构图 `no-gc-types`，1 类型 / 0 字段；清单与计划 `no-gc-instructions` |
| `element-funcidx-out-of-bounds` | 被动元素段（flags 1）的函数索引列表引用函数 5，模块只有 1 个函数 | 准入 `not-gc`；类型检查 `invalid`（1 类型、0 条 supertype 边、0 个具体引用、0 个指令类型操作数、1 个模块形状类型引用、1 条 `function-index-out-of-bounds`），独立复查 `verified`；结构图 `no-gc-types`，1 类型 / 0 字段；清单与计划 `no-gc-instructions` |
| `mutable-global-reference` | 第二个全局的初始化表达式 `global.get 0` 引用可变全局 0 | 准入 `not-gc`；类型检查 `invalid`（1 类型、0 条 supertype 边、0 个具体引用、0 个指令类型操作数、1 个模块形状类型引用、1 条 `mutable-global-reference`），独立复查 `verified`；结构图 `no-gc-types`，1 类型 / 0 字段；清单与计划 `no-gc-instructions` |
| `const-expression-type-mismatch` | funcref 全局的初始化表达式为 `i32.const 0` | 准入 `not-gc`；类型检查 `invalid`（1 类型、0 条 supertype 边、0 个具体引用、0 个指令类型操作数、1 个模块形状类型引用、1 条 `constant-expression-type-mismatch`），独立复查 `verified`；结构图 `no-gc-types`，1 类型 / 0 字段；清单与计划 `no-gc-instructions` |
| `memory-load-without-memory` | 模块无内存，函数体执行 `i32.load` | 准入 `not-gc`；类型检查 `invalid`（1 类型、0 条 supertype 边、0 个具体引用、0 个指令类型操作数、1 个模块形状类型引用、1 条 `memory-index-out-of-bounds`），独立复查 `verified`；结构图 `no-gc-types`，1 类型 / 0 字段；清单与计划 `no-gc-instructions` |
| `local-get-without-locals` | 函数无参数与声明局部，函数体执行 `local.get 0` | 准入 `not-gc`；类型检查 `invalid`（1 类型、0 条 supertype 边、0 个具体引用、0 个指令类型操作数、1 个模块形状类型引用、1 条 `local-index-out-of-bounds`），独立复查 `verified`；结构图 `no-gc-types`，1 类型 / 0 字段；清单与计划 `no-gc-instructions` |
| `export-function-out-of-bounds` | 导出节导出函数 5，模块只有 1 个函数 | 准入 `not-gc`；类型检查 `invalid`（1 类型、0 条 supertype 边、0 个具体引用、0 个指令类型操作数、1 个模块形状类型引用、1 条 `function-index-out-of-bounds`），独立复查 `verified`；结构图 `no-gc-types`，1 类型 / 0 字段；清单与计划 `no-gc-instructions` |
| `duplicate-export-name` | 导出节两次使用名称 `f` 导出同一个函数 | 准入 `not-gc`；类型检查 `invalid`（1 类型、0 条 supertype 边、0 个具体引用、0 个指令类型操作数、1 个模块形状类型引用、1 条 `duplicate-export-name`），独立复查 `verified`；结构图 `no-gc-types`，1 类型 / 0 字段；清单与计划 `no-gc-instructions` |
| `table-limit-min-greater-than-max` | 定义表 `(ref null func)`，limits 声明 `min 2 > max 1` | 准入 `not-gc`；类型检查 `invalid`（0 类型、1 条 `table-limit-min-greater-than-max`，偏移 12），独立复查 `verified`；结构图 `no-gc-types`，0 类型 / 0 字段；清单与计划 `no-gc-instructions` |
| `memory-limit-min-greater-than-max` | 定义内存，limits 声明 `min 2 > max 1` | 准入 `not-gc`；类型检查 `invalid`（0 类型、1 条 `memory-limit-min-greater-than-max`，偏移 11），独立复查 `verified`；结构图 `no-gc-types`，0 类型 / 0 字段；清单与计划 `no-gc-instructions` |
| `memory-min-65537` | 定义内存，limits 只有下限且声明 65537 页 | 准入 `not-gc`；类型检查 `invalid`（0 类型、1 条 `memory-limit-too-large`，偏移 11），独立复查 `verified`；结构图 `no-gc-types`，0 类型 / 0 字段；清单与计划 `no-gc-instructions` |
| `memory-max-65537` | 定义内存，limits 声明 `min 1、max 65537` 页 | 准入 `not-gc`；类型检查 `invalid`（0 类型、1 条 `memory-limit-too-large`，偏移 11），独立复查 `verified`；结构图 `no-gc-types`，0 类型 / 0 字段；清单与计划 `no-gc-instructions` |
| `import-memory-min-65537` | 导入内存，limits 只有下限且声明 65537 页 | 准入 `not-gc`；类型检查 `invalid`（0 类型、1 条 `memory-limit-too-large`，偏移 14），独立复查 `verified`；结构图 `no-gc-types`，0 类型 / 0 字段；清单与计划 `no-gc-instructions` |
| `table-min-above-2p31-valid` | 定义表 `(ref null func)`，limits 只有下限且声明 `0xFFFFFFFF`（4294967295） | 准入 `not-gc`；类型检查 `valid`（0 类型、0 条 issue），独立复查 `verified`；结构图 `no-gc-types`，0 类型 / 0 字段；清单与计划 `no-gc-instructions` |
| `table-max-above-2p31-valid` | 定义表，limits 声明 `min 1、max 0xFFFFFFFF` | 准入 `not-gc`；类型检查 `valid`（0 类型、0 条 issue），独立复查 `verified`；结构图 `no-gc-types`，0 类型 / 0 字段；清单与计划 `no-gc-instructions` |
| `table-unsigned-min-greater-than-max` | 定义表，limits 声明 `min 0xFFFFFFFF > max 1`，只有按无符号比较才成立 | 准入 `not-gc`；类型检查 `invalid`（0 类型、1 条 `table-limit-min-greater-than-max`，偏移 12），独立复查 `verified`；结构图 `no-gc-types`，0 类型 / 0 字段；清单与计划 `no-gc-instructions` |
| `memory-max-above-ceiling` | 定义内存，limits 声明 `min 1、max 0xFFFFFFFF` | 准入 `not-gc`；类型检查 `invalid`（0 类型、1 条 `memory-limit-too-large`，偏移 11），独立复查 `verified`；结构图 `no-gc-types`，0 类型 / 0 字段；清单与计划 `no-gc-instructions` |
| `import-table-min-above-2p31-valid` | 导入表，limits 只有下限且声明 `0xFFFFFFFF` | 准入 `not-gc`；类型检查 `valid`（0 类型、0 条 issue），独立复查 `verified`；结构图 `no-gc-types`，0 类型 / 0 字段；清单与计划 `no-gc-instructions` |
## GC Phase B 向量包（gc-restricted-2）

`vector-pack-v2.json` 是 `gc-restricted-2` 的可重放向量，SHA-256 `8231c66ebe6e0352e3766728e7aa59468ff6c9d5012ee35afac7503adee79761`，共 11 个案例。每个案例绑定模块字节（真实产物用仓库相对路径，夹具用十六进制）、模块摘要，以及准入、成本站点、预扣计划、插桩报告、独立复查与擦除的状态、计数和摘要。拒绝案例只记录拒绝命令与退出码。

在仓库根复放：

```sh
python3 script/gc_vector_v2_test.py \
  --cli _build/native/debug/build/cmd/liwenfuel/liwenfuel.exe
```

脚本只在临时目录写入模块副本与插桩产物，逐案例运行 `gc-admit`、`gc-cost-sites`、`gc-precharge-plan`、`gc-instrument`、`gc-check-instrument` 与 `gc-erase`，核对固定值并复算摘要；任一状态、计数或摘要漂移即退出 1。当前输出为 `652/652 checks passed (11 cases, sha256 bound)`。

| 案例 | 模块 | 断言边界 |
| --- | --- | --- |
| `probe` | 真实 MoonBit 产物 `probe.wasm` | 准入 36 指令 / 6 类型；成本 32 解析 / 4 未解析；计划 32/4；`instrumented-dynamic` 32/4；复查 `verified`、0 差异；擦除逐字节相等 |
| `corpus` | 真实 MoonBit 产物 `corpus.wasm` | 准入 44 指令 / 7 类型；成本 39/5；计划 39/5；`instrumented-dynamic` 39/5；复查 `verified`、0 差异；擦除逐字节相等 |
| `resolved-array-new` | `array.new` 字面 5 元素与 `array.len` | `cost-resolved` 2/0、总额 9；`instrumented-static` 2/0、总额 9 |
| `resolved-zero` | 零长度 `array.new` 与 `array.len` | `cost-resolved` 2/0、总额 4（零长度收基价） |
| `resolved-fixed` | `array.new_fixed` 立即数 3 | 1 个立即数站点、总额 6 |
| `resolved-fill` | `array.fill` 字面计数 3 | 1 个运行期操作数转静态站点、总额 6 |
| `unresolved-new` | 非字面长度 `array.new` 与 `array.len` | 成本 1 解析 / 1 未解析；`instrumented-dynamic` 1/1 |
| `unresolved-copy` | 非字面长度 `array.copy` | 成本 0/1；计划 0/1；`instrumented-dynamic` 0/1 |
| `negative-length` | 负长度 `array.new` | 成本 0/1、计划 0/1；插桩 `LF-E002` 拒绝（`negative-length`） |
| `no-gc` | 无 GC 指令模块 | 准入 `not-gc`；成本与计划 `no-gc-instructions`；插桩 `LF-E002` 拒绝（无成本站点） |
| `ref-i31` | `ref.i31` | 准入 `LF-E002` 拒绝、偏移 36；成本与计划退出 2；插桩 `LF-E002` 拒绝（`GC ref.i31`） |

向量只记录 `gc-restricted-2` 当前的解码、成本、插桩与擦除行为；运行期收据仍未开启，向量不声明任何收据可签发。

## GC 定向 smith 配置

`smith-gc-config-v1.json` 是 Phase B 探针生成 GC 定向语料的固定配置，SHA-256 `232c26433e40d8477279a929ed1a2b7284f6625ffb3c5e53a534e1dd9aa56e92`。默认 `wasm-tools smith` 语料会大量生成 shared-everything-threads import groups 模块，准入按 `LF-E002` 拒绝，GC 覆盖比例低；本配置固定 `gc-enabled`、`reference-types-enabled`、`bulk-memory-enabled`、`tail-call-enabled` 与 `extended-const-enabled`，关闭 threads、shared-everything-threads、SIMD、memory64、exceptions 与 custom descriptors，并限制类型、函数和指令规模。配置与 wasm-tools 1.263.0 一起固定；改变任一字段都会改变生成的模块集合，需要新配置文件名并重新冻结基线。

在仓库根复现 GC 定向探针：

```sh
python3 script/gc_phase_b_corpus.py --smith-seeds 100
python3 script/gc_phase_b_probe.py --rounds 3 --mutants 1000 \
  --seed 202612040 --smith-seeds 100 \
  --smith-config docs/vectors/gc/smith-gc-config-v1.json
python3 script/gc_phase_b_mutate.py --per-seed 3 --smith-seeds 100 \
  --smith-config docs/vectors/gc/smith-gc-config-v1.json
```

两个脚本默认要求 `wasm-tools 1.263.0`；用 `--wasm-tools-version any` 可关闭版本检查，但产生的语料不再属于本基线。

## 固定值政策

- 模块摘要和各项规范摘要一经发布即固定。改变成本模型、结构图编码或检查规范会改变摘要，必须同时更新向量、文档和身份清单，并说明原因。
- 向量中的状态与计数是语义断言，摘要只是同一编码的附加绑定；不要只更新摘要而放宽断言。
- 新增案例用于覆盖新的拒绝路径或真实语料；删除案例需要记录理由，不能用删除向量来让重放转绿。