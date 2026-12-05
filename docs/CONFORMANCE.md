# 一致性分级

## C0–C4

| 级别 | 检查 | 通过条件 |
| --- | --- | --- |
| C0 | 二进制接受 | 原模块与插桩模块都能加载；不支持特性明确拒绝 |
| C1 | 访客语义 | 返回值与是否 trap 一致 |
| C2 | 燃料账本 | 初始/消耗/剩余燃料与 status 一致（需要同实例后置读取） |
| C3 | 耗尽语义 | 刚好够、少 1、为 0 三种预算下行为一致 |
| C4 | 动态成本 | `memory.fill` / `copy` / `init`、`table` 等 0/1/8/64/1024 规模 |

判定只有 `PASS` 算通过；`SKIP`、`NOT_APPLICABLE`、`NOT_COMPARABLE` 分开报告，
不是通过。CLI 退出码 6 表示“有未比较项”。

## 运行

```sh
# 单运行时分级
python3 tests/levels/gen_levels.py /tmp/levels "$BIN"
"$BIN" conformance-levels --vectors /tmp/levels

# 双运行时矩阵（需要 wasm5 与 node）
"$BIN" conformance --vectors tests/lab_vectors
```

当前证据以 `docs/evidence/check-summary.md` 为准。2026-11-28 配置 wasm5 后，
双运行时 lab 的 2 个向量语义结果一致（2/2 comparable）；C0–C4 在 V8 上
C0 2/2、C1 2/2、C2 1/1、C3 3/3、C4 30/30 全部 PASS。Trap 与 Fuel Ledger
因两适配器观测阶段不同（process_per_call vs same_instance）保持
not_comparable，不计入通过率。JSON 契约见
`docs/schema/conformance-levels.schema.json`。
