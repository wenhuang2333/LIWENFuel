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
| arith_loop_1000 | arithmetic | 7003 | 1959 | 1958 | 1.00x | 57 | 382 |
| mem_store_512 | memory | 6147 | 3750 | 4000 | 1.07x | 69 | 394 |
| bulk_fill_1024 | bulk-memory | 142 | 3209 | 2958 | 0.92x | 51 | 344 |
| control_branch_1000 | control-flow | 7003 | 1958 | 2125 | 1.09x | 57 | 382 |
| call_loop_100 | function | 703 | 542 | 541 | 1.00x | 57 | 382 |
| bulk_copy_512 | bulk-memory | 78 | 458 | 458 | 1.00x | 52 | 345 |
| mixed_256 | mixed | 3075 | 3416 | 3583 | 1.05x | 69 | 394 |
| table_fill_1024 | table | 104 | 3583 | 3833 | 1.07x | 53 | 345 |
| table_copy_512 | table | 526 | 416 | 500 | 1.20x | 54 | 347 |
| table_grow_8 | table | 104 | 583 | 583 | 1.00x | 50 | 342 |
| small_const | small | 1 | 375 | 333 | 0.89x | 36 | 327 |

## Percentiles (instrumented, ns)

| workload | p50 | p95 | p99 |
| --- | --- | --- | --- |
| arith_loop_1000 | 1958 | 13250 | 13250 |
| mem_store_512 | 4000 | 16834 | 16834 |
| bulk_fill_1024 | 2958 | 22334 | 22334 |
| control_branch_1000 | 2125 | 13417 | 13417 |
| call_loop_100 | 541 | 11667 | 11667 |
| bulk_copy_512 | 458 | 20000 | 20000 |
| mixed_256 | 3583 | 14583 | 14583 |
| table_fill_1024 | 3833 | 15417 | 15417 |
| table_copy_512 | 500 | 19292 | 19292 |
| table_grow_8 | 583 | 11334 | 11334 |
| small_const | 333 | 8042 | 8042 |

## How to read this

- A high `fuel` with a low wall-clock time (or vice versa) is **not** a defect:
  `cost-v1` prices logical work, not CPU cycles.
- Large `overhead` on tiny modules is fixed ABI cost, not per-instruction cost.
- To propose a cost change, follow Calibration Report -> Cost Model Proposal
  -> cost-v2 Design -> Independent Verification -> New Rule Identity.
