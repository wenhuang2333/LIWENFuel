# ADR-011 引擎经适配器抽象，子进程执行

状态：采纳        日期：2026-11-23

## 背景

需要在一个真实引擎上做差分与边界测试（T5、T6）。wasm5 能否作为库在测试里
调用，取决于其公开 API 能否跨包使用。

## 决策

引擎通过 `ProcessEngine` 适配器抽象，经 `LIWENFUEL_WASM5` 指定的 wasm5 CLI
子进程执行。这是 DOC-05 允许的“库或子进程”两种形态中的子进程形态。

## 备选方案与否决理由

- **直接以库方式调用 wasm5**：其 `Instance` 等类型是 `internal` 包的别名，
  跨模块导入被“internal visibility”规则拒绝，无法在本项目中作为库使用。
- **硬依赖某个特定引擎**：跨引擎一致性本就需要多适配器。

## 后果

- 收益：不绑定内部 API；引擎不可用时测试自动 skip。
- 代价：子进程有启动开销；需要目标引擎的 CLI。

## 验证方式

`tests/integration/engine_test.mbt`：设置 `LIWENFUEL_WASM5` 时运行 T5/T6；
未设置时打印 skipped。

## AI 参与说明

AI 先尝试库方式（被 internal 规则否决），后改为子进程适配器。
