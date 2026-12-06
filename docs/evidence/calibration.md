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
| arith_loop_1000 | arithmetic | 7003 | 2750 | 2708 | 0.98x | 57 | 382 |
| mem_store_512 | memory | 6147 | 4500 | 4500 | 1.00x | 69 | 394 |
| bulk_fill_1024 | bulk-memory | 142 | 3542 | 3542 | 1.00x | 51 | 344 |
| control_branch_1000 | control-flow | 7003 | 2625 | 2750 | 1.05x | 57 | 382 |
| call_loop_100 | function | 703 | 667 | 750 | 1.12x | 57 | 382 |
| bulk_copy_512 | bulk-memory | 78 | 542 | 666 | 1.23x | 52 | 345 |
| mixed_256 | mixed | 3075 | 4500 | 3917 | 0.87x | 69 | 394 |
| table_fill_1024 | table | 104 | 4750 | 4708 | 0.99x | 53 | 345 |
| table_copy_512 | table | 526 | 583 | 500 | 0.86x | 54 | 347 |
| table_grow_8 | table | 104 | 750 | 750 | 1.00x | 50 | 342 |
| small_const | small | 1 | 500 | 375 | 0.75x | 36 | 327 |

## Percentiles (instrumented, ns)

| workload | p50 | p95 | p99 |
| --- | --- | --- | --- |
| arith_loop_1000 | 2708 | 15792 | 15792 |
| mem_store_512 | 4500 | 18417 | 18417 |
| bulk_fill_1024 | 3542 | 25875 | 25875 |
| control_branch_1000 | 2750 | 16750 | 16750 |
| call_loop_100 | 750 | 14917 | 14917 |
| bulk_copy_512 | 666 | 25459 | 25459 |
| mixed_256 | 3917 | 17959 | 17959 |
| table_fill_1024 | 4708 | 18917 | 18917 |
| table_copy_512 | 500 | 21625 | 21625 |
| table_grow_8 | 750 | 15042 | 15042 |
| small_const | 375 | 9709 | 9709 |

## How to read this

- A high `fuel` with a low wall-clock time (or vice versa) is **not** a defect:
  `cost-v1` prices logical work, not CPU cycles.
- Large `overhead` on tiny modules is fixed ABI cost, not per-instruction cost.
- To propose a cost change, follow Calibration Report -> Cost Model Proposal
  -> cost-v2 Design -> Independent Verification -> New Rule Identity.
