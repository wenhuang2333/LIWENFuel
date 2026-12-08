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
| arith_loop_1000 | arithmetic | 7003 | 2917 | 3250 | 1.11x | 57 | 382 |
| mem_store_512 | memory | 6147 | 6000 | 7375 | 1.23x | 69 | 394 |
| bulk_fill_1024 | bulk-memory | 142 | 4916 | 5167 | 1.05x | 51 | 344 |
| control_branch_1000 | control-flow | 7003 | 2916 | 3125 | 1.07x | 57 | 382 |
| call_loop_100 | function | 703 | 792 | 917 | 1.16x | 57 | 382 |
| bulk_copy_512 | bulk-memory | 78 | 667 | 791 | 1.19x | 52 | 345 |
| mixed_256 | mixed | 3075 | 5625 | 5833 | 1.04x | 69 | 394 |
| table_fill_1024 | table | 104 | 7916 | 8000 | 1.01x | 53 | 345 |
| table_copy_512 | table | 526 | 750 | 750 | 1.00x | 54 | 347 |
| table_grow_8 | table | 104 | 875 | 1125 | 1.29x | 50 | 342 |
| small_const | small | 1 | 583 | 708 | 1.21x | 36 | 327 |

## Percentiles (instrumented, ns)

| workload | p50 | p95 | p99 |
| --- | --- | --- | --- |
| arith_loop_1000 | 3250 | 21292 | 21292 |
| mem_store_512 | 7375 | 35083 | 35083 |
| bulk_fill_1024 | 5167 | 34417 | 34417 |
| control_branch_1000 | 3125 | 20958 | 20958 |
| call_loop_100 | 917 | 20000 | 20000 |
| bulk_copy_512 | 791 | 31792 | 31792 |
| mixed_256 | 5833 | 24875 | 24875 |
| table_fill_1024 | 8000 | 26292 | 26292 |
| table_copy_512 | 750 | 29708 | 29708 |
| table_grow_8 | 1125 | 18459 | 18459 |
| small_const | 708 | 13542 | 13542 |

## How to read this

- A high `fuel` with a low wall-clock time (or vice versa) is **not** a defect:
  `cost-v1` prices logical work, not CPU cycles.
- Large `overhead` on tiny modules is fixed ABI cost, not per-instruction cost.
- To propose a cost change, follow Calibration Report -> Cost Model Proposal
  -> cost-v2 Design -> Independent Verification -> New Rule Identity.
