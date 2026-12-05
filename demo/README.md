# 五个评审演示

`script/demo.sh` 依次运行 01–05；任一演示失败即以非零退出码停止。完整 Gate 将
输出写入 `docs/evidence/demos.txt`。下表中的数字是固定输入的预期，不是跨环境的
性能承诺。

| 演示 | 输入 | 操作步骤 | 预期结果 | 限制 |
| --- | --- | --- | --- | --- |
| `01-instrument-verify.sh` | `examples/add.wasm`，导出 `run` | `bound` → `instrument` → `verify --original` → V8 `run` | `Bounded(3)`；`original-bound` 验证通过；返回 3，燃料 3 | 单函数、无循环的固定夹具；验证共享解码器与成本语义，不能代替外部差分；无 Node 时执行步明确记为未执行 |
| `02-tamper-detect.sh` | `add.wasm` 与 `fill.wasm` 的真实插桩模块 | 生成五类字节篡改，逐个 `verify --original` | 删除计量点 `VF-201`；动态 Helper `VF-205`；业务指令 `VF-301`；规则摘要 `VF-401`；Fuel 初值 `VF-105`；均退出 3 | 生成器依赖固定夹具字节模式；模板变化时失败，不静默替换案例；不宣称覆盖所有攻击面 |
| `03-conditional-bound.sh` | `fill.wasm`，参数 `n0 in [0,1024]` | 生成条件上界 → 插桩 → 预算 142 执行 → 预算 141 执行前拒绝 | `14 + ceil_div(n0,8)`；1024 时上界 142；预算 142 完成，141 退出 20 | 只覆盖已实现的 `memory.fill` 条件成本；不证明任意参数或任意动态指令；无 Node 时执行步记为未执行 |
| `04-multiruntime.sh` | `tests/lab_vectors` 中相同模块、规则、输入和预算 | wasm5 进程适配器与 V8 同实例适配器分别执行并汇总 | 返回值可比较；新实例燃料、Trap 和账本按能力标 `not_comparable`，不进入通过率 | 仅覆盖实验室向量；进程适配器不能报告调用后余额；没有 wasm5 时只跑单运行时分级向量并明确未执行 |
| `05-ci-action.sh` | `examples/ci_action_demo` 的独立 MoonBit 库，导出 `add3` | 构建 → 候选 Action 审计，预算 7 与 6 各一次 | 7 通过；6 在决策阶段退出 1；每次使用独立 run 目录 | 项目内消费者夹具，不是外部团队采用记录；Action 引用已推送的候选提交，公开包用 `0.2.0` |

## 复现

```sh
export PATH="$PWD/_build/toolchain-content-test/bin:$PATH"
export LIWENFUEL_WASM5="$PWD/_build/wasm5/wasm5"
sh script/build_wasm5.sh
sh script/demo.sh
```

演示 2 的字节级生成器是 `demo/tamper_vectors.py`；演示 3 的确定性模块生成器是
`demo/gen_vectors.py`。两者都先验证诚实产物可通过，再检查篡改或不满足前提的路径被拒。

## 与规划的关系

- 演示 2 已在脚本内覆盖规划要求的五类篡改，不再只引用变异套件。
- 演示 5 使用不导入 LIWENFuel 的独立消费者布局；GitHub 工作流固定完整 Action
  提交，工具链安装器、版本锁和检查器随消费者夹具分发并与主树逐字节核对。
  真实外部运行、分支保护和处理决定仍需独立仓库证据。
- Studio 未纳入；五个核心演示不依赖 Studio。
