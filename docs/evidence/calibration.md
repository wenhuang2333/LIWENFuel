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
| arith_loop_1000 | arithmetic | 7003 | 2375 | 2542 | 1.07x | 57 | 382 |
| mem_store_512 | memory | 6147 | 4292 | 4250 | 0.99x | 69 | 394 |
| bulk_fill_1024 | bulk-memory | 142 | 3208 | 3417 | 1.07x | 51 | 344 |
| control_branch_1000 | control-flow | 7003 | 2458 | 2625 | 1.07x | 57 | 382 |
| call_loop_100 | function | 703 | 625 | 583 | 0.93x | 57 | 382 |
| bulk_copy_512 | bulk-memory | 78 | 417 | 583 | 1.40x | 52 | 345 |
| mixed_256 | mixed | 3075 | 4166 | 4292 | 1.03x | 69 | 394 |
| table_fill_1024 | table | 104 | 4750 | 4625 | 0.97x | 53 | 345 |
| table_copy_512 | table | 526 | 459 | 459 | 1.00x | 54 | 347 |
| table_grow_8 | table | 104 | 708 | 708 | 1.00x | 50 | 342 |
| small_const | small | 1 | 458 | 416 | 0.91x | 36 | 327 |

## Percentiles (instrumented, ns)

| workload | p50 | p95 | p99 |
| --- | --- | --- | --- |
| arith_loop_1000 | 2542 | 15250 | 15250 |
| mem_store_512 | 4250 | 17833 | 17833 |
| bulk_fill_1024 | 3417 | 24125 | 24125 |
| control_branch_1000 | 2625 | 16500 | 16500 |
| call_loop_100 | 583 | 13041 | 13041 |
| bulk_copy_512 | 583 | 21750 | 21750 |
| mixed_256 | 4292 | 19250 | 19250 |
| table_fill_1024 | 4625 | 17959 | 17959 |
| table_copy_512 | 459 | 20625 | 20625 |
| table_grow_8 | 708 | 14917 | 14917 |
| small_const | 416 | 9459 | 9459 |

## How to read this

- A high `fuel` with a low wall-clock time (or vice versa) is **not** a defect:
  `cost-v1` prices logical work, not CPU cycles.
- Large `overhead` on tiny modules is fixed ABI cost, not per-instruction cost.
- To propose a cost change, follow Calibration Report -> Cost Model Proposal
  -> cost-v2 Design -> Independent Verification -> New Rule Identity.
