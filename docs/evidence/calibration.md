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
| arith_loop_1000 | arithmetic | 7003 | 1958 | 2041 | 1.04x | 57 | 382 |
| mem_store_512 | memory | 6147 | 3917 | 3625 | 0.93x | 69 | 394 |
| bulk_fill_1024 | bulk-memory | 142 | 3292 | 3083 | 0.94x | 51 | 344 |
| control_branch_1000 | control-flow | 7003 | 1958 | 2125 | 1.09x | 57 | 382 |
| call_loop_100 | function | 703 | 541 | 500 | 0.92x | 57 | 382 |
| bulk_copy_512 | bulk-memory | 78 | 333 | 458 | 1.38x | 52 | 345 |
| mixed_256 | mixed | 3075 | 3292 | 4416 | 1.34x | 69 | 394 |
| table_fill_1024 | table | 104 | 3833 | 3791 | 0.99x | 53 | 345 |
| table_copy_512 | table | 526 | 458 | 459 | 1.00x | 54 | 347 |
| table_grow_8 | table | 104 | 583 | 542 | 0.93x | 50 | 342 |
| small_const | small | 1 | 375 | 333 | 0.89x | 36 | 327 |

## Percentiles (instrumented, ns)

| workload | p50 | p95 | p99 |
| --- | --- | --- | --- |
| arith_loop_1000 | 2041 | 13042 | 13042 |
| mem_store_512 | 3625 | 14792 | 14792 |
| bulk_fill_1024 | 3083 | 21417 | 21417 |
| control_branch_1000 | 2125 | 14667 | 14667 |
| call_loop_100 | 500 | 11625 | 11625 |
| bulk_copy_512 | 458 | 18791 | 18791 |
| mixed_256 | 4416 | 17916 | 17916 |
| table_fill_1024 | 3791 | 15917 | 15917 |
| table_copy_512 | 459 | 18708 | 18708 |
| table_grow_8 | 542 | 11417 | 11417 |
| small_const | 333 | 8792 | 8792 |

## How to read this

- A high `fuel` with a low wall-clock time (or vice versa) is **not** a defect:
  `cost-v1` prices logical work, not CPU cycles.
- Large `overhead` on tiny modules is fixed ABI cost, not per-instruction cost.
- To propose a cost change, follow Calibration Report -> Cost Model Proposal
  -> cost-v2 Design -> Independent Verification -> New Rule Identity.
