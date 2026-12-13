# 技术贡献报告

LIWENFuel 的技术主线是把 Wasm 资源计量从“相信插桩器”推进到“可绑定原始模块、
可独立复算、可跨运行时核对”。本报告只列出已经实现并由当次证据覆盖的贡献。

## H1：原始模块绑定的零信任验证

`instrument` 生成的证书绑定原始模块、擦除模块、成本规则、ABI 和起始燃料；
`verify` 不调用 `plan` 或 `instrument` 的判定，独立重切分、重算计费点并比较擦除后的
业务指令。验证等级明确区分 `structural`、`original-bound` 和 `conditional-bound`，
准入只接受 `original-bound` 且 `ok=true`。

稳定 `VF-xxx` 原因码覆盖缺失计量点、检查点错误、动态 Helper 不匹配、ABI 改变、擦除
差异、证书身份不符和 Fuel 初值不符。模块级位置在 JSON 中统一为 `null`，不再用负数
冒充函数偏移。五类字节级篡改在演示 2 中逐一拒绝；完整不健全变异目录见
`docs/evidence/check-summary.md` 与 `script/mutation.sh`。

共享 decoder、成本表和验证器仍是可信计算基；外部 Validator、官方套件与差分用于
发现共享实现错误，不能把“独立验证”写成“形式化证明”。

## H2：动态成本指令计费

`memory.grow` 与批量内存操作使用栈中性的多值透传辅助函数，在调用前后记录动态成本，
避免改变业务栈形状。条件分析为 `memory.fill` 生成 `14 + ceil_div(n0,8)`，并将参数
范围与表达式摘要绑定；`run --under-bound` 必须提供 `--original`，在执行前达到
`original-bound` 且 `ok=true`，再核对实参和预算，调用后复核实测消耗。

边界证据区分 eager / lazy、新实例 / 同实例、Fuel 通过 / 耗尽和 GuestTrap /
UnclassifiedTrap。wasm5 进程适配器不提供调用后余额，V8 同实例适配器提供；不可比较
观测明确标为 `not_comparable`，排除通过分母。

## H3：静态上界与检查布局

静态分析对受限 Core Wasm 子集给出可证明最坏燃料；循环、递归、间接调用和不支持
特性显式返回 Unbounded 或 `LF-E002`，不悄悄降级。规划器按控制流切分并放置计量点，
eager 提供精确基线，bounded-lazy 在检查布局与运行开销之间取舍。

函数粒度的进一步消除仍是后续工作，不把当前结果外推为任意 Wasm 的静态上界。
Component Model 由 `component-inspect` / `component-check` 读取并比较外层图，Wasm-GC 在 `gc-restricted-2` 下准入并统一计量 Core 与 GC 站点；两者均未达到稳定支持。真实 MoonBit `wasm-gc` 产物 `examples/moonbit_gc/probe.wasm` 实测 36 个 GC 站点与 129 个 Core 分段计费点，独立复查 36/36、129/129 且逐字节擦除回原模块；V8 上原模块与插桩模块都输出 `5`、`6`，插桩侧扣费 595，导出 `_start` 无静态上界。组件夹具 `examples/component/moonbit-add.component.wasm` 读出 1 个 Core 模块、1 个实例、1 个 `lift` 与 `add3` 导出，自比较为 `identical`。

## 工程与生态贡献

- **可复现工具链**：锁定 MoonBit 与 core 归档，复用安装时逐文件核对内容；CI 使用
  同一入口。wasm5 在隔离副本中固定兼容依赖，记录来源、构建输入和引擎摘要。
- **机器接口**：CLI 使用严格 `report-v1` Schema；Action 使用 `audit-v1`，每次审计
  独立 run 目录、原始模块快照和失败阶段。失败不暴露最终插桩模块。
- **互操作描述**：LIA 0.1 统一 Manifest 字段与 Cost Model Metadata，同时保留各工具
  自己的规则身份；格式可解析、规则一致、语义一致和数值可比较分别判定。
- **生态语料**：MWCBS 记录真实模块来源、版本、许可、摘要与 Feature Profile，并把
  六维测试和运行时能力矩阵分开。不可比较项不进入通过率。
- **消费者接入**：复合 Action 执行 Bound、Instrument、Verify，按显式预算阻断；独立
  消费者夹具不导入 LIWENFuel 包，可复制到其他 MoonBit 仓库。
- **发布溯源**：in-toto Statement v1 与 SLSA provenance v1 predicate 绑定 108 个发布
  资产、源码提交、Gate 退出码和工具链摘要；subject 摘要逐项从磁盘重算，OpenSSH
  Ed25519 分离签名与计量检查分开报告。契约测试 20/20，见 `docs/PROVENANCE.md`。

## 设计取舍

- 不新增 Wasm import，ABI 使用内部全局与导出函数：见 ADR-002。
- 自研 decoder 与 SHA-256 以控制格式和摘要口径：见 ADR-003、ADR-010。
- 验证器独立于规划器：见 ADR-008。
- 收据提供第二语言实现：`examples/reference_checker/receipt_check.py` 只按规范核对静态不变量，不导入 LIWENFuel；V8 重放仍由 `gc-check-receipt` 承担，两者不互相替代。
- wasm5 采用进程适配器，不用其 internal API：见 ADR-011。
- 不把 Fuel 当作 CPU 时间、内存或 I/O 的统一替代，也不在缺少共同环境时做绝对性能排名。

## 证据入口

`docs/evidence/check-summary.md` 汇总当次 Gate；`evidence-manifest.json` 绑定每个
证据文件；`docs/REPRODUCIBILITY.md` 给出从干净提交重建的步骤。公开包身份与发布提交
见 `docs/RELEASE-INDEX.md`；真实外部采用尚未完成，状态见 `docs/SUBMISSION.md`。
