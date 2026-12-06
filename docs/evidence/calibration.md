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
| arith_loop_1000 | arithmetic | 7003 | 2542 | 2834 | 1.11x | 57 | 382 |
| mem_store_512 | memory | 6147 | 4458 | 4375 | 0.98x | 69 | 394 |
| bulk_fill_1024 | bulk-memory | 142 | 3375 | 3375 | 1.00x | 51 | 344 |
| control_branch_1000 | control-flow | 7003 | 2417 | 2542 | 1.05x | 57 | 382 |
| call_loop_100 | function | 703 | 667 | 667 | 1.00x | 57 | 382 |
| bulk_copy_512 | bulk-memory | 78 | 458 | 500 | 1.09x | 52 | 345 |
| mixed_256 | mixed | 3075 | 5208 | 3791 | 0.73x | 69 | 394 |
| table_fill_1024 | table | 104 | 4708 | 4625 | 0.98x | 53 | 345 |
| table_copy_512 | table | 526 | 500 | 458 | 0.92x | 54 | 347 |
| table_grow_8 | table | 104 | 583 | 625 | 1.07x | 50 | 342 |
| small_const | small | 1 | 500 | 375 | 0.75x | 36 | 327 |

## Percentiles (instrumented, ns)

| workload | p50 | p95 | p99 |
| --- | --- | --- | --- |
| arith_loop_1000 | 2834 | 19375 | 19375 |
| mem_store_512 | 4375 | 17625 | 17625 |
| bulk_fill_1024 | 3375 | 25625 | 25625 |
| control_branch_1000 | 2542 | 15750 | 15750 |
| call_loop_100 | 667 | 14000 | 14000 |
| bulk_copy_512 | 500 | 22791 | 22791 |
| mixed_256 | 3791 | 16916 | 16916 |
| table_fill_1024 | 4625 | 17083 | 17083 |
| table_copy_512 | 458 | 20916 | 20916 |
| table_grow_8 | 625 | 13042 | 13042 |
| small_const | 375 | 11250 | 11250 |

## How to read this

- A high `fuel` with a low wall-clock time (or vice versa) is **not** a defect:
  `cost-v1` prices logical work, not CPU cycles.
- Large `overhead` on tiny modules is fixed ABI cost, not per-instruction cost.
- To propose a cost change, follow Calibration Report -> Cost Model Proposal
  -> cost-v2 Design -> Independent Verification -> New Rule Identity.
