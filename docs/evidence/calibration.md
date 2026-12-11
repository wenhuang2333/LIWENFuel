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
| arith_loop_1000 | arithmetic | 7003 | 2125 | 2250 | 1.06x | 57 | 382 |
| mem_store_512 | memory | 6147 | 3750 | 4084 | 1.09x | 69 | 394 |
| bulk_fill_1024 | bulk-memory | 142 | 3250 | 2792 | 0.86x | 51 | 344 |
| control_branch_1000 | control-flow | 7003 | 2000 | 2125 | 1.06x | 57 | 382 |
| call_loop_100 | function | 703 | 542 | 541 | 1.00x | 57 | 382 |
| bulk_copy_512 | bulk-memory | 78 | 458 | 458 | 1.00x | 52 | 345 |
| mixed_256 | mixed | 3075 | 4084 | 3042 | 0.74x | 69 | 394 |
| table_fill_1024 | table | 104 | 3833 | 3834 | 1.00x | 53 | 345 |
| table_copy_512 | table | 526 | 417 | 375 | 0.90x | 54 | 347 |
| table_grow_8 | table | 104 | 625 | 583 | 0.93x | 50 | 342 |
| small_const | small | 1 | 333 | 292 | 0.88x | 36 | 327 |

## Percentiles (instrumented, ns)

| workload | p50 | p95 | p99 |
| --- | --- | --- | --- |
| arith_loop_1000 | 2250 | 14042 | 14042 |
| mem_store_512 | 4084 | 15792 | 15792 |
| bulk_fill_1024 | 2792 | 21875 | 21875 |
| control_branch_1000 | 2125 | 13125 | 13125 |
| call_loop_100 | 541 | 11833 | 11833 |
| bulk_copy_512 | 458 | 19125 | 19125 |
| mixed_256 | 3042 | 14584 | 14584 |
| table_fill_1024 | 3834 | 14375 | 14375 |
| table_copy_512 | 375 | 16916 | 16916 |
| table_grow_8 | 583 | 11834 | 11834 |
| small_const | 292 | 8334 | 8334 |

## How to read this

- A high `fuel` with a low wall-clock time (or vice versa) is **not** a defect:
  `cost-v1` prices logical work, not CPU cycles.
- Large `overhead` on tiny modules is fixed ABI cost, not per-instruction cost.
- To propose a cost change, follow Calibration Report -> Cost Model Proposal
  -> cost-v2 Design -> Independent Verification -> New Rule Identity.
