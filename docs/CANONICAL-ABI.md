# C1–C4 Canonical ABI 计量、Invocation Budget Context 与组件级收据（实验原型）

本文件对应远期规划 §3.3 的 C1–C4。C1 对带 `record`、`string` 等参数的 lift/lower 生成物执行 Core 插桩与验证，并把可观测的预扣费归入指定账本；C2 把一次导出调用定义为静态预算检查点；C3 用宿主原型把同一预算沿 A→B 边界传递并结算；C4 把契约摘要、Canonical ABI 版本、组件制品摘要和两套 Core 收据绑定成可独立重算的组件收据。C1 的实现范围只有**函数级静态归属**：

- 消费外部工具链给出的 `canonical-abi-map-v1` 函数标注；
- 按标注把已插桩、已验证的 guest Core 模块的函数分成业务、lift、lower、分配、post-return 五个账本；
- 核对契约身份（C0）、原件与插桩件摘要、规则身份、验证等级和账本分区；
- 列出未标注函数与宿主导入，不把未覆盖部分算作已归属。

这是研究原型，不是 Component Model 支持声明。C0–C4 不解析 WIT 文本或 Canonical ABI 选项语义，也不重建绑定生成器；`component-inspect` 另行读取组件外层图（见 `docs/COMPONENT-GRAPH.md`）。两者都不把宿主内部分配、调度与等待时间计入确定性燃料。C5 的 Future/Stream 续体预算传播按 DOC-16 的异步扩展单独发布 Profile：Future 见 `docs/FUTURE-CONTEXT.md`，Stream 见 `docs/STREAM-CONTEXT.md`。

## 1 命令

```sh
liwenfuel instrument guest.wasm -o guest.metered.wasm
liwenfuel verify guest.metered.wasm --original guest.wasm
liwenfuel contract-id contract.json
liwenfuel abi-meter guest.wasm guest.metered.wasm contract.json map.json --json
liwenfuel abi-meter guest.wasm guest.metered.wasm contract.json map.json -o report.json
liwenfuel abi-boundary guest.wasm guest.metered.wasm contract.json map.json \
  --export echo --fuel 1000 --json
liwenfuel run-context job.json --json
liwenfuel component-receipt job.json --json
liwenfuel check-component-receipt receipt.json job.json --json
```

退出码：

| 退出码 | 结果 | 含义 |
| --- | --- | --- |
| 0 | `complete` | 全部已定义函数已标注，制品、契约、规则与验证核对通过 |
| 3 | `incomplete` / `rejected` | 有函数未标注，或制品/契约/规则/验证核对失败；报告仍会输出 |
| 2 | `malformed` | JSON 畸形、字段缺失、标注指向导入或重复索引 |
| 6 | `unknown-format` | 未知 schema、角色或 ABI 版本 |
| 7 | `resource-limit` | 输入超过大小或函数数上限 |
| 1 | 用法错误 | 命令行参数不完整 |

只有退出码 0 的 `complete` 报告可以声称“转换已归集”。退出码 2/6/7 的 `--json` 输出是 `canonical-abi-error-v1` 错误对象，不是报告；退出码 3 仍输出完整报告，便于定位失败检查项。

## 2 输入标注

`map.json` 由外部工具链生成，字段固定：

| 字段 | 内容 |
| --- | --- |
| `schema_version` | `canonical-abi-map-v1` |
| `canonicalization` | `canonical-abi-map-v1` |
| `contract_sha256` | `contract-id` 输出的 C0 契约身份 |
| `abi_version` | 当前只接受 `canonical-abi-v1` |
| `module_sha256` | 原始 guest Core 模块摘要 |
| `functions` | 每个已定义函数一项：`index`、`role`、`label` |

`functions[].index` 使用 Wasm 函数索引空间。导入函数没有函数体，不能标注；它们的调用成本已经计入调用方分段的固定权重，不另立宿主账本。指向导入、指向越界索引、重复索引或把已定义函数标成 `host-work` 都会拒绝输入。

角色：

| 角色 | 含义 |
| --- | --- |
| `guest-business` | 业务代码 |
| `guest-lift` | guest 侧 lift 转换 |
| `guest-lower` | guest 侧 lower 转换 |
| `guest-alloc` | guest 侧分配器，例如 `cabi_realloc` |
| `guest-post-return` | guest 侧 post-return 清理 |
| `host-work` | 宿主内转换；当前不允许落在 guest 定义函数上 |

