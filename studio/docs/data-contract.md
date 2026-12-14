# Studio 数据契约 v1

Studio 把导入文件分成两类：`.wasm` 由内置结构解码器读取；JSON 报告按 shape 分类、校验并原样保留。Fuel、上界与验证结论只来自报告，界面不重算。

`contracts/` 下的 7 份 Schema 与 `collect.mjs` 输出逐字段对齐，并同时接受 0.1.0 报告与 0.2.0 的 `schema_version: "report-v1"` 报告；`fixtures/add`、`fixtures/add-v2`、`fixtures/add-v3` 与 `fixtures/conditional` 已逐份通过校验。

## 1. 来源与状态

每个数值带一个来源标识，不能互换：

| 标识 | 含义 |
| --- | --- |
| Measured | 直接来自导入的 CLI 或 analysis 报告 |
| Decoded | `.wasm` 结构解码结果，不构成 Fuel 或验证结论 |
| Report required | 对应报告未导入；依赖它的计算停用 |
| Not executed | 没有执行观测或报告未提供该项 |
| Unsupported | 超出当前 feature profile |
| Not comparable | 规则、策略、身份或观测前提不同 |
| Fixture | 随仓库提供的示例数据，不是现场测量 |

视图在缺失报告时显示 Report required / Not executed，不用绿色状态代替证据。

## 2. 核心报告

### instrument

来源：`liwenfuel instrument <module> -o <metered> --report <file>`。

必需字段：`spec="LFS-1"`、`tool`、`rule_id`（16 hex）、`policy`、`emit`、`start_fuel`、`input{bytes,functions,sha256}`、`output{bytes,growth_permille}`、`plan{charge_points,max_segment_cost,dynamic_sites{grow,bulk8,bulk1},flat_table_ops}`、`warnings`。`rule_sha256`、`enforcement`、`plan.max_overrun_fuel` 与 0.2.0 的 `schema_version` 是可选字段；0.2.0 报告带全这四项。

`input.sha256` 是唯一能把报告绑定到某个原件模块的摘要。Studio 用它做身份匹配。

### verify

来源：`liwenfuel verify <metered> --original <module> --json`。

字段：`ok`、`verification_level`（`structural` / `original-bound` / `conditional-bound`）、`erased_sha256`、`violations[{code,func,offset,message}]`、`stats{functions_checked,charge_points,max_segment_cost}`。0.2.0 还带 `schema_version`。

`func` 与 `offset` 允许为 `null`：报告无法给出局部位置时必须保留缺失，不能填 0 冒充位置。Studio 将 `null` 显示为 `—`，并且不提供定位按钮。violations 的 `func` 是绝对函数索引；Studio 用 `func - imported_functions` 定位到 Instruction Viewer 的 code index。

报告不带被验证模块的摘要，也不带规则身份。`erased_sha256` 是擦除计量后模块的摘要，不能当作原件或 metered 模块的摘要。

### bound

来源：`liwenfuel bound <module> --export <name> --json`，或 `bound --symbolic --param <idx:lo:hi>`。

三种互斥形态：

- Bounded：`{export,result:"Bounded",bound,import_call_cost,host_work:"excluded"}`
- Unbounded：`{export,result:"Unbounded",reason,func,offset,chain,host_work:"excluded"}`；`chain` 是调用深度数组。
- Conditional：`{export,module_sha256,bound_type:"conditional",expression,expression_hash,verification_level:"conditional-bound",constraints,constraint_hash,parameters[],precondition_enforced:false,host_work:"excluded"}`。`parameters[]` 给出 `index/wasm_type/bit_width/interpretation/minimum/maximum`。

0.2.0 报告带 `schema_version`。Conditional 是报告值，不是 Studio 推导值；`precondition_enforced` 在 bound 报告中固定为 false，执行前必须用 `run --under-bound --original` 绑定实参并复核。`func` 是绝对函数索引，`offset` 是 CLI 位置。

### inspect

来源：`liwenfuel inspect <module> --json`。字段：`spec`、`bytes`、`functions`、`imported_functions`、`globals`、`exports`、`charge_points`、`max_segment_cost`、`rule_id`；0.2.0 还带 `schema_version`。只有结构计数。

### cost-table

来源：`liwenfuel cost-table --json`。字段：`spec`、`name`、`rule_id`、`note`、`entries[{opcode,name,cost,segment_cost?}]`；0.2.0 还带 `schema_version`。`cost` 是指令成本；`segment_cost` 是段边界向上取整后的成本，仅在它与 `cost` 不同时出现。

## 3. Studio 聚合格式

### analysis

来源：`tools/collect.mjs` 读取 `inspect --segments` 文本后聚合。`format="liwenfuel-studio-analysis/1"`。

关键字段：`source{name,bytes,sha256}`、`rule{id,sha256?}`、`module{...}`、`functions[{code_index,index,type_index,instr_count,segments[{start_index,cost,offset,decoded_offset?,offset_delta?}],segment_source}]`、`limitations`、`commands`、`warnings`。

`source.sha256` 绑定原件。段长度不在 CLI 文本中，由下一段起点或函数结尾推断，`segment_source="cli-inspect-text"` 记录这一事实。检查点、动态站点位置与预扣路径不在该格式中。

### bundle manifest

