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
| arith_loop_1000 | arithmetic | 7003 | 2208 | 2250 | 1.02x | 57 | 382 |
| mem_store_512 | memory | 6147 | 4250 | 4041 | 0.95x | 69 | 394 |
| bulk_fill_1024 | bulk-memory | 142 | 2875 | 2833 | 0.99x | 51 | 344 |
| control_branch_1000 | control-flow | 7003 | 1916 | 2333 | 1.22x | 57 | 382 |
| call_loop_100 | function | 703 | 584 | 500 | 0.86x | 57 | 382 |
| bulk_copy_512 | bulk-memory | 78 | 500 | 500 | 1.00x | 52 | 345 |
| mixed_256 | mixed | 3075 | 3667 | 3500 | 0.95x | 69 | 394 |
| table_fill_1024 | table | 104 | 3916 | 3834 | 0.98x | 53 | 345 |
| table_copy_512 | table | 526 | 458 | 375 | 0.82x | 54 | 347 |
| table_grow_8 | table | 104 | 625 | 625 | 1.00x | 50 | 342 |
| small_const | small | 1 | 333 | 292 | 0.88x | 36 | 327 |

## Percentiles (instrumented, ns)

| workload | p50 | p95 | p99 |
| --- | --- | --- | --- |
| arith_loop_1000 | 2250 | 14250 | 14250 |
| mem_store_512 | 4041 | 15625 | 15625 |
| bulk_fill_1024 | 2833 | 21458 | 21458 |
| control_branch_1000 | 2333 | 14625 | 14625 |
| call_loop_100 | 500 | 11125 | 11125 |
| bulk_copy_512 | 500 | 21500 | 21500 |
| mixed_256 | 3500 | 15334 | 15334 |
| table_fill_1024 | 3834 | 14875 | 14875 |
| table_copy_512 | 375 | 17917 | 17917 |
| table_grow_8 | 625 | 11667 | 11667 |
| small_const | 292 | 8333 | 8333 |

## How to read this

- A high `fuel` with a low wall-clock time (or vice versa) is **not** a defect:
  `cost-v1` prices logical work, not CPU cycles.
- Large `overhead` on tiny modules is fixed ABI cost, not per-instruction cost.
- To propose a cost change, follow Calibration Report -> Cost Model Proposal
  -> cost-v2 Design -> Independent Verification -> New Rule Identity.
