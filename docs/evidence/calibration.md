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
| arith_loop_1000 | arithmetic | 7003 | 1959 | 2167 | 1.11x | 57 | 382 |
| mem_store_512 | memory | 6147 | 4042 | 3750 | 0.93x | 69 | 394 |
| bulk_fill_1024 | bulk-memory | 142 | 2875 | 2959 | 1.03x | 51 | 344 |
| control_branch_1000 | control-flow | 7003 | 1917 | 2125 | 1.11x | 57 | 382 |
| call_loop_100 | function | 703 | 625 | 458 | 0.73x | 57 | 382 |
| bulk_copy_512 | bulk-memory | 78 | 417 | 458 | 1.10x | 52 | 345 |
| mixed_256 | mixed | 3075 | 3292 | 3167 | 0.96x | 69 | 394 |
| table_fill_1024 | table | 104 | 3500 | 3625 | 1.04x | 53 | 345 |
| table_copy_512 | table | 526 | 417 | 459 | 1.10x | 54 | 347 |
| table_grow_8 | table | 104 | 583 | 584 | 1.00x | 50 | 342 |
| small_const | small | 1 | 334 | 333 | 1.00x | 36 | 327 |

## Percentiles (instrumented, ns)

| workload | p50 | p95 | p99 |
| --- | --- | --- | --- |
| arith_loop_1000 | 2167 | 14042 | 14042 |
| mem_store_512 | 3750 | 15709 | 15709 |
| bulk_fill_1024 | 2959 | 22667 | 22667 |
| control_branch_1000 | 2125 | 13833 | 13833 |
| call_loop_100 | 458 | 11542 | 11542 |
| bulk_copy_512 | 458 | 18417 | 18417 |
| mixed_256 | 3167 | 15375 | 15375 |
| table_fill_1024 | 3625 | 15292 | 15292 |
| table_copy_512 | 459 | 17917 | 17917 |
| table_grow_8 | 584 | 13542 | 13542 |
| small_const | 333 | 8125 | 8125 |

## How to read this

- A high `fuel` with a low wall-clock time (or vice versa) is **not** a defect:
  `cost-v1` prices logical work, not CPU cycles.
- Large `overhead` on tiny modules is fixed ABI cost, not per-instruction cost.
- To propose a cost change, follow Calibration Report -> Cost Model Proposal
  -> cost-v2 Design -> Independent Verification -> New Rule Identity.