来源：`tools/collect.mjs`。`format="liwenfuel-studio-bundle/1"`。`files[{file,kind,bytes,sha256,export?}]` 列出目录中的每个文件；`module{file,sha256,bytes}` 指向原件；`commands` 记录每次 CLI 调用的 argv、exit 与 stderr；`limitations`、`warnings`、`issues`、`bound_errors` 记录收集过程。

`kind` 为 `wasm`、`wasm-metered`、`instrument`、`verify`、`inspect`、`costTable`、`analysis`、`bound`。Studio 用文件名与 kind 把原件、metered 模块和报告配成同一 bundle；跨 bundle 不自动配对。

### audit summary

来源：CI 消费者 Action 的 `audit.sh` 输出 `audit-summary.json`，`schema_version="audit-v1"`。Studio 把它作为 `kind=audit` 的顶层决策报告，而不是未知文件。

字段：`run_id`、`run_dir`、`stage`、`module`、`module_sha256`、`metered_sha256`、`metered_bytes`、`export`、`budget`、`bound`、`verification_ok`、`decision`（`pass` / `fail`）、`problems[]`、`commands{bound,instrument,verify}`（各含 `status` / `exit_code`）、`artifacts{}`。校验器要求 `decision=fail` 至少带一个问题，`decision=pass` 带问题只记 warning。

可选证据字段：`rule_id`（16 位十六进制）、`rule_sha256`（64 位十六进制）、`growth_permille`（整数），以及 `baseline{status,reason,run_id,module_sha256,rule_id,bound,growth_permille,bound_delta,growth_delta}`。`baseline.status` 为 `not_requested`、`missing`、`invalid`、`incomparable` 或 `comparable`；差值字段为整数或 `null`。旧摘要不带这些字段时仍按 audit-v1 接受。

`fixtures/audit/audit-summary.json` 是真实 `audit.sh` 在预算 2 下的失败输出：`decision=fail`、`stage=decision`、`problems=["bound 3 exceeds budget 2"]`，并带 `rule_id`、`rule_sha256`、`growth_permille=35564` 与 `baseline.status=comparable`（差值均为 0）。Studio 只显示摘要中的决策、预算、上界、规则身份、增长、基线趋势、问题与运行身份，不重跑审计，也不从 `bound` 字段反推成本。

## 4. 身份规则

| 报告 | 可绑定的摘要 | 规则身份 |
| --- | --- | --- |
| instrument | `input.sha256` = 原件 sha256 | `rule_id`、`rule_sha256` |
| analysis | `source.sha256` = 原件 sha256 | `rule.id`、`rule.sha256` |
| inspect | 无 | `rule_id` |
| cost-table | 无 | `rule_id` |
| verify | 无（`erased_sha256` 是擦除后摘要） | 无 |
| bound | 无 | 无 |
| audit | `module_sha256` = 原件 sha256 | 无；按摘要优先选取与原件一致的摘要 |

Compare 只在 instrument 的 `rule_id`、`rule_sha256`、`policy`、`emit` 全部相同时计算差值；否则并列显示并标 Not comparable。instrument 报告不携带导出与参数域，界面明确标为模块级比较并提示这一限制。

bound 比较要求导出相同、形态相同（Bounded / Unbounded / Conditional）且条件上界的参数域相同；条件形态还显示 `precondition_enforced=false`。verify 报告不带规则身份，不做排名。

## 5. 段与偏移

Studio 用 `start_index` 把报告段映射到解码指令，不靠 offset 反查。每个段同时显示：

- `offset`：报告给出的段起点。
- `decoded_offset`：Studio 解码出的该 `start_index` 指令的绝对字节偏移。
- `offset_delta`：两者之差。

当前 CLI 的段 offset 比解码偏移大一个 locals 前缀。示例 `add.wasm`：段 `start_index=0`，报告 offset 34，解码 offset 33，Δ1。`collect.mjs` 写入 `decoded_offset`/`offset_delta`，Instruction Viewer 与 Metering 同时显示两列并给出提示。报告 offset 仍原样保留，便于与 CLI 输出对照。

## 6. 大整数与未知版本

JSON 解析器把超出 `Number.MAX_SAFE_INTEGER` 的整数字面量保留为 `BigInt`，显示与比较都不经过浮点舍入；`intText` 只在格式化时转成十进制字符串。前端不会因为数值过大而显示“预算通过”。

分类顺序先看 Studio format，再看 `schema_version: "audit-v1"`（要求同时带 `decision` 与 `problems`），最后看 `spec`。`spec` 存在且不等于 `LFS-1` 时一律判为 unknown，不按当前 verify/instrument shape 解释。未知版本保留原文并产生 error 级诊断；依赖该文件的视图退回 Report required。

## 7. 生成与检查

```sh
node tools/collect.mjs --cli <liwenfuel> --wasm <module.wasm> --out <bundle>
node tools/verify-bundle.mjs --bundle fixtures/add
node tools/verify-bundle.mjs --bundle fixtures/add-v2
node tools/validate-contracts.mjs
node tools/validate-contracts.mjs --fixtures fixtures/add-v2
```

`verify-bundle.mjs` 只读：核对 manifest 列出的文件与磁盘双向一致、bytes/sha256、报告分类、规则一致性、原件与 metered 解码、跨报告的 charge points 与 max segment cost、命令退出码。失败返回 1。
