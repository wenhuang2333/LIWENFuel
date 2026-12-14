# 中期规划 Studio 方向的实现与验收

本目录实现《LIWENFuel 中期规划》§5 的 Studio 工作流：在浏览器本地导入 `.wasm` 与报告，展示模块结构、插桩计划、验证、上界、成本与制品差异。Fuel 与验证结论全部来自与 CLI 相同的报告。

## 1. 数据流

```
module.wasm ──decode──────────────────────────────┐
     │                                            │
     ├─ instrument → metered.wasm + instrument.json
     ├─ verify metered --original module → verify.json
     ├─ inspect --segments → analysis.json (collect.mjs)
     ├─ inspect / cost-table / bound → JSON
     └─ manifest.json ← tools/collect.mjs
                        │
                        ▼
             浏览器：分类 → 校验 → 绑定 → 视图
```

`collect.mjs` 是唯一把 CLI 文本聚合成机器可读 analysis 的地方。浏览器不做插桩、验证或成本计算；它只解码 wasm 结构并展示报告。

## 2. §5.1 视图验收

| 要求 | 现状 | 证据 / 边界 |
| --- | --- | --- |
| Module Inspector：结构、函数、导入导出、特性 Profile | 已实现 sections、types、imports、exports、globals、memories/tables、函数体、feature profile、custom sections、解码诊断 | `renderModule`；结构计数来自 `decodeModule`，标 Decoded |
| Instruction Viewer：指令、成本、规则身份、原始偏移 | 已实现逐指令 index/offset/opcode/立即数/feature/class；段起点显示 cost 与报告 offset、解码 offset、Δ；页头显示报告规则身份 | 逐指令 Fuel 不存在于报告，界面显示段级成本 |
| Metering Visualization：计量点、检查点、动态 Helper、预扣路径 | 已实现每函数段起点、cost、offset、偏移差、段分布与动态站点计数 | 检查点、Helper 位置、预扣路径当前不在 CLI 报告；界面标 Not executed |
| Control Flow Graph：分支、循环、调用、最坏路径成本 | 已实现结构化控制树、分支目标、直接/间接调用边；最坏路径成本标 Not executed | `buildControlTree`、`resolveBranches`；报告不含路径级成本 |
| Cost Analysis：函数成本、构成、导入成本、条件表达式 | 已实现 opcode 使用 ∩ 成本表、每函数段数与成本合计、逐导出 import_call_cost、插桩计划、条件表达式与动态站点计数 | 条件表达式来自 `--symbolic` bound 报告；无报告时标 Not executed；函数成本为报告段成本合计，不是执行 Fuel |
| Static Bound：上界、前提、原因、位置、调用链 | 已实现每导出 Bounded/Unbounded/Conditional、上界、import_call_cost、host_work、表达式、参数域、reason/func/offset/chain | 条件上界报告声明 `precondition_enforced=false`，执行前仍需 `run --under-bound` 绑定实参；常量上界标 Measured |
| Verification Report：V1–V4、Level、规则摘要、失败原因 | 已实现 ok/level、violations 表（含定位）、stats、erased_sha256、V1–V4 说明 | verify 报告无规则摘要与模块摘要；界面显式标注 |
| Artifact Comparison：原件 vs 插桩结构、大小、验证绑定 | 已实现原件/metered 结构差异、导出/导入变化、函数体指令数变化与定位；instrument 报告严格可比较判断；verify 并列不排名 | 验证绑定以 instrument/analysis 摘要为准；verify 无模块摘要 |
| CI audit summary（audit-v1） | 已实现 Overview 决策卡：decision、stage、export/budget、bound、verification_ok、problems、rule_id/rule_sha256、growth_permille、baseline（status 与差值）、run_id/run_dir、逐命令状态；按 `module_sha256` 优先与原件配对 | 决策与数值均来自 `audit.sh` 摘要；Studio 不重跑审计，`fixtures/audit` 为真实失败输出 |

## 3. §5.3 交互验收

| 要求 | 实现 |
| --- | --- |
| 首次打开显示模块摘要、报告版本、规则、所选导出 | Overview 页头显示模块 sha、Decoded/Measured 来源、`LFS-1 · contract v1`、rule id；Static Bound 卡片带 export 选择器，默认第一个导出，选中行高亮 |
| 比较前校验类型与身份 | Compare 只允许 wasm↔wasm、instrument↔instrument、verify↔verify、bound↔bound；instrument 比较要求 rule_id/rule_sha256/policy/emit 全同；其他情况标 Not comparable |
| 不同源码可比较成本，但核对规则、策略、导出与参数域 | instrument 比较并列显示两侧 input sha、policy、rule；身份不同时禁用差值列。instrument 报告不携带导出与参数域，界面明确声明只做模块级比较，不把它当作同导出结论。bound 比较核对导出、形态与条件参数域 |
| 点击差异行定位函数、原始偏移、计费段；缺映射时退回报告位置 | 模块比较的函数体差异行有“定位”，打开对应 code index；verify violation 与 Unbounded bound 也提供定位；Instruction Viewer 显示报告 offset 与解码 offset，Metering 显示段起点与成本 |
| 仅导入报告 | 所有视图在没有 wasm 时退回报告视图；Overview、Bound、Verification、Cost 可独立使用 |
| 未知版本保留诊断与原文件 | `classifyReport` 先判 format / spec；未知 spec 不按当前 shape 解释；原文保存在 Data 视图 |
| 大整数无损 | `parseJson` 把 >2^53 整数保留为 BigInt；格式化用 `intText`，不经过浮点 |
| 验收：用 CI 失败归档定位函数并对上违规码或 Bound 原因 | verify 表同时显示 `code`、`meaning`、`func`、`offset`、message、定位；bound 表显示 reason、func、offset、chain；均为报告原值 |
| 中英文切换覆盖整个界面 | 右上角切换中文 / EN；导航、页头、指标、表格、提示、状态栏、空状态与弹层一起重绘，瞬时状态消息保存为词典键而不是已翻译文本；选择写入 `localStorage`，首次打开跟随浏览器语言。报告原文按原样保留 |