## 3 报告

`canonical-abi-report-v1` 绑定：

- 原件、插桩件与擦除结果摘要；
- C0 `contract_sha256` 与外部 `canonical_abi_version`；
- `cost_model_id`、`rule_id`、`rule_sha256`、`ruleset_sha256`、支持特性矩阵与 LFS-1 ABI 身份；
- 验证等级与证书身份。

账本按角色汇总函数、分段、计量点和**预扣燃料**。`precharged_fuel` 是分段静态成本之和，与插桩时预扣的口径一致；运行期动态成本依赖实际参数，报告只列 `dynamic_sites` 计数，不把它们折算成运行期读数。`host_imports` 单独列出，其调用开销已经包含在调用方分段里，不重复计入。

检查项：

| 检查 | 内容 |
| --- | --- |
| AB-101 | 原件摘要与 map 声明一致 |
| AB-102 | 由契约描述重算的 C0 身份与 map 声明一致 |
| AB-103 | map 的 Canonical ABI 版本受支持 |
| AB-104 | 插桩件通过 `verify --original` 并达到 `original-bound` |
| AB-105 | 证书的原件、规则集、Profile、ABI、擦除摘要与本机规则一致 |
| AB-106 | 全部已定义函数都有标注 |
| AB-107 | 所有标注都落在已定义 guest 函数上 |
| AB-108 | 账本分段与计量点总和等于验证器重算值 |

`result` 的判定顺序：任一硬检查（AB-101、AB-102、AB-104、AB-105、AB-108）失败为 `rejected`；否则只要存在未标注函数为 `incomplete`；全部通过为 `complete`。

`report_sha256` 绑定 CLI **发出的字节**：把 `--json` 或 `-o` 文件中的 `  "report_sha256"` 一行及其前导逗号去掉，在原位置补回右花括号，再对剩余文本求 SHA-256。字段顺序和两空格缩进是编码的一部分；重新序列化 JSON 不会得到同一摘要。第三方可以按下面的规则独立重算：

```python
import hashlib
import json
text = open("report.json", encoding="utf-8").read()
cut = text.rfind(',\n  "report_sha256":')
body = text[:cut] + "\n}"
digest = hashlib.sha256(body.encode("utf-8")).hexdigest()
assert digest == json.loads(text)["report_sha256"]
```

这个摘要保证同一实现重复生成同一报告，不构成签名或证明。

## 4 C2 边界检查点（静态原型）

`abi-boundary` 把一次导出调用当作预算决策点。它复用 C1 的 `analyse` 结果，从原始 Core 模块沿直接调用（`call`、`return_call`）计算导出可达的 guest 函数集合，然后检查：

| 检查 | 内容 |
| --- | --- |
| BC-200 | C1 报告没有硬失败（制品、契约、规则、证书与验证均通过） |
| BC-201 | 导出在模块和契约中都存在，且是已定义函数 |
| BC-202 | 每个可达 guest 函数都在 C1 标注内 |
| BC-203 | 可达图没有间接调用；否则转换覆盖未知 |
| BC-204 | 声明预算不小于可达函数的静态预扣费 |

`result` 只有 `admitted` / `rejected`。未标注的可达函数、可达的 `call_indirect` / `call_ref`、预算不足、导出缺失，以及 C1 的身份失败都会拒绝总预算声明。

报告 `canonical-abi-boundary-v1` 列出可达函数的索引、角色、标注与预扣费，并单列 ABI 转换函数（角色不是 `guest-business`）。所有可达函数共享一个 `invocation_id`，计算规则是：

```text
SHA-256("canonical-abi-boundary-v1\n" + abi_report_sha256 + "\n" + export + "\n" + budget)
```

该 id 绑定 C1 报告摘要（因此绑定契约、原件/插桩件、规则、Profile、ABI 和标注）以及本次导出名和预算。相同输入的重复调用得到同一 id；预算或导出变化会改变 id。

合并可达调用图只沿模块内直接调用；导入函数没有函数体，其调用成本已包含在调用方分段成本里。间接调用、函数表或宿主回调会使覆盖无法从字节确定，因此一律拒绝，而不是猜测目标集合。

