# LIM-7 cost calibration report

Fuel is a deterministic logical measure; wall clock is an observation.
This report **does not** change `cost-v1`.

Environment:

```
node: v24.15.0
samples per workload: 9
cli: /Users/zhanshishan/Desktop/LIWEN/LIWENFuel/code/_build/native/debug/build/cmd/liwenfuel/liwenfuel.exe
```

| workload | category | fuel | orig p50 (ns) | met p50 (ns) | overhead | orig bytes | met bytes |
| --- | --- | --- | --- | --- | --- | --- | --- |
| arith_loop_1000 | arithmetic | 7003 | 2375 | 2584 | 1.09x | 57 | 382 |
| mem_store_512 | memory | 6147 | 4542 | 5875 | 1.29x | 69 | 394 |
| bulk_fill_1024 | bulk-memory | 142 | 3666 | 3291 | 0.90x | 51 | 344 |
| control_branch_1000 | control-flow | 7003 | 2458 | 2541 | 1.03x | 57 | 382 |
| call_loop_100 | function | 703 | 625 | 625 | 1.00x | 57 | 382 |
| bulk_copy_512 | bulk-memory | 78 | 541 | 541 | 1.00x | 52 | 345 |
| mixed_256 | mixed | 3075 | 3750 | 3542 | 0.94x | 69 | 394 |
| table_fill_1024 | table | 104 | 4708 | 4584 | 0.97x | 53 | 345 |
| table_copy_512 | table | 526 | 541 | 500 | 0.92x | 54 | 347 |
| table_grow_8 | table | 104 | 750 | 667 | 0.89x | 50 | 342 |
| small_const | small | 1 | 416 | 375 | 0.90x | 36 | 327 |

## Percentiles (instrumented, ns)

| workload | p50 | p95 | p99 |
| --- | --- | --- | --- |
| arith_loop_1000 | 2584 | 15375 | 15375 |
| mem_store_512 | 5875 | 17833 | 17833 |
| bulk_fill_1024 | 3291 | 24375 | 24375 |
| control_branch_1000 | 2541 | 25791 | 25791 |
| call_loop_100 | 625 | 13917 | 13917 |
| bulk_copy_512 | 541 | 23000 | 23000 |
| mixed_256 | 3542 | 19667 | 19667 |
| table_fill_1024 | 4584 | 17375 | 17375 |
| table_copy_512 | 500 | 20375 | 20375 |
| table_grow_8 | 667 | 15208 | 15208 |
| small_const | 375 | 9625 | 9625 |

## How to read this

- A high `fuel` with a low wall-clock time (or vice versa) is **not** a defect:
  `cost-v1` prices logical work, not CPU cycles.
- Large `overhead` on tiny modules is fixed ABI cost, not per-instruction cost.
- To propose a cost change, follow Calibration Report -> Cost Model Proposal
  -> cost-v2 Design -> Independent Verification -> New Rule Identity.
