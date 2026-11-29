# Wasm-GC 与 Component Model Feature Profiles

本文件落实近期规划 §4.7 的近期边界。为便于跟踪，将规划中的 Phase A/B/C 定义为：

- Phase A：Core Module 的受限 Wasm-GC 子集。
- Phase B：Canonical ABI 生成物中的 Core 指令计量。
- Phase C：Component 容器、WIT Contract 与跨组件 invocation 预算。

这是阶段命名，不表示实现已经发生。状态分为四类：**支持**、**不支持**、**已验证**、**未验证**。“已验证拒绝”只证明 fail-closed 行为正确，不表示该特性已受支持。

## 1 当前特性矩阵

| 特性 | 功能状态 | 验证状态 | 当前行为与证据 |
| --- | --- | --- | --- |
| LFS-1 Core Module 子集 | 支持 | 部分已验证 | 范围见 `docs/LFS-1.md` §4.10；四后端检查、官方套件、语料和外部 Validator 覆盖已执行部分 |
| Wasm-GC 指令前缀 `0xFB` | 不支持 | 已验证拒绝 | `src/wasm/roundtrip_test.mbt` 断言 `LF-E002`；`script/feature_profile_test.py` 覆盖公开 CLI |
| GC rec group、tag import | 不支持 | 已验证拒绝 | `src/wasm/roundtrip_test.mbt` 的 D09 用例 |
| Component 二进制容器 | 不支持 | 已验证拒绝 | 标准 Component header 在 `inspect`、`bound`、`instrument` 均返回退出码 2 与 `LF-E002 component model` |
| Canonical ABI glue 的普通 Core 指令 | 仅限现有 Core 子集 | 未验证 | 没有 WIT/ABI 端到端样例；不把“指令可能可计”写成“组件已支持” |
| WIT Contract 摘要与 invocation id | 不支持 | 未验证 | 无实现、无公开身份格式 |
| 跨组件 Invocation Budget Context | 不支持 | 未验证 | 无实现、无跨组件预算传播测试 |
| 组件级收据与独立验证 | 不支持 | 未验证 | `report-v1` 与 `audit-v1` 均不声明组件收据 |

Core 子集中的支持结论不等价于完整 WebAssembly 规范支持。SIMD、原子与线程、异常处理、多内存、memory64 和扩展常量表达式仍按 `docs/LFS-1.md` §4.10 拒绝。

## 2 Phase A：受限 Wasm-GC Core 子集

| 字段 | 内容 |
| --- | --- |
| 目标 | 只定义后续可实现的 GC Core 指令、类型和验证子集，不扩展 Component 容器 |
| 当前状态 | 不支持；所有已测 GC 入口 fail-closed |
| 已验证 | `0xFB` 指令前缀、rec group、tag import 返回 `LF-E002`，不退化为畸形输入 `LF-E001` |
| 未验证 | 未定义可支持的具体 GC 指令清单、类型合法性和独立 GC 验证器 |
| 晋级门槛 | 先给出封闭特性清单与正负向量，再实现解码、成本、插桩、原始模块绑定和外部差分；每层独立验收 |
| 成本身份 | 若未来扩展，必须重算并发布新的规则身份；不得静默改变 `cost-v1` |

## 3 Phase B：Canonical ABI 生成物计量

| 字段 | 内容 |
| --- | --- |
| 目标 | 计量 WIT 工具链生成的 lift/lower Core 指令，不另建组件成本货币 |
| 当前状态 | 仅现有 Core 子集可进入工具链；Canonical ABI 场景未验证 |
| 已验证 | 无 ABI 端到端证据 |
| 未验证 | `record`、`string`、`list`、`variant`、`result` 的 glue 覆盖、动态复制成本和循环边界 |
| 晋级门槛 | 固定 WIT 与生成工具版本，公开生成物原始摘要，完成构建、分析、插桩、验证、执行和外部参考计数 |
| 信任边界 | Host 内部分配、调度与等待时间不计入确定性燃料；生成的 Core 指令按实际 `cost-v1` 计费 |

## 4 Phase C：Component 与 invocation 预算

| 字段 | 内容 |
| --- | --- |
| 目标 | Component 边界只增加调用点和预算上下文，不重置预算 |
| 当前状态 | 不支持；Component header 返回 `LF-E002` |
| 已验证 | Component 不是 Core Module，公开 CLI 不会把它当普通模块继续处理 |
| 未验证 | WIT Contract 摘要、Canonical ABI 版本绑定、跨组件预算传播、组件收据独立重算 |
| 晋级门槛 | 先完成 Phase B，再实现 invocation 上下文；A→B 调用共享预算，耗尽在边界可观察且可分类 |
| 身份边界 | `rule_sha256` 仍只描述 Core 成本；contract 摘要与 ABI 版本使用另一组身份 |

## 5 DOC-16 技术评审结论

本文件已对照 `doc/DOC-16 组件层计量设计基线.md` 核对以下边界；这是代码侧技术评审，不记录外部批准或合作结论。

1. 计量层留在 Core 指令和 Canonical ABI glue，不把 WIT 类型变成第二套成本表。
2. 组件边界不重新给满预算；invocation 的剩余燃料必须沿调用传播。
3. `rule_sha256`、contract 摘要和 Canonical ABI 版本分层绑定，不修改当前 `cost-v1` 身份。
4. Host 函数内部工作、分配器物理内存、调度与等待时间不进入确定性燃料。
5. DOC-16 阶段 2 是 Canonical ABI 可运行证据的分水岭；当前未达到该阶段。阶段 3 的跨组件上下文和阶段 4 的组件收据均未实现。
6. 当前不解析 Component、WIT 或 Canonical ABI，不宣称支持 Wasm-GC 或 Component Model。

## 6 可重复检查

在仓库根执行：

```sh
python3 script/feature_profile_test.py \
  --cli _build/native/debug/build/cmd/liwenfuel/liwenfuel.exe
```

脚本使用临时目录，检查 Component 的 `inspect`、`bound`、`instrument`，GC 指令拒绝，以及 Core Module 未知版本仍为 `LF-E001` 的负例。完整 Gate 将结果写入 `docs/evidence/feature-profile.txt`；退出码非零时阻断 Gate。
