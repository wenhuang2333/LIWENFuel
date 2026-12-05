# Proof-Carrying Metering（可携带计量证明原型）

本文件对应远期规划 §4.2「第三方验证与可携带证明」与 §4.3「证明格式与检查器契约」。当前实现两个命题：

- **Coverage Proof v1**：给定原始模块、插桩模块、Cost Model 和 Feature Profile，检查器从实际字节重建覆盖见证，确认应收费的指令在执行前已计费。
- **Bound Proof v1**：给定原始模块，检查器重算符号化成本形态，核对声明的表达式、参数域、倒计时循环证明与算术求值。条件上界的前提由宿主在执行前强制，证明本身不代替这一步。

这是研究原型，不是稳定版能力声明。它只覆盖当前 `core-mvp.1` 的 Core Module 子集；Wasm-GC 与 Component Model 未实现。Coverage 与 Bound 检查器的分析已改为独立第二实现；Bound 的表达式解析、约束解析、参数域准备和成本计算也不再调用生成器的 `src/symbolic` 或 `@cost`。两个检查器都用独立第二解码器构造分析输入：第二解码器保留类型、导入、函数、全局、起始、透传和自定义节，Bound 直接消费它，Coverage 的第二扫描与擦除以它为准，另用共享解码结果做逐节交叉核对。Coverage 的擦除摘要与擦除结构比对再由独立第二编码器重新编码，不依赖共享编码器。两个检查器的制品摘要、擦除摘要、表达式/约束摘要和 `proof_sha256` 重算都由独立第二 SHA-256 完成，不调用 `@cert.sha256_hex`。第二解码失败或核对不一致时返回 `unknown-format`。

## 1 命令

```sh
# Coverage：先插桩并验证，再生成证明
liwenfuel instrument original.wasm -o metered.wasm
liwenfuel prove original.wasm metered.wasm -o coverage.json
liwenfuel check-proof coverage.json original.wasm metered.wasm

# Bound：分析器不发明参数域，表达式用到的参数必须有 --param
liwenfuel prove-bound original.wasm --export run --param 0:0:8 -o bound.json
liwenfuel check-bound-proof bound.json original.wasm

# CI 策略准入：证明必须命中显式策略
liwenfuel proof-gate policy.json coverage.json original.wasm metered.wasm --json
liwenfuel proof-gate bound-policy.json bound.json original.wasm --json
```

`prove` 要求 `verify --original` 达到 `original-bound`；验证失败、缺少 `liwenfuel.cert` 或规则身份不符时拒绝生成证明。`prove-bound` 在无法给出上界、导出缺失、参数没有约束或域求值溢出时拒绝生成证明。

两个检查命令共用退出码：

| 退出码 | 结果 | 含义 |
| --- | --- | --- |
| 0 | `verified` | 证明通过全部检查 |
| 3 | `counterexample` | 证明是反例；输出 `counterexample.code` 和定位 |
| 6 | `unknown-format` | schema、命题、格式、分析规则不被检查器支持，或第二解码器与共享解码器不一致；未证明 |
| 7 | `resource-limit` | 超过证明大小或函数见证上限；未证明 |
| 2 | `malformed` | 证明不是合法 JSON，或字段缺失、类型错误、未知字段 |
| 1 | 用法错误 | 命令行参数不完整 |

只有退出码 0 能满足“要求证明”的策略；未知格式和资源不足不能伪装成通过。

## 2 Coverage Proof v1

`coverage-v1` 的顶层字段固定为：

| 字段 | 内容 |
| --- | --- |
| `schema_version` | `liwenfuel-proof-v1` |
| `proposition` | `coverage` |
| `format` | `coverage-v1` |
| `artifact` | 原始模块、插桩模块、擦除结果、规则与 Profile 身份 |
| `witness` | 逐函数覆盖见证与总计 |
| `checker` | 分析规则、共享可信计算基声明与解析器/整数运算/宿主假设 |
| `proof_sha256` | 不含本字段的规范编码摘要 |

`artifact` 绑定：

- `cost_model_id`、`rule_id`、`rule_sha256`、`ruleset_sha256`；
- `support_profile`、`support_profile_sha256`、`abi_version`、`abi_sha256`；
- `enforcement`、`policy`、`emit`；
- `original_sha256`、`metered_sha256`、`erased_sha256`。

