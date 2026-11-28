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
| arith_loop_1000 | arithmetic | 7003 | 1958 | 2166 | 1.11x | 57 | 382 |
| mem_store_512 | memory | 6147 | 3500 | 4333 | 1.24x | 69 | 394 |
| bulk_fill_1024 | bulk-memory | 142 | 2542 | 3208 | 1.26x | 51 | 344 |
| control_branch_1000 | control-flow | 7003 | 1958 | 2083 | 1.06x | 57 | 382 |
| call_loop_100 | function | 703 | 542 | 542 | 1.00x | 57 | 382 |
| bulk_copy_512 | bulk-memory | 78 | 458 | 458 | 1.00x | 52 | 345 |
| mixed_256 | mixed | 3075 | 3541 | 3667 | 1.04x | 69 | 394 |
| table_fill_1024 | table | 104 | 3667 | 3833 | 1.05x | 53 | 345 |
| table_copy_512 | table | 526 | 417 | 417 | 1.00x | 54 | 347 |
| table_grow_8 | table | 104 | 584 | 666 | 1.14x | 50 | 342 |
| small_const | small | 1 | 333 | 292 | 0.88x | 36 | 327 |

## Percentiles (instrumented, ns)

| workload | p50 | p95 | p99 |
| --- | --- | --- | --- |
| arith_loop_1000 | 2166 | 13750 | 13750 |
| mem_store_512 | 4333 | 14417 | 14417 |
| bulk_fill_1024 | 3208 | 20958 | 20958 |
| control_branch_1000 | 2083 | 12958 | 12958 |
| call_loop_100 | 542 | 11250 | 11250 |
| bulk_copy_512 | 458 | 18584 | 18584 |
| mixed_256 | 3667 | 16041 | 16041 |
| table_fill_1024 | 3833 | 15500 | 15500 |
| table_copy_512 | 417 | 17334 | 17334 |
| table_grow_8 | 666 | 12541 | 12541 |
| small_const | 292 | 7958 | 7958 |

## How to read this

- A high `fuel` with a low wall-clock time (or vice versa) is **not** a defect:
  `cost-v1` prices logical work, not CPU cycles.
- Large `overhead` on tiny modules is fixed ABI cost, not per-instruction cost.
- To propose a cost change, follow Calibration Report -> Cost Model Proposal
  -> cost-v2 Design -> Independent Verification -> New Rule Identity.
