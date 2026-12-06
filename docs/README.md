# 文档索引

本目录是发布资产的入口，深度材料仍在 `doc/`（DOC-01…DOC-16）。

- [PRODUCT.md](PRODUCT.md) — 产品定位与能力边界
- [ARCHITECTURE.md](ARCHITECTURE.md) — 包结构、可信链路、不变量
- [SECURITY.md](SECURITY.md) — 信任模型与已覆盖威胁
- [LFS-1.md](LFS-1.md) — 计量规格（权威定义）
- [BENCHMARK.md](BENCHMARK.md) — 基准方法与复现
- [CONFORMANCE.md](CONFORMANCE.md) — C0–C4 与运行方式
- [LIA-0.1.md](LIA-0.1.md) — 互操作描述与参考适配器
- [PROOF-CARRYING.md](PROOF-CARRYING.md) — Coverage/Bound Proof 原型与检查器契约
- [CONTRACT-IDENTITY.md](CONTRACT-IDENTITY.md) — C0 规范化 WIT 契约身份
- [CANONICAL-ABI.md](CANONICAL-ABI.md) — C1–C4 Canonical ABI、边界检查、调用上下文与组件收据原型
- [FUTURE-CONTEXT.md](FUTURE-CONTEXT.md) — C5 Future 续体预算传播、宿主取消与释放原型（单独 Profile）
- [STREAM-CONTEXT.md](STREAM-CONTEXT.md) — C5 Stream 续体预算传播、宿主取消与释放原型（单独 Profile）
- [GC-PROFILE.md](GC-PROFILE.md) — Phase A 关闭 GC Profile 与 fail-closed 准入
- [GC-PHASE-B-BASELINE.md](GC-PHASE-B-BASELINE.md) — Phase B 校验基线：探针、差分与证据链冻结（历史，自 2026-12-05 起由 C1 取代）
- [GC-PHASE-C-BASELINE.md](GC-PHASE-C-BASELINE.md) — Phase C C1 分析准入基线：`gc-restricted-1`、四条转换指令与冻结身份（历史，自 2026-12-06 起由 C2 取代）
- [GC-PHASE-C2-BASELINE.md](GC-PHASE-C2-BASELINE.md) — Phase C C2 分析成本基线：`gc-cost-v1`、分析清单与静态计量计划（历史，自 2026-12-06 起由 C3 取代）
- [GC-PHASE-C3-BASELINE.md](GC-PHASE-C3-BASELINE.md) — Phase C C3 插桩基线：S-EAGER 静态预扣、`gc-metering-layout-v1`、逐字节擦除等价与独立复核（历史，自 2026-12-06 起由 C4 取代）
- [GC-PHASE-C4-BASELINE.md](GC-PHASE-C4-BASELINE.md) — Phase C C4 运行期差分基线：V8/wasm5 语义、账本、Trap 与不可比较项，直线型静态上界（历史，自 2026-12-06 起由 C5 取代）
- [GC-PHASE-C5-BASELINE.md](GC-PHASE-C5-BASELINE.md) — Phase C C5 调用图上界基线：`call-graph` 形状、加权可达成本、共享被调函数体与形状原因（历史，自 2026-12-06 起由 C6 取代）
- [GC-PHASE-C6-BASELINE.md](GC-PHASE-C6-BASELINE.md) — Phase C C6 分支上界基线：`branch-graph` 形状、`branch-upper-bound`、回边/间接调用/调用环的无上界判定（历史，自 2026-12-06 起由 C7 取代）
- [GC-PHASE-C7-BASELINE.md](GC-PHASE-C7-BASELINE.md) — Phase C C7 有界循环基线：规范递减循环的迭代次数与每轮成本相乘、嵌套相乘、不可界回边的 fail-closed 判定（历史，自 2026-12-07 起由 C8 取代）
- [GC-PHASE-C8-BASELINE.md](GC-PHASE-C8-BASELINE.md) — Phase C C8 循环族基线：i32/i64 递减与 i32/i64 常量上界递增循环、混合嵌套相乘与不可界形态的 fail-closed 判定（历史，自 2026-12-07 起由 C9 取代）
- [GC-PHASE-C9-BASELINE.md](GC-PHASE-C9-BASELINE.md) — Phase C C9 间接调用基线：可枚举 funcref 表的元素段目标加入无环调用图、`reachable-call-upper-bound`、不可枚举形态的 fail-closed 判定
- [MWCBS-PACK.md](MWCBS-PACK.md) — MWCBS 可验证语料包与离线重放
- [CORPUS-HISTORY.md](CORPUS-HISTORY.md) — 两份语料报告的逐案例差异、六类归档与环境矩阵
- [FAILURE-VECTORS.md](FAILURE-VECTORS.md) — 声明不支持向量的导出、摘要核对与重放状态
- [PERF-TREND.md](PERF-TREND.md) — 机器可读性能基线、报告带与两次采集的趋势比较
- [CALIBRATION-OBSERVATORY.md](CALIBRATION-OBSERVATORY.md) — Fuel/Wall 原始观测、比值与两次采集的趋势比较
- [TOOL-DIVERGENCE.md](TOOL-DIVERGENCE.md) — 同一向量上不同工具的准入观测与分歧分类
- [ROADMAP.md](ROADMAP.md) — 阶段完成度
- [REVIEW.md](REVIEW.md) — 评审入口
- [toolchain.md](toolchain.md) — 工具链、外部工具、内嵌执行器
- [schema/](schema/) — CLI JSON Schema 与版本说明
- [evidence/](evidence/) — 门禁证据与清单
- [adr/](adr/) — 架构决策记录
- [SOURCES.md](SOURCES.md) — 第三方来源与许可证
