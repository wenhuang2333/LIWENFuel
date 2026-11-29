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
| arith_loop_1000 | arithmetic | 7003 | 2000 | 1959 | 0.98x | 57 | 382 |
| mem_store_512 | memory | 6147 | 3958 | 3625 | 0.92x | 69 | 394 |
| bulk_fill_1024 | bulk-memory | 142 | 3708 | 2959 | 0.80x | 51 | 344 |
| control_branch_1000 | control-flow | 7003 | 2000 | 2125 | 1.06x | 57 | 382 |
| call_loop_100 | function | 703 | 500 | 541 | 1.08x | 57 | 382 |
| bulk_copy_512 | bulk-memory | 78 | 416 | 417 | 1.00x | 52 | 345 |
| mixed_256 | mixed | 3075 | 3583 | 3791 | 1.06x | 69 | 394 |
| table_fill_1024 | table | 104 | 3750 | 3791 | 1.01x | 53 | 345 |
| table_copy_512 | table | 526 | 458 | 458 | 1.00x | 54 | 347 |
| table_grow_8 | table | 104 | 542 | 584 | 1.08x | 50 | 342 |
| small_const | small | 1 | 333 | 375 | 1.13x | 36 | 327 |

## Percentiles (instrumented, ns)

| workload | p50 | p95 | p99 |
| --- | --- | --- | --- |
| arith_loop_1000 | 1959 | 13416 | 13416 |
| mem_store_512 | 3625 | 17709 | 17709 |
| bulk_fill_1024 | 2959 | 21417 | 21417 |
| control_branch_1000 | 2125 | 13417 | 13417 |
| call_loop_100 | 541 | 10959 | 10959 |
| bulk_copy_512 | 417 | 19125 | 19125 |
| mixed_256 | 3791 | 14125 | 14125 |
| table_fill_1024 | 3791 | 15208 | 15208 |
| table_copy_512 | 458 | 16916 | 16916 |
| table_grow_8 | 584 | 11875 | 11875 |
| small_const | 375 | 9167 | 9167 |

## How to read this

- A high `fuel` with a low wall-clock time (or vice versa) is **not** a defect:
  `cost-v1` prices logical work, not CPU cycles.
- Large `overhead` on tiny modules is fixed ABI cost, not per-instruction cost.
- To propose a cost change, follow Calibration Report -> Cost Model Proposal
  -> cost-v2 Design -> Independent Verification -> New Rule Identity.
