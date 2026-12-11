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
| arith_loop_1000 | arithmetic | 7003 | 3125 | 2458 | 0.79x | 57 | 382 |
| mem_store_512 | memory | 6147 | 4584 | 19666 | 4.29x | 69 | 394 |
| bulk_fill_1024 | bulk-memory | 142 | 22083 | 14833 | 0.67x | 51 | 344 |
| control_branch_1000 | control-flow | 7003 | 2167 | 2541 | 1.17x | 57 | 382 |
| call_loop_100 | function | 703 | 584 | 584 | 1.00x | 57 | 382 |
| bulk_copy_512 | bulk-memory | 78 | 541 | 459 | 0.85x | 52 | 345 |
| mixed_256 | mixed | 3075 | 3792 | 4000 | 1.05x | 69 | 394 |
| table_fill_1024 | table | 104 | 4125 | 4083 | 0.99x | 53 | 345 |
| table_copy_512 | table | 526 | 500 | 375 | 0.75x | 54 | 347 |
| table_grow_8 | table | 104 | 666 | 625 | 0.94x | 50 | 342 |
| small_const | small | 1 | 375 | 292 | 0.78x | 36 | 327 |

## Percentiles (instrumented, ns)

| workload | p50 | p95 | p99 |
| --- | --- | --- | --- |
| arith_loop_1000 | 2458 | 35709 | 35709 |
| mem_store_512 | 19666 | 36709 | 36709 |
| bulk_fill_1024 | 14833 | 42875 | 42875 |
| control_branch_1000 | 2541 | 17208 | 17208 |
| call_loop_100 | 584 | 14583 | 14583 |
| bulk_copy_512 | 459 | 20083 | 20083 |
| mixed_256 | 4000 | 18375 | 18375 |
| table_fill_1024 | 4083 | 15791 | 15791 |
| table_copy_512 | 375 | 18334 | 18334 |
| table_grow_8 | 625 | 12209 | 12209 |
| small_const | 292 | 9792 | 9792 |

## How to read this

- A high `fuel` with a low wall-clock time (or vice versa) is **not** a defect:
  `cost-v1` prices logical work, not CPU cycles.
- Large `overhead` on tiny modules is fixed ABI cost, not per-instruction cost.
- To propose a cost change, follow Calibration Report -> Cost Model Proposal
  -> cost-v2 Design -> Independent Verification -> New Rule Identity.