`witness.functions` 每项包含 `func`、`erased_instructions`、`segments`、`charges`、`charge_total`、`max_segment_cost`、`dynamic_calls`、`dynamic_sites`、`segments_sha256`、`charges_sha256`、`dynamic_sha256`。函数按索引升序排列；删去任意一项都会在检查阶段被发现，删去首项或打乱顺序则在解析阶段被拒绝。

见证摘要由生成端与检查端各自重算（生成端使用验证器平铺扫描，检查端使用第二扫描器），规范编码为：

- 分段行：`start:length:cost:loop:entry:call\n`；
- 扣费行：`pos:amount:check\n`；
- 动态辅助调用：`call:pos:target\n`；
- 动态成本指令：`site:pos:opcode\n`。

`loop`、`entry`、`check` 只取 `0` 或 `1`；行序即扫描顺序。

`proof_sha256` 是 `artifact`、`witness` 和 `checker` 的规范 JSON（不含自身）的 SHA-256。它绑定内容，但不是签名，不证明发布者身份。

## 3 Bound Proof v1

`bound-v1` 的顶层字段固定为：

| 字段 | 内容 |
| --- | --- |
| `schema_version` | `liwenfuel-proof-v1` |
| `proposition` | `bound` |
| `format` | `bound-v1` |
| `artifact` | 原始模块、规则、Profile 与 ABI 身份；不含插桩件 |
| `claim` | 导出、表达式、约束、参数域、循环证明 |
| `checker` | 分析规则、共享可信计算基声明与解析器/整数运算/宿主假设 |
| `proof_sha256` | 不含本字段的规范编码摘要 |

`claim` 字段：

- `export`：被分析的导出名。
- `bound_type`：`conditional` 或 `unconditional`。
- `expression`、`expression_hash`：规范表达式及其 SHA-256。
- `constraints`、`constraint_hash`：每行 `n<idx> in [<lo>, <hi>]` 的规范文本及其 SHA-256。
- `verification_level`：`conditional-bound` 或 `unconditional-bound`。
- `precondition_enforced`：固定为 `false`；宿主必须按参数域拒绝越界调用，证明本身不执行前置条件。
- `parameters`：每个驱动成本的参数一项，含 `index`、`wasm_type`、`bit_width`、`interpretation`、`minimum`、`maximum`。当前只接受无符号 i32。
- `loop_proofs`：每个可证明循环一项，含 `rule`、`func`、`offset`、`counter_param`、`step`、`max_iterations`、`max_over_domain`、`zero_check_cost`、`iteration_cost`。
- `calls`：从导出可达的每个直接调用点一项，含 `func`、`offset`、`target`。删去、改目标或改偏移都会与模块字节冲突。

无条件声明不携带约束和参数；条件声明要求表达式用到的每个参数都有区间，缺一项就拒绝生成。循环证明当前只识别 `i32-u32-countdown-v1`：先检查计数器为零，再对无符号 i32 参数减一，循环体为固定成本的直线代码。`max_iterations` 是参数表达式，`max_over_domain` 是它在声明域上界的取值。

`proof_sha256` 的计算范围与 Coverage Proof 相同，均为不含自身字段的规范 JSON。

## 4 检查器检查项

Coverage：

| 检查 | 内容 | 失败码 |
| --- | --- | --- |
| PB-101 | 证明声明的原始/插桩字节摘要与实际输入一致；两个模块的共享解码结果均与第二解码器逐节一致（类型、导入、函数、全局、起始、透传、代码和自定义节），否则 `unknown-format` | `PR-101` / `PF-004` |
| PB-102 | 独立验证通过且达到 `original-bound` | `PR-102` |
| PB-103 | 验证器与第二扫描器重算的擦除摘要一致；第二扫描器把擦除后的指令与局部变量逐条对回原模块（忽略字节偏移）；擦除摘要最终与证明声明一致 | `PR-103` |
| PB-104 | 收据与本地规则身份（cost-v1、`core-mvp.1`、ABI、策略）一致 | `PR-104` |
| PB-105 | 逐函数覆盖见证与总计由第二扫描器重算一致；第二扫描器另行检查每段起点足额扣费、动态点与辅助调用一一对应、无游离记录，以及入口、分支目标和循环体都落在已扣费的分段上 | `PR-105` |
| PB-106 | `proof_sha256` 与规范编码一致 | `PR-106` |

Bound：