## 4. 核心侧前提与已发现的问题

Studio 没有修改 `code/` 或 `doc/`。以下问题会限制 Studio 能展示的证据：

1. **段 offset 偏移。** `code/src/wasm/decode_module.mbt` 的 `decode_codes` 在计算指令绝对位置时，把 body 起点又加了一次 locals 前缀。`add.wasm` 的报告段 offset 为 34，Studio 解码的同一条指令为 33；metered 模块的差值与该函数 locals 前缀一致。Studio 按 `start_index` 映射，记录 `decoded_offset`/`offset_delta` 并显式提示，避免把报告 offset 当成字节反查依据。
2. **本地 `main` 的文档 Schema 落后于 CLI。** 本地 `code/docs/schema/instrument-report.schema.json` 缺少 `rule_sha256`、`enforcement`、`plan.max_overrun_fuel`；`origin/main` 的 0.2.0 schema 已补齐。Studio 契约已改为兼容 0.1.0 与 0.2.0，两个 fixture 均通过。
3. **缺机器可读段报告。** 段长度、检查点、动态站点位置与预扣路径只存在于文本输出或计划内部。`collect.mjs` 从 `inspect --segments` 聚合，段长度由下一段起点推断并登记限制；这些项在 Studio 中保持 Not executed。
4. **verify / bound 身份有限。** verify 无模块摘要与规则身份；常量 bound 无模块摘要、规则身份与参数域。Studio 不做跨报告排名，只用同批次 bundle 文件配对。
5. **无逐指令 Fuel。** 报告只有段级成本；Instruction Viewer 不把段成本分摊到单条指令。

## 5. 可重复检查

```sh
cd desktopCode
node --test tests/*.test.mjs
node tools/verify-bundle.mjs --bundle fixtures/add
node tools/verify-bundle.mjs --bundle fixtures/add-v2
node tools/validate-contracts.mjs
node tools/validate-contracts.mjs --fixtures fixtures/add-v2
node tools/gen-opcodes.mjs --source ../code/src/wasm/optable.mbt --out src/opcode-table.js --check
```

本次运行结果：

- 56 个测试全部通过（json、wasm、reports、analysis、views、contracts、format、bundle、i18n）。
- 两个 bundle 检查通过：各 8 个文件摘要匹配、无未登记文件、rule 一致、charge points 一致、命令 exit 0。
- 示例数据：原件 39 B / 1 个定义函数；metered 1387 B / 8 个定义函数；4 → 92 条指令；1 个 charge point；max segment cost 3；`run` 上界 3；original-bound 验证 0 violations。
- 0.2.0 fixture 的 7 份报告带 `schema_version`，全部通过契约；条件上界 fixture 以 `(14 + ceil_div(n0, 8))` 和 `n0 in [0, 1024]` 渲染。
- opcode 表 209 行，与 `optable.mbt` 一致。
- 7 份契约对 0.1.0 与 0.2.0 fixture 均通过校验。
- `fixtures/audit/audit-summary.json` 为真实 `audit.sh` 输出（预算 2、上界 3），分类为 `kind=audit`、非 fatal，Overview 显示 `decision=fail`、`bound 3 exceeds budget 2`、规则身份、`35564` permille 增长与 `baseline.status=comparable`。

## 6. 决策与假设

- 目录使用用户创建的 `desktopCode/`，与 `code/` 平级；Studio 是独立静态项目，不进入 MoonBit 模块仓库。
- 前端零依赖，使用原生 ES modules；Node 只用于静态服务器、收集器、生成器与测试。
- 示例 bundle 由真实 CLI 对 `code/examples/add.wasm` 生成，标为 Fixture，不与现场测量混淆。
- 浏览器只在 localhost 静态服务下运行；Data 视图可下载每个制品的原始报告或 wasm 字节，下载由浏览器 Blob 完成，不经过服务器。
- 界面文案集中在 `src/i18n.js`，中英词典键集合由测试强制一致；报告自带的 reason、message、限制与命令输出不翻译，避免把证据改写成界面措辞。语言与主题选择只存于浏览器 `localStorage`，不上传。
- `AGENTS.md` §1 尚未加入 `desktopCode/` 条目；它属于项目规则文件，本次未改写。
