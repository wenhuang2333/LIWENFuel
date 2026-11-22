# ADR-002 不新增 import，状态全局不导出，只导出三个函数

状态：采纳        日期：2026-11-23

## 背景

计量需要读写燃料与状态。候选做法：导入宿主扣费函数；导出可变全局；
或全部包进不导出的全局 + 导出读写函数。

## 决策

不新增任何 import；两个状态全局不导出；只导出 `__lf_fuel_get`、
`__lf_fuel_set`、`__lf_status` 三个函数。

## 备选方案与否决理由

- **导入宿主扣费函数**：新增 import 会让全部既有函数索引整体后移，
  破坏 INV-1 的追加式不变量，也让输出不再是“纯”模块。
- **导出可变全局**：并非所有引擎都支持导出可变全局；宿主通过函数读写
  的可移植性更好。

## 后果

- 收益：函数与全局索引空间前缀不变；输出在任何支持多值的引擎上可用。
- 代价：宿主需通过函数而非全局读写。

## 验证方式

`tests/instrument/instrument_test.mbt` 的“FR-05 no new imports and no new locals”
与“FR-05 instrument appends ABI without changing original indices”。

## AI 参与说明

AI 提出把状态做成导出全局；负责人按可移植性否决，改为导出函数。
