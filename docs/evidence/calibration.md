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
| arith_loop_1000 | arithmetic | 7003 | 2000 | 2125 | 1.06x | 57 | 382 |
| mem_store_512 | memory | 6147 | 3875 | 3708 | 0.96x | 69 | 394 |
| bulk_fill_1024 | bulk-memory | 142 | 3291 | 3209 | 0.98x | 51 | 344 |
| control_branch_1000 | control-flow | 7003 | 2000 | 2042 | 1.02x | 57 | 382 |
| call_loop_100 | function | 703 | 542 | 500 | 0.92x | 57 | 382 |
| bulk_copy_512 | bulk-memory | 78 | 458 | 417 | 0.91x | 52 | 345 |
| mixed_256 | mixed | 3075 | 3375 | 3333 | 0.99x | 69 | 394 |
| table_fill_1024 | table | 104 | 3834 | 3666 | 0.96x | 53 | 345 |
| table_copy_512 | table | 526 | 333 | 417 | 1.25x | 54 | 347 |
| table_grow_8 | table | 104 | 583 | 541 | 0.93x | 50 | 342 |
| small_const | small | 1 | 334 | 334 | 1.00x | 36 | 327 |

## Percentiles (instrumented, ns)

| workload | p50 | p95 | p99 |
| --- | --- | --- | --- |
| arith_loop_1000 | 2125 | 13250 | 13250 |
| mem_store_512 | 3708 | 15333 | 15333 |
| bulk_fill_1024 | 3209 | 22500 | 22500 |
| control_branch_1000 | 2042 | 13041 | 13041 |
| call_loop_100 | 500 | 11167 | 11167 |
| bulk_copy_512 | 417 | 17875 | 17875 |
| mixed_256 | 3333 | 17125 | 17125 |
| table_fill_1024 | 3666 | 15000 | 15000 |
| table_copy_512 | 417 | 17208 | 17208 |
| table_grow_8 | 541 | 11541 | 11541 |
| small_const | 334 | 7958 | 7958 |

## How to read this

- A high `fuel` with a low wall-clock time (or vice versa) is **not** a defect:
  `cost-v1` prices logical work, not CPU cycles.
- Large `overhead` on tiny modules is fixed ABI cost, not per-instruction cost.
- To propose a cost change, follow Calibration Report -> Cost Model Proposal
  -> cost-v2 Design -> Independent Verification -> New Rule Identity.
