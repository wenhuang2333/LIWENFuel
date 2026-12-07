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
| arith_loop_1000 | arithmetic | 7003 | 2791 | 2959 | 1.06x | 57 | 382 |
| mem_store_512 | memory | 6147 | 4375 | 4625 | 1.06x | 69 | 394 |
| bulk_fill_1024 | bulk-memory | 142 | 3292 | 3458 | 1.05x | 51 | 344 |
| control_branch_1000 | control-flow | 7003 | 2541 | 2750 | 1.08x | 57 | 382 |
| call_loop_100 | function | 703 | 625 | 625 | 1.00x | 57 | 382 |
| bulk_copy_512 | bulk-memory | 78 | 541 | 625 | 1.16x | 52 | 345 |
| mixed_256 | mixed | 3075 | 4000 | 3583 | 0.90x | 69 | 394 |
| table_fill_1024 | table | 104 | 4708 | 4667 | 0.99x | 53 | 345 |
| table_copy_512 | table | 526 | 625 | 500 | 0.80x | 54 | 347 |
| table_grow_8 | table | 104 | 750 | 750 | 1.00x | 50 | 342 |
| small_const | small | 1 | 417 | 375 | 0.90x | 36 | 327 |

## Percentiles (instrumented, ns)

| workload | p50 | p95 | p99 |
| --- | --- | --- | --- |
| arith_loop_1000 | 2959 | 17875 | 17875 |
| mem_store_512 | 4625 | 19208 | 19208 |
| bulk_fill_1024 | 3458 | 26750 | 26750 |
| control_branch_1000 | 2750 | 16708 | 16708 |
| call_loop_100 | 625 | 13833 | 13833 |
| bulk_copy_512 | 625 | 23083 | 23083 |
| mixed_256 | 3583 | 18166 | 18166 |
| table_fill_1024 | 4667 | 17750 | 17750 |
| table_copy_512 | 500 | 21083 | 21083 |
| table_grow_8 | 750 | 14708 | 14708 |
| small_const | 375 | 11208 | 11208 |

## How to read this

- A high `fuel` with a low wall-clock time (or vice versa) is **not** a defect:
  `cost-v1` prices logical work, not CPU cycles.
- Large `overhead` on tiny modules is fixed ABI cost, not per-instruction cost.
- To propose a cost change, follow Calibration Report -> Cost Model Proposal
  -> cost-v2 Design -> Independent Verification -> New Rule Identity.
