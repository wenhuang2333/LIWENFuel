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
| arith_loop_1000 | arithmetic | 7003 | 1959 | 2125 | 1.08x | 57 | 382 |
| mem_store_512 | memory | 6147 | 3708 | 3583 | 0.97x | 69 | 394 |
| bulk_fill_1024 | bulk-memory | 142 | 2875 | 2959 | 1.03x | 51 | 344 |
| control_branch_1000 | control-flow | 7003 | 2041 | 1959 | 0.96x | 57 | 382 |
| call_loop_100 | function | 703 | 542 | 542 | 1.00x | 57 | 382 |
| bulk_copy_512 | bulk-memory | 78 | 458 | 458 | 1.00x | 52 | 345 |
| mixed_256 | mixed | 3075 | 3416 | 3083 | 0.90x | 69 | 394 |
| table_fill_1024 | table | 104 | 3833 | 3792 | 0.99x | 53 | 345 |
| table_copy_512 | table | 526 | 375 | 417 | 1.11x | 54 | 347 |
| table_grow_8 | table | 104 | 708 | 500 | 0.71x | 50 | 342 |
| small_const | small | 1 | 334 | 334 | 1.00x | 36 | 327 |

## Percentiles (instrumented, ns)

| workload | p50 | p95 | p99 |
| --- | --- | --- | --- |
| arith_loop_1000 | 2125 | 12000 | 12000 |
| mem_store_512 | 3583 | 15125 | 15125 |
| bulk_fill_1024 | 2959 | 21166 | 21166 |
| control_branch_1000 | 1959 | 11833 | 11833 |
| call_loop_100 | 542 | 11500 | 11500 |
| bulk_copy_512 | 458 | 18333 | 18333 |
| mixed_256 | 3083 | 17667 | 17667 |
| table_fill_1024 | 3792 | 13958 | 13958 |
| table_copy_512 | 417 | 18417 | 18417 |
| table_grow_8 | 500 | 11792 | 11792 |
| small_const | 334 | 8416 | 8416 |

## How to read this

- A high `fuel` with a low wall-clock time (or vice versa) is **not** a defect:
  `cost-v1` prices logical work, not CPU cycles.
- Large `overhead` on tiny modules is fixed ABI cost, not per-instruction cost.
- To propose a cost change, follow Calibration Report -> Cost Model Proposal
  -> cost-v2 Design -> Independent Verification -> New Rule Identity.
