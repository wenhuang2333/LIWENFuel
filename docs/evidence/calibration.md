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
| mem_store_512 | memory | 6147 | 4042 | 3750 | 0.93x | 69 | 394 |
| bulk_fill_1024 | bulk-memory | 142 | 3750 | 2875 | 0.77x | 51 | 344 |
| control_branch_1000 | control-flow | 7003 | 1958 | 2125 | 1.09x | 57 | 382 |
| call_loop_100 | function | 703 | 542 | 500 | 0.92x | 57 | 382 |
| bulk_copy_512 | bulk-memory | 78 | 417 | 375 | 0.90x | 52 | 345 |
| mixed_256 | mixed | 3075 | 3500 | 3458 | 0.99x | 69 | 394 |
| table_fill_1024 | table | 104 | 4041 | 3750 | 0.93x | 53 | 345 |
| table_copy_512 | table | 526 | 416 | 417 | 1.00x | 54 | 347 |
| table_grow_8 | table | 104 | 625 | 667 | 1.07x | 50 | 342 |
| small_const | small | 1 | 333 | 292 | 0.88x | 36 | 327 |

## Percentiles (instrumented, ns)

| workload | p50 | p95 | p99 |
| --- | --- | --- | --- |
| arith_loop_1000 | 2125 | 13166 | 13166 |
| mem_store_512 | 3750 | 15542 | 15542 |
| bulk_fill_1024 | 2875 | 19667 | 19667 |
| control_branch_1000 | 2125 | 13083 | 13083 |
| call_loop_100 | 500 | 12041 | 12041 |
| bulk_copy_512 | 375 | 20083 | 20083 |
| mixed_256 | 3458 | 16208 | 16208 |
| table_fill_1024 | 3750 | 15042 | 15042 |
| table_copy_512 | 417 | 19750 | 19750 |
| table_grow_8 | 667 | 16708 | 16708 |
| small_const | 292 | 8500 | 8500 |

## How to read this

- A high `fuel` with a low wall-clock time (or vice versa) is **not** a defect:
  `cost-v1` prices logical work, not CPU cycles.
- Large `overhead` on tiny modules is fixed ABI cost, not per-instruction cost.
- To propose a cost change, follow Calibration Report -> Cost Model Proposal
  -> cost-v2 Design -> Independent Verification -> New Rule Identity.
