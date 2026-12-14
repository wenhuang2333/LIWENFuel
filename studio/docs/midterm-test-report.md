# 中期规划测试报告

测试日期：2026-11-30。对象为 `code/` 的 CLI 与核心，以及同级的 `desktopCode/` Studio。本文只记录本次实际执行的检查；未在 GitHub Runner、外部仓库或外部计量工具上执行的项单列。

## 1 测试对象

| 对象 | 版本 / 提交 | 说明 |
| --- | --- | --- |
| 本地 `code` | `a63ec28`，CLI `liwenfuel 0.1.0 (LFS-1)` | 本地 `main` 落后远端 `main` 26 个提交；不含 LIA、MWCBS、CI Action、Feature Profile |
| 远端 `origin/main` | `dc2bca4` | 含 LIA、MWCBS、CI Action、Feature Profile；本次未检出为独立工作树 |
| 发布候选工作树 | `code/.claude/worktrees/fix-d01-d13`，`20952ba`，CLI `liwenfuel 0.2.0 (LFS-1)` | `origin/main` 加 8 个发布身份/证据提交；本次 LIA、MWCBS、CI、Feature Profile 在这一侧执行 |
| Studio | `desktopCode` 工作树 | 56 个测试，7 份 v1 契约，0.1.0/0.2.0/条件上界/audit-v1 fixture |
| 规则身份 | `cost-v1`，`rule_id=29c4f2e4f979920a`，`rule_sha256=29c4f2e4f979920a…fd1055` | 两侧 CLI 一致 |

本地 `main` 缺中期交付物，是检出状态问题，不是 `origin/main` 缺失。下文的“通过”指在 `20952ba` 或 `desktopCode` 上复现；不能把本地 `main` 的结果当作当前生态交付。

## 2 结果总表

| 方向 | 结果 | 本次证据 |
| --- | --- | --- |
| LIA 0.1 | 通过（本地） | 18/18 回归；4 个向量族、7 个案例、7 个 Manifest，7 个均通过 Schema |
| MWCBS | 部分通过 | 38 条：35 ok、3 declared-unsupported、0 regression；七维矩阵（含 Memory Boundary）、Feature Compatibility 表、p95 与峰值 RSS 已实现；外部独立语料包未提供 |
| Studio §5.1 / §5.3 | 通过（报告可支持的范围） | 56/56 测试；中英两套界面与 10 个路由渲染；0.1.0/0.2.0 bundle 可导入；条件上界表达式与参数域可显示；audit-v1 决策可显示 |
| Studio 与 0.2.0 契约一致性 | 通过 | 0.2.0 bundle：7/7 契约通过；0.1.0 与 0.2.0 两个 fixture 同时受测 |
| CI Action | 部分通过 | 预算 3 通过、预算 2 阻断；内部消费者 add3 预算 7/6 通过/阻断；基线趋势、增长阈值、GitHub 注解与条件上界明确拒绝已实现；外部采用未完成 |
| 核心能力 | 通过（有边界） | 本地 `main` 141/141、发布候选 151/151；条件上界执行前拒绝与实测复核通过；`cost-v2` 仅声明 evaluating |
| Wasm-GC / Component | 未进入 Phase A，拒绝路径通过 | 5 个 Feature Profile 用例；GC/Component 均 `LF-E002` fail-closed |

本次已落地的修复：

- Studio 契约兼容 0.1.0 与 0.2.0；`schema_version`、三种 bound 形态、`conditional-bound`、violations 的 `null` 位置均进入 Schema 与校验器。
- 新增 `fixtures/add-v2` 与 `fixtures/conditional`，两个 bundle 与条件报告进入同一测试集。
- 条件上界进入分类、Static Bound、Cost Analysis 与 bound Compare；参数域不同的比较明确标为 Different parameter domains。
- instrument 比较显式声明“导出与参数域不在报告中”，不再只以规则/策略/emit 暗示同条件。
- audit-v1 摘要（`audit-summary.json`）进入分类、校验与 Overview 决策卡；真实失败摘要登记为 `fixtures/audit`。
- CI Action 增加基线趋势、增长阈值、GitHub 注解格式与符号条件上界的明确拒绝；audit-v1 增加可选的 `rule_id`、`rule_sha256`、`growth_permille` 与 `baseline` 证据字段。
- MWCBS 增加 Memory Boundary 维度与 `matmul.boundary` 实测、Feature Compatibility 类别表、性能 p95/峰值 RSS/模块分桶；语料从 37 条增至 38 条。
- 测试从 35 个增至 56 个，全部通过；0.2.0 bundle 的 7/7 契约通过。

