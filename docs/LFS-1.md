# DOC-04 LFS-1 计量规格（v0.1 草案）

本规格是项目行为的权威定义。插桩器、验证器、一致性套件、第三方运行时都以本规格为准。成本数值在 D5 校准后冻结为 `cost-v1.0`，其余条款在 D2 冻结。

### 4.1 范围与一致性级别

| 级别 | 对象 | 要求 |
| --- | --- | --- |
| L1 插桩器 | 产出模块 M′ | M′ 满足 §4.7 全部不变量，并通过 §4.8 的 V1–V3 |
| L2 验证器 | 判定程序 | 对 L1 输出零误报；对 §8.3 变异目录中的不健全变异体 100% 拒绝 |
| L3 引擎 | 执行 M′ 的运行时 | 通过一致性向量：同一 M′ 与同一输入得到相同结果与相同燃料读数 |

### 4.2 术语

- **燃料 F**：有符号 64 位整数；`FUEL_MAX = 2^62 − 1`；**耗尽**指 F < 0。
- **成本 c(op, args)**：指令的燃料开销，分**静态成本**（仅由操作码决定）与**动态成本**（由栈上操作数决定）。
- **分段（segment）**：函数体中按 §4.4 规则切出的最大直线指令序列。**计量点**是分段起点处的扣费片段；**检查点**是判断 F<0 的位置。
- **M / M′**：原模块 / 插桩模块。

### 4.3 模块 ABI

| 名称 | 种类 | 类型 | 可见性 | 语义 |
| --- | --- | --- | --- | --- |
| `G_FUEL` | global | mut i64 | 内部 | 初始值 = `start-fuel`（默认 100,000,000） |
| `G_STATUS` | global | mut i32 | 内部 | 初始 0；耗尽时置 1 |
| `F_EXHAUST` | func | () → () | 内部 | 置 `G_STATUS=1` 后执行 `unreachable` |
| `__lf_fuel_get` | func | () → i64 | **导出** | 返回 `G_FUEL` 原始有符号值 |
| `__lf_fuel_set` | func | (i64) → () | **导出** | `G_FUEL := clamp(n, 0, FUEL_MAX)`；`G_STATUS := 0` |
| `__lf_status` | func | () → i32 | **导出** | 返回 `G_STATUS`（0 正常，1 已耗尽） |
| `F_DYN_GROW` | func | (i32) → i32 | 内部 | 按页数 Δ 计费后原样返回 Δ |
| `F_DYN_BULK8` | func | (i32,i32,i32) → (i32,i32,i32) | 内部 | 按字节数 n 计费后原样返回三个参数 |
| `F_DYN_BULK1` | func | (i32,i32,i32) → (i32,i32,i32) | 内部 | 按元素数 n 计费后原样返回三个参数 |

设计取舍：两个状态全局**不导出**，宿主只通过三个导出**函数**读写，因为“导出可变全局”并非所有引擎都支持；也**不新增任何 import**，因为新增 import 会让全部既有函数索引整体后移。名称前缀可用 `--prefix` 改，冲突时返回 LF-E003。

### 4.4 计量语义

#### 4.4.1 分段规则

- **R1** 函数体起点开启一个分段。
- **R2** `br`、`br_if`、`br_table`、`br_on_null`、`br_on_non_null`、`return`、`return_call`、`return_call_indirect`、`unreachable`、`if`、`else`、`end` 为**终结指令**，属于当前分段且是其最后一条；其后开启新分段。
- **R3** `block`、`loop` 属于当前分段，其后开启新分段（所以 `loop` 的第一个分段在循环体内，每次迭代都会执行）。
- **R4** 无条件转移（`br`、`br_table`、`return`、`return_call*`、`unreachable`）之后到匹配的 `else`/`end` 之间是**死区**，不放置计量，成本视为 0。
- **R5** 分段成本 = 段内全部指令静态成本之和；动态成本由 §4.6 的辅助函数在指令执行时单独计费。
- **R6** 成本为 0 的分段不放置计量点。

#### 4.4.2 检查策略

