# C5 Future 续体预算传播（实验原型）

本文件对应远期规划 §3.3 的 C5，按 DOC-16 的异步扩展要求单独发布 Profile。一次 `future-context-v1` 作业让外层 `start`、若干内层 `poll` 和一次外层 `resume` 共享同一个初始预算：每次进入下一实例时，宿主写入上一帧的结算余额；等待只作为宿主事件记录，不计燃料；轮询和恢复调用都按 `cost-v1` 计费。宿主可以在第 K 个待定轮询后取消续体，并在终帧后释放一次；两者都不计燃料。这是单续体宿主原型，不是 Component Model 异步支持声明。Stream 的对应原型见 `docs/STREAM-CONTEXT.md`。

## 1 命令

```sh
liwenfuel run-future job.json --json
liwenfuel run-future job.json -o report.json
```

退出码：

| 退出码 | 结果 | 含义 |
| --- | --- | --- |
| 0 | `completed` / `cancelled` | 续体完成或被宿主取消，全部 CV 检查通过 |
| 20 | `exhausted` | start、poll 或 resume 耗尽预算 |
| 21 | `trapped` | guest trap；按终止帧归入 start、poll 或 resume |
| 22 | `unclassified_trap` | `__lf_status` 既非 0 也非 1 |
| 3 | 拒绝 | 账本完整但 CV 检查失败，`claim` 为 `none` |
| 4 | `incomplete` / 验证失败 | 无终态读数、模块未通过验证或执行器失败 |
| 2 / 6 / 7 | `malformed` / `unknown-format` / `resource-limit` | 作业或模块输入错误 |
| 1 | 用法错误 | 命令行参数不完整 |

只有退出码 0 或 20/21/22 且全部 CV 检查通过时，报告才给出 `claim: total-consumption`。退出码 2/6/7 的 `--json` 输出是 `future-context-error-v1` 错误对象；账本不完整时仍输出完整报告，`consumed`、`remaining`、`overrun` 和 `wait_fuel` 为 `null`。

## 2 作业

`future-context-v1` 字段固定：

| 字段 | 内容 |
| --- | --- |
| `schema_version` | `future-context-v1` |
| `budget` | 初始预算，十进制字符串或精确 JSON 整数 |
| `max_polls` | 可选轮询上限，默认 16，范围 1–64 |
| `cancel_after_pending` | 可选，在第 K 个待定轮询后取消，范围 1–`max_polls` |
| `release` | 可选布尔；终帧后释放一次；设置 `cancel_after_pending` 时必须为 `true` |
| `outer` | `{module, original?, start, resume}` |
| `inner` | `{module, original?, poll}` |

模块路径相对作业文件解析。`original` 可选；提供时 CLI 要求 `original-bound`，否则只做结构验证。两个模块都必须导出 Canonical ABI 计量接口，外层必须导出 `start` 和 `resume`，内层必须导出 `poll`。执行前还会核对模块里的函数导出；缺少任一导出即拒绝。

`poll` 返回 `0` 表示待定，返回 `1` 表示就绪；其他返回值拒绝执行。`start` 不接收参数，`resume` 接收就绪值 `1`。作业不声明 `resume` 的额外参数，也不声明多层续体。

## 3 执行

执行器在同一 V8 进程内实例化两个模块：

1. 把作业预算写入外层，调用 `start`；结算后的非负余额写入内层。
2. 每次轮询从内层当前余额开始；轮询结束后把结算余额写回外层。返回 `0` 时记录一条 `host-wait`，余额不变，轮询序号递增；返回 `1` 时停止轮询。
3. 作业设置 `cancel_after_pending=K` 时，第 K 个待定轮询后宿主不再轮询或恢复：记录一条 `cancel` 事件，执行类别为 `cancelled`；取消后出现额外帧，或取消事件未挂在该轮询上，CV-506 拒绝。
4. 未取消时，把最后一次轮询的结算余额留在外层，调用一次 `resume(1)`。
5. `release=true` 时，执行器在最后一帧后追加一条 `release` 事件；执行不完整时不追加。取消与释放都只记录事件，不调用 guest，也不计燃料。
6. 任一帧耗尽或 trap 时立即停止，后续帧不再执行。轮询次数达到 `max_polls` 仍未就绪时执行器失败，报告为 `incomplete`。

等待时间不计燃料。每次轮询和 `resume` 都是独立调用，由插桩模块按 `cost-v1` 先扣费再执行；没有边界重新给满预算。取消和释放是宿主生命周期事件，不是 guest 导出调用；本 Profile 不覆盖 guest 内部取消、续体迁移或重复恢复的语义。

## 4 报告

`future-context-report-v1` 绑定：

