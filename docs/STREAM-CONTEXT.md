# C5 Stream 续体预算传播（实验原型）

本文件对应远期规划 §3.3 的 C5，按 DOC-16 的异步扩展单独发布 Profile，是 `docs/FUTURE-CONTEXT.md` 的 Stream 对应物。一次 `stream-context-v1` 作业让外层 `start` 和若干内层 `poll` 共享同一个初始预算：每次进入内层时，宿主写入上一帧的结算余额；待定轮询之后的等待只作为宿主事件记录，不计燃料；每次轮询按 `cost-v1` 计费。作业可声明宿主在第 K 个待定轮询后取消续体，并在终止后释放一次；取消与释放同样不计燃料。这是单流宿主原型，不是 Component Model 异步支持声明。

## 1 命令

```sh
liwenfuel run-stream job.json --json
liwenfuel run-stream job.json -o report.json
```

退出码：

| 退出码 | 结果 | 含义 |
| --- | --- | --- |
| 0 | `completed` | 流关闭（最后一次轮询返回 2），全部 SV 检查通过 |
| 0 | `cancelled` | 宿主在请求的待定轮询处取消，全部 SV 检查通过 |
| 20 | `exhausted` | start 或某次 poll 耗尽预算 |
| 21 | `trapped` | guest trap；按终止帧归入 start 或 poll |
| 22 | `unclassified_trap` | `__lf_status` 既非 0 也非 1 |
| 3 | 拒绝 | 账本完整但 SV 检查失败，`claim` 为 `none` |
| 4 | `incomplete` / 验证失败 | 无终态读数、轮询上限到期、模块未通过验证或执行器失败 |
| 2 / 6 / 7 | `malformed` / `unknown-format` / `resource-limit` | 作业或模块输入错误 |
| 1 | 用法错误 | 命令行参数不完整 |

只有退出码 0 或 20/21/22 且全部 SV 检查通过时，报告才给出 `claim: total-consumption`。退出码 2/6/7 的 `--json` 输出是 `stream-context-error-v1` 错误对象；账本不完整时仍输出完整报告，`consumed`、`remaining`、`overrun`、`wait_fuel`、`items`、`closed`、`cancelled` 和 `released` 为 `null`。

## 2 作业

`stream-context-v1` 字段固定：

| 字段 | 内容 |
| --- | --- |
| `schema_version` | `stream-context-v1` |
| `budget` | 初始预算，十进制字符串或精确 JSON 整数 |
| `max_polls` | 可选轮询上限，默认 32，范围 1–128 |
| `cancel_after_pending` | 可选；在第 K 个待定轮询后由宿主取消，K 为 1 到 `max_polls` 的整数；`null` 或省略表示不取消 |
| `release` | 可选布尔；终止后是否释放一次。`cancel_after_pending` 存在时必须为 `true` |
| `outer` | `{module, original?, start}` |
| `inner` | `{module, original?, poll}` |

模块路径相对作业文件解析。`original` 可选；提供时 CLI 要求 `original-bound`，否则只做结构验证。两个模块都必须导出 Canonical ABI 计量接口，外层必须导出 `start`，内层必须导出 `poll`。执行前还会核对模块里的函数导出；缺少任一导出即拒绝。

`poll` 返回 `0` 表示待定，返回 `1` 表示交付一项，返回 `2` 表示关闭；其他返回值拒绝执行。`start` 不接收参数，`poll` 也不接收参数，作业不声明 `resume`。

## 3 执行

执行器在同一 V8 进程内实例化两个模块：

1. 把作业预算写入外层，调用 `start`；结算后的非负余额写入内层。
2. 每次轮询从内层当前余额开始；轮询结束后把结算余额同时写回外层和内层。
3. 返回 `0` 时递增待定轮询计数。若作业声明 `cancel_after_pending: K` 且这是第 K 个待定轮询，记录一条 `cancel` 事件并停止，不再轮询；否则记录一条 `host-wait`，余额不变，轮询序号递增，继续轮询。
4. 返回 `1` 时计一项，余额不变，轮询序号递增，继续轮询。
5. 返回 `2` 时停止，流关闭；这是正常的关闭终态。宿主取消是另一条正常终态。
6. 任一帧耗尽或 trap 时立即停止，后续帧不再执行。轮询次数达到 `max_polls` 仍未关闭或取消时执行器失败，报告为 `incomplete`。
7. 作业声明 `release: true` 且执行有终态时，在最后一帧之后记录一条 `release` 事件并释放内层实例；释放只发生一次，不计燃料。

等待、取消与释放都不计燃料。每次轮询都是独立调用，由插桩模块按 `cost-v1` 先扣费再执行；没有边界重新给满预算。取消由宿主发起，guest 没有独立的取消导出；释放是宿主丢弃续体句柄，不调用 guest。

## 4 报告

`stream-context-report-v1` 绑定：

- 作业原始字节摘要、初始预算和 `max_polls`；
- 外层与内层模块摘要、原模块摘要（提供时）、验证等级和两个导出名；
- 每帧的入口余额、原始出口余额、结算余额、消耗、状态、类别、轮询结果和归属；
- 每条宿主等待的位置和计费（必须为 0）；
- 每条取消/释放事件的位置、种类和计费（必须为 0）；
- 已交付项数 `items`、是否关闭 `closed`、是否取消 `cancelled` 和是否释放 `released`；
- `context_id` 与 `continuation_id`。

