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
| arith_loop_1000 | arithmetic | 7003 | 1958 | 2083 | 1.06x | 57 | 382 |
| mem_store_512 | memory | 6147 | 3875 | 3625 | 0.94x | 69 | 394 |
| bulk_fill_1024 | bulk-memory | 142 | 3083 | 2875 | 0.93x | 51 | 344 |
| control_branch_1000 | control-flow | 7003 | 1958 | 2000 | 1.02x | 57 | 382 |
| call_loop_100 | function | 703 | 583 | 500 | 0.86x | 57 | 382 |
| bulk_copy_512 | bulk-memory | 78 | 417 | 458 | 1.10x | 52 | 345 |
| mixed_256 | mixed | 3075 | 4333 | 4000 | 0.92x | 69 | 394 |
| table_fill_1024 | table | 104 | 3875 | 3833 | 0.99x | 53 | 345 |
| table_copy_512 | table | 526 | 417 | 458 | 1.10x | 54 | 347 |
| table_grow_8 | table | 104 | 584 | 666 | 1.14x | 50 | 342 |
| small_const | small | 1 | 333 | 375 | 1.13x | 36 | 327 |

## Percentiles (instrumented, ns)

| workload | p50 | p95 | p99 |
| --- | --- | --- | --- |
| arith_loop_1000 | 2083 | 12833 | 12833 |
| mem_store_512 | 3625 | 15042 | 15042 |
| bulk_fill_1024 | 2875 | 21542 | 21542 |
| control_branch_1000 | 2000 | 12791 | 12791 |
| call_loop_100 | 500 | 12167 | 12167 |
| bulk_copy_512 | 458 | 18666 | 18666 |
| mixed_256 | 4000 | 17583 | 17583 |
| table_fill_1024 | 3833 | 15333 | 15333 |
| table_copy_512 | 458 | 18000 | 18000 |
| table_grow_8 | 666 | 12250 | 12250 |
| small_const | 375 | 8584 | 8584 |

## How to read this

- A high `fuel` with a low wall-clock time (or vice versa) is **not** a defect:
  `cost-v1` prices logical work, not CPU cycles.
- Large `overhead` on tiny modules is fixed ABI cost, not per-instruction cost.
- To propose a cost change, follow Calibration Report -> Cost Model Proposal
  -> cost-v2 Design -> Independent Verification -> New Rule Identity.
