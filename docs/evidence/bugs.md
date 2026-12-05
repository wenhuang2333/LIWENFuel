# 开发中真实发现并修复的缺陷

记录被哪个测试或哪次运行发现，便于评审确认“开发与验证”维度。

## B01 内存索引在解码时被丢弃，重编码少字节

- 现象：含 `memory.grow`（操作数是 0 的内存索引）的模块，插桩后再次解码报
  `LF-E002 multi-memory`，重编码比原文少一个字节。
- 根因：`ImmKind::MemIdx/Mem2/DataIdx` 只校验索引为 0，却没有把它保留到 IR，
  编码时就省掉了这个字节。
- 修复：保留原索引到 `Imm::U32`/`Imm::Idx2`，编码时原样写回。
- 发现者：`tests/instrument/erase_test.mbt` 的“V3 erase: dynamic helper call removed”。

## B02 类型索引在 push 之后才取值，ABI 签名错位

- 现象：`__lf_fuel_get` 的类型被写成 `() -> ()` 而不是 `() -> i64`。
- 根因：`append_abi` 先在 `types` 里 push 新条目，再用 `m.types.length()` 当基址，
  基址因此后移了 6。
- 修复：push 之前记下 `t_base = m.types.length()`。
- 发现者：`tests/instrument/instrument_test.mbt` 的“FR-06 ABI export signatures”。

## B03 SHA-256 对非空消息给出错误摘要

- 现象：空串通过，`abc` 失败。
- 根因一：消息总长度用 32 位 `Int` 累计，且长度字节写入用了**算术**右移，
  `24 >> 56` 符号扩展污染了高位。
- 根因二：长度写入位置偏移，`w[14]/w[15]` 出现 24 而非保留字。
- 修复：长度改为 `Int64` 累计；长度字节写入用无符号右移。
- 发现者：`tests/cert/sha256_test.mbt` 的 NIST 向量。

## B04 规划器与验证器对 `else` 的切分不一致

- 现象：含 `if/else` 的模块插桩后 verify 报 VF-201/VF-203。
- 根因：树形规划器把 `else` 当作 then 分支之外的独立项，平铺扫描把它当作
  then 分支的最后一条终结指令；两者分段边界不同。
- 修复：统一为“`else` 属于 then 分支且是其最后一条”（LFS-1 R2）。
- 发现者：`tests/integration/verify_test.mbt` 的“if/else module”。

## B05 嵌套 block/loop 的 `end` 未计入平铺索引

- 现象：`block{loop{...}}` 之后的分段起点，规划器与验证器差 1。
- 根因：树里不含 `end`，但平铺指令流含；`count_instrs` 少算了每个结构的 `end`。
- 修复：`count_instrs` 为每个 block/loop/if 计 `+2`（自身 + `end`）。
- 发现者：`tests/integration/verify_test.mbt` 的“br_if inside block/loop aligns
  plan and verify”。

## B06 证书 payload 按 UTF-16 解码导致解析失败

- 现象：V4 报“certificate is malformed”，即便证书是合法 UTF-8 JSON。
- 根因：`parse_certificate` 用 `to_unchecked_string`（按 UTF-16 码元解释），
  而 payload 是 UTF-8。
- 修复：改用 UTF-8 解码。
- 发现者：`tests/integration/cert_test.mbt`。

## B07 `erased_sha256` 在插桩器与验证器两侧口径不一致

- 现象：V4 报 `erased_sha256 mismatch`。
- 根因：插桩器对“无证书版本”取摘要，验证器对“含证书版本”取摘要，且二者对
  是否保留 ABI 函数体处理不同。
- 修复：统一为“结构节取自插桩模块、原函数体恢复、剔除证书节、保留 ABI 函数体”。
- 发现者：`tests/integration/cert_test.mbt`。

## B08 死区里的动态指令被误报 VF-205

- 现象：官方套件 `br`、`return`、`unreachable` 的首个模块插桩成功，但 verify 报
  `VF-205 dynamic cost instruction has no helper call before it`。
- 根因：规划器按 R4 跳过无条件转移后的死区，不插辅助调用；验证器却把死区里的
  `memory.grow` 也记入 `dyn_sites`，要求一条永远不会执行的辅助调用。
- 修复：验证器扫描时维护死区与嵌套深度，死区里的动态点与辅助调用都不再收集；
  新增 `tests/integration/dead_code_test.mbt` 的 `memory.grow (br ...)` 回归。
- 发现者：官方套件全量扫描 98 个 `.wast`。

## B09 memarg offset 0xFFFFFFFF 被当成非法索引

- 现象：官方套件 `address.wast` 是合法 MVP 模块，`wasm-validate` 接受，但
  `instrument` 报 `LF-E001 u32 value exceeds addressable range`。