帧角色与归属：

| 角色 | 归属 | 作用 |
| --- | --- | --- |
| `start` | 外层模块 | 启动流，入口等于作业预算 |
| `poll` | 内层模块 | 轮询流，返回 `0`、`1` 或 `2`；序号从 0 递增 |

检查项：

| 检查 | 内容 |
| --- | --- |
| SV-601 | `start` 入口等于作业预算；每次轮询入口等于上一帧结算余额；边界和等待都不重置预算 |
| SV-602 | 每帧都有终态余额、状态和与类别一致的 trap/耗尽读数；只有最后一帧可以终止；完成的轮询必须有 `poll_result`，终止的轮询必须没有 |
| SV-603 | 恰好一个 `start` 且在最前；轮询序号连续；恰好一个返回 2 的关闭轮询且在最后；终止帧之后不得有轮询；每帧模块摘要和导出名匹配其归属 |
| SV-604 | 外层 `start` 消耗加全部轮询消耗等于上下文总消耗；每帧只计一次；`overrun` 单列 |
| SV-605 | 每个未被取消的待定轮询之后恰好一条 `host-wait`；每条等待计费为 0；交付项和关闭轮询之后没有等待；`wait_fuel` 为 0 |
| SV-606 | 取消至多一次；作业未请求时不得出现；请求后第 K 个待定轮询必须是最后一帧，取消事件附着在该帧且计费为 0；流提前终止时不得记录取消 |
| SV-607 | `release: true` 时恰好一条释放事件，附着在最后一帧且计费为 0；未请求时不得出现；释放只发生一次 |

耗尽时原始出口余额可能为负，报告把负值记为 `exit_balance`，把 `max(-exit, 0)` 记为 `overrun`，结算余额取 0。`consumed` 只计实际持有的余额；`overrun` 单列，不重复计入总消耗。`items` 是 `poll_result` 为 1 的完成轮询数；`closed` 只在类别为 `completed` 时为 `true`，取消终态为 `false`。`cancelled` 只在类别为 `cancelled` 时为 `true`；`released` 表示报告中恰好一条释放事件。

`context_id` 绑定作业、模块摘要、预算、导出名和轮询上限：

```text
SHA-256("stream-context-v1\n" + job_sha256 + "\n" + outer_sha256 + "\n" +
        budget + "\n" + start_export + "\n" + inner_sha256 + "\n" +
        poll_export + "\n" + max_polls)
```

`continuation_id` 绑定本次流的唯一归属：

```text
SHA-256("stream-continuation-v1\n" + context_id + "\n" + inner_sha256 + "\n" +
        poll_export + "\n" + start_export)
```

两个 id 都对相同输入稳定；预算、模块、导出、轮询上限或生命周期字段（经由 `job_sha256`）变化会改变 `context_id`，内层模块或轮询导出变化也会改变 `continuation_id`。它们是身份绑定，不是签名或证明。

## 5 边界

- 单流、单层：一次作业只有一个内层 Stream 模块；多流和续体迁移不在原型内。Future 续体见 `docs/FUTURE-CONTEXT.md`，两者都支持宿主按待定轮询计数发起取消并在终帧释放。
- 取消是宿主按作业声明的待定轮询计数发起的；guest 内部发起取消、取消信号携带原因、释放后的句柄复用与跨实例迁移不在原型内。
- 等待只记录位置和 0 计费；宿主调度、队列和计时器成本仍归 Runtime/Host，不进入确定性燃料。
- 不做流状态跨实例迁移或持久化；每次执行重新实例化两个模块，预算由作业重新给出。
- 模块必须通过结构验证；`original-bound` 只在提供原模块时成立。原型不证明每次轮询的逐指令扣费都落在声明的分段上。
- 不解析 Component 或 WIT；不重建组件图，也不把 `stream-context-report-v1` 当作组件级收据。C4 收据见 `docs/CANONICAL-ABI.md` §6。

## 6 可重复检查

```sh
moon test --target native -p zhanshishan/liwenfuel/src/stream
python3 -B script/stream_context_test.py \
  --cli _build/native/debug/build/cmd/liwenfuel/liwenfuel.exe
```

MoonBit 单测覆盖作业与执行读数解析、预算链、帧关闭、轮询结果、唯一关闭、终止后轮询、等待计费、取消因果与位置、释放唯一性、账本不完整、上下文/续体 id 和规范 JSON，共 30 项。集成脚本构建带可变计数器的内层轮询模块，按 `0,1,0,1,2` 脚本覆盖完成、精确预算、关闭轮询耗尽、首轮耗尽、第二轮回零、start 耗尽、零预算、立即关闭、两阶段 trap、轮询上限、非法轮询结果、原件绑定、绝对路径、子目录作业、确定性输出、取消后停止、提前关闭不取消、释放一次和生命周期错误路径，共 68 项；三种 Schema 另由 `script/schema_check.py` 校验（含一个 `cancelled` 报告用例）。
