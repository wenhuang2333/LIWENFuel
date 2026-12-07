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
| arith_loop_1000 | arithmetic | 7003 | 2125 | 2209 | 1.04x | 57 | 382 |
| mem_store_512 | memory | 6147 | 3958 | 4125 | 1.04x | 69 | 394 |
| bulk_fill_1024 | bulk-memory | 142 | 3083 | 2917 | 0.95x | 51 | 344 |
| control_branch_1000 | control-flow | 7003 | 2084 | 2166 | 1.04x | 57 | 382 |
| call_loop_100 | function | 703 | 541 | 500 | 0.92x | 57 | 382 |
| bulk_copy_512 | bulk-memory | 78 | 500 | 458 | 0.92x | 52 | 345 |
| mixed_256 | mixed | 3075 | 3541 | 3709 | 1.05x | 69 | 394 |
| table_fill_1024 | table | 104 | 3917 | 3875 | 0.99x | 53 | 345 |
| table_copy_512 | table | 526 | 458 | 458 | 1.00x | 54 | 347 |
| table_grow_8 | table | 104 | 584 | 542 | 0.93x | 50 | 342 |
| small_const | small | 1 | 333 | 375 | 1.13x | 36 | 327 |

## Percentiles (instrumented, ns)

| workload | p50 | p95 | p99 |
| --- | --- | --- | --- |
| arith_loop_1000 | 2209 | 14125 | 14125 |
| mem_store_512 | 4125 | 16041 | 16041 |
| bulk_fill_1024 | 2917 | 20375 | 20375 |
| control_branch_1000 | 2166 | 14458 | 14458 |
| call_loop_100 | 500 | 11750 | 11750 |
| bulk_copy_512 | 458 | 19709 | 19709 |
| mixed_256 | 3709 | 17167 | 17167 |
| table_fill_1024 | 3875 | 14542 | 14542 |
| table_copy_512 | 458 | 16708 | 16708 |
| table_grow_8 | 542 | 11584 | 11584 |
| small_const | 375 | 8750 | 8750 |

## How to read this

- A high `fuel` with a low wall-clock time (or vice versa) is **not** a defect:
  `cost-v1` prices logical work, not CPU cycles.
- Large `overhead` on tiny modules is fixed ABI cost, not per-instruction cost.
- To propose a cost change, follow Calibration Report -> Cost Model Proposal
  -> cost-v2 Design -> Independent Verification -> New Rule Identity.