- 根因：memarg 的 align/offset 复用了 `u32_index`，该函数把大于 `2^31−1` 的
  u32 视为畸形；这两个字段是任意 u32，不是数组下标。
- 修复：新增 `u32_bits` 按位重解释，memarg 解码保留完整 32 位；编码经
  `reinterpret_as_uint` 原样写回，并加 roundtrip 测试。
- 发现者：官方套件全量扫描。

## B10 异常处理 tag 节被报成畸形而不是不支持

- 现象：含 tag 节的 EH 模块报 `LF-E001 unknown section id 13`，与“特性不支持”
  的 LF-E002 混淆。
- 根因：模块解码只接受节 id 1–12，13 落入未知节。
- 修复：节 id 13 显式报 `LF-E002 exception handling (tag section)`。
- 扩展：同一分类覆盖全部分析扫描器（引用/索引空间、类型图、清单、计划及第二实现）
  与导出 kind 4 的 tag 导出，分析命令与 `gc-admit` 一致报 `LF-E002`；
  `gc_profile_test` 新增 3 个模块（空 tag 节、非空 tag 节、tag 导出）验证六条命令。
- 发现者：官方套件 `imports`、`instance`、`try_table`。

## B11 准入把未知类型字节报成不支持

- 现象：参数、结果、全局、局部、`select`、表、导入表与元素段中的未知值类型/
  引用类型字节（例如 0x7A）被 `gc-admit` 报 `LF-E002 value type 0x7a`，而分析
  命令报 `LF-E001`；块类型首字节 0x7A 与 GC 值类型 0x6B 被 `gc-admit` 直接接受。
  `wasm-tools validate` 对前者报 `invalid value type` 或 `malformed reference type`。
- 根因：`read_valtype`、`check_reftype_byte` 与导入表 elemtype 的兜底分支把所有
  未识别字节归为 `Unsupported`；指令解码器读取块类型后未校验。
- 修复：未识别字节改报 `LF-E001`，已定义 GC/EH 类型保持 `LF-E002`；块类型首字节
  接受 `0x40` 与 Core 数值/引用类型，v128 与 GC 值类型按 `LF-E002`，负数 s33
  首字节按 `LF-E001`。
- 发现者：远期 §3.2 类型字节探针。

## B12 块类型索引在 V3 擦除等价中被误报不等

- 现象：语料 `fib.wasm`（含 `loop (type 1)`）的诚实插桩产物过不了验证，
  报 `VF-301 func=0 instruction mismatch at index 3`。
- 根因：块类型索引从 `BlockType(Byte)` 拆出 `BlockTypeIdx(Int)` 后，
  验证器 `imm_equal` 仍只有 `BlockType` 分支，两个相等的索引落入 `_ => false`。
- 修复：`imm_equal` 增加 `BlockTypeIdx` 按值比较，并新增 `src/verify`
  回归单测；语料集成套件的诚实产物恢复通过。
- 发现者：完整 native 套件的 `corpus_mutation_test`（G-06）。

## B13 多表与多内存可通过导入项绕过准入

- 现象：两张导入表、导入表加定义表、两张导入内存、导入内存加定义内存
  都被 `gc-admit` 接受（退出 0），而两张定义表/内存已被拒绝。
- 根因：准入只统计表节与内存节条目，未把导入项计入表/内存索引空间总数；
  没有定义节时检查根本不触发。
- 修复：导入解码按 kind 计数并在第二个同类导入处报 `LF-E002`；表节与
  内存节把导入数与定义数相加后与 1 比较；第二解码器同步同一总数检查。
- 发现者：§3.2 表/内存索引空间探针。

## B14 准入接受未配对的控制结构

- 现象：未闭合块、只有块结束而没有函数结束、多余 `end`、块内 `else`
  四类函数体都被 `gc-admit` 接受（退出 0），分析命令却报 `LF-E001`。
- 根因：代码节解码只用 depth 计数做嵌套上限，没有在函数体末尾检查
  帧栈为空、`else` 所在帧为 `if`，也不检查函数结束后的多余字节。
- 修复：改为 0=block、1=if、2=else 的帧栈加 `closed` 标志；`else` 校验
  栈顶为 `if`，空栈 `end` 关闭函数体并要求无后续字节，循环结束仍未见
  函数结束则拒绝；第二解码器同步。错误原因与偏移同分析扫描器。
- 发现者：§3.2 控制帧探针。

## B15 准入接受越界的分支标签

- 现象：块内 `br 5`、`br_table [5] default 5`、函数顶层 `br_if 5` 与
  `br_on_null 5` 都被 `gc-admit` 接受（退出 0），分析命令却报 `LF-E001`。
- 根因：代码节解码只维护帧栈配对，没有把 `labelidx` 与当前帧数比较；
  `br_table` 的每个目标与默认目标也未检查。