- 作业原始字节摘要、初始预算和 `max_polls`；
- 外层与内层模块摘要、原模块摘要（提供时）、验证等级和三个导出名；
- 每帧的入口余额、原始出口余额、结算余额、消耗、状态、类别、就绪值和归属；
- 每条宿主等待与取消/释放事件的位置和计费（必须为 0）；
- `cancelled`、`released` 标志、`context_id` 与 `continuation_id`。

帧角色与归属：

| 角色 | 归属 | 作用 |
| --- | --- | --- |
| `start` | 外层模块 | 启动续体，入口等于作业预算 |
| `poll` | 内层模块 | 轮询续体，返回 `0` 或 `1`；序号从 0 递增 |
| `resume` | 外层模块 | 恰好一次，在唯一就绪轮询之后 |

检查项：

| 检查 | 内容 |
| --- | --- |
| CV-501 | `start` 入口等于作业预算；每个后续帧入口等于上一帧结算余额；边界和等待都不重置预算 |
| CV-502 | 每帧都有终态余额、状态和与类别一致的 trap/耗尽读数；只有最后一帧可以终止；待定/就绪轮询的 `ready` 值符合类别 |
| CV-503 | 恰好一个 `start` 且在最前；轮询序号连续；恰好一个就绪轮询且是最后一次轮询；恰好一个 `resume` 且在最后；终止后不得出现 `resume`；重复 `resume` 拒绝；每帧模块摘要和导出名匹配其归属 |
| CV-504 | `start`+`resume` 消耗加全部轮询消耗等于上下文总消耗；每帧只计一次；`overrun` 单列 |
| CV-505 | 每个待定轮询之后恰好一条 `host-wait`（被取消的待定轮询除外）；每条等待计费为 0；`wait_fuel` 为 0 |
| CV-506 | 作业请求的取消恰好发生在第 K 个待定轮询；取消事件唯一、挂在该轮询上、计费为 0、之后无额外帧；请求取消但续体先终止时不算失败，未请求却出现取消事件则失败 |
| CV-507 | `release=true` 时恰好一条 `release` 事件，挂在最后一帧上、计费为 0；未请求释放却出现释放事件则失败 |

耗尽时原始出口余额可能为负，报告把负值记为 `exit_balance`，把 `max(-exit, 0)` 记为 `overrun`，结算余额取 0。`consumed` 只计实际持有的余额；`overrun` 单列，不重复计入总消耗。

`context_id` 绑定作业、模块摘要、预算、导出名和轮询上限：

```text
SHA-256("future-context-v1\n" + job_sha256 + "\n" + outer_sha256 + "\n" +
        budget + "\n" + start_export + "\n" + resume_export + "\n" +
        inner_sha256 + "\n" + poll_export + "\n" + max_polls)
```

`continuation_id` 绑定本次续体的唯一归属：

```text
SHA-256("future-continuation-v1\n" + context_id + "\n" + inner_sha256 + "\n" +
        poll_export + "\n" + start_export + "." + resume_export)
```

两个 id 都对相同输入稳定；预算、模块、导出或轮询上限变化会改变 `context_id`，内层模块或轮询导出变化也会改变 `continuation_id`。它们是身份绑定，不是签名或证明。

## 5 边界

- 单续体、单层：一次作业只有一个内层 Future 模块和一个 `resume`。多层续体、续体迁移和 guest 内部取消不在原型内；宿主取消与释放由 CV-506/507 约束。Stream 另见 `docs/STREAM-CONTEXT.md`。
- 等待只记录位置和 0 计费；宿主调度、队列和计时器成本仍归 Runtime/Host，不进入确定性燃料。
- 不做续体跨实例迁移或持久化；每次执行重新实例化两个模块，预算由作业重新给出。
- 模块必须通过结构验证；`original-bound` 只在提供原模块时成立。原型不证明每次轮询的逐指令扣费都落在声明的分段上。
- 不解析 Component 或 WIT；不重建组件图，也不把 `future-context-report-v1` 当作组件级收据。C4 收据见 `docs/CANONICAL-ABI.md` §6。

## 6 可重复检查

```sh
moon test --target native -p zhanshishan/liwenfuel/src/future
python3 -B script/future_context_test.py \
  --cli _build/native/debug/build/cmd/liwenfuel/liwenfuel.exe
```

MoonBit 单测覆盖作业与执行读数解析、预算链、帧关闭、就绪轮询唯一性、重复恢复、等待计费、三段终止分类、取消/释放检查、账本不完整、上下文/续体 id 和规范 JSON，共 32 项。集成脚本构建带可变计数器的内层轮询模块，覆盖完成、精确预算、start/poll/resume 耗尽、零预算、就绪即完成、三阶段 trap、轮询上限、非法轮询状态、原件绑定、绝对路径、子目录作业、确定性输出、宿主取消、终帧释放和错误路径，共 64 项；三种 Schema 另由 `script/schema_check.py` 校验。
