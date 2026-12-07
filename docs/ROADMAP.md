# 路线图状态

依据 `doc/LIWENFuel_近期规划.md`，本轮（2026-11-29）完成情况：

| 工作包 | 状态 | 证据 |
| --- | --- | --- |
| 工具链迁移与锁定 | 完成：二进制与 core 摘要锁定，安装后精确核对 moon、moonc、moonrun；复用安装时核对逐文件内容清单；CI 与消费者 Action 使用同一安装脚本 | `script/toolchain.lock`、`script/install_moonbit.sh`、`docs/evidence/toolchain-lock.txt`、`docs/evidence/cli-identity.txt` |
| 唯一源码身份与发布 | 完成：候选源码已提交并推送到远端 `main`，`v0.2.0` 标签指向受测源码提交，公开包与 CLI 回显一致；发布身份清单在身份不符时仍 fail-closed | `docs/RELEASE-INDEX.md`、`docs/evidence/release-identity.json`、`docs/evidence/consumer-install.json` |
| 证据清单 | 完成 `evidence-v1` 清单与 SHA-256 校验器；全深度遍历证据目录，复算 LIA/MWCBS 分母，并覆盖发布资产清单中目录外的资产 | `docs/evidence/evidence-manifest.json`、`script/evidence_manifest_test.py` |
| 外部验证器 | wasm-tools 1.263.0 与 WABT 1.0.42；原始模块、插桩模块与负例对照分开记录 | `docs/evidence/external-validator.txt` |
| 官方套件 | 98 个文件分为通过、拒绝、WAT 拒绝和无模块；失败与缺失单列 | `docs/evidence/spec-suite.txt` |
| Fuzz 分级 | PR、nightly、release 使用不同迭代预算；工作流固定工具链与第三方 Action | `docs/evidence/fuzz.txt`、`.github/workflows/` |
| 规模性能 | 1 MiB 合成模块、RSS 与漂移测量；仅作当次环境证据 | `docs/evidence/benchmark.md` |
| 第二执行环境 | 完成：CI 从锁定 wasm5 0.1.1 源码隔离构建测试引擎，使用项目锁定的 async 0.22.10；Gate 记录引擎二进制摘要并执行 smoke | `script/build_wasm5.sh`、`docs/evidence/wasm5-build.txt`、`docs/evidence/wasm5-engine.txt` |
| LFS-1 / JSON Schema | `report-v1` 与严格 `audit-v1`；CLI 契约逐命令校验，缺失位置统一为 `null`，进程级 `conform` 读数显式标记 `fresh_instance` | `docs/schema/`、`docs/evidence/schema-check.txt` |
| Wasm-GC / Component 边界 | 完成 GC Phase A、近期规划 Phase B（Canonical ABI）与 Component C0–C5 Feature Profile，以及 DOC-16 技术评审；GC Phase A 已发布关闭目录 `gc-restricted-0`、`gc-admit` fail-closed 准入、`gc-type-graph` 类型节结构图与 `gc-inventory` 指令清单，支持指令与类型均为空；GC Phase C C1–C42 依次冻结分析准入、成本模型、插桩布局、运行期差分、调用图、结构化分支、规范递减/递增循环族、可枚举间接调用目标上界、非单位常量步长与循环内直接调用的边权重、尾调用边与循环内可枚举间接调用的权重、导出函数 i32 参数的循环初值与递增上界、直接调用点实参向单 i32 参数被调函数的传播、入口直线段单次赋值 i32 局部作为循环初值与递增上界、同一已知局部作为直接调用实参、`local.tee` 写入的已知局部与 tee 表达式实参、多个已知实参按被调叶函数最大成本取保守上界、多值实参按逐候选最大成本穿过含调用的被调函数并继续向下游传播、至少一个且全部为 i32 参数的被调函数按逐参数已知元组传播、常量算术与 set/tee 栈窗口求值直接调用实参、i32 二元算术窗口（除法/取余/位运算/移位/循环移位）求值直接调用实参、已知不可变 i32 全局常量求值直接调用实参、已知不可变 i32 全局常量作为规范循环递减初值或递增上界、纯 i32 表达式窗口折叠规范循环初值与递增上界、i32 比较运算在直接调用实参窗口与循环初值/上界表达式窗口中折叠为已知 1（为假与 `i32.eqz` 保持未知）、已知不可变 i64 全局常量作为规范 i64 循环递减初值或递增上界、纯 i64 表达式窗口折叠规范 i64 循环初值与递增上界、入口直线段已知 i64 局部求值 i64 表达式窗口、i64 比较经 i32-to-i64 扩展折叠为已知 1、i32 叶子经 i64 扩展进入 i64 表达式窗口、i32 比较经扩展折叠为已知 1、i32 二元算术经扩展折叠、已知 i32 参数（`--arg` 或调用点传播）经扩展进入 i64 窗口、i64 循环移位 0x89/0x8A 按 64 位环绕折叠、已知 i64 参数（`--arg`，1..2^63-1）直接作为 i64 窗口的已知 i64 叶子（CLI 按导出签名给 i64 位置加 `i64:` 前缀）、`i64.extend8_s` 到 `i64.extend32_s` 有符号扩展按低 8/16/32 位折叠、直接调用点已知元组向全部为整型（i32 或 i64）参数的被调函数传播（类型化 i32/i64 实参窗口、混合 `(i32, i64)` 元组与根 i64 参数转发）、已知值域扩展到 0 与假比较/`eqz` 折叠为 0/1（0 参与比较、算术与元组传播，但 0 仍不是循环初值或上界）、i32/i64 表达式窗口内的非计数器局部 `local.set`/`local.tee` 写入与窗口内已知值重建（写入循环计数器、局部类型不符或读取窗口内未知值仍按 `loop-cycle` 拒绝）、入口直线段的多次局部写入（未知写入可由后续已知写入恢复，最后一次控制流之前的已知写入生效，控制流之后的写入与分支汇合保持未知）、首个 void `if`/`else` 两臂同值汇合作为已知值（两臂异值、首个循环及其之后的写入与嵌套分支保持未知）、无 `else` 的 void `if` 只在其 then 臂写入分支前相同已知值时合并与首个循环前的链式 void `if`/`else` 汇合（两臂异值、链中任一级不同、首个循环及其之后的写入与非链控制流保持未知），均不签发收据；Component 和 GC 均按 `LF-E002` 拒绝，不宣称支持 | `docs/GC-PROFILE.md`、`docs/FEATURE-PROFILES.md`、`docs/GC-PHASE-C33-BASELINE.md`、`docs/GC-PHASE-C34-BASELINE.md`、`docs/GC-PHASE-C35-BASELINE.md`、`docs/GC-PHASE-C36-BASELINE.md`、`docs/GC-PHASE-C37-BASELINE.md`、`docs/GC-PHASE-C38-BASELINE.md`、`docs/GC-PHASE-C39-BASELINE.md`、`docs/GC-PHASE-C40-BASELINE.md`、`docs/GC-PHASE-C41-BASELINE.md`、`docs/GC-PHASE-C42-BASELINE.md`、`docs/evidence/feature-profile.txt` |
| LIA 0.1 | 完成统一 Manifest、Cost Model Metadata、4 个向量族、7 个案例与 18 项回归；格式可解析、规则不同、语义未评估和燃料不可比较分别记录 | `docs/LIA-0.1.md`、`examples/lia/public-vectors.json`、`docs/evidence/lia-test.txt` |
| MWCBS 语料 | 原始 28 条中 25 ok + 3 固定不支持，新增 10 条中 9 ok + 1 固定拒绝；合计 38 条中 34 ok、4 固定不支持、0 regression，六维与运行时矩阵排除不可比项 | `docs/MWCBS.md`、`docs/evidence/corpus.json`、`docs/evidence/corpus.md` |
| MWCBS 历史比较 | 完成：`corpus_history.py` 按 `id` 比较两份 `mwcb-report-v1`，归档上游演进、尚未支持、验证回归、运行时差异、诊断修正与案例身份六类；`environment.differences` 另记平台、工具链、Node/V8/wasm5、CLI 与规则版本，不进入案例类别。0.2.0 到候选版 35 不变、3 变化（`unsupported=1`、`diagnostic-change=2`）及 2 项环境差异 | `docs/CORPUS-HISTORY.md`、`docs/evidence/corpus-history.json` |
| 可重放失败向量 | 完成：`failure_vector.py record` 从语料报告导出 4 个声明不支持向量（3 个 Wasm + 1 个 WAST 首模块），只引用相对路径与源/模块摘要；`replay` 核对摘要后运行 `inspect`，比较退出码与 `LF-E###`，五类状态分开；4/4 匹配，0 漂移/缺失/构建失败 | `docs/FAILURE-VECTORS.md`、`docs/vectors/failures/vector-pack-v1.json`、`docs/evidence/failure-vector-replay.json` |
| 性能基线与趋势 | 完成：`perf_baseline.py` 写出机器可读基线（环境/构建身份、7 模块 3 阶段 p50/p95、峰值 RSS、40 次长时漂移），`perf_trend.py` 按 10% 报告带比较并拒绝跨环境/跨构建的计时；两次同环境采集 42 项比较中 41 在带内、1 项小模块计时越界，0 增删 | `docs/PERF-TREND.md`、`docs/evidence/perf-baseline.json`、`docs/evidence/perf-trend.json` |
| 校准观测与趋势 | 完成：`calibrate.py --json` 写出 `calibration-observatory-v1`（11 个 workload 的 Fuel、原始时间样本、百分位、字节数、overhead 与每毫秒 Fuel 比值）；`calibration_trend.py` 按 10% 报告带比较两次观测，环境/运行时/规则/采样不一致时整体不可比；两次观测 33 项比较中 22 在带内、11 项变化（7 个 workload），Fuel 11/11 稳定，0 增删 | `docs/CALIBRATION-OBSERVATORY.md`、`docs/evidence/calibration-observatory.json`、`docs/evidence/calibration-trend.json` |
| 版本化发布资产 | 92 个文件形成带角色、字节数和 SHA-256 的清单；生成、校验与 10 项反例进入 Gate | `docs/evidence/release-assets.json`、`script/release_assets_test.py` |
| 真实 MoonBit 示例 | `add3` 完成构建、分析、插桩、验证与执行；返回值 6，燃料 7 等于静态上界 | `docs/evidence/moonbit-example.txt` |
| CI Action MVP | 本地复合 Action 契约通过：独立 run 目录、原始快照、完整报告、预算和 `original-bound`；审计后可选出证明、身份、版本回放与成本基线门禁，四类报告分文件归档；示例 pin 固定候选提交 `e53077f`（尚未推送），公开包版本 `0.2.0`；外部采用仍待完成 | `.github/actions/liwenfuel-audit/`、`examples/ci_action_demo/.github/workflows/audit.yml`、`docs/evidence/audit-contract.txt`、`docs/evidence/version_gate_action_test.txt`、`docs/evidence/cost_gate_action_test.txt` |
| 五个演示 | 01–05 可运行；输入、步骤、预期与限制见演示说明 | `demo/`、`docs/evidence/demos.txt` |
| Studio | 未启动；核心发布闭环完成前不纳入交付 | — |

