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
| arith_loop_1000 | arithmetic | 7003 | 2209 | 2334 | 1.06x | 57 | 382 |
| mem_store_512 | memory | 6147 | 4166 | 3792 | 0.91x | 69 | 394 |
| bulk_fill_1024 | bulk-memory | 142 | 2917 | 2959 | 1.01x | 51 | 344 |
| control_branch_1000 | control-flow | 7003 | 2125 | 2125 | 1.00x | 57 | 382 |
| call_loop_100 | function | 703 | 583 | 583 | 1.00x | 57 | 382 |
| bulk_copy_512 | bulk-memory | 78 | 417 | 375 | 0.90x | 52 | 345 |
| mixed_256 | mixed | 3075 | 3417 | 3542 | 1.04x | 69 | 394 |
| table_fill_1024 | table | 104 | 3791 | 3666 | 0.97x | 53 | 345 |
| table_copy_512 | table | 526 | 375 | 459 | 1.22x | 54 | 347 |
| table_grow_8 | table | 104 | 625 | 583 | 0.93x | 50 | 342 |
| small_const | small | 1 | 333 | 333 | 1.00x | 36 | 327 |

## Percentiles (instrumented, ns)

| workload | p50 | p95 | p99 |
| --- | --- | --- | --- |
| arith_loop_1000 | 2334 | 14125 | 14125 |
| mem_store_512 | 3792 | 15958 | 15958 |
| bulk_fill_1024 | 2959 | 32000 | 32000 |
| control_branch_1000 | 2125 | 14292 | 14292 |
| call_loop_100 | 583 | 12458 | 12458 |
| bulk_copy_512 | 375 | 19083 | 19083 |
| mixed_256 | 3542 | 15125 | 15125 |
| table_fill_1024 | 3666 | 18542 | 18542 |
| table_copy_512 | 459 | 19042 | 19042 |
| table_grow_8 | 583 | 11708 | 11708 |
| small_const | 333 | 8500 | 8500 |

## How to read this

- A high `fuel` with a low wall-clock time (or vice versa) is **not** a defect:
  `cost-v1` prices logical work, not CPU cycles.
- Large `overhead` on tiny modules is fixed ABI cost, not per-instruction cost.
- To propose a cost change, follow Calibration Report -> Cost Model Proposal
  -> cost-v2 Design -> Independent Verification -> New Rule Identity.
