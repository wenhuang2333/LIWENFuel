# Component 外层图读取

`liwenfuel component-inspect <component.wasm> [--json]` 读取 Component Model
二进制的第 13 版、layer 1 外层结构，输出 `component-graph-v1`。它回答五个问题：

- 组件内有哪些 Core Module，各自的偏移、字节数与 SHA-256；
- 哪些 Core Instance 由哪个 Core Module 实例化，实例化实参有多少；
- 哪些 Alias 把 Core 导出接进组件作用域，来源实例和导出名是什么；
- 哪些 Canonical Function 以 `lift` / `lower` 绑定 Core 函数，字符串编码、
  memory、realloc、post-return 等选项是什么；
- 组件导出哪些名字，分别指向哪个函数/模块/实例。

## 真实制品

`examples/component/moonbit-add.component.wasm` 由真实 MoonBit `wasm-gc`
产物包装而来：

```sh
WASM_TOOLS=wasm-tools sh examples/component/build.sh
```

构建步骤是 `moon build --target wasm-gc lib` 后执行
`wasm-tools component embed` 与 `component new`。当前制品 499 字节，sha256
`ed5c0ffff64f988480f77fc1b5af497548f45161ce2f1ee4956d104dc1425447`。

```sh
liwenfuel component-inspect examples/component/moonbit-add.component.wasm --json
```

输出中的关键项：

| 字段 | 当前值 |
| --- | --- |
| `sections` | `core-module, core-instance, type, alias, canon, export, custom, custom` |
| `core_modules[0]` | offset 11、319 字节、独立 SHA-256 |
| `core_instances[0]` | `instantiate`，module 0，0 个实参 |
| `aliases[0]` | `core-export`，`func`，实例 0，名字 `add3` |
| `canons[0]` | `lift`，Core 函数 0，类型 0，无选项 |
| `exports[0]` | `add3`，`func`，canon 0 |

同一制品由外部工具交叉校验：`wasm-tools validate --features all` 接受；
wasmoon 0.22.0 输出 `component validated ok`，并执行
`--invoke add3 --arg 1 --arg 2 --arg 3` 返回 `[6]`。

## 图比较

`component-check <expected.wasm> <actual.wasm>` 分别读取两份组件图，输出
`component-graph-diff-v1`。`status` 为 `identical` 或 `changed`，差异逐条写成
`字段路径: 期望值 -> 实际值`，可直接定位到边界：

| 反例 | 差异路径 |
| --- | --- |
| 替换内层 Core Module | `core_modules[i].sha256`、`core_modules[i].bytes` |
| 改写 Core Instance 连线或 Alias | `core_instances[i].module_index`、`aliases[i].name` |
| 修改字符串编码选项 | `canons[i].options`（`utf8` / `utf16` / `compact-utf16`） |
| 删除 `post-return` | `canons[i].options`（例如 `utf8 post-return=1 -> utf8`） |
| 替换嵌套组件字节 | `nested_component_digests[i]`、`nested_components` |

图相同时退出 0，有差异退出 3，输入畸形退出 2。`--json -o FILE` 原子写出完整
差异报告；Schema 见 `docs/schema/component-graph-diff.schema.json`。

§3.4 的五类反例里，替换内层模块、改写连线、改字符串编码和删 `post-return` 由
组件图直接定位；嵌套重置预算属于执行语义，图比较只回答“结构是否与期望一致”，
由 C3 `run-context` 在调用边界检出：单元测试
`rejects a boundary that resets the budget` 构造内层入口余额高于边界余额，
CT-301 判失败并把报告 `claim` 置为 `none`。两条路径分别覆盖结构与运行期，
组件图不据此宣称运行期预算传播已纳入。

`script/component_check_test.py` 用独立构造的组件字节复放以上路径：1 个相同
对照与 6 个变异案例，共 21 项断言全部通过。

## 校验边界

`parse_component_graph` 在以下情况 fail-closed：

- 头部不是 component 版本 13 / layer 1；
- 段长度越过文件末尾、段解析后有剩余字节、未知段 id；
- Core Instance 引用不存在的 Core Module；
- Alias 引用不存在的 Core Instance；
- 重复的组件导出名；
- 重复的字符串编码选项、未知的 Canonical 选项、非同步 `lift` / `lower`；
- `lift` / `lower` 以外的 Canonical Function 种类。

它不执行 Canonical ABI，不解析 Type 段的函数签名，不校验 Core Module 内部的
函数索引，也不递归解析嵌套组件（只计数并记录嵌套字节摘要）。因此 `component-inspect` 证明的是
“外层图和选项被读到并自洽”，不是“组件可执行”或“内层 Core 模块已通过
LIWENFuel 准入”。组件收据仍按 `component-receipt-v1` 独立绑定契约、ABI 与两套
Core 收据，尚未消费这份图。