| 策略 | 规则 | 超支上界 | 优先级 |
| --- | --- | --- | --- |
| `eager`（现名 `strict`） | 每个计量点扣费后立即检查 | 0（检查紧跟扣费） | P0 |
| `lazy`（现名 `bounded_lazy`） | 计量点只扣费；检查点放在环头、函数入口与含内部调用的分段 | `max_overrun_fuel`（路径级重算，写入证书） | P1 |

`bounded_lazy` 的超支上界按**执行路径**定义：取每个可执行路径上、每个真正经过的检查点（含该检查点自身分段成本）到下一个真正经过的检查点之前的成本之和的最大值；不可达分段不计；没有检查点的环视为不可证明，插桩拒绝。Planner 与 Verifier 各自独立重算，证书值与重算值必须相等。

#### 4.4.3 定理（均需自动化测试，对应 NFR-03）

- **T-Halt 终止性**：任何无限执行都会触发无限多次扣费，F 严格下降直至耗尽，随后 trap（eager 立即，lazy 于下一个检查点）。前提是成本表满足 CT-1。
- **T-Exact 精确性**：对任一**未耗尽且正常返回**的调用，实际扣减总量等于被执行指令的成本之和，不多不少。
- **T-Over 超支界**：耗尽时 −F ≤ 当前策略的超支上界；在段中途 trap（如除零）造成的多收费不超过该段剩余成本。
- **T-Equiv 等价性**：若执行中从未耗尽，M′ 与 M 的可观察行为相同（返回值、内存、表、原有全局、宿主调用序列与参数、trap 类型）。
- **T-Sound 验证器可靠性**：V1–V3 通过 ⇒ T-Halt、“实际扣减 ≥ 成本之和”、T-Equiv 成立。其信任基础仅为**解码器、成本表与验证器本身**。

#### 4.4.4 耗尽与 trap 分类

检查失败时调用 `F_EXHAUST`，置 `G_STATUS=1` 后 trap。宿主在 trap 后读取 `__lf_status`：1 为 OutOfFuel，0 为其他 trap。**耗尽后的实例应丢弃**；调用 `__lf_fuel_set` 可清除状态，但原程序状态可能不一致。

### 4.5 成本模型 `cost-v1`（草案）

权重是设计估计值，D5 用 wasm5 与 wasmoon 的微基准校准后冻结（FR-25）。

| 类 | 指令 | 静态成本 |
| --- | --- | --- |
| K0 结构 | `nop`、`block`、`loop`、`else`、`end` | 0 |
| K1 简单 | 各类 `const`、`local.*`、`global.*`、`drop`、`select`、整数加减/逻辑/位移/旋转/`clz`/`ctz`/`popcnt`/`eqz`/比较、`wrap`/`extend`（含符号扩展）、`reinterpret`、`ref.null`、`ref.is_null`、`unreachable` | 1 |
| K2 控制与乘法 | `if`、`br`、`br_if`、`return`、整数 `mul`、浮点 `add/sub/neg/abs/min/max/copysign`、浮点比较、`ceil/floor/trunc/nearest` | 2 |
| K3 访存与重运算 | 全部 `load`/`store`、`table.get/set`、`br_table`、浮点 `mul`、`trunc/convert/demote/promote`、饱和转换、`ref.func` | 3 |
| K4 调用与查询 | `call` 5；`memory.size`、`table.size`、`data.drop`、`elem.drop` 各 2 | 5 / 2 |
| K5 重指令 | `call_indirect` 8；`return_call` 5；`return_call_indirect` 8；整数 `div/rem` 6；浮点 `div` 6；`sqrt` 8 | 5–8 |
| K6 动态 | `memory.grow`：200 + 8192×Δ；`memory.fill/copy`：10 + ⌈n/8⌉（`F_DYN_BULK8`）；`memory.init/table.copy/table.init`：10 + n（`F_DYN_BULK1`）；`table.grow/fill`：固定 100 并告警（LIM-3） | 见公式 |
- **导入函数调用**：`call` 目标为导入函数时静态成本取 20，可按 `module.name` 覆盖。宿主工作量不可计量，用保守固定权重代替（LIM-1）。
- **合法性（FR-03 的具体内容）**：CT-1 `br`、`br_if`、`br_table`、`call`、`call_indirect`、`return_call*` 的成本必须 ≥ 1（否则 T-Halt 不成立）；CT-2 成本为非负整数且 ≤ 2^20；CT-3 动态公式在 i64 内不溢出（8192×(2^32−1)+200 < 2^63，满足）。
- **`rule_id`**：成本表按规范化编码（操作码升序、键值定长）后取 SHA-256 的前 16 个十六进制字符。

