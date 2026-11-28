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
| mem_store_512 | memory | 6147 | 4084 | 3834 | 0.94x | 69 | 394 |
| bulk_fill_1024 | bulk-memory | 142 | 3125 | 3625 | 1.16x | 51 | 344 |
| control_branch_1000 | control-flow | 7003 | 1958 | 2000 | 1.02x | 57 | 382 |
| call_loop_100 | function | 703 | 541 | 500 | 0.92x | 57 | 382 |
| bulk_copy_512 | bulk-memory | 78 | 458 | 417 | 0.91x | 52 | 345 |
| mixed_256 | mixed | 3075 | 3459 | 3458 | 1.00x | 69 | 394 |
| table_fill_1024 | table | 104 | 3750 | 3708 | 0.99x | 53 | 345 |
| table_copy_512 | table | 526 | 458 | 417 | 0.91x | 54 | 347 |
| table_grow_8 | table | 104 | 625 | 667 | 1.07x | 50 | 342 |
| small_const | small | 1 | 334 | 291 | 0.87x | 36 | 327 |

## Percentiles (instrumented, ns)

| workload | p50 | p95 | p99 |
| --- | --- | --- | --- |
| arith_loop_1000 | 2083 | 13084 | 13084 |
| mem_store_512 | 3834 | 15083 | 15083 |
| bulk_fill_1024 | 3625 | 21125 | 21125 |
| control_branch_1000 | 2000 | 14125 | 14125 |
| call_loop_100 | 500 | 11084 | 11084 |
| bulk_copy_512 | 417 | 19000 | 19000 |
| mixed_256 | 3458 | 15375 | 15375 |
| table_fill_1024 | 3708 | 15458 | 15458 |
| table_copy_512 | 417 | 18666 | 18666 |
| table_grow_8 | 667 | 12209 | 12209 |
| small_const | 291 | 8000 | 8000 |

## How to read this

- A high `fuel` with a low wall-clock time (or vice versa) is **not** a defect:
  `cost-v1` prices logical work, not CPU cycles.
- Large `overhead` on tiny modules is fixed ABI cost, not per-instruction cost.
- To propose a cost change, follow Calibration Report -> Cost Model Proposal
  -> cost-v2 Design -> Independent Verification -> New Rule Identity.
