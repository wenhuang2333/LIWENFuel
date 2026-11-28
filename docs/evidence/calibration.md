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
| arith_loop_1000 | arithmetic | 7003 | 1917 | 2125 | 1.11x | 57 | 382 |
| mem_store_512 | memory | 6147 | 3708 | 3958 | 1.07x | 69 | 394 |
| bulk_fill_1024 | bulk-memory | 142 | 2542 | 3708 | 1.46x | 51 | 344 |
| control_branch_1000 | control-flow | 7003 | 1917 | 2042 | 1.07x | 57 | 382 |
| call_loop_100 | function | 703 | 584 | 500 | 0.86x | 57 | 382 |
| bulk_copy_512 | bulk-memory | 78 | 417 | 458 | 1.10x | 52 | 345 |
| mixed_256 | mixed | 3075 | 3583 | 3541 | 0.99x | 69 | 394 |
| table_fill_1024 | table | 104 | 3625 | 3833 | 1.06x | 53 | 345 |
| table_copy_512 | table | 526 | 417 | 458 | 1.10x | 54 | 347 |
| table_grow_8 | table | 104 | 666 | 833 | 1.25x | 50 | 342 |
| small_const | small | 1 | 333 | 333 | 1.00x | 36 | 327 |

## Percentiles (instrumented, ns)

| workload | p50 | p95 | p99 |
| --- | --- | --- | --- |
| arith_loop_1000 | 2125 | 13708 | 13708 |
| mem_store_512 | 3958 | 14125 | 14125 |
| bulk_fill_1024 | 3708 | 19917 | 19917 |
| control_branch_1000 | 2042 | 13375 | 13375 |
| call_loop_100 | 500 | 11459 | 11459 |
| bulk_copy_512 | 458 | 18916 | 18916 |
| mixed_256 | 3541 | 15083 | 15083 |
| table_fill_1024 | 3833 | 15459 | 15459 |
| table_copy_512 | 458 | 18375 | 18375 |
| table_grow_8 | 833 | 12791 | 12791 |
| small_const | 333 | 8291 | 8291 |

## How to read this

- A high `fuel` with a low wall-clock time (or vice versa) is **not** a defect:
  `cost-v1` prices logical work, not CPU cycles.
- Large `overhead` on tiny modules is fixed ABI cost, not per-instruction cost.
- To propose a cost change, follow Calibration Report -> Cost Model Proposal
  -> cost-v2 Design -> Independent Verification -> New Rule Identity.