| 检查 | 内容 | 失败码 |
| --- | --- | --- |
| PB-201 | 声明的原始模块摘要与输入一致；第二解码器能从字节构造分析所需模块，否则 `unknown-format` | `PR-201` / `PF-004` |
| PB-202 | 表达式由第二解析器解析、按第二规范编码重写后与声明一致、摘要匹配，且等于从字节由第二分析器独立重算的形态 | `PR-202` |
| PB-203 | 约束文本由第二解析器解析、第二规范编码与摘要匹配；参数域由第二实现独立准备并与声明逐项一致，且域非空、在 u32 内 | `PR-203` |
| PB-204 | 循环证明数量、偏移、计数器、迭代表达式与域内最大值逐项一致；第二分析器重识别仍是倒计时循环；可达直接调用点列表由第二可达扫描重算并逐项一致 | `PR-204` |
| PB-205 | 表达式与迭代上限在域最大值处可无溢出求值 | `PR-205` |
| PB-206 | `proof_sha256` 与规范编码一致 | `PR-206` |
| 前置检查 | 导出存在且规则/Profile/ABI 身份与本地 cost-v1 一致 | `PR-207` |
| 分析边界 | 第二分析器无法重算形态、循环或实参代换时，结果为 `unknown-format`，不降级为通过或反例 | `PF-004` |

解析阶段先核对 `checker.assumptions`：三组列表必须与检查器的固定集合逐项相等。任一标识被改写、增删或重排都按 `unknown-format`（`PF-001`）拒绝；缺少假设块、改名或出现空项按畸形（`PF-003`）拒绝。该检查发生在 `proof_sha256` 比对之前，因此被篡改的假设不会先被摘要差异掩盖。

反例输出带 `func` 和具体字段差异。Bound 检查先定位字段差异（表达式、参数域、循环证明），再检查整个对象摘要，避免只报“摘要不符”。

## 5 CI 策略准入

`proof-gate` 落实远期规划 §6.2 的版本与证明门禁：CI 不再只看“有没有证明文件”，而是显式声明本轮要求的命题、证明格式和规则身份。策略文件是 `proof-gate-policy-v1`，固定字段为：

| 字段 | 内容 |
| --- | --- |
| `schema_version` | `proof-gate-policy-v1` |
| `proposition` | `coverage` 或 `bound` |
| `accepted_formats` | 可接受的证明格式列表，不能为空或重复 |
| `required_identities` | 必须与证明 `artifact` 逐项相等的身份 |

`required_identities` 的公共字段为 `cost_model_id`、`rule_id`、`rule_sha256`、`ruleset_sha256`、`support_profile`、`support_profile_sha256`、`abi_version`、`abi_sha256`；Coverage 策略另需 `enforcement`、`policy`、`emit`，Bound 策略不接受这三个字段。字段集合按命题封闭，多一个或少一个都按畸形策略拒绝。

门禁检查项：

| 检查 | 内容 |
| --- | --- |
| PG-401 | 证明可解析，且格式在 `accepted_formats` 内 |
| PG-402 | 证明包里的独立检查器返回 `verified` |
| PG-403 | 证明声明的身份与策略要求逐项一致 |

只有三项全部通过才输出 `admitted`（退出码 0）。反例、未知格式、资源不足、身份漂移和策略格式不匹配都输出 `rejected`；对应退出码沿用检查器语义：3 拒绝、2 畸形、6 未知格式、7 资源上限。报告 `proof-gate-report-v1` 回显 `policy_sha256`、`proof_sha256`、三项门禁检查、独立检查器已通过的 `proof_checks`、检查器 `assumptions` 和逐字段 `mismatches`；解析失败时 `proof_checks` 为空、`format` 与 `artifact` 为 `null`，假设集合仍按命题固定。策略摘要绑定策略文件的原始字节，换行或空白改动都会得到不同摘要。

策略文件不是证明，也不扩大证明的命题。`proof-gate` 调用 `check-proof` / `check-bound-proof` 同一个独立检查器；它不重算覆盖或上界，只在检查器已确认证明有效后做策略比较。CI 应把 `required_identities` 固定到发布时登记的规则、Profile 与 ABI 身份，而不是在运行时从被检查的证明里回填。当前策略不绑定 Runtime Adapter 能力、观测阶段或发布签名；这些需要各自的证据，不能由证明通过替代。

