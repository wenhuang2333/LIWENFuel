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
| arith_loop_1000 | arithmetic | 7003 | 1958 | 2167 | 1.11x | 57 | 382 |
| mem_store_512 | memory | 6147 | 3584 | 3667 | 1.02x | 69 | 394 |
| bulk_fill_1024 | bulk-memory | 142 | 2917 | 3375 | 1.16x | 51 | 344 |
| control_branch_1000 | control-flow | 7003 | 2000 | 2042 | 1.02x | 57 | 382 |
| call_loop_100 | function | 703 | 458 | 500 | 1.09x | 57 | 382 |
| bulk_copy_512 | bulk-memory | 78 | 417 | 416 | 1.00x | 52 | 345 |
| mixed_256 | mixed | 3075 | 3792 | 3250 | 0.86x | 69 | 394 |
| table_fill_1024 | table | 104 | 3833 | 3834 | 1.00x | 53 | 345 |
| table_copy_512 | table | 526 | 458 | 459 | 1.00x | 54 | 347 |
| table_grow_8 | table | 104 | 625 | 583 | 0.93x | 50 | 342 |
| small_const | small | 1 | 375 | 375 | 1.00x | 36 | 327 |

## Percentiles (instrumented, ns)

| workload | p50 | p95 | p99 |
| --- | --- | --- | --- |
| arith_loop_1000 | 2167 | 14500 | 14500 |
| mem_store_512 | 3667 | 15958 | 15958 |
| bulk_fill_1024 | 3375 | 20875 | 20875 |
| control_branch_1000 | 2042 | 12792 | 12792 |
| call_loop_100 | 500 | 11750 | 11750 |
| bulk_copy_512 | 416 | 18833 | 18833 |
| mixed_256 | 3250 | 15542 | 15542 |
| table_fill_1024 | 3834 | 14875 | 14875 |
| table_copy_512 | 459 | 17500 | 17500 |
| table_grow_8 | 583 | 12375 | 12375 |
| small_const | 375 | 7833 | 7833 |

## How to read this

- A high `fuel` with a low wall-clock time (or vice versa) is **not** a defect:
  `cost-v1` prices logical work, not CPU cycles.
- Large `overhead` on tiny modules is fixed ABI cost, not per-instruction cost.
- To propose a cost change, follow Calibration Report -> Cost Model Proposal
  -> cost-v2 Design -> Independent Verification -> New Rule Identity.