## 3 核心与条件上界

### 3.1 集成测试

| 树 | 命令 | 结果 |
| --- | --- | --- |
| `code`（0.1.0） | `moon test --target native tests/integration` | `Total tests: 141, passed: 141, failed: 0`；8 条 `LIWENFUEL_WASM5` 环境跳过 |
| `fix-d01-d13`（0.2.0） | 同上 | `Total tests: 151, passed: 151, failed: 0`；9 条环境跳过 |

MoonBit 的 `Total tests` 不含跳过行；项目 `docs/ROADMAP.md` 写的“0 not executed”与本次看到的 9 条跳过不一致，应按“151 执行通过，9 环境跳过”记录。

### 3.2 条件上界

`sh demo/03-conditional-bound.sh` 在 0.2.0 上通过：

- `bound --symbolic --param 0:0:1024` 给出 `(14 + ceil_div(n0, 8))`、`n0 in [0, 1024]`、`conditional-bound`。
- 预算 142：执行完成，`precondition_enforced: true`，`measured: 142`，`within_bound: true`。
- 预算 141：执行前拒绝，`refused: conditional bound 142 exceeds the invocation budget 141`，退出 20。

这满足“执行前检查 + 实测复核”的核心要求，但只覆盖 `memory.fill` 夹具；`bound` 报告本身仍写 `precondition_enforced: false`，需要调用方用 `run --under-bound` 绑定实参。Studio 已能识别并展示这类报告（见 §7.3）；CI Action 会报告条件表达式、参数域与拒绝原因，但仍不按常量预算准入。

### 3.3 篡改验证

直接运行五类篡改向量，CLI 均退出 3：

| 篡改 | 违规码 |
| --- | --- |
| 删除计量点 | VF-201 |
| 修改动态 Helper | VF-205 |
| 修改业务指令 | VF-301 |
| 修改规则摘要 | VF-401 |
| 修改 Fuel 初值 | VF-401 + VF-105 |

`demo/02-tamper-detect.sh` 在默认 macOS bash 3.2 + `zh_CN.UTF-8` 下执行时，第 22 行 `$case_name（预期…` 把全角括号字节并入变量名，报 `case_name: unbound variable` 并跳过验证循环；`LC_ALL=C bash demo/02-tamper-detect.sh` 可完整通过。这是演示脚本的语言环境问题，不影响上面的直接验证结果。

## 4 LIA

在 `fix-d01-d13` 执行 `WASM_TOOLS=/opt/homebrew/bin/wasm-tools python3 script/lia_test.py`：

- `Ran 18 tests ... OK`，`lia: 18/18 cases passed; 0 skipped; 18 discovered`。
- `examples/lia/public-vectors.json` 的分母为 4 个向量族、7 个案例、7 个 adapter Manifest、7 个通过 Schema 的 Manifest。
- 测试覆盖格式拒绝、字段缺失、规则身份不符、快照被改、不同 Cost Model 不可比较、Fuel 耗尽、原始/插桩 trap 一致和真实 `add` smoke。

结论：本地适配器的“解析 / 映射 / 身份 / 拒绝 / 不可比较”分项成立。计划 §3.3 要求的“与一个外部计量工具实际执行”尚未完成；这里的 wasm-tools 只做 Validator/打印参考，V8/wasm5 是运行时，不是第二个计量实现。`public-vectors.json` 的 `limitations` 也明确写了外部作者评审未发生。

