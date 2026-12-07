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
| arith_loop_1000 | arithmetic | 7003 | 2625 | 2750 | 1.05x | 57 | 382 |
| mem_store_512 | memory | 6147 | 4750 | 4750 | 1.00x | 69 | 394 |
| bulk_fill_1024 | bulk-memory | 142 | 3334 | 3584 | 1.07x | 51 | 344 |
| control_branch_1000 | control-flow | 7003 | 2542 | 2750 | 1.08x | 57 | 382 |
| call_loop_100 | function | 703 | 625 | 708 | 1.13x | 57 | 382 |
| bulk_copy_512 | bulk-memory | 78 | 459 | 584 | 1.27x | 52 | 345 |
| mixed_256 | mixed | 3075 | 4000 | 4250 | 1.06x | 69 | 394 |
| table_fill_1024 | table | 104 | 4750 | 4666 | 0.98x | 53 | 345 |
| table_copy_512 | table | 526 | 458 | 500 | 1.09x | 54 | 347 |
| table_grow_8 | table | 104 | 625 | 791 | 1.27x | 50 | 342 |
| small_const | small | 1 | 417 | 375 | 0.90x | 36 | 327 |

## Percentiles (instrumented, ns)

| workload | p50 | p95 | p99 |
| --- | --- | --- | --- |
| arith_loop_1000 | 2750 | 15958 | 15958 |
| mem_store_512 | 4750 | 21375 | 21375 |
| bulk_fill_1024 | 3584 | 27375 | 27375 |
| control_branch_1000 | 2750 | 15875 | 15875 |
| call_loop_100 | 708 | 14791 | 14791 |
| bulk_copy_512 | 584 | 22417 | 22417 |
| mixed_256 | 4250 | 21459 | 21459 |
| table_fill_1024 | 4666 | 17500 | 17500 |
| table_copy_512 | 500 | 19500 | 19500 |
| table_grow_8 | 791 | 14000 | 14000 |
| small_const | 375 | 9500 | 9500 |

## How to read this

- A high `fuel` with a low wall-clock time (or vice versa) is **not** a defect:
  `cost-v1` prices logical work, not CPU cycles.
- Large `overhead` on tiny modules is fixed ABI cost, not per-instruction cost.
- To propose a cost change, follow Calibration Report -> Cost Model Proposal
  -> cost-v2 Design -> Independent Verification -> New Rule Identity.
