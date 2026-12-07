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
| arith_loop_1000 | arithmetic | 7003 | 2416 | 2583 | 1.07x | 57 | 382 |
| mem_store_512 | memory | 6147 | 4583 | 4334 | 0.95x | 69 | 394 |
| bulk_fill_1024 | bulk-memory | 142 | 4541 | 3208 | 0.71x | 51 | 344 |
| control_branch_1000 | control-flow | 7003 | 2375 | 2583 | 1.09x | 57 | 382 |
| call_loop_100 | function | 703 | 666 | 625 | 0.94x | 57 | 382 |
| bulk_copy_512 | bulk-memory | 78 | 583 | 542 | 0.93x | 52 | 345 |
| mixed_256 | mixed | 3075 | 3583 | 4875 | 1.36x | 69 | 394 |
| table_fill_1024 | table | 104 | 4792 | 4625 | 0.97x | 53 | 345 |
| table_copy_512 | table | 526 | 542 | 541 | 1.00x | 54 | 347 |
| table_grow_8 | table | 104 | 792 | 750 | 0.95x | 50 | 342 |
| small_const | small | 1 | 417 | 375 | 0.90x | 36 | 327 |

## Percentiles (instrumented, ns)

| workload | p50 | p95 | p99 |
| --- | --- | --- | --- |
| arith_loop_1000 | 2583 | 15750 | 15750 |
| mem_store_512 | 4334 | 17875 | 17875 |
| bulk_fill_1024 | 3208 | 24666 | 24666 |
| control_branch_1000 | 2583 | 15625 | 15625 |
| call_loop_100 | 625 | 13917 | 13917 |
| bulk_copy_512 | 542 | 21084 | 21084 |
| mixed_256 | 4875 | 22333 | 22333 |
| table_fill_1024 | 4625 | 17500 | 17500 |
| table_copy_512 | 541 | 23125 | 23125 |
| table_grow_8 | 750 | 13667 | 13667 |
| small_const | 375 | 9292 | 9292 |

## How to read this

- A high `fuel` with a low wall-clock time (or vice versa) is **not** a defect:
  `cost-v1` prices logical work, not CPU cycles.
- Large `overhead` on tiny modules is fixed ABI cost, not per-instruction cost.
- To propose a cost change, follow Calibration Report -> Cost Model Proposal
  -> cost-v2 Design -> Independent Verification -> New Rule Identity.