## 5 MWCBS

在 `fix-d01-d13` 执行：

```sh
python3 script/corpus_report.py \
  --perf-runs 25 \
  --out "$TMP/corpus.json" \
  --markdown "$TMP/corpus.md"
```

本次输出 `corpus: 35 ok, 3 declared-unsupported, 0 regression (total 38, floor 32)`，退出 0。逐维结果：

| 维度 | pass | fail | not_executed | not_applicable | unsupported | 分母 |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Binary Validation | 35 | 0 | 0 | 0 | 3 | 35 |
| Memory Boundary | 1 | 0 | 24 | 10 | 3 | 1 |
| Control Flow | 11 | 0 | 24 | 0 | 3 | 11 |
| Trap Semantics | 2 | 0 | 24 | 9 | 3 | 2 |
| Resource Metering | 11 | 0 | 24 | 0 | 3 | 11 |
| Performance | 9 | 0 | 24 | 2 | 3 | 9 |
| Differential Testing | 11 | 0 | 24 | 0 | 3 | 11 |

报告器自测为 `11 unit tests, 0 failures, 0 errors`。V8 同实例与 wasm5 进程级运行时的能力差异按 `not_comparable` 排除，未把不可比项计入分母。三条固定拒绝（tag import、GC rec group、GC typed function reference）均为 `LF-E002`。

Memory Boundary 用上游 `matmul.wat` 的 `N=250` 向量实测：8 页内存上限下，V8 与 wasm5 都观察到原始与插桩模块的越界 trap，进入分母 1。Feature Compatibility 按 `core-mvp` 与 `unsupported:*` 类别汇总：35 条 core-mvp，exception-handling、gc、gc+simd 各 1 条固定拒绝。

Performance 记录 median、最近秩 p95、min/max、峰值 RSS 和模块字节数，并按模块大小分桶。默认 `--perf-runs=5`，证据运行用 25；25 样本下 p95 是第二大的观测值，不再等于最大值，但仍是单机描述性数据，不足以支撑跨机尾部延迟结论。峰值 RSS 包含运行时启动。计划 §4.3 的外部可下载语料包仍未提供。

## 6 CI Action

在 `fix-d01-d13` 直接运行 `audit.sh`：

| 输入 | 退出码 | 结果 |
| --- | --- | --- |
| `examples/add.wasm`，`run`，预算 3 | 0 | `decision: pass`，`bound: 3` |
| 同模块，预算 2 | 1 | `decision: fail`，`problems: ["bound 3 exceeds budget 2"]`，`stage: decision` |
| 预算 4，以上次通过摘要为 baseline | 0 | `baseline.status: comparable`，`bound_delta: 0`，`growth_delta: 0` |
| 预算 3，`--max-growth-permille 100` | 1 | `problems: ["metered module growth 35564 permille exceeds limit 100"]` |
| 符号参数 `0:0:1024` | 1 | `problems: ["conditional bound (14 + ceil_div(n0, 8)) over n0 in [0, 1024] cannot be admitted by a constant budget; bind parameters with run --under-bound --original"]` |

`sh demo/05-ci-action.sh` 通过：项目内消费者 `add3`，预算 7 准入，预算 6 阻断，两次使用独立 `runs/run-*` 目录。

Action 当前覆盖绝对预算、`original-bound` 验证、audit-v1 JSON、运行归档、基线趋势（上界/体积/规则身份与差值）、模块增长阈值、GitHub 注解格式和符号条件上界的明确拒绝。逐项对照计划 §6：