这是静态归属原型：它绑定转换函数的归属，不观测运行期实际参数、返回值或逐段扣费事件；宿主仍须记录入口余额、扣费事件和出口余额。跨组件 A→B 预算传播和组件级收据不在本命令内。

## 5 C3 Invocation Budget Context（宿主原型）

`run-context` 把一次 invocation 的预算交给一个外层导出调用；外层模块调用声明的宿主导入时，宿主把当前剩余余额交给内层插桩模块。内层返回后，宿主把结算后的余额写回外层。边界只做一次检查，不重新给满预算。

作业 `invocation-context-v1` 的字段固定：

| 字段 | 内容 |
| --- | --- |
| `schema_version` | `invocation-context-v1` |
| `budget` | 初始预算，十进制字符串或精确 JSON 整数 |
| `outer` | `{module, export, args?, original?}` |
| `inner` | 可选，`{module, export, args?, original?, import_module, import_field}` |

模块路径相对作业文件解析。`original` 可选；提供时 CLI 做 `original-bound` 验证，否则只做结构验证。两个模块都必须通过验证并导出 Canonical ABI 计量接口；外层必须真的导入 `inner.import_module.inner.import_field`，否则在执行前拒绝。

执行器在同一 V8 进程内实例化两个模块。外层每次调用导入时，宿主读取外层 `__lf_fuel_get()`，用 `__lf_fuel_set` 把它写入内层，调用内层导出，再读内层 `__lf_fuel_get()` 并把结算后的非负余额写回外层。内层正常返回时外层继续；内层耗尽或 trap 时宿主中止外层调用。同一导入可被调用多次，每次边界都重新结算，预算沿调用链递减。声明了 `inner` 的作业要求外层在正常完成前至少调用一次该导入；外层先耗尽或 trap 时不要求调用，按外层类别结算。

退出码沿用 `run`：

| 退出码 | 结果 | 含义 |
| --- | --- | --- |
| 0 | `completed` | 上下文完成，全部 CT 检查通过 |
| 20 | `exhausted` | 外层或边界耗尽 |
| 21 | `trapped` | guest trap；内层 trap 归为 `nested_guest_trap` |
| 22 | `unclassified_trap` | 状态既非 0 也非 1 |
| 3 | 拒绝 | 账本完整但 CT-301 或 CT-304 失败，`claim` 为 `none` |
| 4 | `incomplete` / 验证失败 | 无终态读数、模块未通过验证或执行器失败 |
| 2 / 6 / 7 | `malformed` / `unknown-format` / `resource-limit` | 作业或模块输入错误 |

报告 `invocation-context-report-v1` 为每个执行帧记录入口余额、原始出口余额、结算余额、状态、类别、边界余额和自身归属。检查项：

| 检查 | 内容 |
| --- | --- |
| CT-301 | 外层入口等于作业预算；每个内层入口等于边界上读到的外层余额，且不高于上一边界后的余额 |
| CT-302 | 每帧都有终态余额、状态和与类别一致的 trap / 耗尽读数 |
| CT-303 | 终止事件之后没有新的内层调用；嵌套终止归到最后一帧 |
| CT-304 | 外层自身消耗加已归属内层消耗等于上下文总消耗，内层不重复计入 |
| CT-305 | 账本完整；不完整时禁止 `total-consumption` 声明 |

耗尽时原始出口余额可能为负（strict 计量先扣费再检查）。报告把负值记为 `exit_balance`，把 `max(-exit, 0)` 记为 `overrun`，结算余额取 0；`consumed` 只计实际持有的余额，`overrun` 单列，不重复计入总消耗。

`context_id` 绑定作业原始字节、外层模块摘要、预算、外层导出，以及内层模块摘要、导出和导入点：

```text
SHA-256("invocation-context-v1\n" + job_sha256 + "\n" + outer_sha256 + "\n" +
        budget + "\n" + outer_export + "\n" + inner_desc)
```

`inner_desc` 在没有内层时为 `-`，否则为 `inner_sha256 + "\n" + inner_export + "\n" + import_module + "." + import_field`。路径本身由 `job_sha256` 绑定，模块身份由摘要绑定。

