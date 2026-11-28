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
| arith_loop_1000 | arithmetic | 7003 | 2000 | 2083 | 1.04x | 57 | 382 |
| mem_store_512 | memory | 6147 | 4208 | 3875 | 0.92x | 69 | 394 |
| bulk_fill_1024 | bulk-memory | 142 | 2917 | 3500 | 1.20x | 51 | 344 |
| control_branch_1000 | control-flow | 7003 | 1958 | 1958 | 1.00x | 57 | 382 |
| call_loop_100 | function | 703 | 583 | 500 | 0.86x | 57 | 382 |
| bulk_copy_512 | bulk-memory | 78 | 459 | 417 | 0.91x | 52 | 345 |
| mixed_256 | mixed | 3075 | 3250 | 3208 | 0.99x | 69 | 394 |
| table_fill_1024 | table | 104 | 3834 | 3750 | 0.98x | 53 | 345 |
| table_copy_512 | table | 526 | 375 | 417 | 1.11x | 54 | 347 |
| table_grow_8 | table | 104 | 625 | 666 | 1.07x | 50 | 342 |
| small_const | small | 1 | 292 | 375 | 1.28x | 36 | 327 |

## Percentiles (instrumented, ns)

| workload | p50 | p95 | p99 |
| --- | --- | --- | --- |
| arith_loop_1000 | 2083 | 12875 | 12875 |
| mem_store_512 | 3875 | 15250 | 15250 |
| bulk_fill_1024 | 3500 | 19000 | 19000 |
| control_branch_1000 | 1958 | 13459 | 13459 |
| call_loop_100 | 500 | 12333 | 12333 |
| bulk_copy_512 | 417 | 18042 | 18042 |
| mixed_256 | 3208 | 13292 | 13292 |
| table_fill_1024 | 3750 | 14583 | 14583 |
| table_copy_512 | 417 | 16792 | 16792 |
| table_grow_8 | 666 | 11667 | 11667 |
| small_const | 375 | 8500 | 8500 |

## How to read this

- A high `fuel` with a low wall-clock time (or vice versa) is **not** a defect:
  `cost-v1` prices logical work, not CPU cycles.
- Large `overhead` on tiny modules is fixed ABI cost, not per-instruction cost.
- To propose a cost change, follow Calibration Report -> Cost Model Proposal
  -> cost-v2 Design -> Independent Verification -> New Rule Identity.
