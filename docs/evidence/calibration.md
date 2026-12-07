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
| arith_loop_1000 | arithmetic | 7003 | 2417 | 2542 | 1.05x | 57 | 382 |
| mem_store_512 | memory | 6147 | 4750 | 4583 | 0.96x | 69 | 394 |
| bulk_fill_1024 | bulk-memory | 142 | 3542 | 3458 | 0.98x | 51 | 344 |
| control_branch_1000 | control-flow | 7003 | 2417 | 2583 | 1.07x | 57 | 382 |
| call_loop_100 | function | 703 | 667 | 500 | 0.75x | 57 | 382 |
| bulk_copy_512 | bulk-memory | 78 | 458 | 500 | 1.09x | 52 | 345 |
| mixed_256 | mixed | 3075 | 4125 | 3708 | 0.90x | 69 | 394 |
| table_fill_1024 | table | 104 | 4792 | 4500 | 0.94x | 53 | 345 |
| table_copy_512 | table | 526 | 583 | 500 | 0.86x | 54 | 347 |
| table_grow_8 | table | 104 | 708 | 625 | 0.88x | 50 | 342 |
| small_const | small | 1 | 375 | 333 | 0.89x | 36 | 327 |

## Percentiles (instrumented, ns)

| workload | p50 | p95 | p99 |
| --- | --- | --- | --- |
| arith_loop_1000 | 2542 | 15625 | 15625 |
| mem_store_512 | 4583 | 18458 | 18458 |
| bulk_fill_1024 | 3458 | 24500 | 24500 |
| control_branch_1000 | 2583 | 16750 | 16750 |
| call_loop_100 | 500 | 13417 | 13417 |
| bulk_copy_512 | 500 | 21834 | 21834 |
| mixed_256 | 3708 | 17750 | 17750 |
| table_fill_1024 | 4500 | 17666 | 17666 |
| table_copy_512 | 500 | 20792 | 20792 |
| table_grow_8 | 625 | 14666 | 14666 |
| small_const | 333 | 9084 | 9084 |

## How to read this

- A high `fuel` with a low wall-clock time (or vice versa) is **not** a defect:
  `cost-v1` prices logical work, not CPU cycles.
- Large `overhead` on tiny modules is fixed ABI cost, not per-instruction cost.
- To propose a cost change, follow Calibration Report -> Cost Model Proposal
  -> cost-v2 Design -> Independent Verification -> New Rule Identity.
