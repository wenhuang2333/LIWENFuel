# 示例

## add.wasm（手写 WAT）

`add.wat` 是源码，`add.wasm` 是已编译的 39 字节模块，导出一个
`run: () -> i32`，返回 3。

需要重新生成二进制时（WABT）：

```sh
wat2wasm add.wat -o add.wasm
```

插桩、验证和静态上界的完整命令见仓库根目录 `README.mbt.md` 的“快速开始”。

## moonbit_add（真实 MoonBit 工程）

`moonbit_add/` 是一个独立的 MoonBit 模块，`lib` 包以
`pkgtype(kind: "foreign_library")` 和 `#export_name("add3")` 直接产出
`lib.wasm`，不依赖 WASI。`moonbit_add/run.sh` 依次完成构建、分析、静态上界、
插桩、验证和在 V8 上执行，并断言返回值 6、实际燃料 7 等于静态上界。

```sh
sh examples/moonbit_add/run.sh
```

没有 `node` 时执行步骤会明确标为 `not executed`。

## moonbit_gc（真实 MoonBit wasm-gc 产物）

`moonbit_gc/` 构建真实 `wasm-gc` 模块。`run.sh` 展示关闭 Profile 的
`LF-E002` 拒绝、类型结构图与指令清单；`probe.wasm` 与 `corpus.wasm` 也在
`gc-restricted-2` 下用于成本、计划、插桩、擦除与运行期差分。

```sh
sh examples/moonbit_gc/run.sh
```

## facade_consumer（门面库消费模块）

`facade_consumer/` 是一个独立的 MoonBit 模块，只导入
`zhanshishan/liwenfuel/src/liwenfuel` 门面包，演示上界、默认插桩、独立验证与
身份清单读取。`moon.work` 把仓库根模块放进工作区，因此本地解析到 `0.5.0`
候选源码；发布后同一布局可改用 `moon add zhanshishan/liwenfuel@0.5.0`。

```sh
sh examples/facade_consumer/run.sh
```

## component（真实 MoonBit 组件）

`component/build.sh` 用 `moon build --target wasm-gc lib` 构建 `add3`，再经
`wasm-tools component embed` / `component new` 生成
`moonbit-add.component.wasm`。`component-inspect` 读取外层图，
`component-check` 比较两份组件并定位模块、连线、Canonical 选项或嵌套组件
的差异。

```sh
WASM_TOOLS=wasm-tools sh examples/component/build.sh
liwenfuel component-inspect examples/component/moonbit-add.component.wasm --json
liwenfuel component-check GOOD.wasm ACTUAL.wasm --json
```

## agent_sandbox_demo（LFS-2 AI Agent 插件沙箱演示）

`agent_sandbox_demo/` 包含两个合法插件（`text_transform`、`finance_nan`）和一个循环无上界插件（`malicious_bomb`），演示 `govern` → `bound --v2` → `verify --v2` → `run --engine v8` 与 `.github/workflows/sandbox-gate.yml` 工作流。

```sh
sh examples/agent_sandbox_demo/run_demo_ci.sh
```

## ci_action_demo（独立消费者 CI Action 夹具）

`ci_action_demo/` 是不导入 LIWENFuel 包的最小消费者仓库布局，用于验证 `.github/actions/liwenfuel-audit`（预算 7 通过、预算 6 阻断）。注意：它是项目内夹具，不是外部团队采用记录。

## four_backends（四后端逐位一致性探针）

`four_backends/hash_probe/` 在 `native`、`js`、`wasm-gc`、`wasm` 四个后端编译运行同一组治理/证书/见证/上界摘要，配合 `sh script/check_v2_four_backends.sh` 验证逐字节一致。

## lia（LIA 0.1 互操作适配器与向量）

`lia/` 提供 `lia_adapter.py`、`build_report.py`、`check_policy_vectors_v2.py` 以及公开向量 `public-vectors.json` 与 `policy-vectors-v2.json`。

## reference_checker（零依赖 Python 独立检查器）

`reference_checker/receipt_check.py` 仅使用 Python 标准库验证 `gc-receipt-v1`、`cert-v2` 与 `admit-v2` 的身份、摘要、算术与封印（不重放字节码或 V8 执行）。
