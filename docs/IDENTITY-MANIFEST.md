# 身份清单与规范编码

本文件描述 `identity-manifest-v1`：把 LIWENFuel 已发布的独立身份、公开格式、验证层级、证据能力、运行时适配器能力、观测阶段和不可比较类别汇总为一份封闭、可重算的机器可读清单。它落实远期规划 §4.1 中“版本化 Metering Manifest 和规范化编码”以及“Cost Model、Policy、ABI、Metering Layout、Feature Profile 的独立身份”两项，不改变任何身份的计算方式。

## 1 范围

清单是**发布身份的聚合视图**，不是新的权威来源：

- 每个身份摘要都从现有实现读取或由固定描述文本重算；清单不重新定义成本表、策略、ABI 或 Profile。
- 清单不包含每次运行的模块摘要、证书或收据；这些证据留在各自的报告和证书中。
- 清单不表示 GC 或 Component Model 已受支持，也不表示任何规则已可签发收据；各身份的 `status` 原样携带。
- 清单不是开放规范治理政策；变更、弃用与旧版本验证规则尚未发布。

## 2 独立身份

| kind | id | status | 摘要覆盖 | 权威来源 |
| --- | --- | --- | --- | --- |
| `cost_model` | `cost-v1` | `frozen` | 逐操作码成本表 | `@cost.ruleset(...).rule_sha256` |
| `dynamic_cost` | `cost-v1` | `frozen` | 动态成本公式 | `@cost.ruleset(...).dynamic_cost_sha256` |
| `enforcement_policy` | `LFS-1` | `defined` | Strict / Bounded Lazy 策略 | `@cost.ruleset(...).policy_sha256` |
| `core_abi` | `LFS-1.abi.1` | `defined` | 宿主 ABI 语义 | `@cost.ruleset(...).abi_sha256` |
| `feature_profile` | `core-mvp.1` | `defined` | Core 特性矩阵 | `@cost.ruleset(...).support_profile_sha256` |
| `ruleset` | `ruleset-v1` | `defined` | 以上身份的合成规则集 | `@cost.ruleset(...).ruleset_sha256` |
| `metering_layout` | `metering-layout-v1` | `defined` | 插桩追加的 ABI 结构 | 固定描述文本，见 §3 |
| `gc_profile` | `gc-restricted-0` | `defined-unsupported` | 关闭的 GC 目录 | `gc_profile_sha256()` |
| `gc_cost_model` | `gc-cost-v0` | `evaluating` | 31 条 GC 评估规则 | `GcCostModelReport.model_sha256` |

`cost_model` 与 `dynamic_cost` 共用 `cost-v1` 这个 ID，但摘要覆盖不同对象：前者是逐操作码静态成本，后者是动态公式。两者必须同时匹配 `rule_id` 所在的规则集。`gc_profile` 与 `gc_cost_model` 的状态保持 `defined-unsupported` / `evaluating`，清单不会把评估规则升格为可签发收据的规则。

`gc-restricted-1` 是 Phase C 的分析准入身份，`gc-cost-v1` 是其独立分析成本身份，两者尚未进入 `identity-manifest-v1`。它们的摘要由 `script/gc_phase_c2_test.py`、`script/gc_phase_c2_baseline_test.py` 与 `docs/evidence/gc_phase_c2_baseline.txt` 固定；`gc-metering-layout-v1` 是 GC 插桩的追加布局身份（摘要 `28729867740375861127945a727fb5abe2126bd01d8fe9bf70ff155e731d572e`），与 Core 的 `metering-layout-v1` 分开，尚未进入发布清单；`gc-instrument-v1` 与 `gc-instrument-check-v1` 的夹具摘要由 `script/gc_phase_c3_test.py`、`script/gc_phase_c3_baseline_test.py` 与 `docs/evidence/gc_phase_c3_baseline.txt` 固定。把它们纳入发布清单需要另发清单版本，不能复用当前清单的摘要。

## 3 Metering Layout 身份

`metering-layout-v1` 的规范文本固定为：

