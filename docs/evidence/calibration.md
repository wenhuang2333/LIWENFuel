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
| arith_loop_1000 | arithmetic | 7003 | 2167 | 2375 | 1.10x | 57 | 382 |
| mem_store_512 | memory | 6147 | 4167 | 3958 | 0.95x | 69 | 394 |
| bulk_fill_1024 | bulk-memory | 142 | 3125 | 2917 | 0.93x | 51 | 344 |
| control_branch_1000 | control-flow | 7003 | 2250 | 2250 | 1.00x | 57 | 382 |
| call_loop_100 | function | 703 | 625 | 583 | 0.93x | 57 | 382 |
| bulk_copy_512 | bulk-memory | 78 | 459 | 500 | 1.09x | 52 | 345 |
| mixed_256 | mixed | 3075 | 3542 | 3500 | 0.99x | 69 | 394 |
| table_fill_1024 | table | 104 | 4334 | 4083 | 0.94x | 53 | 345 |
| table_copy_512 | table | 526 | 458 | 458 | 1.00x | 54 | 347 |
| table_grow_8 | table | 104 | 625 | 792 | 1.27x | 50 | 342 |
| small_const | small | 1 | 417 | 375 | 0.90x | 36 | 327 |

## Percentiles (instrumented, ns)

| workload | p50 | p95 | p99 |
| --- | --- | --- | --- |
| arith_loop_1000 | 2375 | 14834 | 14834 |
| mem_store_512 | 3958 | 17125 | 17125 |
| bulk_fill_1024 | 2917 | 23875 | 23875 |
| control_branch_1000 | 2250 | 14000 | 14000 |
| call_loop_100 | 583 | 12625 | 12625 |
| bulk_copy_512 | 500 | 20125 | 20125 |
| mixed_256 | 3500 | 15959 | 15959 |
| table_fill_1024 | 4083 | 17084 | 17084 |
| table_copy_512 | 458 | 21000 | 21000 |
| table_grow_8 | 792 | 14041 | 14041 |
| small_const | 375 | 8792 | 8792 |

## How to read this

- A high `fuel` with a low wall-clock time (or vice versa) is **not** a defect:
  `cost-v1` prices logical work, not CPU cycles.
- Large `overhead` on tiny modules is fixed ABI cost, not per-instruction cost.
- To propose a cost change, follow Calibration Report -> Cost Model Proposal
  -> cost-v2 Design -> Independent Verification -> New Rule Identity.