- 修复：准入与分析共用“标签不得超过帧数（含函数体隐含标签）”的规则；
  越界偏移取指令首字节，第二解码器同步。公开向量
  `structured-control-label-oob` 的准入期望改为 `malformed`。
- 发现者：§3.2 分支标签探针。

## B16 类型检查未校验表与内存 limits 的最小/最大顺序

- 现象：定义表、定义内存、导入表与导入内存的 limits 声明 `min 2 > max 1`
  时，`gc-admit`、`gc-type-graph`、`gc-type-check`、`gc-check-type`、
  `gc-inventory` 与 `gc-metering-plan` 全部退出 0，类型检查报 `valid`；
  `wasm-tools validate` 报 "size minimum must not be greater than maximum"。
- 根因：两侧引用扫描器只跳过 limits 的 flags、min 与可选 max，不保留取值；
  `gc-type-check` 的规则清单没有 limits 顺序规则。
- 修复：`GcRefFuncScope` 与 `Gc2RefFuncScope` 记录导入与定义表/内存的
  limits（种类、min、可选 max、flags 字节偏移）；`gc-type-check` 与
  `gc-check-type` 两侧新增 `limits-min-max-order` 规则，min>max 报
  `table-limit-min-greater-than-max` 或 `memory-limit-min-greater-than-max`，
  min=max 与未声明 max 合法；准入结论不变。
- 发现者：§3.2 limits 探针。

## B17 类型检查未校验内存的 65536 页上限

- 现象：定义内存的 min 65537、max 65537、min=max 65537，以及导入内存的
  min 65537 四类模块，`gc-admit` 与五条分析命令退出 0，类型检查报 `valid`；
  `wasm-tools validate` 报 "memory size must be at most 0x10000 65536-byte pages"
  （偏移 0xb）。
- 根因：`limits-min-max-order` 只比较 min 与 max 的相对顺序，不检查 32 位内存
  的页数上限；两侧扫描器虽已保留 limits 取值，但没有页上限规则。
- 修复：`gc-type-check` 与 `gc-check-type` 新增第二十条规则
  `memory-page-limit`，由 `gct_check_memory_pages` 与 `gtsc_check_memory_pages`
  独立复算；内存的 min 或 max 超过 65536 页报 `memory-limit-too-large`（偏移取
  limits 标志字节），表不受页上限约束，65536 页与 min=max=65536 合法。
- 发现者：§3.2 limits 探针扩展。

## B18 类型检查把全局/表初始化中的 ref.func 误判为未声明

- 现象：函数 0 未被导出或元素段声明，但其索引出现在全局初始化（或
  funcref 表的 `0x40` 初始化表达式）的 `ref.func 0` 中，代码节再使用
  `ref.func 0` 时，`gc-type-check` 报 `function-reference-undeclared`
  （退出 3）；`wasm-tools validate` 接受同一模块。
- 根因：两侧扫描器只把函数导出与元素段（索引列表与元素表达式）加入
  `declared`；全局初始化与表初始化中的 `ref.func` 只记录为常量表达式
  使用，没有加入声明集合。
- 修复：`shape_scan_ref_globals` 与 `shape_scan_ref_tables` 在扫描初始化
  表达式后把新增的 `ref.func` 使用加入 `declared`；第二实现
  `gc2_ref_globals` 与 `gc2_ref_tables` 独立复算同一规则。start 入口的
  函数索引仍不声明，界内与类型检查保持不变。
- 发现者：§3.2 ref.func 声明来源探针。

## B19 表 limits 大于 2^31−1 的合法 u32 被误报为畸形

- 现象：定义表 `min 0xFFFFFFFF`、`min 1/max 0xFFFFFFFF`、`min 2147483648`
  与导入表同形模块，`gc-admit` 及五条分析命令全部退出 2，报
  `LF-E001 u32 value exceeds addressable range`；`wasm-tools validate` 接受
  这些模块。
- 根因：limits 的 min/max 复用了按“数组下标”语义的 `u32_index`，把大于
  `2^31−1` 的值当畸形；它们与 memarg 的 align/offset 一样是任意 u32。第二
  扫描器 `Gc2Reader.take_u32` 已返回完整位模式，但第一扫描器与准入解码器
  先失败；诊断文本也按有符号渲染。
- 修复：新增 `shape_read_u32_bits` 包装 `u32_bits(read_uleb32)`，第一扫描器
  的 `shape_read_limits` 与 `shape_read_table_limits` 改用它；准入
  `read_limits` 的 min/max 改用 `u32_bits`。类型检查的 limits 顺序与内存页
  上限规则在两侧实现中改为无符号比较（`reinterpret_as_uint`），诊断文本
  按无符号十进制渲染。`gc-admit` 与结构图、清单、计划对 min>max 仍退出 0，
  由类型检查报规则；合法大值在六条命令接受。