```
metering-layout-v1
order|append-only|types,funcs,globals,exports
type|0|()->()
type|1|()->i64
type|2|(i64)->()
type|3|()->i32
type|4|(i32)->(i32)
type|5|(i32,i32,i32)->(i32,i32,i32)
function|F_EXHAUST|0
function|fuel_get|1
function|fuel_set|2
function|status|3
function|F_DYN_GROW|4
function|F_DYN_BULK8|5
function|F_DYN_BULK1|5
global|G_FUEL|mut|i64
global|G_STATUS|mut|i32
export|fuel_get|function|1
export|fuel_set|function|2
export|status|function|3
indices|original-prefix-preserved
```

类型、函数和导出的索引都相对于追加块；原有类型、函数、全局和导出索引空间保持不变。导出名使用宿主可配置的 `prefix`（默认 `__lf_`），因此描述文本只记录后缀 `fuel_get`、`fuel_set`、`status`。全部追加项位于模块末尾，这是 LFS-1 的追加式布局约束。

布局身份覆盖追加块的签名、索引顺序、全局类型/可变性和导出映射，不覆盖辅助函数的指令体；指令体语义由规则集与验证层分别绑定。身份是对上述文本的 SHA-256。`tests/integration/identity_layout_test.mbt` 对空模块执行一次真实插桩，逐项核对追加的类型字节、函数类型索引、全局可变性与初始化形式、导出名称和数量；布局改动会让测试失败，发布者必须同时更新描述文本和身份。

## 4 规范编码与摘要

规范文本按固定顺序逐行拼接，每行以换行结束：

```
identity-manifest-v1
tool=liwenfuel@0.5.1
spec=LFS-1
identity|<kind>|<id>|<status>|<sha256>
format|<id>|<purpose>
level|<id>|<scope>
evidence|<id>|<format>
adapter|<id>|<same_instance>|<pre_budget>|<post_ledger>|<traps>|<memory_limit>|<wall_clock>
phase|<name>
incomparable|<label>
```

数组按报告中的顺序展开，布尔值写作 `true` / `false`。`manifest_sha256` 是整段 UTF-8 文本的 SHA-256，不包含自身字段；JSON 的键顺序、缩进和空白不参与计算。`script/identity_test.py` 从 JSON 独立重建该文本并重算摘要，因此摘要不是对序列化字节的盲绑定。

## 5 公开格式

`formats` 列出**承担身份绑定的格式**，不是全部 CLI 报告；普通运行报告的统一版本 `report-v1` 不在其中。共 29 项：

| 组 | 格式 |
| --- | --- |
| 契约与组件 | `contract-description-v1`、`canonical-abi-map-v1`、`canonical-abi-report-v1`、`canonical-abi-boundary-v1`、`component-receipt-v1` |
| 证明与门禁 | `proof-gate-policy-v1`、`liwenfuel-proof-v1` |
| 预算上下文 | `invocation-context-report-v1`、`future-context-report-v1`、`stream-context-report-v1` |
| GC 分析 | `gc-profile-v1`、`gc-admission-v1`、`gc-type-graph-v1`、`gc-instruction-inventory-v1`、`gc-cost-model-v1`、`gc-metering-plan-v1`、`gc-plan-check-v1`、`gc-cost-sites-v1`、`gc-precharge-plan-v1` |
| GC 插桩与运行期 | `gc-instrument-v1`、`gc-instrument-check-v1`、`gc-instrument-v2`、`gc-instrument-check-v2`、`gc-run-report-v2`、`gc-run-report-v3`、`gc-receipt-v1`、`gc-receipt-check-v1`、`gc-bound-v1`、`gc-vector-pack-v2` |

`evidence_capabilities` 把证明能力映射到具体证明格式：`coverage` → `liwenfuel-proof-v1/coverage-v1`，`bound` → `liwenfuel-proof-v1/bound-v1`。验证层级沿用现有 V1–V4：