- §6.1 上界变化：已有 `--baseline` 与 `baseline.bound_delta`；基线缺失、导出不同或规则升级标 `incomparable/missing`，可用 `require-baseline` 阻断。
- §6.4 体积阈值：已有 `--max-growth-permille`，超限在 `decision` 阶段失败并记录 `growth_permille`。
- §6.6 注解：`GITHUB_ACTIONS=true` 或本地强制时输出 `::notice`/`::warning`/`::error`；机器可读 JSON 与归档不变。真实 GitHub Runner 上的注解渲染未执行。
- §6.5 条件上界：现行 Action 仍不接受常量预算准入；现在会报告表达式、参数域、执行责任与拒绝原因。要准入，仍需按计划绑定实参或证明全参数域都在预算内。
- §6.3 不支持特性：命令失败时会把 stderr 中的 `LF-E###` 行并入 problem，Feature Profile 的完整分类仍由核心 CLI 输出。
- 外部仓库持续采用仍未发生；`examples/ci_action_demo` 是项目内夹具。

本地审计契约测试 `python3 script/audit_test.py` 在新增用例处通过；最后一次汇总检查停在“consumer workflow pin”，因为 Action 改动尚未提交、`LIWENFUEL_ACTION_REF` 仍指向 `976029d`。这是发布 pin 的预期状态，不是行为失败。

## 7 Studio

### 7.1 自动化检查

在 `desktopCode`：

| 命令 | 结果 |
| --- | --- |
| `node --test tests/*.test.mjs` | 56 tests，56 pass，0 fail |
| `node tools/verify-bundle.mjs --bundle fixtures/add` | OK；8 文件、原件 39 B/1 函数、metered 1387 B/8 函数、1 charge point、段偏移差 1、`run` 上界 3、verify 0 violations |
| `node tools/verify-bundle.mjs --bundle fixtures/add-v2` | OK；0.2.0 bundle 的 8 个文件与摘要一致 |
| `node tools/validate-contracts.mjs` | 0.1.0 fixture 7/7 OK；0.2.0 fixture 7/7 OK |
| `node tools/gen-opcodes.mjs --source ../code/src/wasm/optable.mbt --out src/opcode-table.js --check` | 209 行，与 core 一致 |

### 7.2 两种 CLI 版本的导入

| CLI | `collect.mjs` | `verify-bundle.mjs` | Studio 7 份契约 |
| --- | --- | --- | --- |
| 0.1.0 | 退出 0，8 文件 | OK | 7/7 OK |
| 0.2.0 | 退出 0，8 文件 | OK | 7/7 OK |

0.2.0 的报告新增顶层 `schema_version`。Studio 的应用层 `classifyReport` 能接受全部 6 份报告，`contracts/` 的五份核心 Schema 也已把 `schema_version` 作为可选约束；`verify` 的 `verification_level` 枚举补齐 `conditional-bound`，violations 的 `func`/`offset` 允许 `null`。两个 fixture 进入同一测试集，避免再次出现只对齐本地 0.1.0 的回归。

### 7.3 条件上界报告

0.2.0 的 `bound --symbolic --param 0:0:1024 --json` 输出带 `bound_type: "conditional"`、`expression`、`constraints`、`parameters` 的报告。Studio 的 `classifyReport` 现在返回 `kind=bound`、非 fatal；`boundKind` 为 `conditional`，参数域格式化为 `n0 in [0, 1024]`。

结果：Static Bound 显示 Conditional 行与表达式，Cost Analysis 的条件表达式表显示导出、表达式、参数域、`precondition_enforced` 和报告文件名。报告中的 `precondition_enforced` 为 false，界面明确提示执行前仍需 `run --under-bound --original`；Studio 不求值表达式。计划 §5.1 的展示与 §5.3 的参数域核对已覆盖到报告值层面。

### 7.4 已完成交互验收

本次会话的浏览器检查（`http://127.0.0.1:4173/`）确认：

