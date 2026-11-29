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
| mem_store_512 | memory | 6147 | 3583 | 4542 | 1.27x | 69 | 394 |
| bulk_fill_1024 | bulk-memory | 142 | 2667 | 2792 | 1.05x | 51 | 344 |
| control_branch_1000 | control-flow | 7003 | 2000 | 2041 | 1.02x | 57 | 382 |
| call_loop_100 | function | 703 | 541 | 500 | 0.92x | 57 | 382 |
| bulk_copy_512 | bulk-memory | 78 | 375 | 458 | 1.22x | 52 | 345 |
| mixed_256 | mixed | 3075 | 3417 | 3250 | 0.95x | 69 | 394 |
| table_fill_1024 | table | 104 | 3833 | 3625 | 0.95x | 53 | 345 |
| table_copy_512 | table | 526 | 458 | 416 | 0.91x | 54 | 347 |
| table_grow_8 | table | 104 | 584 | 625 | 1.07x | 50 | 342 |
| small_const | small | 1 | 375 | 375 | 1.00x | 36 | 327 |

## Percentiles (instrumented, ns)

| workload | p50 | p95 | p99 |
| --- | --- | --- | --- |
| arith_loop_1000 | 2084 | 13334 | 13334 |
| mem_store_512 | 4542 | 16667 | 16667 |
| bulk_fill_1024 | 2792 | 25625 | 25625 |
| control_branch_1000 | 2041 | 13125 | 13125 |
| call_loop_100 | 500 | 11750 | 11750 |
| bulk_copy_512 | 458 | 18834 | 18834 |
| mixed_256 | 3250 | 17667 | 17667 |
| table_fill_1024 | 3625 | 15375 | 15375 |
| table_copy_512 | 416 | 19542 | 19542 |
| table_grow_8 | 625 | 11625 | 11625 |
| small_const | 375 | 8250 | 8250 |

## How to read this

- A high `fuel` with a low wall-clock time (or vice versa) is **not** a defect:
  `cost-v1` prices logical work, not CPU cycles.
- Large `overhead` on tiny modules is fixed ABI cost, not per-instruction cost.
- To propose a cost change, follow Calibration Report -> Cost Model Proposal
  -> cost-v2 Design -> Independent Verification -> New Rule Identity.
