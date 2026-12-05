# 架构

## 包结构

| 包 | 职责 |
| --- | --- |
| `src/wasm` | 自有 decoder、LEB128、模块结构与指令表 |
| `src/cost` | `cost-v1` 成本表、规则摘要（`rule_id` / `rule_sha256`） |
| `src/plan` | 分段、计量点、最坏路径上界 |
| `src/instrument` | 模块改写、计量片段、原子写 |
| `src/verify` | 独立验证 V1–V4、擦除比较、证书校验 |
| `src/cert` | 严格收据、SHA-256、ABI 常量 |
| `src/symbolic` | 条件成本表达式、约束求值与符号化形态 |
| `src/proof` | Coverage Proof v1 与 Bound Proof v1 的生成、解析和独立检查；两个检查器都用第二解码器构造分析输入；检查器含独立第二解码器、第二成本表、第二编码器、第二覆盖扫描器，以及独立的第二形态分析器与第二表达式/约束/参数域实现 |
| `src/contract` | C0 WIT 契约描述的严格校验与稳定身份 |
| `src/engine` | V8 同实例与 wasm5 进程适配器 |
| `src/lab` | 跨运行时可比较性判定与分级矩阵 |
| `cmd/liwenfuel` | CLI；native-only |

## 可信链路

1. `instrument` 读取原模块，生成插桩模块和收据；收据绑定原始/擦除后摘要、
   规则摘要、ABI 版本与 `start_fuel`。
2. `verify` 不调用 `plan`/`instrument` 的判定结果，独立重算分段与扣费；
   给定原模块时逐指令比较擦除后的函数体。
3. `run` 在执行前把模块写入本次调用独占的暂存目录，并把 SHA-256 交给执行器复核，
   避免“验证 A、执行 B”。
4. `lint`/门禁：`script/check-deps.sh` 约束依赖方向，`script/check.sh` 汇总四后端
   测试、黄金摘要、变异、语料、外部验证器和证据清单。

## 不变量

- 不新增 Wasm import；ABI 只使用导出函数与内部全局。
- 原始模块与插桩模块的导出语义一致，计量片段不改变求值顺序。
- 验证器对不健全变异体拒绝，对等价变异体不误报（见变异目录 M01–M27）。

架构决策记录见 `docs/adr/`。