这是宿主驱动的单层原型：内层不能再声明自己的内层，`Future` / `Stream` 续体、组件图连线、宿主内部转换成本和组件级收据都不在这里，续体另见 `docs/FUTURE-CONTEXT.md` 与 `docs/STREAM-CONTEXT.md`。它证明预算沿边界传递、耗尽可分类、帧归属不重复；不证明运行期每个扣费事件都落在声明的分段上。

## 6 C4 组件级收据（单层原型）

`component-receipt` 把一次单层组件调用的身份绑进一份 `component-receipt-v1`。它只校验组件二进制的 8 字节头（magic、version、layer），不解析组件图或实例连线；对交付字节求摘要。它也不解析 WIT，契约身份来自 C0 的规范化描述。收据绑定：

- C0 契约身份（从契约描述重算的 `contract_sha256`）；
- 外部 Canonical ABI 版本（当前 `canonical-abi-v1`）；
- 组件制品摘要与字节数；
- 外层与内层 Core 模块的原件、插桩件、擦除摘要、验证等级和 `liwenfuel.cert` 规范字节摘要；
- 证书声明的 cost-v1 规则身份、`core-mvp.1` Profile 与 LFS-1 ABI 身份，并与本机规则逐项核对；
- 外层导入点与两个导出名。

作业 `component-receipt-job-v1` 字段固定：

| 字段 | 内容 |
| --- | --- |
| `schema_version` | `component-receipt-job-v1` |
| `component` | 组件制品路径，相对作业文件解析；解析组件图、核对核心模块摘要并绑定制品摘要 |
| `contract` | C0 契约描述路径 |
| `canonical_abi_version` | 当前只接受 `canonical-abi-v1` |
| `outer` / `inner` | `{name, module, original, export}`；两个模块都必须提供 `original` |
| `wiring` | `{import_module, import_field}` |

检查项：

| 检查 | 内容 |
| --- | --- |
| CR-401 | 组件制品通过组件图解析且包含外层/内层插桩 Core 模块（按 SHA-256 核对），摘要与字节数已绑定 |
| CR-402 | 契约描述可解析，身份已重算 |
| CR-403 | 外层模块通过 `original-bound` 验证，证书存在且原件/擦除摘要一致 |
| CR-404 | 内层模块同上 |
| CR-405 | 外层真的导入 wiring 点，两个导出名都存在，实例名不重复 |
| CR-406 | 两份证书的 cost-v1 / Profile / LFS-1 ABI 身份与本机规则一致 |

全部通过才是 `complete`；否则仍输出完整收据，`result` 为 `rejected`，退出码 3。

检查命令不信任收据。它用同一作业与制品重新生成一份收据，逐字段比对，并重算声明收据的规范编码摘要。`receipt_sha256` 是 `ComponentReceipt::canonical_body()` 的 SHA-256；规范编码按下列固定顺序、两空格缩进序列化，不含 `receipt_sha256` 自身。第三方按同一顺序重建即可重算，JSON 键顺序和空白不影响结果。

```text
schema_version, result, contract_sha256, canonical_abi_version,
component{sha256, size_bytes},
outer{name, export, original_sha256, metered_sha256, erased_sha256,
      verification_level, certificate_sha256, cost_model_id, rule_id,
      rule_sha256, ruleset_sha256, support_profile, support_profile_sha256,
      lfs_abi_version, lfs_abi_sha256, start_fuel, max_segment_cost,
      max_overrun_fuel},
inner{同上},
wiring{import_module, import_field},
checks[6]
```

检查报告 `component-receipt-check-v1` 给出 `digest_status`、`binding_status`、`receipt_sha256`、`recomputed_sha256` 和逐字段 `mismatches`。`verified` 要求摘要通过、绑定逐项一致、声明与重算结果都为 `complete`。退出码：0 verified / complete，3 rejected，2 malformed，6 unknown-format，7 resource-limit。

这是单层收据原型。组件二进制只校验 8 字节头并做摘要；不重建实例连线，不检查 Canonical ABI 选项（字符串编码、post-return 策略等），不核对 C1 标注本身是否正确，也不把运行期逐段扣费纳入收据。契约导出与 Core 导出名之间的映射由外部工具链负责。

