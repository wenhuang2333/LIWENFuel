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
| arith_loop_1000 | arithmetic | 7003 | 2416 | 2584 | 1.07x | 57 | 382 |
| mem_store_512 | memory | 6147 | 4125 | 4416 | 1.07x | 69 | 394 |
| bulk_fill_1024 | bulk-memory | 142 | 3125 | 3208 | 1.03x | 51 | 344 |
| control_branch_1000 | control-flow | 7003 | 2458 | 2542 | 1.03x | 57 | 382 |
| call_loop_100 | function | 703 | 667 | 625 | 0.94x | 57 | 382 |
| bulk_copy_512 | bulk-memory | 78 | 500 | 500 | 1.00x | 52 | 345 |
| mixed_256 | mixed | 3075 | 3917 | 3875 | 0.99x | 69 | 394 |
| table_fill_1024 | table | 104 | 4667 | 4667 | 1.00x | 53 | 345 |
| table_copy_512 | table | 526 | 542 | 500 | 0.92x | 54 | 347 |
| table_grow_8 | table | 104 | 792 | 791 | 1.00x | 50 | 342 |
| small_const | small | 1 | 500 | 458 | 0.92x | 36 | 327 |

## Percentiles (instrumented, ns)

| workload | p50 | p95 | p99 |
| --- | --- | --- | --- |
| arith_loop_1000 | 2584 | 15333 | 15333 |
| mem_store_512 | 4416 | 18666 | 18666 |
| bulk_fill_1024 | 3208 | 25541 | 25541 |
| control_branch_1000 | 2542 | 15583 | 15583 |
| call_loop_100 | 625 | 14666 | 14666 |
| bulk_copy_512 | 500 | 22917 | 22917 |
| mixed_256 | 3875 | 18000 | 18000 |
| table_fill_1024 | 4667 | 19333 | 19333 |
| table_copy_512 | 500 | 21875 | 21875 |
| table_grow_8 | 791 | 17625 | 17625 |
| small_const | 458 | 9500 | 9500 |

## How to read this

- A high `fuel` with a low wall-clock time (or vice versa) is **not** a defect:
  `cost-v1` prices logical work, not CPU cycles.
- Large `overhead` on tiny modules is fixed ABI cost, not per-instruction cost.
- To propose a cost change, follow Calibration Report -> Cost Model Proposal
  -> cost-v2 Design -> Independent Verification -> New Rule Identity.
