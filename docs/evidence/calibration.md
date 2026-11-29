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
| arith_loop_1000 | arithmetic | 7003 | 1959 | 2083 | 1.06x | 57 | 382 |
| mem_store_512 | memory | 6147 | 3666 | 4416 | 1.20x | 69 | 394 |
| bulk_fill_1024 | bulk-memory | 142 | 2959 | 2834 | 0.96x | 51 | 344 |
| control_branch_1000 | control-flow | 7003 | 2000 | 2042 | 1.02x | 57 | 382 |
| call_loop_100 | function | 703 | 500 | 625 | 1.25x | 57 | 382 |
| bulk_copy_512 | bulk-memory | 78 | 458 | 416 | 0.91x | 52 | 345 |
| mixed_256 | mixed | 3075 | 3458 | 3750 | 1.08x | 69 | 394 |
| table_fill_1024 | table | 104 | 3750 | 3792 | 1.01x | 53 | 345 |
| table_copy_512 | table | 526 | 375 | 458 | 1.22x | 54 | 347 |
| table_grow_8 | table | 104 | 584 | 542 | 0.93x | 50 | 342 |
| small_const | small | 1 | 375 | 333 | 0.89x | 36 | 327 |

## Percentiles (instrumented, ns)

| workload | p50 | p95 | p99 |
| --- | --- | --- | --- |
| arith_loop_1000 | 2083 | 13334 | 13334 |
| mem_store_512 | 4416 | 16959 | 16959 |
| bulk_fill_1024 | 2834 | 24958 | 24958 |
| control_branch_1000 | 2042 | 12750 | 12750 |
| call_loop_100 | 625 | 11625 | 11625 |
| bulk_copy_512 | 416 | 18500 | 18500 |
| mixed_256 | 3750 | 15375 | 15375 |
| table_fill_1024 | 3792 | 15000 | 15000 |
| table_copy_512 | 458 | 17792 | 17792 |
| table_grow_8 | 542 | 12875 | 12875 |
| small_const | 333 | 8250 | 8250 |

## How to read this

- A high `fuel` with a low wall-clock time (or vice versa) is **not** a defect:
  `cost-v1` prices logical work, not CPU cycles.
- Large `overhead` on tiny modules is fixed ABI cost, not per-instruction cost.
- To propose a cost change, follow Calibration Report -> Cost Model Proposal
  -> cost-v2 Design -> Independent Verification -> New Rule Identity.
