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
| arith_loop_1000 | arithmetic | 7003 | 2375 | 2541 | 1.07x | 57 | 382 |
| mem_store_512 | memory | 6147 | 4541 | 4750 | 1.05x | 69 | 394 |
| bulk_fill_1024 | bulk-memory | 142 | 3750 | 3625 | 0.97x | 51 | 344 |
| control_branch_1000 | control-flow | 7003 | 2417 | 2459 | 1.02x | 57 | 382 |
| call_loop_100 | function | 703 | 625 | 666 | 1.07x | 57 | 382 |
| bulk_copy_512 | bulk-memory | 78 | 500 | 542 | 1.08x | 52 | 345 |
| mixed_256 | mixed | 3075 | 3958 | 4042 | 1.02x | 69 | 394 |
| table_fill_1024 | table | 104 | 4666 | 4583 | 0.98x | 53 | 345 |
| table_copy_512 | table | 526 | 500 | 541 | 1.08x | 54 | 347 |
| table_grow_8 | table | 104 | 791 | 791 | 1.00x | 50 | 342 |
| small_const | small | 1 | 458 | 375 | 0.82x | 36 | 327 |

## Percentiles (instrumented, ns)

| workload | p50 | p95 | p99 |
| --- | --- | --- | --- |
| arith_loop_1000 | 2541 | 15750 | 15750 |
| mem_store_512 | 4750 | 18625 | 18625 |
| bulk_fill_1024 | 3625 | 26417 | 26417 |
| control_branch_1000 | 2459 | 15875 | 15875 |
| call_loop_100 | 666 | 13959 | 13959 |
| bulk_copy_512 | 542 | 21084 | 21084 |
| mixed_256 | 4042 | 17875 | 17875 |
| table_fill_1024 | 4583 | 17250 | 17250 |
| table_copy_512 | 541 | 22041 | 22041 |
| table_grow_8 | 791 | 17167 | 17167 |
| small_const | 375 | 9500 | 9500 |

## How to read this

- A high `fuel` with a low wall-clock time (or vice versa) is **not** a defect:
  `cost-v1` prices logical work, not CPU cycles.
- Large `overhead` on tiny modules is fixed ABI cost, not per-instruction cost.
- To propose a cost change, follow Calibration Report -> Cost Model Proposal
  -> cost-v2 Design -> Independent Verification -> New Rule Identity.
