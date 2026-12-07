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
| arith_loop_1000 | arithmetic | 7003 | 2333 | 2583 | 1.11x | 57 | 382 |
| mem_store_512 | memory | 6147 | 3958 | 4875 | 1.23x | 69 | 394 |
| bulk_fill_1024 | bulk-memory | 142 | 3625 | 3666 | 1.01x | 51 | 344 |
| control_branch_1000 | control-flow | 7003 | 2375 | 2584 | 1.09x | 57 | 382 |
| call_loop_100 | function | 703 | 667 | 625 | 0.94x | 57 | 382 |
| bulk_copy_512 | bulk-memory | 78 | 583 | 500 | 0.86x | 52 | 345 |
| mixed_256 | mixed | 3075 | 4084 | 3750 | 0.92x | 69 | 394 |
| table_fill_1024 | table | 104 | 4750 | 4458 | 0.94x | 53 | 345 |
| table_copy_512 | table | 526 | 541 | 459 | 0.85x | 54 | 347 |
| table_grow_8 | table | 104 | 666 | 583 | 0.88x | 50 | 342 |
| small_const | small | 1 | 417 | 375 | 0.90x | 36 | 327 |

## Percentiles (instrumented, ns)

| workload | p50 | p95 | p99 |
| --- | --- | --- | --- |
| arith_loop_1000 | 2583 | 14125 | 14125 |
| mem_store_512 | 4875 | 17458 | 17458 |
| bulk_fill_1024 | 3666 | 24083 | 24083 |
| control_branch_1000 | 2584 | 15917 | 15917 |
| call_loop_100 | 625 | 14375 | 14375 |
| bulk_copy_512 | 500 | 22166 | 22166 |
| mixed_256 | 3750 | 16583 | 16583 |
| table_fill_1024 | 4458 | 18042 | 18042 |
| table_copy_512 | 459 | 21250 | 21250 |
| table_grow_8 | 583 | 14166 | 14166 |
| small_const | 375 | 10041 | 10041 |

## How to read this

- A high `fuel` with a low wall-clock time (or vice versa) is **not** a defect:
  `cost-v1` prices logical work, not CPU cycles.
- Large `overhead` on tiny modules is fixed ABI cost, not per-instruction cost.
- To propose a cost change, follow Calibration Report -> Cost Model Proposal
  -> cost-v2 Design -> Independent Verification -> New Rule Identity.
