# GC Phase C C109 基线：gc-restricted-2 统一 Core 计费

- 日期：2026-12-10
- Profile：`gc-restricted-2`（`defined-decode`）
- 成本模型：`gc-cost-v2`
- 布局：`gc-metering-layout-v2`

## 1. 变更

C108 的 `gc_instrument_v2` 只对 `0xFB 0x00–0x17` GC 站点插入预扣片段，
Core 指令原样放行。C109 在每条成本大于 0 的非 GC 指令前插入同一 10 指令
预扣片段（`global.get G_FUEL` / `i64.const` / `i64.sub` / `global.set` /
比较 / `if` / `call F_EXHAUST`），与 GC 站点共用燃料全局和耗尽入口。
同一轮把 `0xFB 0x18–0x1E` 纳入解码与计费：`br_on_cast` /
`br_on_cast_fail` 静态 2，`any.convert_extern` / `extern.convert_any` /
`ref.i31` / `i31.get_s` / `i31.get_u` 静态 1；`ref.i31` 从拒绝例改为正例。

- 不可静态计费的 Core 指令（`memory.grow`、`memory.init/copy/fill`、
  `table.init/copy/grow/fill`）在 `gc-restricted-2` 中 fail-closed。
- 独立复查从原模块重建应计费 Core 点数，并从插桩模块擦除片段、逐条核对
  金额；擦除结果必须与原模块逐字节相等。

## 2. 实测

| 项目 | 结果 |
| --- | --- |
| `probe.wasm` 插桩 | 36 个 GC 站点（32 预扣 / 4 运行期）+ 674 个 Core 计费点，Core 静态成本 960 |
| `corpus.wasm` 插桩 | 44 个 GC 站点（39 预扣 / 5 运行期）+ 707 个 Core 计费点，Core 静态成本 997 |
| 独立复查 | 两者均 `verified`，GC 站点与 Core 点数重建一致，擦除逐字节相等 |
| 公开向量 | `vector-pack-v2.json` 718/718 项检查通过（11 个案例），摘要 `8231c66e…` |
| Core 计费验收 | 100 万次 Core 循环 + `struct.new`/`struct.get`，预算 10，扣费 12，`fuel_exhausted` |
| `0x18–0x1E` 验收 | 含 `br_on_cast`、`extern.convert_any`、`ref.i31`、`i31.get_s` 的模块插桩 7 个 GC 站点 + 8 个 Core 点，独立复查 `verified`，擦除字节相等 |
| Profile / 成本摘要 | `gc-restricted-2` 为 `e6c4ff91…`（31 条支持指令），`gc-cost-v2` 为 `0f942b9e…`（31 条规则） |
| `src/gcprofile` 单测 | 935/935 × `wasm` / `wasm-gc` / `js` / `native` |
| 身份清单 | 15 个身份（含 `gc-restricted-1/2`、`gc-cost-v1/v2`、两套布局）、26 个公开格式 |

## 3. 复现

```sh
sh script/build_wasm5.sh   # 需要 wasm5 适配器时
moon build --target native cmd/liwenfuel
python3 script/gc_core_metering_test.py
python3 script/gc_vector_v2_test.py
python3 script/gc_phase_c108_test.py
python3 script/identity_test.py
```

`script/gc_core_metering_test.py` 在进程内生成模块，只依赖 CLI 与 `node`；
模块生成、插桩、独立复查与 V8 运行结果全部断言，失败退出 1。
