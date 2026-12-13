# 评审演示（含 30 秒汇总演示与七个分项演示）

- **30 秒四幕汇总演示**：`sh demo/00-killer-30s.sh`（默认串行跑完“符号上界精准拒收 → 五类字节篡改瞬杀 → 真实 MoonBit `wasm-gc` `Map` 业务程序计量 + 独立 Python 收据复核 → Component 一字节篡改定位”，实测执行 < 0.5 秒）。
- **七个分项演示**：`script/demo.sh` 依次运行 01–07；任一演示失败即以非零退出码停止。完整 Gate 将输出写入 `docs/evidence/demos.txt`。下表中的数字是固定输入的预期，不是跨环境的性能承诺。

| 演示 | 输入 | 操作步骤 | 预期结果 | 限制 |
| --- | --- | --- | --- | --- |
| `00-killer-30s.sh` | `fill.wasm`、`add.wasm`、`business_map.wasm`、`moonbit-add.component.wasm` | 1) 符号上界 142/141 准入 2) 五类篡改拦截 3) 真实 GC `Map` 计量 + 独立 Python 验算 4) Component 篡改定位 | 4 幕全绿退出 0（~0.35s） | 需 `node` 与 `python3`；仅代表演示用例路径 |
| `01-instrument-verify.sh` | `examples/add.wasm`，导出 `run` | `bound` → `instrument` → `verify --original` → V8 `run` | `Bounded(3)`；`original-bound` 验证通过；返回 3，燃料 3 | 单函数、无循环的固定夹具；验证共享解码器与成本语义，不能代替外部差分；无 Node 时执行步明确记为未执行 |
| `02-tamper-detect.sh` | `add.wasm` 与 `fill.wasm` 的真实插桩模块 | 生成五类字节篡改，逐个 `verify --original` | 删除计量点 `VF-201`；动态 Helper `VF-205`；业务指令 `VF-301`；规则摘要 `VF-401`；Fuel 初值 `VF-105`；均退出 3 | 生成器依赖固定夹具字节模式；模板变化时失败，不静默替换案例；不宣称覆盖所有攻击面 |
| `03-conditional-bound.sh` | `fill.wasm`，参数 `n0 in [0,1024]` | 生成条件上界 → 插桩 → 预算 142 执行 → 预算 141 执行前拒绝 | `14 + ceil_div(n0,8)`；1024 时上界 142；预算 142 完成，141 退出 20 | 只覆盖已实现的 `memory.fill` 条件成本；不证明任意参数或任意动态指令；无 Node 时执行步记为未执行 |
| `04-multiruntime.sh` | `tests/lab_vectors` 中相同模块、规则、输入和预算 | wasm5 进程适配器与 V8 同实例适配器分别执行并汇总 | 返回值可比较；新实例燃料、Trap 和账本按能力标 `not_comparable`，不进入通过率 | 仅覆盖实验室向量；进程适配器不能报告调用后余额；没有 wasm5 时只跑单运行时分级向量并明确未执行 |
| `05-ci-action.sh` | `examples/ci_action_demo` 的独立 MoonBit 库，导出 `add3` | 构建 → 候选 Action 审计，预算 7 与 6 各一次 | 7 通过；6 在决策阶段退出 1；每次使用独立 run 目录 | 项目内消费者夹具，不是外部团队采用记录；Action 引用已推送的候选提交，公开包用 `0.4.0` |
| `06-gc-bound-receipt.sh` | `demo/gen_vectors.py` 生成的 `gc_array.wasm`（直线型）、`gc_branch.wasm`（无环分支）、`gc_call.wasm`（无环直接调用）与 `loop.wasm` | `gc-bound` → `gc-instrument` → `gc-check-instrument` → 预算 9/8、5 与 9 的 `gc-run` → `gc-run --receipt` → `gc-check-receipt` | 直线型上界 9；无环分支上界 5；无环调用上界 9，均按上界完成；预算 8 为 `expected-difference`；循环夹具 `control-flow` 无上界；收据 `verified` | 只覆盖无循环、无运行期长度站点的导出（含无环直接调用图）；间接/导入调用与递归仍无上界 |
| `07-component-graph.sh` | `examples/component/moonbit-add.component.wasm` 与翻转一个字节的副本 | `component-inspect` → 相同组件 `component-check` → 改写内层模块后 `component-check` | 相同退出 0（`identical`）；改写退出 3，差异指向 `core_modules[0].sha256` | 不执行 Canonical ABI；预算重置等运行期语义不在图比较范围 |

## 复现

```sh
export PATH="$PWD/_build/toolchain-content-test/bin:$PATH"
export LIWENFUEL_WASM5="$PWD/_build/wasm5/wasm5"
sh script/build_wasm5.sh
sh script/demo.sh
```

演示 2 的字节级生成器是 `demo/tamper_vectors.py`；演示 3 与演示 6 的确定性模块生成器是
`demo/gen_vectors.py`；演示 7 的字节改写器是 `demo/tamper_component.py`。它们都先验证诚实产物可通过，再检查篡改或不满足前提的路径被拒。

## 与规划的关系

- 演示 2 已在脚本内覆盖规划要求的五类篡改，不再只引用变异套件。
- 演示 5 使用不导入 LIWENFuel 的独立消费者布局；GitHub 工作流固定完整 Action
  提交，工具链安装器、版本锁和检查器随消费者夹具分发并与主树逐字节核对。
  真实外部运行、分支保护和处理决定仍需独立仓库证据。
- Studio 未纳入；七个核心演示不依赖 Studio。