审计 Action 的 `proof` 与 `proof-policy` 输入把同一策略接入 CI：预算审计通过后，Action 从本次 run 目录读取 `module.metered.wasm`，调用 `proof-gate` 并写成 `proof-gate.json`。覆盖证明因此必须绑定 Action 本次插桩的同一制品；策略或证明不匹配时步骤失败，证明报告仍作为独立 artifact 上传。该步骤是可选的，两个输入都未提供时 Action 行为不变。所选 CLI 必须包含 `proof-gate`；公开 `0.2.0` 尚未包含该命令，因此当前需用 `cli-path` 指向包含该命令的候选构建，默认安装路径会 fail-closed。

CI 还可以在工作流层显式写出本轮要求的 Profile、规则、证明格式和证明等级，而不只依赖策略文件：

| Action 输入 | `proof_gate.sh` 参数 | 准入后核对 |
| --- | --- | --- |
| `required-profile` | `--require-profile` | 报告的 `artifact.support_profile` 必须相等 |
| `required-rule` | `--require-rule` | 报告的 `artifact.rule_id` 必须相等；写成 `<rule_id>:<rule_sha256>` 时摘要也必须相等 |
| `required-proof-format` | `--require-proof-format` | 报告的 `format` 必须相等，如 `coverage-v1`、`bound-v1` |
| `required-verification-level` | `--require-verification-level` | Coverage 报告按 PB-102 记为 `original-bound`；Bound 报告取已检查证明的 `claim.verification_level`，即 `conditional-bound` 或 `unconditional-bound` |

这些输入是策略之外的独立要求：`proof-gate` 先按策略判定 `admitted`，包装脚本再逐项核对显式要求，任一不等即退出 2 并保留 `proof-gate.json` 供诊断，Action 把 `proof-decision` 记为 `rejected`。输入格式非法（规则不是 16 位十六进制或 16 位加 64 位摘要、证明等级不是三个准入等级之一）同样退出 2。只写显式要求而不提供 `proof` 与 `proof-policy` 时步骤失败，不会把要求当成新的证明来源。

## 6 信任边界

