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
| arith_loop_1000 | arithmetic | 7003 | 2208 | 2208 | 1.00x | 57 | 382 |
| mem_store_512 | memory | 6147 | 4291 | 4083 | 0.95x | 69 | 394 |
| bulk_fill_1024 | bulk-memory | 142 | 3291 | 3250 | 0.99x | 51 | 344 |
| control_branch_1000 | control-flow | 7003 | 2084 | 2375 | 1.14x | 57 | 382 |
| call_loop_100 | function | 703 | 583 | 583 | 1.00x | 57 | 382 |
| bulk_copy_512 | bulk-memory | 78 | 458 | 458 | 1.00x | 52 | 345 |
| mixed_256 | mixed | 3075 | 3791 | 3750 | 0.99x | 69 | 394 |
| table_fill_1024 | table | 104 | 4500 | 4084 | 0.91x | 53 | 345 |
| table_copy_512 | table | 526 | 459 | 417 | 0.91x | 54 | 347 |
| table_grow_8 | table | 104 | 709 | 584 | 0.82x | 50 | 342 |
| small_const | small | 1 | 333 | 375 | 1.13x | 36 | 327 |

## Percentiles (instrumented, ns)

| workload | p50 | p95 | p99 |
| --- | --- | --- | --- |
| arith_loop_1000 | 2208 | 15250 | 15250 |
| mem_store_512 | 4083 | 16625 | 16625 |
| bulk_fill_1024 | 3250 | 26541 | 26541 |
| control_branch_1000 | 2375 | 14042 | 14042 |
| call_loop_100 | 583 | 12583 | 12583 |
| bulk_copy_512 | 458 | 19958 | 19958 |
| mixed_256 | 3750 | 17292 | 17292 |
| table_fill_1024 | 4084 | 16791 | 16791 |
| table_copy_512 | 417 | 19750 | 19750 |
| table_grow_8 | 584 | 13125 | 13125 |
| small_const | 375 | 8833 | 8833 |

## How to read this

- A high `fuel` with a low wall-clock time (or vice versa) is **not** a defect:
  `cost-v1` prices logical work, not CPU cycles.
- Large `overhead` on tiny modules is fixed ABI cost, not per-instruction cost.
- To propose a cost change, follow Calibration Report -> Cost Model Proposal
  -> cost-v2 Design -> Independent Verification -> New Rule Identity.