### 4.6 法定插桩片段

**S-EAGER（P0，inline）**：

```
23 G_FUEL        ;; global.get $fuel
42 sleb(COST)    ;; i64.const COST
7D               ;; i64.sub
24 G_FUEL        ;; global.set $fuel
23 G_FUEL        ;; global.get $fuel
42 00            ;; i64.const 0
53               ;; i64.lt_s
04 40            ;; if (void)
10 F_EXHAUST     ;;   call $exhaust
0B               ;; end
```

- **S-CALL（P1）**：`42 sleb(COST)` 后接 `10 F_CHARGE`，`F_CHARGE : (i64) → ()` 的函数体取规范模板；**当前实现状态**：准入阶段对 `Emit::Call` fail-closed 以 `LF-E002` 拒绝（`"emit=call (F_CHARGE) is not implemented"`），不生成 inline 冒充 call。
- **S-LAZY（P1）**：计量点只发前四条（仅扣费）；检查点发完整 S-EAGER。
- **`F_EXHAUST` 规范体**：`41 01 / 24 G_STATUS / 00 / 0B`。
- **动态辅助函数**：均无局部变量、不访问内存、栈中性；先扣费并检查（总是 eager），再原样返回参数。`F_DYN_GROW` 的扣费量为 `200 + 8192×Δ`（Δ 按无符号 32 位扩展为 i64）；`F_DYN_BULK8` 为 `10 + ((n + 7) >> 3)`；`F_DYN_BULK1` 为 `10 + n`，其中 n 为栈顶参数（无符号）。
- **插入规则**：需要读操作数计费的动态指令（`memory.grow`、`memory.fill/copy/init`、`table.copy/init`）前紧邻插入 `call F_DYN_*`，其静态成本记为 0。
- **固定权重的动态指令**：`table.grow` / `table.fill` 的成本是常数 100（cost-v1 把 n 标为 ignored），因此**不插辅助调用**，而是把 100 并入所在分段的预扣费——和静态成本一样在段首扣除，不需要在运行期读操作数。这样它们既受预算约束，也不会重复计费。
- 片段与辅助函数在任意位置都不改变操作数栈类型（INV-3），所以可以插在 `br_if` 之后等任意带操作数的位置。

### 4.7 不变量

| 编号 | 不变量 |
| --- | --- |
| INV-1 追加式 | M′ 的 type、function、global、export 索引空间的前缀与 M 完全相同，新增项只出现在末尾 |
| INV-2 最小改动 | 无新增 import、memory、table、element、data、start、局部变量 |
| INV-3 栈中性 | 片段与辅助函数不改变所在位置的操作数栈类型 |
| INV-4 隔离 | 新增全局只被片段与辅助函数访问，原代码不得访问 |
| INV-5 导出 | 原有导出全部保留；新增导出恰为三个 ABI 导出 |
| INV-6 自定义节 | 保留除 `.debug_*` 外的原自定义节；P1 追加 `liwenfuel.cert` |
| INV-7 确定性 | 同输入与同配置产出逐字节相同的输出 |

### 4.8 验证规则与违规码

