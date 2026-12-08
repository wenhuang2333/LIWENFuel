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
| arith_loop_1000 | arithmetic | 7003 | 4333 | 4167 | 0.96x | 57 | 382 |
| mem_store_512 | memory | 6147 | 8250 | 7292 | 0.88x | 69 | 394 |
| bulk_fill_1024 | bulk-memory | 142 | 5166 | 5416 | 1.05x | 51 | 344 |
| control_branch_1000 | control-flow | 7003 | 4250 | 4125 | 0.97x | 57 | 382 |
| call_loop_100 | function | 703 | 1166 | 1041 | 0.89x | 57 | 382 |
| bulk_copy_512 | bulk-memory | 78 | 917 | 1000 | 1.09x | 52 | 345 |
| mixed_256 | mixed | 3075 | 6167 | 7500 | 1.22x | 69 | 394 |
| table_fill_1024 | table | 104 | 10250 | 8583 | 0.84x | 53 | 345 |
| table_copy_512 | table | 526 | 959 | 958 | 1.00x | 54 | 347 |
| table_grow_8 | table | 104 | 1250 | 1584 | 1.27x | 50 | 342 |
| small_const | small | 1 | 667 | 958 | 1.44x | 36 | 327 |

## Percentiles (instrumented, ns)

| workload | p50 | p95 | p99 |
| --- | --- | --- | --- |
| arith_loop_1000 | 4167 | 27292 | 27292 |
| mem_store_512 | 7292 | 30459 | 30459 |
| bulk_fill_1024 | 5416 | 3124208 | 3124208 |
| control_branch_1000 | 4125 | 27542 | 27542 |
| call_loop_100 | 1041 | 21750 | 21750 |
| bulk_copy_512 | 1000 | 40417 | 40417 |
| mixed_256 | 7500 | 30833 | 30833 |
| table_fill_1024 | 8583 | 29041 | 29041 |
| table_copy_512 | 958 | 35750 | 35750 |
| table_grow_8 | 1584 | 35583 | 35583 |
| small_const | 958 | 17709 | 17709 |

## How to read this

- A high `fuel` with a low wall-clock time (or vice versa) is **not** a defect:
  `cost-v1` prices logical work, not CPU cycles.
- Large `overhead` on tiny modules is fixed ABI cost, not per-instruction cost.
- To propose a cost change, follow Calibration Report -> Cost Model Proposal
  -> cost-v2 Design -> Independent Verification -> New Rule Identity.
