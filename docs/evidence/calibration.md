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
| arith_loop_1000 | arithmetic | 7003 | 3041 | 3666 | 1.21x | 57 | 382 |
| mem_store_512 | memory | 6147 | 5208 | 5375 | 1.03x | 69 | 394 |
| bulk_fill_1024 | bulk-memory | 142 | 4541 | 4208 | 0.93x | 51 | 344 |
| control_branch_1000 | control-flow | 7003 | 2959 | 3000 | 1.01x | 57 | 382 |
| call_loop_100 | function | 703 | 750 | 875 | 1.17x | 57 | 382 |
| bulk_copy_512 | bulk-memory | 78 | 625 | 583 | 0.93x | 52 | 345 |
| mixed_256 | mixed | 3075 | 4666 | 4709 | 1.01x | 69 | 394 |
| table_fill_1024 | table | 104 | 6500 | 5500 | 0.85x | 53 | 345 |
| table_copy_512 | table | 526 | 584 | 625 | 1.07x | 54 | 347 |
| table_grow_8 | table | 104 | 750 | 833 | 1.11x | 50 | 342 |
| small_const | small | 1 | 500 | 459 | 0.92x | 36 | 327 |

## Percentiles (instrumented, ns)

| workload | p50 | p95 | p99 |
| --- | --- | --- | --- |
| arith_loop_1000 | 3666 | 20875 | 20875 |
| mem_store_512 | 5375 | 21250 | 21250 |
| bulk_fill_1024 | 4208 | 28542 | 28542 |
| control_branch_1000 | 3000 | 17917 | 17917 |
| call_loop_100 | 875 | 16250 | 16250 |
| bulk_copy_512 | 583 | 25917 | 25917 |
| mixed_256 | 4709 | 20958 | 20958 |
| table_fill_1024 | 5500 | 20792 | 20792 |
| table_copy_512 | 625 | 23875 | 23875 |
| table_grow_8 | 833 | 17000 | 17000 |
| small_const | 459 | 11125 | 11125 |

## How to read this

- A high `fuel` with a low wall-clock time (or vice versa) is **not** a defect:
  `cost-v1` prices logical work, not CPU cycles.
- Large `overhead` on tiny modules is fixed ABI cost, not per-instruction cost.
- To propose a cost change, follow Calibration Report -> Cost Model Proposal
  -> cost-v2 Design -> Independent Verification -> New Rule Identity.