- 10 个路由均能渲染，无 `undefined` / `NaN` 文本。
- 首屏显示模块摘要、`LFS-1 · contract v1`、规则身份和所选导出。
- wasm 与报告混合选择时 Compare 显示“类型不匹配”；instrument 的 policy/emit/rule 不一致时显示 Not comparable，并隐藏差值列。
- `LFS-9` 报告保留原文，标为未知规范，不按当前 shape 解释。
- BigInt `9223372036854775807` 原样显示，没有经过浮点。
- 网络记录只有 localhost 静态资源与本地 fixture，没有远端上传。
- 篡改后的 metered 模块和 verify 报告可导入；两条违规（VF-102、VF-401）均显示，定位可打开对应 code index。
- CI 失败归档中的 `bound.json`、`instrument.json`、`verify.json` 与 `audit-summary.json` 均能导入；摘要显示 `decision=fail`、`budget=2`、`bound=3` 与 `bound 3 exceeds budget 2`，并列出示 `bound`/`instrument`/`verify` 三条命令的退出码。增强后的摘要同时显示 `rule_id=29c4f2e4f979920a`、`35564 permille` 增长与 `baseline.status=comparable`（`bound 3 → 3`、growth delta 0），页头标 `CI audit fail`。

浏览器原生文件上传受测试环境文件读取权限限制，改用构造的 `File` 对象走同一导入路径；这验证了应用逻辑，不验证操作系统文件选择器。

### 7.5 尚未达成的 Studio 项

- Compare 的 instrument 身份检查 `rule_id`、`rule_sha256`、`policy`、`emit`，并明确提示 instrument 报告不携带导出与参数域，因此只能做模块级比较；要形成导出级结论，仍需 CLI 报告新增这两项。
- Metering 的检查点、动态 Helper 位置、预扣路径，Control Flow 的最坏路径成本，Instruction Viewer 的逐指令 Fuel，均无 CLI 报告支撑；界面正确标 Not executed，但 §5.1 的完整产品要求仍缺数据。

## 8 Wasm-GC / Component

在 `fix-d01-d13`：

```sh
python3 script/feature_profile_test.py --cli _build/native/debug/build/cmd/liwenfuel/liwenfuel.exe
```

输出 `feature-profile: 5 cases passed`，覆盖 Component 的 inspect/bound/instrument、GC 拒绝、Core 未知版本负例。`docs/FEATURE-PROFILES.md` 明确 Phase A 为“不支持，所有已测 GC 入口 fail-closed”，且没有可支持的 GC 指令清单、类型合法性规则或独立 GC 验证器。因此：

- fail-closed 边界：通过。
- 受限 Wasm-GC Phase A：未进入；计划要求的外部受阻样本与指令清单未出现，不能把 5 个拒绝用例当作支持证据。
- `cost-v1` 的规则身份保持不变；没有静默迁移。

## 9 主要发现与建议

1. **已修复：Studio 契约落后于 0.2.0 CLI。** `schema_version` 成为可选字段，条件 bound 三形态与 `conditional-bound` 验证等级进入契约，violations 的 `func`/`offset` 允许 `null`；`fixtures/add` 与 `fixtures/add-v2` 同时跑 7 份 Schema。
2. **已修复：Studio 不识别条件上界报告。** `classifyReport`、`boundKind`、Static Bound、Cost Analysis、bound Compare 均支持 `bound_type: conditional`，表达式与参数域原样显示，precondition 的执行责任明确留给 `run --under-bound`。
3. **已修复：Compare 身份校验说明不完整。** instrument 比较仍只能核对规则/策略/emit，但界面现在明确标出“导出与参数域不在 instrument 报告中”；bound 比较增加形态与参数域检查。
4. **已改进：CI Action 的本地门禁能力。** 基线趋势、增长阈值、GitHub 注解、符号条件上界拒绝与规则身份已实现；外部仓库持续采用和真实 Runner 注解仍未发生。Action 改动尚未提交，consumer pin 仍指 `976029d`。
5. **已改进：MWCBS 维度与性能报告。** Memory Boundary 成为独立维度并用 `matmul.boundary` 实测；Feature Compatibility 有支持类别表；Performance 记录 p95、峰值 RSS 与模块分桶，证据运行用 25 个样本。外部语料包仍未提供。
6. **Studio §5.1 的若干视图只有降级证据（中）。** 逐指令 Fuel、检查点/Helper/预扣路径、最坏路径成本需要 CLI 报告扩展；当前界面标 Not executed 是诚实降级，不是伪造通过。
7. **已修复：文档计数与脚本环境差异。** `docs/ROADMAP.md` 改为记录 9 条环境跳过；`demo/02-tamper-detect.sh` 的提示行改用 ASCII 括号，默认 `bash` 与 `zh_CN.UTF-8` 下已复现通过。
8. **已修复：Studio 不识别 audit-v1 摘要。** `classifyReport` 增加 `schema_version="audit-v1"` 分支，`validateAudit` 校验决策、问题与逐命令状态；Overview 显示 CI 决策卡，并按 `module_sha256` 与原件配对。`fixtures/audit/audit-summary.json` 来自真实 `audit.sh` 失败运行。
9. **本地检出状态（低）。** 本地 `main` 落后 `origin/main` 26 个提交，中期交付物在远端与候选工作树；后续验收应以 `origin/main` 或发布提交为对象，不以本地 `main` 代替。