| 层级 | 范围 |
| --- | --- |
| `V1` | ABI 与插桩模板 |
| `V2` | 覆盖与分账 |
| `V3` | 擦除等价 |
| `V4` | `original-bound` 或 `conditional-bound` |

## 6 运行时适配器与观测阶段

适配器能力用六位显式布尔值表达，与 `capabilities` 命令同源：

| 适配器 | same-instance | pre-budget | post-ledger | trap-classification | memory-limit | wall-clock-limit |
| --- | --- | --- | --- | --- | --- | --- |
| `v8-same-instance` | true | true | true | true | false | false |
| `wasm5-process-per-call` | false | false | false | false | false | false |
| `wasmoon-process-per-call` | false | false | false | false | false | false |

观测阶段固定为 `pre-execution`、`post-execution`、`trap-classification`。不可比较类别沿用 LIA 报告：`passed`、`failed`、`declared-unsupported`、`not-executed`、`not-applicable`、`not-comparable`。不同 Cost Model 的燃料数值不因清单存在而变得可横向比较。

## 7 身份兼容性检查

`check-identity <manifest.json|->` 读取一份已发布的 `identity-manifest-v1` 参考向量，先从向量自身的规范文本重算 `manifest_sha256`，再与当前构建逐身份比较。参考向量不可复算时按畸形输入拒绝（退出码 2），不会拿一个无法重放的清单充当基线。

| 观察 | 分类 | 当前准入 |
| --- | --- | --- |
| kind、id、status、sha256 全部相同 | 未变化 | 兼容 |
| 参考向量缺少当前已有的 kind | `added` | 兼容（旧消费者可忽略新增身份） |
| 当前缺少参考向量中的 kind | `removed` | 不兼容 |
| id 不同 | `id-changed` | 不兼容 |
| status 不同 | `status-changed` | 不兼容 |
| 摘要不同 | `digest-changed` | 不兼容 |
| 当前缺少参考向量中的格式 | `removed`（`formats`） | 不兼容 |
| 参考向量缺少当前已有的格式 | `added`（`formats`） | 兼容 |
| 当前缺少参考向量中的适配器 | `removed`（`adapters`） | 不兼容 |
| 参考向量缺少当前已有的适配器 | `added`（`adapters`） | 兼容 |
| 适配器任一能力位不同 | `capability-changed` 与 `changed_capabilities` | 不兼容 |
| 格式 `purpose` 文本不同 | 不报告 | 兼容 |

同一身份可同时报告多项变化。`identity-compat-v1` 报告保存两侧清单摘要、逐身份两侧值（缺失侧为 `null`）、变化码、格式存续、适配器能力位变化与各不兼容计数；`status=compatible` 要求身份、格式、适配器三类不兼容计数均为 0。退出码为 0 兼容、3 不兼容、2 畸形、6 不支持的清单版本、7 资源超限。

仓库固定向量 `docs/vectors/identity/identity-manifest-v1.json` 是当前身份的发布基线。任何身份摘要、ID 或状态变化都会让 `check-identity` 拒绝该向量；发布者必须审查变化、有意更新向量并重新生成，而不是让兼容检查随构建自动漂移。

```sh
liwenfuel check-identity docs/vectors/identity/identity-manifest-v1.json
liwenfuel check-identity docs/vectors/identity/identity-manifest-v1.json --json
liwenfuel check-identity docs/vectors/identity/identity-manifest-v1.json -o FILE
```

审计 Action 的 `identity-vector` 输入把同一检查接入 CI：预算审计通过后，Action 从本次 run 目录调用 `identity_gate.sh`，运行 `check-identity` 并要求报告 `status=compatible` 且三个不兼容计数全为零；兼容报告写为 `identity-compat.json`，以独立 artifact 上传。该步骤是可选的，未提供
`identity-vector` 时 Action 行为不变。公开 `0.5.0` 已包含 `check-identity`（`0.5.1` GitHub Release 已发布，待上架 Mooncakes），默认安装
路径可直接使用，`cli-path` 仍可用于本地候选构建。

## 8 命令与 Schema

