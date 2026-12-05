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
| arith_loop_1000 | arithmetic | 7003 | 2125 | 2208 | 1.04x | 57 | 382 |
| mem_store_512 | memory | 6147 | 4167 | 4250 | 1.02x | 69 | 394 |
| bulk_fill_1024 | bulk-memory | 142 | 3292 | 2833 | 0.86x | 51 | 344 |
| control_branch_1000 | control-flow | 7003 | 1958 | 2125 | 1.09x | 57 | 382 |
| call_loop_100 | function | 703 | 542 | 500 | 0.92x | 57 | 382 |
| bulk_copy_512 | bulk-memory | 78 | 416 | 375 | 0.90x | 52 | 345 |
| mixed_256 | mixed | 3075 | 3417 | 3917 | 1.15x | 69 | 394 |
| table_fill_1024 | table | 104 | 3875 | 3833 | 0.99x | 53 | 345 |
| table_copy_512 | table | 526 | 458 | 458 | 1.00x | 54 | 347 |
| table_grow_8 | table | 104 | 625 | 625 | 1.00x | 50 | 342 |
| small_const | small | 1 | 375 | 333 | 0.89x | 36 | 327 |

## Percentiles (instrumented, ns)

| workload | p50 | p95 | p99 |
| --- | --- | --- | --- |
| arith_loop_1000 | 2208 | 13500 | 13500 |
| mem_store_512 | 4250 | 18583 | 18583 |
| bulk_fill_1024 | 2833 | 21375 | 21375 |
| control_branch_1000 | 2125 | 14459 | 14459 |
| call_loop_100 | 500 | 14708 | 14708 |
| bulk_copy_512 | 375 | 17958 | 17958 |
| mixed_256 | 3917 | 16834 | 16834 |
| table_fill_1024 | 3833 | 16084 | 16084 |
| table_copy_512 | 458 | 18458 | 18458 |
| table_grow_8 | 625 | 13458 | 13458 |
| small_const | 333 | 9250 | 9250 |

## How to read this

- A high `fuel` with a low wall-clock time (or vice versa) is **not** a defect:
  `cost-v1` prices logical work, not CPU cycles.
- Large `overhead` on tiny modules is fixed ABI cost, not per-instruction cost.
- To propose a cost change, follow Calibration Report -> Cost Model Proposal
  -> cost-v2 Design -> Independent Verification -> New Rule Identity.
