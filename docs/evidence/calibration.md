# LIM-7 cost calibration report

Fuel is a deterministic logical measure; wall clock is an observation.
This report **does not** change `cost-v1`.

Environment:

```
node: v24.15.0
samples per workload: 9
cli: /Users/zhanshishan/Desktop/LIWEN/LIWENFuel/code/.claude/worktrees/fix-d01-d13/_build/native/debug/build/cmd/liwenfuel/liwenfuel.exe
```

| workload | category | fuel | orig p50 (ns) | met p50 (ns) | overhead | orig bytes | met bytes |
| --- | --- | --- | --- | --- | --- | --- | --- |
| arith_loop_1000 | arithmetic | 7003 | 1959 | 2084 | 1.06x | 57 | 382 |
| mem_store_512 | memory | 6147 | 3625 | 3792 | 1.05x | 69 | 394 |
| bulk_fill_1024 | bulk-memory | 142 | 3000 | 2833 | 0.94x | 51 | 344 |
| control_branch_1000 | control-flow | 7003 | 2333 | 2125 | 0.91x | 57 | 382 |
| call_loop_100 | function | 703 | 458 | 500 | 1.09x | 57 | 382 |
| bulk_copy_512 | bulk-memory | 78 | 375 | 458 | 1.22x | 52 | 345 |
| mixed_256 | mixed | 3075 | 3333 | 3542 | 1.06x | 69 | 394 |
| table_fill_1024 | table | 104 | 3750 | 3750 | 1.00x | 53 | 345 |
| table_copy_512 | table | 526 | 459 | 375 | 0.82x | 54 | 347 |
| table_grow_8 | table | 104 | 500 | 542 | 1.08x | 50 | 342 |
| small_const | small | 1 | 334 | 291 | 0.87x | 36 | 327 |

## Percentiles (instrumented, ns)

| workload | p50 | p95 | p99 |
| --- | --- | --- | --- |
| arith_loop_1000 | 2084 | 13000 | 13000 |
| mem_store_512 | 3792 | 15458 | 15458 |
| bulk_fill_1024 | 2833 | 20833 | 20833 |
| control_branch_1000 | 2125 | 13208 | 13208 |
| call_loop_100 | 500 | 11583 | 11583 |
| bulk_copy_512 | 458 | 19875 | 19875 |
| mixed_256 | 3542 | 15208 | 15208 |
| table_fill_1024 | 3750 | 14500 | 14500 |
| table_copy_512 | 375 | 17250 | 17250 |
| table_grow_8 | 542 | 13167 | 13167 |
| small_const | 291 | 7917 | 7917 |

## How to read this

- A high `fuel` with a low wall-clock time (or vice versa) is **not** a defect:
  `cost-v1` prices logical work, not CPU cycles.
- Large `overhead` on tiny modules is fixed ABI cost, not per-instruction cost.
- To propose a cost change, follow Calibration Report -> Cost Model Proposal
  -> cost-v2 Design -> Independent Verification -> New Rule Identity.