```sh
liwenfuel identity-manifest            # 人类可读摘要
liwenfuel identity-manifest --json     # identity-manifest-v1
liwenfuel identity-manifest -o FILE    # 原子写入报告，同时打印摘要或 JSON
```

`docs/schema/identity-manifest.schema.json` 是封闭 Schema：固定 15 个身份、33 个格式、4 个层级、2 项证据能力、3 个适配器、3 个观测阶段和 6 个不可比较类别；身份数组按 kind 固定顺序，适配器数组固定顺序和六位能力；摘要字段使用严格结尾的 SHA-256 模式。`docs/schema/identity-compat.schema.json` 约束兼容性报告：`compatible` 必须三个不兼容计数全为零，`incompatible` 至少一个计数非零；`added` 行的参考侧字段为 `null`，`removed` 行的当前侧字段为 `null`，未变化行两侧 ID 必须存在；格式行只记 `added` / `removed`，适配器行在 `capability-changed` 时必须列出至少一个 `<能力位>=<旧值>-><新值>`。

## 9 不变量

1. 身份摘要只从权威来源复制或由固定描述文本重算；清单不成为第二个定义点。
2. `metering-layout-v1` 与真实插桩追加块一致；布局改动必须同时更新描述文本、从测试和文档三处。
3. `status` 原样携带；`defined-unsupported` 与 `evaluating` 不得被清单改写成支持或可签发收据。
4. 清单不包含运行期模块摘要、证书或收据；每次运行的证据仍由对应报告与证书绑定。
5. `manifest_sha256` 覆盖规范文本而非 JSON 字节；重排 JSON 不改变摘要。
6. 适配器能力必须与 `capabilities` 命令逐字段一致，集成检查在漂移时报失败。
7. 参考向量必须能由自身规范文本重算摘要；不兼容变化必须让 `check-identity` 退出 3，不能降级为警告。
8. `docs/vectors/identity/identity-manifest-v1.json` 只随有意的身份变更更新；兼容检查不自动改写基线。

## 10 可重复检查

在仓库根执行：

```sh
moon test --target native src/identity
python3 script/identity_test.py \
  --cli _build/native/debug/build/cmd/liwenfuel/liwenfuel.exe
python3 script/identity_gate_action_test.py \
  --cli _build/native/debug/build/cmd/liwenfuel/liwenfuel.exe
python3 script/schema_check.py
```

当前实测：`src/identity` 单元测试 17/17（`wasm`、`wasm-gc`、`js`、`native` 四后端）；`script/identity_test.py` 33/33，覆盖摘要重算、确定性、`-o` 一致、参数拒绝、9 个身份种类、状态、跨命令身份、固定向量兼容、摘要/状态漂移拒绝、身份/格式/适配器新增放行、身份/格式/适配器删除与适配器能力位变化拒绝、格式 `purpose` 忽略、重复格式/适配器 ID 拒绝、不可重算向量与畸形输入拒绝；`script/identity_gate_action_test.py` 37/37，覆盖兼容/不兼容向量、摘要漂移、畸形/不支持向量、缺失文件、无 `check-identity` 的 CLI 与复合步骤接线；`script/schema_check.py` 65 项，含 `identity-manifest`、`identity-compat` 与 `capabilities` 适配器逐字段比对。完整 Gate 的 4e 阶段运行 `identity_test.py` 与 `identity_gate_action_test.py`，并把结果写入 `docs/evidence/identity_test.txt` 与 `docs/evidence/identity_gate_action_test.txt`，失败即阻断。

## 11 边界

清单只汇总已有身份与契约，不实现规范治理：变更、弃用、旧版本验证与外部工具兼容规则尚未发布。它不校验证书或收据，不替代 `proof-gate`，也不把 LFS-1 声明为其他工具必须采用的公共标准。GC 与 Component 的支持状态仍由各自 Profile 与命令决定。Action 的 `identity-vector` 门禁要求 CLI 提供 `check-identity`；公开 `0.4.0` 已包含该命令，默认安装路径可直接使用。