- Coverage 生成器使用 `verify` 的平铺扫描器；检查器改用 `src/proof/second_coverage.mbt` 的第二扫描器，自行识别片段、维护死区、擦除并重新切分。分析前，`src/proof/second_decode.mbt` 的第二解码器独立读取全部结构节，逐项核对共享解码器的类型、导入、函数、全局、起始、透传、自定义节以及函数体、局部变量、指令偏移、操作码和立即数；Coverage 的第二扫描、擦除摘要和擦除结构比对直接消费第二解码结果构造的模块。分段成本由 `src/proof/second_cost.mbt` 的第二成本表重算，不调用 `CostModel::cost_of`、`segment_cost` 或 `dynamic_cost`。擦除摘要与擦除结构比对由 `src/proof/second_encode.mbt` 的第二编码器重新编码，它有自己的 uleb/sleb、指令、函数体和整模块编码，不调用 `@wasm.encode_instr`、`@wasm.encode_func_body`、`@wasm.encode_module` 或 `@wasm.encode_uleb32`。所有摘要由 `src/proof/second_sha256.mbt` 的第二 SHA-256 重算，不调用 `@cert.sha256`、`@cert.sha256_hex` 或 `@cert.digest_hex`。`checker.shared_tcb` 记为 `wasm-decoder`、`cost-v1`、`verify`、`verify-scan`、`second-decode-v1`、`second-cost-v1`、`second-encode-v1`、`second-sha256-v1`、`second-coverage-v1`。PB-102 仍调用 `@verify.verify`，共享解码结果仍用于 PB-101 交叉核对与证书提取，因此共享解码器与验证器在可信计算基内；共享编码器不再参与 Coverage 检查。
- Coverage 检查器不依赖插桩计划或 `instrument` 包；它从实际字节重建擦除结果和分段/扣费见证，用第二解码结果构造原模块并把擦除后的函数体逐条对回原函数体，并独立检查每段起点的扣费金额、动态点/辅助调用的配对，以及入口、分支目标与循环体是否都落在已扣费分段。
- Bound 生成器使用 `src/symbolic` 的符号化形态分析；Bound 检查器改用 `src/proof/second_shape.mbt` 的第二分析器，它有自己的表达式类型、倒计时识别、实参代换与求值，不调用 `src/symbolic` 的形态分析、循环识别或求值；可达直接调用点也由第二分析器的队列式扫描重算，而不是复用生成器的 DFS。表达式解析、规范文本、摘要、参数提取与参数域准备由 `src/proof/second_expr.mbt` 独立实现，也不调用 `@symbolic.parse_expr`、`Expr::to_canonical`、`Expr::sha256`、`expr_params`、`constraints_canonical`、`constraints_sha256` 或 `prepare_bound_domain`。Bound 检查器不调用 `@wasm.decode_module`；`src/proof/second_decode.mbt` 直接从原始字节构造分析所需模块视图，它有自己的 LEB128、指令长度、立即数解码和节遍历，不调用 `@wasm.decode_module`、`@wasm.Reader` 或 `@wasm.OpIndex`。静态成本、分段成本、导入调用权重和动态成本公式由 `src/proof/second_cost.mbt` 独立实现，第二分析器不再调用 `@cost.CostModel`。摘要重算也由 `src/proof/second_sha256.mbt` 完成，不调用 `@cert.sha256_hex`。`checker.shared_tcb` 记为 `cost-v1`、`second-decode-v1`、`second-cost-v1`、`second-shape-v1`、`second-expr-v1`、`second-sha256-v1`；`cost-v1` 仍用于证明声明的规则身份核对。
- 第二分析器覆盖范围窄于生成器：直接调用、单计数器倒计时循环、参数或常数尺寸的动态成本；间接调用、引用值条件分支（`br_on_null` / `br_on_non_null`）、无法识别的循环或无法代换的实参返回 `unknown-format` / `PF-004`。Coverage 仍调用 `@verify.verify`，共享解码结果仍用于 PB-101 交叉核对与证书提取；成本数值仍来自同一份 cost-v1 规范，第二实现只降低查表与公式代码的共模风险，不能发现规范本身的数值错误。这些是 Coverage 的残余风险。Coverage 与 Bound 的分析路径都不再消费共享解码器。第二解码器无法解析的 Core 子集返回 `unknown-format`，不降级为通过或反例。
- 假设记录按远期规划 §4.3 分为解析器、整数运算和宿主三类，生成端与检查端使用同一组固定标识。解析器组为 `core-binary-decoder-v1`（Core 二进制解码）、`strict-uleb128-width`（LEB128 宽度受限，超宽编码拒绝）、`cert-custom-section-only`（规则身份只来自 `liwenfuel.cert` 自定义节，其它自定义节不带计量语义）、`no-signature-verification`（`proof_sha256` 是内容摘要，不是签名）。Coverage 的整数运算组为 `u32-count-domain`（计数与索引按 u32）和 `machine-integer-witness`（见证计数使用检查器的机器整数，受模块与证明大小上限约束）；Bound 的整数运算组为 `u32-count-domain`、`i64-expression-evaluation`（表达式与迭代求值使用 64 位有符号整数）和 `overflow-rejected`（溢出按未知格式拒绝，不回绕）。Coverage 的宿主组为 `budget-set-before-invoke`、`no-fuel-reset-mid-invocation`、`discard-instance-after-trap`；Bound 的宿主组为 `budget-set-before-invoke`、`no-fuel-reset-mid-invocation`、`parameter-domain-enforced`（条件上界要求宿主在调用前拒绝越界参数，`claim.precondition_enforced` 固定为 `false`）。`check-proof` / `check-bound-proof` 结果对象的 `assumptions` 字段回显本次检查使用的集合，未知格式、资源不足和畸形结果也带该字段，因此验证结果自身说明检查器接受证明时依赖了什么。
- 证明不覆盖宿主执行、Wasm-GC、Component Model 或发布签名。

## 7 可重复检查

```sh
python3 -B script/proof_test.py \
  --cli _build/native/debug/build/cmd/liwenfuel/liwenfuel.exe
python3 -B script/proof_gate_test.py \
  --cli _build/native/debug/build/cmd/liwenfuel/liwenfuel.exe
python3 -B script/proof_gate_action_test.py \
  --cli _build/native/debug/build/cmd/liwenfuel/liwenfuel.exe
python3 -B script/proof_vector_test.py \
  --cli _build/native/debug/build/cmd/liwenfuel/liwenfuel.exe
```

