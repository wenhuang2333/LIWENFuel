# LIWENFuel Studio

浏览器本地的 WebAssembly 计量、验证与实时攻防界面（Studio v2，14 个视图）。读取 `.wasm` 与 LIWENFuel JSON 报告，展示 CLI 已经产出的插桩计划、验证结果、静态上界与成本表；第 14 个视图把 MoonBit `liwenfuel-web` 纯前端核心装进模块 Web Worker，可以在浏览器里现场治理、验证、求上界并模拟六种字节攻击。界面提供中文与英文两套内容，可在右上角切换。

Studio 的只读视图不计算 Fuel，不重新实现成本或验证语义，不上传模块。实时验真视图直接调用随仓库发布的 MoonBit 核心（`vendor/liwenfuel-web.js`），结果仍由核心的 `cert-v2` / `verify_v2` / `bound-v2` 给出。所有文件在当前浏览器标签页内读取、解码和执行；`tools/serve.mjs` 只提供静态文件。

## 快速开始

```sh
node tools/serve.mjs --port 4173
# 打开 http://127.0.0.1:4173/
```

点“载入示例”默认载入 `branch_loop_opt`（下拉框另提供 `sandbox_all`、`affine_loop`、`tail_recursive`、`fixtures/add` 共 5 个示例），或拖入 `.wasm` / `.json` 文件。界面使用原生 ES modules，无 npm 依赖。发布版的 MoonBit JS 核心已经复制到 `vendor/liwenfuel-web.js`；重新构建后运行 `npm run sync:web-core` 更新它。

## 界面

- 右上角切换中文 / EN。切换后导航、页头、卡片、表格、状态栏与提示语一起更新；选择写入 `localStorage`，首次打开时跟随浏览器语言（`zh-*` 用中文，其余用英文）。
- 报告自带的原文（原因、消息、限制、命令输出、`rule_id`、摘要）按报告原样展示，不翻译，作为证据保留。
- Logo 使用 `assets/liwen.jpg`；页面以白色为底，搭配低饱和的嫩黄、青灰、褐色与樱色。猫出现在 Logo、空状态插画、状态栏小图标与导航选中项的爪印上，只用图形表达，不占用说明文字。
- 支持明暗两套主题，跟随右上角按钮切换，选择同样写入 `localStorage`。

从真实 CLI 生成一个 bundle：

```sh
node tools/collect.mjs \
  --cli /path/to/liwenfuel \
  --wasm /path/to/module.wasm \
  --out ../bundles/module-name
```

`collect.mjs` 对同一份原件快照运行 `inspect --analysis --json`、`cost-table`、`instrument`、`verify` 和逐导出 `bound`，并生成 `manifest.json`。旧 CLI 使用 `inspect --segments`。Node.js 22 及以上支持无损写入报告中的大整数。

## 视图

| 视图 | 内容 | 数值来源 |
| --- | --- | --- |
| Overview | 模块摘要、插桩计划、验证、上界、身份与限制；所选导出 | wasm 解码 + 导入报告 |
| Module Inspector | sections、types、imports/exports、函数体、特性 Profile、解码诊断 | wasm 结构解码 |
| Instruction Viewer | 逐指令偏移、助记名、立即数、feature/class、计费段；搜索过滤 | 解码 + analysis bundle |
| Metering | 计量点、每函数段成本、动态站点数量、预扣路径的可得性 | analysis + instrument |
| Control Flow | 嵌套控制树、分支目标、调用边、最坏路径成本的可得性 | wasm 结构解码 |
| Cost Analysis | opcode 使用与成本表交集、每函数段成本、逐导出导入成本、插桩计划、条件表达式、动态站点计数 | cost-table + instrument + analysis + bound |
| Static Bound | 每个导出的 Bounded / Unbounded / Conditional、上界、导入调用、参数域、原因、位置、调用链 | bound 报告 |
| Verification | V1–V4 等级、violations、统计、erased_sha256 | verify 报告 |
| Compare | 两个 wasm 的结构差异，或两份同类型报告；不可比较时明确标注 | 解码 + 报告 |
| Data | 制品清单、原始 JSON、bundle 命令与限制、数据契约 | 工作区 |
| Policy Governance | 六维策略矩阵、证书身份哈希、静态导入能力审计、逐维守卫站点 | cert-v2 / govern bundle / 实时运行 |
| Opt Waterfall | Strict 基线对比 opt-v1 计费点、体积、合并区域松弛、叶函数与 NaN 消除 | InstrumentV2Stats + OptWitness |
| CFG Heatmap | 控制流树、结构最坏路径、CoalesceRegion 框、trace-v1 绿色边覆盖 | 解码 + witness + trace |
| Live Verifier | 零上传拖放 / 四个示例、策略控件、治理与验证、六种实时攻击、bound-v2 与 cert-v2 检查器 | MoonBit 核心（Web Worker） |

