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
| arith_loop_1000 | arithmetic | 7003 | 4375 | 4625 | 1.06x | 57 | 382 |
| mem_store_512 | memory | 6147 | 6875 | 8459 | 1.23x | 69 | 394 |
| bulk_fill_1024 | bulk-memory | 142 | 6959 | 6375 | 0.92x | 51 | 344 |
| control_branch_1000 | control-flow | 7003 | 3917 | 4625 | 1.18x | 57 | 382 |
| call_loop_100 | function | 703 | 1208 | 1167 | 0.97x | 57 | 382 |
| bulk_copy_512 | bulk-memory | 78 | 916 | 1000 | 1.09x | 52 | 345 |
| mixed_256 | mixed | 3075 | 7958 | 9458 | 1.19x | 69 | 394 |
| table_fill_1024 | table | 104 | 10292 | 8542 | 0.83x | 53 | 345 |
| table_copy_512 | table | 526 | 917 | 959 | 1.05x | 54 | 347 |
| table_grow_8 | table | 104 | 1542 | 1541 | 1.00x | 50 | 342 |
| small_const | small | 1 | 875 | 792 | 0.91x | 36 | 327 |

## Percentiles (instrumented, ns)

| workload | p50 | p95 | p99 |
| --- | --- | --- | --- |
| arith_loop_1000 | 4625 | 25000 | 25000 |
| mem_store_512 | 8459 | 34084 | 34084 |
| bulk_fill_1024 | 6375 | 42416 | 42416 |
| control_branch_1000 | 4625 | 24917 | 24917 |
| call_loop_100 | 1167 | 23375 | 23375 |
| bulk_copy_512 | 1000 | 40041 | 40041 |
| mixed_256 | 9458 | 32125 | 32125 |
| table_fill_1024 | 8542 | 28500 | 28500 |
| table_copy_512 | 959 | 33792 | 33792 |
| table_grow_8 | 1541 | 22209 | 22209 |
| small_const | 792 | 17333 | 17333 |

## How to read this

- A high `fuel` with a low wall-clock time (or vice versa) is **not** a defect:
  `cost-v1` prices logical work, not CPU cycles.
- Large `overhead` on tiny modules is fixed ABI cost, not per-instruction cost.
- To propose a cost change, follow Calibration Report -> Cost Model Proposal
  -> cost-v2 Design -> Independent Verification -> New Rule Identity.