## 7 边界

- `contract-id`、`abi-meter` 与 `abi-boundary` 不解析 WIT 或 Component 二进制，只消费外部工具的规范化输出；`component-inspect` 另行读取组件外层图，但不解析 Canonical ABI 选项语义。
- 不生成可证明组件图完整的收据；`component-receipt` 只绑定单层制品身份、契约、ABI 版本和两套 Core 收据，不解析组件图、实例连线或 Canonical ABI 选项。`abi-boundary` 的 `invocation_id` 与 `run-context` 的 `context_id` 仍不是组件收据。Component header 仍按 `LF-E002` 拒绝。
- 组件二进制在 C4 中只校验 8 字节头并求 SHA-256 与字节数，不校验组件图或内部结构；契约导出与 Core 导出名的映射由外部工具链负责。
- 不证明标注本身正确。外部工具把业务函数标成 `guest-lower`，本原型只按标注分账；错误的标注会在账本里反映成错误归属。
- 不覆盖运行期动态成本归属。`memory.grow`、`memory.copy`、`memory.fill` 等动态点只计数，不折算成运行期 Fuel。
- 宿主内部分配、调度与等待时间不属于确定性燃料；`host-work` 目前只作为保留角色，不能标注 guest 函数。
- Future/Stream 续体、轮询与恢复的预算传播在 `docs/FUTURE-CONTEXT.md` 和 `docs/STREAM-CONTEXT.md` 单独定义；C1–C4 的边界检查、调用上下文和组件收据不覆盖这两个 Profile。

## 8 可重复检查

```sh
moon test --target native -p zhanshishan/liwenfuel/src/abi
moon test --target native -p zhanshishan/liwenfuel/src/invocation
moon test --target native -p zhanshishan/liwenfuel/src/component
python3 -B script/abi_meter_test.py \
  --cli _build/native/debug/build/cmd/liwenfuel/liwenfuel.exe
python3 -B script/abi_boundary_test.py \
  --cli _build/native/debug/build/cmd/liwenfuel/liwenfuel.exe
python3 -B script/invocation_context_test.py \
  --cli _build/native/debug/build/cmd/liwenfuel/liwenfuel.exe
python3 -B script/component_receipt_test.py \
  --cli _build/native/debug/build/cmd/liwenfuel/liwenfuel.exe
```

C5 的单测、集成脚本和 Schema 检查见 `docs/FUTURE-CONTEXT.md` §6。

MoonBit 单测覆盖标注解析、重复索引、未知角色、未知 schema、完整/不完整归属、模块与契约摘要失配、`host-work` 拒绝、插桩件错配和报告摘要；C2 另覆盖直接调用链、可达覆盖缺失、预算不足、导出缺失、负预算和 C1 拒绝传播。集成脚本用四函数 guest 形状（分配器、lower、业务、post-return，其中含一个 `memory.grow` 动态点）覆盖 44 项正反例；`abi_boundary_test.py` 覆盖直接调用、可达/不可达间接调用、导入函数全局索引、预算边界、身份失败和 invocation id 重算，共 48 项。C3 的 22 项单测覆盖作业与执行读数解析、帧关闭、预算重置、终止位置、归属守恒、账本不完整和诊断文本转义；`invocation_context_test.py` 覆盖完成、精确预算、嵌套/外层耗尽、零预算、内层/外层 trap、两次嵌套调用、原始模块绑定、绝对路径、子目录作业、确定性和错误路径，共 46 项。C4 的 13 项单测覆盖作业解析、未知 schema/ABI 版本、重复键、同名实例、收据往返、规范摘要、逐字段比对、摘要过期、声明完整但重算拒绝、收据字段与检查顺序的拒绝，以及组件头的空、截断、Core 模块与错误 layer；`component_receipt_test.py` 覆盖完整收据、规范编码重算、格式无关、组件/模块/原件/契约/证书替换、未导入接线、缺失导出、未插桩模块、空组件、Core 模块冒充组件、截断组件头、错误 layer、字段篡改与重新封装、结果翻转、未知 schema、缺失字段、错误路径和确定性输出，共 37 项。四者都对各自的 map/report 做 Schema 校验；未安装 `jsonschema` 时 Schema 校验跳过，其余检查仍执行。