来源标识固定为 Measured / Decoded / Report required / Not executed / Unsupported / Not comparable / Fixture（界面按当前语言显示对应译文）。缺失报告不会被绿色状态掩盖。

## 目录

```
index.html            应用外壳
styles.css            设计系统（中英双语、明暗主题、打印）
assets/liwen.jpg      Logo 与 favicon（水彩樱花与黄猫）
src/app.js            状态、文件导入、拖放、路由、语言/主题切换、事件
src/i18n.js           中英词典、插值、语言状态
src/wasm.js           WebAssembly 结构解码（core + 0xFC）
src/json.js           无损 JSON（>2^53 整数保留为 BigInt）
src/reports.js        报告分类、shape 校验、未知版本保留
src/analysis.js       段映射、身份检查、模块/报告差异
src/format.js         数字、字节、偏移、摘要格式化
src/opcode-table.js   由 core optable.mbt 生成的 209 行表
src/views/            14 个视图与共享组件
src/web-core-client.js  Web Worker RPC 客户端（Node 下自动直连 ESM 核心）
src/worker/verifier-worker.js  模块 Worker：demo_samples / govern / verify_v2 / bound_v2 / tamper_mutate
vendor/liwenfuel-web.js  发布版 MoonBit JS 核心（自包含，供 GitHub Pages 使用）
vendor/liwenfuel-web.d.ts  核心导出类型声明
tools/serve.mjs       零依赖静态服务器
tools/collect.mjs     CLI 驱动的 bundle 收集器
tools/verify-bundle.mjs  只读 bundle 完整性检查
tools/validate-contracts.mjs  Schema 对 fixture 的零依赖校验
tools/gen-opcodes.mjs  从 optable.mbt 重新生成 opcode 表
tools/sync-web-core.mjs  把 ../_build/js/release 的 web_abi.js 复制到 vendor/
contracts/            7 份 v1 JSON Schema（兼容 0.1.0 与 0.2.0 报告）
fixtures/add/         0.1.0 示例 bundle（module 39 B，metered 1387 B）
fixtures/add-v2/      0.2.0 示例 bundle（带 schema_version）
fixtures/add-v3/      0.3.0 CLI 采集的示例 bundle（report-v1）
fixtures/conditional/ --symbolic 条件上界报告
fixtures/audit/       真实 audit.sh 的 audit-v1 失败摘要
tests/                node --test 测试
docs/                 数据契约与实现说明
```

## 检查

```sh
npm test                                  # 85 项：词典、报告配对、路由、Studio v2 核心与安全回归
npm run sync:web-core                     # 从 ../_build/js/release 同步 vendored 核心
npm run sync:web-core -- --check          # 只检查 vendor/ 是否与发布版一致
npm run verify:bundle                     # 0.1.0 fixture 的文件摘要、报告 shape、跨报告计数
npm run verify:bundle:v2                  # 0.2.0 fixture，带 schema_version
npm run verify:bundle:v3                  # 0.3.0 CLI 采集的 fixture
npm run verify:contracts                  # 7 份 v1 Schema 对三个 fixture 的校验 + 7 份 contracts/v2 静态校验
npm run check:opcodes                     # opcode 表与 core 源一致（209 行）
```

当前 fixture 的检查结果：