## 10 复现命令

```sh
# Studio
cd desktopCode
node --test tests/*.test.mjs
node tools/verify-bundle.mjs --bundle fixtures/add
node tools/verify-bundle.mjs --bundle fixtures/add-v2
node tools/validate-contracts.mjs
node tools/validate-contracts.mjs --fixtures fixtures/add-v2
node tools/gen-opcodes.mjs --source ../code/src/wasm/optable.mbt --out src/opcode-table.js --check

# 两个 CLI 版本各生成一个 bundle
TMP="$(mktemp -d)"
node tools/collect.mjs --cli ../code/_build/native/debug/build/cmd/liwenfuel/liwenfuel.exe \
  --wasm ../code/examples/add.wasm --out "$TMP/bundle-0.1.0"
node tools/collect.mjs --cli ../code/.claude/worktrees/fix-d01-d13/_build/native/debug/build/cmd/liwenfuel/liwenfuel.exe \
  --wasm ../code/.claude/worktrees/fix-d01-d13/examples/add.wasm --out "$TMP/bundle-0.2.0"
node tools/validate-contracts.mjs --fixtures "$TMP/bundle-0.1.0"
node tools/validate-contracts.mjs --fixtures "$TMP/bundle-0.2.0"

# 核心与发布候选
cd ../code && moon test --target native tests/integration
cd .claude/worktrees/fix-d01-d13
WASM_TOOLS=/opt/homebrew/bin/wasm-tools python3 script/lia_test.py
python3 script/corpus_report.py --perf-runs 25 --out "$TMP/corpus.json" --markdown "$TMP/corpus.md"
python3 script/feature_profile_test.py --cli _build/native/debug/build/cmd/liwenfuel/liwenfuel.exe
sh demo/03-conditional-bound.sh
sh demo/05-ci-action.sh
```

本次未改写 `doc/` 与本地 `code/main`。修复落在 `desktopCode/`，以及 `code` 发布候选工作树的 CI Action（`action.yml`、`audit.sh`、`audit-summary.schema.json`、`audit_test.py`）、MWCBS 报告器（`corpus_report.py`）与相关文档/证据文件（`MWCBS.md`、`ROADMAP.md`、`SUBMISSION.md`、`TECHNICAL-CONTRIBUTIONS.md`、`验收.md`、`docs/evidence/corpus.json`、`docs/evidence/corpus.md`）、`demo/02-tamper-detect.sh` 的提示行。这些改动都保持未提交。测试输出均写入临时目录。

## 11 测试边界

未执行：真实 GitHub Runner 上的 Action setup/upload 与注解渲染；独立第三方仓库的持续采用；FuelGuard 作者评审；完整 Wasm-GC Phase A；跨平台（Linux/Windows）复现；公开 mooncakes 包的重新安装复验（只复核了本地 0.2.0 构建）；外部可下载的独立语料包。这些项不应从本次本地结果外推为已通过。p95 与峰值 RSS 已在本机以 25 个样本采集，但仍是单机描述性数据。