## 当前测试分母

以 `docs/evidence/check-summary.md` 和对应原始日志为准：

- 集成测试：154 total，154 executed and passed，0 not executed；未执行项不进入通过分母。
- CLI JSON Schema：17 个用例通过，0 未执行；2 个尾随换行负例被拒绝；`run-report` 覆盖 V8 同实例与 wasm5 进程级形态。
- 消费者审计：本地 Action 契约与 `audit-v1` Schema 通过；示例 pin 指向已推送的候选提交，第三方工作流尚未验证。
- 特性边界：5 个公开 CLI 用例通过，覆盖 Component 的 inspect/bound/instrument、GC 拒绝和 Core 未知版本负例。
- GC 运行差分：`gc-run` 覆盖 `flat`/`call-graph`/`branch-graph`/`control-flow` 四种形状；C8 契约 153/153 项通过，i32/i64 递减与递增循环夹具扣费等于声明上界（三次迭代 6、混合嵌套 2×2 为 8），零上界与有符号比较保持 `loop-cycle` 与 `none`；C9 契约 118/118 项通过，可枚举 funcref 表的 `call_indirect` 目标集加入调用图后上界为 4 个目标成本之和（双目标 6、双站点 12），实际扣费只命中一个目标（2 与 6），被动段、表写入与导入目标保持无上界，循环内可枚举间接调用按迭代次数加权；C10 契约 168/168 项通过，步长二递减与递增按 `C/S` 与 `ceil(C/S)` 得 3 次迭代、扣费 6，循环内直接调用与嵌套循环按边权重得 12 与 16、被调循环得 12，入口直线段赋值一次的局部计数自 C14 起得上界 10 与扣费 10，不整除步长与零步长保持 `loop-cycle` 与 `none`；C11 契约 195/195 项通过，循环内可枚举间接调用按两次迭代得 8/16 与 12、双站点得 28/16，直接尾调用得调用图 4/4，循环内尾调用得加权上界 8 而实际扣费 4，可枚举 `return_call_indirect` 得上界 6 而扣费 2，循环内 `return_call_indirect`、被动目标与导入尾目标分别保持 `loop-cycle`、`indirect-call` 与 `import-call`，两个引擎都执行尾调用夹具；C12 契约 109/109 项通过，参数递减（实参 6、步长 2）与参数递增（实参 5、步长 2）都得上界 6 且扣费 6，一次迭代边界（实参 1、步长 1）得上界 2 且扣费 2，被写入的参数保持 `loop-cycle` 而实际扣费 14，C11 循环内可枚举间接调用回归上界 16、扣费 8，预算 1 得到 `expected-difference`；C13 契约 195/195 项通过，常量实参传给单 i32 参数被调函数后递减与递增都得上界 8、扣费 8，同值双调用点得上界 14、扣费 14，异值双调用点自 C17 起取最大叶函数成本得上界 14、扣费 12，导出目标保持 `loop-cycle`，双参数自 C19 起得上界 8、扣费 8，已知局部实参得上界 8，根参数转发得上界 8，尾调用得上界 6，被写入的调用方参数保持 `loop-cycle`；C14 契约 194/194 项通过，根函数入口直线段赋值的局部作为递减初值与递增上界都得上界 6 且扣费 6，根参数复制到局部后同样得上界 6，被调函数把传播参数复制到局部后递增与递减都得上界 8、扣费 8，局部两次写入自 C40 起按最后一次写入得上界 14、扣费 14，控制流后赋值与被写入参数复制保持 `loop-cycle`；C15 契约 183/183 项通过，根局部实参传给步长二被调函数得上界 8、扣费 8，根参数复制局部实参得上界 8，同值双调用点上界 14、扣费 14，异值局部自 C17 起取最大叶函数成本得上界 14、扣费 12，两次写入、控制流后赋值、零值局部与导出目标保持 `loop-cycle`，尾调用局部实参得上界 6，三函数局部复制链得上界 8、可达函数体 3；C16 契约 217/217 项通过，`local.tee` 常量实参与 tee 写入的入口直线段局部都得上界 8、扣费 8，链式 tee 得上界 8，同值双 tee 调用点上界 14、扣费 14，异值 tee 自 C17 起得上界 14、扣费 12，双写 tee 局部、控制流后 tee 与零值 tee 保持 `loop-cycle`，纯 tee 循环初值与根参数 tee 复制都得上界 6、扣费 6，尾调用 tee 得上界 6，导出 tee 目标保持 `loop-cycle`；C17 契约 174/174 项通过，两个与三个异值常量调用点分别得上界 14/26、扣费 12/20，递增被调、异值局部与异值 tee 都得保守上界 14、扣费 12，同值调用点保持上界 14、扣费 14，混合未知实参与非规范有符号循环保持 `loop-cycle`，含调用的被调函数自 C18 起得上界 14、扣费 12。 C18 契约 140/140 项通过，非叶被调、两层非叶链与递增叶函数都得上界 14、扣费 12，参数相关循环的非叶被调得上界 38、扣费 32，同值非叶调用点保持上界 14、扣费 14；C19 契约 162/162 项通过，异值双参数元组得上界 18、扣费 16，同值元组保持上界 14、扣费 14，入口直线段已知局部元组得上界 18、扣费 16，双参数中转函数得上界 14、扣费 12，双常量尾调用得上界 6、扣费 6，非相邻生产者自 C20 起得上界 8、扣费 8，混合未知元组保持 `loop-cycle`，i64 参数自 C37 起得上界 8、扣费 8；C20 契约 174/174 项通过，单参数与双参数算式实参得上界 8/10、扣费 8/10，`local.set` 窗口与 tee 窗口得上界 8、扣费 8，算式元组经双参数中转函数得上界 6、扣费 6，常量算式尾调用得上界 12、扣费 12，两次写入局部与零结果保持 `loop-cycle`，`i32.div_u` 自 C21 起得上界 4、扣费 4。C21 契约 191/191 项通过，位与/或/异或得上界 4/8/6、扣费 4/8/6，左移、掩码移位、右移与循环移位得上界 10/4/4/4、扣费 10/4/4/4，有符号除法与无符号取余的双参数元组得上界 4、扣费 4，两次写入除数与异或零结果保持 `loop-cycle`。C22 契约 106/106 项通过，单全局实参、双全局元组与全局加常量算术都得保守上界 8、扣费 8，可变全局与零值全局保持 `loop-cycle`。C23 契约 89/89 项通过，全局递减初值与全局递增上界都得保守上界 6、扣费 6，可变全局初值与零值全局上界保持 `loop-cycle`。C24 契约 123/123 项通过，全局加常量初值、全局除法上界与已知局部加上界都得保守上界 6、扣费 6，可变全局、零值全局与 tee 初值保持 `loop-cycle`。C25 契约 118/118 项通过，真相等/不等比较实参与被调函数都得保守上界 4、扣费 4，真大于比较的循环上界得上界 2、扣费 2，假比较与 `i32.eqz` 保持 `loop-cycle`。C26 契约 89/89 项通过，i64 全局递减初值与 i64 全局递增上界都得保守上界 6、扣费 6，可变 i64 全局与零值 i64 全局上界保持 `loop-cycle`。C27 契约 106/106 项通过，i64 全局加常量初值、i64 除法上界与 i64 左移上界都得保守上界 6、扣费 6，零值 i64 表达式上界与 `local.get` 初值保持 `loop-cycle`（`local.get` 自 C28 起得上界 6、扣费 6）。C28 契约 111/111 项通过，i64 局部递减初值、局部加常量上界与链式局部上界都得保守上界 6、扣费 6，两次写入自 C40 起按最后一次写入得上界 6、扣费 6，控制流之后赋值的局部保持 `loop-cycle`。C29 契约 116/116 项通过，真相等与真大于经扩展得上界 6 与扣费 6，真不等初值得上界 2 与扣费 2，假比较与 `i64.eqz` 经扩展保持 `loop-cycle`。C30 契约 116/116 项通过，i32 常量、入口 i32 局部与 i32 全局经扩展都得保守上界 6、扣费 6，i32 局部扩展初值得上界 6、扣费 6，零值 i32 常量扩展保持 `loop-cycle`。C31 契约 116/116 项通过，真 i32 相等与真大于经扩展得上界 6 与扣费 6，真不等初值得上界 2 与扣费 2，假比较与 `i32.eqz` 经扩展保持 `loop-cycle`。C32 契约 116/116 项通过，i32 加、无符号除法与左移经扩展得上界 6 与扣费 6，零差值与无符号取余零经扩展保持 `loop-cycle`。C33 契约 136/136 项通过，根 i32 参数与传播到被调函数的 i32 参数经扩展得上界 6 与扣费 6，参数算术得上界 8 与扣费 8，零值与写入参数保持 `loop-cycle`。C34 契约 106/106 项通过，i64 循环左移/右移经 64 位环绕得上界 6 与扣费 6，65 的移位量按低 6 位折叠，移入符号位的旋转保持 `loop-cycle`。C35 契约 128/128 项通过，根 i64 参数与混合 `run(i32, i64)` 签名的 i64 位置得上界 6 与扣费 6，参数算术得上界 8 与扣费 8，零值与写入参数保持 `loop-cycle`。C36 契约 118/118 项通过，`i64.extend8_s`/`i64.extend16_s`/`i64.extend32_s` 的小正操作数得上界 6 与扣费 6，低 8/16/32 位符号位置 1 的扩展保持 `loop-cycle`。C37 契约 146/146 项通过，常量 i64 实参、i64 递增上界、调用点 i64 算术、混合 `(i32, i64)` 元组与根 i64 参数转发都被直接调用点传播进被调函数，得上界 8 与扣费 8，写入的被调 i64 参数保持 `loop-cycle`，零值 i64 实参自 C38 起得上界 4、扣费 4。C38 契约 304/304 项通过，零中间与零值实参、假比较、`i32.eqz`/`i64.eqz`、零值第二槽位、零值局部、零值根参数、零值不可变全局与 i64 零值都得有界上界 4 或 6、扣费 4 或 6，0 直接作为循环上界、假比较上界、零全局上界与写入参数四个对照保持 `loop-cycle` 与 `none`，17 个夹具的 34 个模块与 `wasm-tools validate` 一致。C39 契约 142/142 项通过，i32/i64 初值窗口的 `local.set`/`local.get` 重建得上界 12 与扣费 12，`local.tee` 上界得上界 4 与扣费 4，写入未知但未读回得上界 20 与扣费 20，写入循环计数器与读取窗口内未知值两个对照保持 `loop-cycle` 与 `none`，7 个夹具的 14 个模块与 `wasm-tools validate` 一致。C40 契约 151/151 项通过，i32/i64 未知写入后的恢复与两次写入上界都得 4 或 8 的上界与扣费，最后一次写入未知与循环体内写入两个对照保持 `loop-cycle` 与 `none`，8 个夹具的 16 个模块与 `wasm-tools validate` 一致。C41 契约 151/151 项通过，void `if`/`else` 两臂同值汇合作为 i32 初值/i32 上界/i64 初值/i64 上界得 8/4/4/4 的上界与扣费，两臂异值与循环体内写入两个对照保持 `loop-cycle` 与 `none`，8 个夹具的 16 个模块与 `wasm-tools validate` 一致。C42 契约 151/151 项通过，无 `else` 与链式同值汇合作为 i32 初值/i32 链/i64 初值/i64 链得 8/8/4/4 的上界与扣费，无 `else` 异值、链式异值、i64 无 `else` 异值与 i64 链式异值四个对照实际扣费 4/8/2/4 并保持 `loop-cycle` 与 `none`，8 个夹具的 16 个模块与 `wasm-tools validate` 一致。
- 工具链：6 项通过，覆盖摘要格式、精确版本、内容清单缺失、已验证复用、篡改拒绝和非破坏性安装保护。
- LIA：18/18 回归通过，0 skipped；公开报告为 4 个向量族、7 个案例、7 个 Manifest，7 个均通过 Schema。
- MWCBS：报告器 9 项单测通过；38 条语料中 34 ok、4 declared-unsupported、0 regression。Binary Validation 分母 34；Control Flow、Resource Metering、Differential Testing 分母各 11，Trap Semantics 分母 2，Performance 分母 9。
- 发布资产：96 个文件摘要一致，10 项反例通过；发布身份 16 项测试通过；证据清单 12 项测试通过。
- 校准观测：11 个 workload、33 项比较，22 在带内、11 项变化（7 个 workload），Fuel 11/11 稳定、0 增删；趋势契约 61 项通过。
- 跨后端黄金摘要：wasm、wasm-gc、js、native 四个值相同。
- 公开数字以对应原始日志和最近一次完整 Gate 为准；候选树改动后，旧数字不得当作当次结果。环境跳过、不支持、失败和未执行分别列示。