| 规则 | 内容 | 违规码 |
| --- | --- | --- |
| **V1 ABI 与模板** | 三个导出存在且签名正确；两个全局的类型与可变性正确；两个全局的初始化表达式是单条常量（`G_FUEL` 为 `i64.const`，`G_STATUS` 为 `i32.const 0`）；全部辅助函数体与规范模板逐字节一致；无多余导出或 import | VF-101 ABI 缺失或错误；VF-102 辅助函数体不一致；VF-105 全局初值形态不符 |
| **V2 覆盖与记账** | 在每个非辅助函数内，按 §4.4 **独立重新切分**；每个成本 > 0 的分段起点必须紧跟合法片段，扣费额 A ≥ 分段成本（exact 模式要求 A = 成本）；其他位置不得出现片段；每个动态成本指令前**恰好一条** kind 与目标都正确的辅助调用，且不得有游离调用；lazy 另要求每个环头与含调用函数入口有检查，**入口检查与第一段成本无关**：零成本结构前缀（如函数体以 `block` / `loop` 开头）不得吞掉它，函数第一条指令前必须存在检查片段 | VF-201 缺少计量点；VF-202 少扣费；VF-203 游离片段；VF-204 缺少环头或入口检查；VF-205 动态辅助调用缺失、重复、kind 或目标不匹配 |
| **V3 擦除等价** | 擦除全部片段与动态辅助调用后，各函数体与原模块逐指令相等；其余各节除 §4.7 允许的追加外与原模块相等：导入、memory / table / element / data / datacount 逐字节，global 条目（类型、可变性、初值），函数类型索引，类型条目，start 函数，locals 分组与值类型；导出只能是原导出前缀加三个 ABI 导出；无原代码访问新增全局或调用辅助函数 | VF-301 擦除后不等；VF-302 越界访问；VF-303 非追加式改动 |
| **V4 绑定（P1）** | 证书中的 `rule_id`、`orig_sha256`、`erased_sha256` 与重算值一致；`max_overrun_fuel` 与路径级重算一致；`start_fuel` 与 `G_FUEL` 的初值一致 | VF-401；VF-105 |

未提供原模块时，V3 退化为“输出 `erased_sha256` 供外部比对”。验证器**不信任证书**，证书只做绑定与报告。

### 4.9 证书与契约（P1）

- `liwenfuel.cert`：UTF-8 JSON，键按字典序。含 `spec`（`LFS-1`）、`rule_id`、`policy`、`emit`、`start_fuel`、`max_segment_cost`、`orig_sha256`、`erased_sha256`、`tool`。**证书不是数字签名**，不提供来源真实性。
- `liwenfuel.contract`：由 `bound` 写入，形如 `{export, bound, kind}`，宿主可据此做准入控制。

### 4.10 Wasm 特性支持矩阵（fail-closed）

| 特性 | 处理 |
| --- | --- |
| MVP、符号扩展、饱和转换、多值、批量内存、引用类型、尾调用 | 支持（FR-01） |
| SIMD（0xFD）、原子与线程（0xFE）、GC（0xFB）、异常处理、多内存、memory64 | 拒绝（LF-E002），列入路线图 |
| 扩展常量表达式 | 全局初值与 element/data 偏移仅接受 `i32/i64` `add/sub/mul`（`0x6A..0x6C`、`0x7C..0x7E`）；表初值与元素表达式保持严格集合；拒绝 `0x02..0x04`、`0x0C`、`0xCC` 及未列入白名单的 `0xFB` 操作码（Core 拒绝全部 `0xFB`；GC 模式仅放行 `0x1C`、`0x00`、`0x01`、`0x06`、`0x07`、`0x08`） |
| 自定义节 `.debug_*` | 默认丢弃并告警 |
| 自定义节 `name`、`producers` 等 | 保留（函数索引未变，仍有效） |

### 4.11 已知限制

| 编号 | 限制 |
| --- | --- |
| LIM-1 | 宿主函数内部工作量不计，只收固定权重 |
| LIM-2 | 部分引擎 trap 后实例不可再进入，此时无法读取 `__lf_status` |
| LIM-3 | `table.grow/fill` 按固定权重计费，未随 n 增长 |
| LIM-4 | 实例化阶段的 data/element 初始化不计量（受模块体积约束），start 函数受 `start-fuel` 约束 |
| LIM-5 | 引擎自身的调用栈溢出等资源 trap 与引擎相关，P2 的调用深度计数器可缓解 |
| LIM-6 | NaN 位模式等引擎层非确定性不由本项目消除 |
| LIM-7 | 不保证与任一引擎自带 fuel 的数值一致 |