- 8 个 bundle 文件，摘要全部匹配，无未登记文件；0.1.0 与 0.2.0 两个 fixture 均通过。
- rule `29c4f2e4f979920a` 在 instrument / inspect / cost-table / analysis 中一致。
- 原件 39 B、1 个定义函数；metered 1387 B、8 个定义函数。
- 四份报告一致给出 1 个 charge point；original-bound 验证通过，0 violations。
- `run` 的常量上界为 3，`import_call_cost` 为 0，host work excluded。
- 示例的段 `start_index` 为 0、报告 offset 34、解码 offset 33，差值为该函数的 locals 前缀长度 1。
- 条件上界 fixture 给出 `(14 + ceil_div(n0, 8))` 与 `n0 in [0, 1024]`，由 Static Bound 与 Cost Analysis 原样展示。
- audit-v1 fixture 为真实 `audit.sh` 的失败摘要：`decision=fail`、`budget=2`、`bound=3`、`problems=["bound 3 exceeds budget 2"]`，并带 `rule_id`、`rule_sha256`、`growth_permille=35564` 与 `baseline.status=comparable`；Overview 显示决策、规则、增长、基线趋势与逐命令状态。

## Studio v2 实时验真

打开 **Live Verifier**，四个内置示例（`sandbox_all`、`affine_loop`、`tail_recursive`、`branch_loop_opt`）或任意本地 `.wasm` 都可以直接进入工作台。`Govern & Verify` 在模块 Web Worker 内依次调用 `web_govern`、`web_verify_v2` 和 `web_bound_v2`，把 `cert-v2`、`OptWitness`、统计与上界同步到 Policy Governance、Opt Waterfall 与 CFG Heatmap。六个攻击按钮分别制造 `delete_charge`、`forge_witness`、`inflate_mem_cap`、`delete_nan_canon`、`delete_stack_epilogue`、`tamper_guest_instr`，独立验证器必须在毫秒级给出对应的 `VF-*` 码；`Reset to Clean` 重新验证未篡改的治理模块。

浏览器端到端目标（蓝图 B-6）为 `govern + verify_v2 < 80 ms`。本机 Chrome 实测约 28 ms（govern 23 ms + verify 3 ms + bound 1 ms），Node 直连核心实测约 9 ms。

## 数据契约

`contracts/` 中的 v1 Schema 描述 Studio 接受的报告形状，兼容 0.1.0 报告与 0.2.0 的 `schema_version` 报告；常量、Unbounded 和条件上界三种 bound 形态均已覆盖。两个 fixture 已逐份通过 schema 校验。`audit-v1` 摘要由应用层 `classifyReport` / `validateAudit` 校验（不进入 `contracts/` 的 7 份 Schema），在 Overview 显示为 CI 决策卡片。字段语义、身份绑定规则和未知版本策略见 [`docs/data-contract.md`](docs/data-contract.md)。

## 当前边界

- Instruction Viewer 展示规则对应的静态成本表权重、指令结构和段级扣费。动态规模与调用点特例由核心计量计划决定。
- Static Bound 展示 `symbolic-v2` 的倒计时证明。CI 归档的 `admit.json` 可以与 `audit-summary.json`、`bound.json` 和原件一同导入，查看已核对的实参、重算上界和预算。
- `inspect --analysis --json` 提供 Strict 计量计划、原始偏移、动态 Helper 位置与函数上界。旧版 `inspect --segments` 的段长度标为推断，其余字段按缺失处理。
- Studio 用文件摘要和字节数核对 bundle 配对。独立的 verify 与常量 bound 报告可以单独打开，也可通过带 `report_sha256` 的 CI 摘要关联到原件。
- 条件上界报告可由 `bound --symbolic --param` 导入并显示表达式与参数域；报告中的 `precondition_enforced` 为 false，执行前仍需 `run --under-bound --original` 绑定实参。曲线预览使用无 `eval`/`new Function` 的递归下降算术求值器绘制展示图形，不替代核心的准入复核。
- Compare 的 instrument 报告不携带导出与参数域，界面只声明模块级比较，并在提示中明确这一限制。
- 旧样例的 segment offset 包含一次额外的 locals 前缀。新版 CLI 输出零起点原始字节偏移，Studio 继续显示旧报告的偏移差值。

实现说明与 Studio §5 验收映射见 [`docs/implementation-plan.md`](docs/implementation-plan.md)；中期规划各方向的测试结果与已知缺口见 [`docs/midterm-test-report.md`](docs/midterm-test-report.md)。