## 发布状态

1. 历史公开 `0.1.1` 包 CLI 回显为 `liwenfuel 0.1.0`，Action 的精确版本检查拒绝它；`0.2.0` 包回显与包版本一致，公开注册表安装记录见 `docs/evidence/consumer-install.json`。
2. 候选源码已提交并推送到远端 `main`；发布标签 `v0.2.0` 指向本轮受测源码提交，Gate 证据差异单独提交，发布身份由 `script/release_identity.py --require-released` 校验。
3. 消费者示例 pin 固定在本地候选提交 `e53077fc59d1c4c2dbe5922d4d3e9ca4197211c9`；该提交尚未推送到远端，推送前示例工作流不能从远端解析 Action。

## 剩余阻断

1. 独立第三方仓库的真实工作流尚未执行；现有 Action 验收属于项目内消费者契约测试。
2. 分支保护设置与外部处理决定需要独立仓库证据。

## 下一步

1. 在干净候选提交上保存完整 Gate 结果，证据差异单独提交，发布标签指向受测源码提交。
2. 用 `docs/RELEASE-INDEX.md` 的命令校验发布身份，核对包版本、CLI 回显、自描述输出摘要和规则身份。
3. 获得授权后，把 `examples/ci_action_demo` 落到独立第三方仓库并保留真实工作流及处理决定。
4. Studio 仍为条件性功能，本轮未启动。