- 发现者：§3.2 limits 完整 u32 探针。

## B20 准入把 limits flags 当 u32 LEB，接受填充编码

- 现象：定义表与导入表/导入内存的 limits flags 用填充编码 `80 00`（数值仍为 0）
  时，`gc-admit` 退出 0 接受模块，而 `wasm-tools validate` 报
  “invalid table/memory limits flags” 拒绝；五条分析命令按 `LF-E002` 拒绝，
  与准入结论不一致。
- 根因：`read_limits` 用 `u32_index(read_uleb32)` 读 limits flags，把两字节填充
  编码当成合法的 flags 0；规范中 limits flags 是单字节字面量。元素段与数据段的
  flags 是 u32 LEB，其填充编码合法且两侧已正确接受。
- 修复：`decode_module.mbt` 的 `read_limits` 改为单字节读取 flags；第二解码器
  `second_decode.mbt` 的 `second_skip_limits` 同步。定义/导入表与内存的填充
  flags 现在由准入按 `LF-E002` 退出 3、五条分析命令按 `LF-E002` 退出 2；
  合法的填充元素/数据 flags 仍接受。
- 发现者：§3.2 flags 编码探针。

## B21 共享表被准入接受

- 现象：定义表 flags 3、min 1/max 2 与 flags 2、min 1，以及导入表同形模块，
  `gc-admit` 退出 0 接受；五条分析命令已按 `LF-E002` 拒绝，
  `wasm-tools validate` 报共享表缺少 maximum 等错误。
- 根因：准入解码器的 `read_limits` 是内存与表共用的读取器，只检查 flags
  为 0–3 且 shared 有 max，没有执行表的专用规则“flags 只允许 0/1”。表
  shared 标记（bit 1）与 64 位表（bit 2）都属于未支持提案。
- 修复：`decode_module.mbt` 新增 `read_table_limits`，导入表描述符与两处
  定义表分支改用它；第二解码器 `second_decode.mbt` 新增
  `second_skip_table_limits`。共享表与 table64 现在由六条命令统一按
  `LF-E002` 拒绝，内存 limits 仍接受 shared-with-max。
- 发现者：Phase B 字节变异探针的共享表用例。

## B22 typed select 接受非 1 的结果类型数

- 现象：结果类型数为 0 或 2 的 `select`（0x1C）被六条命令接受，外部
  `wasm-tools validate` 报 `invalid result arity`。
- 根因：准入解码器、清单扫描器与第二解码器都只读取结果类型数量并跳过
  类型向量，没有校验数量必须为 1。
- 修复：`decode_instr.mbt` 的 `ImmKind::SelectT`、`gc_inventory.mbt` 的
  0x1C 分支与 `second_decode.mbt` 的 `SelectTKind` 在数量字段处检查
  `n == 1`，否则报 `LF-E001 select result arity must be 1`。
- 发现者：Phase B 字节变异探针的 select arity 用例。

## B23 custom section 名称未在分析命令中校验

- 现象：截断的 custom section 名称与非法 UTF-8 名称被 `gc-admit` 按
  `LF-E001`/`LF-E002` 拒绝，而 `gc-type-check` 等分析命令跳过 custom
  section 后返回 valid；外部拒绝。
- 根因：准入解码器有 `validate_custom_section`，分析扫描器的 custom
  section 循环只按载荷长度跳过，未读取并校验名称结构与 UTF-8。
- 修复：`decode_module.mbt` 的 `validate_custom_section` 由同一包的扫描器
  调用，`gc_inventory`、`gc_shape`（三处）、`gc_refs`、`gc_graph`、
  `gc_segments` 的 custom section 循环统一执行名称结构与 UTF-8 校验；
  名称截断与非法 UTF-8 现在由六条命令一致拒绝。
- 发现者：Phase B 字节变异探针的 custom section 用例。

## B24 import groups 被误报为 bad import kind

- 现象：`wasm-tools smith` 生成的合法模块含 shared-everything-threads
  import groups（external kind 为值类型字节），六条命令报
  `LF-E001 bad import kind`；外部接受该模块，错误分类与 Profile 的
  “未支持提案按 `LF-E002`”不一致。
- 根因：导入 kind 的兜底分支把值类型字节当成未知 kind 的 malformed，
  没有识别 shared-everything-threads 的 import descriptor 形式。
- 修复：`decode_module.mbt` 新增 `import_kind_diagnostic`，值类型字节
  （0x63、0x64、0x69–0x74、0x7B–0x7F）返回
  `import groups (shared-everything-threads)`；准入、五条分析命令与第二
  扫描器统一按 `LF-E002` 拒绝，tag 导入仍报异常处理未支持。
- 发现者：Phase B smith 语料探针。