`proof_gate_test.py` 用同一份 Coverage 与 Bound 证明派生策略，覆盖准入、重复运行、报告文件、规则/Profile 身份漂移、格式漂移、证明摘要篡改、原件错换、命题错配、畸形证明、畸形策略、未知策略 schema、缺少身份字段和缺少插桩模块，并核对准入报告回显的独立检查项与假设集合；当前 51 项通过。`proof_gate_action_test.py` 直接执行 Action 的 `proof_gate.sh` 与复合步骤的 shell 块：覆盖/Bound 准入、从 audit summary 取 run 目录内的插桩模块、策略漂移、篡改证明、缺少输入、缺少 `proof-gate` 的 CLI、显式 Profile/规则/格式/等级要求的匹配与拒绝，以及 Action 输入/步骤接线；当前 106 项通过，含符号链接 audit summary 拒绝、显式要求缺少证明输入和空要求值拒绝。`proof_vector_test.py` 只读复放 `docs/vectors/proof/vector-pack-v1.json` 的 8 个案例，逐项核对退出码、结果、失败前已通过的检查项、反例码、证明摘要、检查器假设集合与模块 SHA-256；当前 290 项断言通过（verified 2、counterexample 4、unknown-format 2）。`src/gate` 的 7 项单测另覆盖策略解析、策略摘要绑定、字段集合封闭和非法策略值。完整 Gate 的 4e 阶段会运行 proof、proof vectors、cost baseline、contract、C1 ABI、C2 边界、proof-gate、proof Action、C3 调用上下文、C4 组件收据、C5 Future 续体、C5 Stream 续体与 Phase A GC 准入契约脚本，失败即阻断。

脚本自建单函数、双函数、循环、if/else 死区、memory.grow/memory.copy 动态点和 i32 参数倒计时模块，执行插桩、验证、生成证明和检查；Coverage 的正例同时校验第二扫描器与生成器扫描结果逐字段一致，且擦除后的函数体逐条等于原模块。负例覆盖 Coverage 的函数见证篡改、删去见证、擦除摘要篡改、规则身份篡改、原始模块错配、错换插桩模块、删去动态扣费辅助调用与错误种类替换（独立扫描 `VF-205`、`prove` 拒绝生成、制品绑定 `PR-101`、回填插桩摘要后独立验证仍以 `PR-102` 拒绝）、证明摘要篡改、未知 schema、畸形 JSON 和资源上限；Bound 覆盖表达式与独立推导不符、表达式摘要篡改、参数上界放宽、约束摘要篡改、非规范约束文本、循环迭代数篡改、删去调用见证、原始模块错配、证明摘要篡改、导出缺失、未知格式、资源上限和缺少参数域时拒绝生成；Coverage 与 Bound 还各覆盖假设标识改写（`unknown-format` / `PF-001`）和假设块缺失（`malformed`），另覆盖无参数的无条件常数证明和两级直接调用链。当前 45 项通过。MoonBit 单元测试 67 项另覆盖生成、序列化、解析、反例定位、调用见证、拒绝未验证模块，假设集合随证明写入并改变 `proof_sha256`、改写标识按 `ProofUnsupported` 拒绝、空标识与改名假设块按 `ProofMalformed` 拒绝、Bound 整数运算标识改写被拒绝，第二分析器的倒计时形态、上限/下取整求值、间接调用与动态操作数拒绝、两级调用链的队列式可达扫描，第二表达式解析器与生成器在规范文本/摘要/参数提取上的一致性和减法求值拒绝，第二约束解析/规范化/摘要与生成器一致，第二参数域准备与生成器逐项一致，第二解码器对简单模块和多类立即数指令的逐项一致、对立即数差异的定位、对共享操作码表全部操作码及其立即数种类的逐项一致、对含导入/表/内存/全局/起始/数据/自定义节的完整模块逐节一致，以及对导入、全局、起始、透传或自定义节单字段篡改的定位，对不支持前缀的拒绝，第二成本表对 cost-v1 每个操作码的静态/分段成本和采样动态成本逐项一致及动态公式边界值，第二编码器对共享操作码表全部操作码、LEB128 正负边界值和含全部结构节的完整模块与共享编码器字节级一致，第二解码结果构造的模块视图在指令偏移、操作码和立即数上与解码结果一致，擦除结构比较的相等/不等两种输入，以及覆盖见证中缺扣费段、缺辅助调用、未扣费入口和未覆盖分支目标的拒绝（其中结构与表达式相关项为白盒测试）。
