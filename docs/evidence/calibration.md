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
| arith_loop_1000 | arithmetic | 7003 | 2958 | 3500 | 1.18x | 57 | 382 |
| mem_store_512 | memory | 6147 | 5500 | 7416 | 1.35x | 69 | 394 |
| bulk_fill_1024 | bulk-memory | 142 | 4500 | 6042 | 1.34x | 51 | 344 |
| control_branch_1000 | control-flow | 7003 | 3750 | 3459 | 0.92x | 57 | 382 |
| call_loop_100 | function | 703 | 917 | 1084 | 1.18x | 57 | 382 |
| bulk_copy_512 | bulk-memory | 78 | 875 | 750 | 0.86x | 52 | 345 |
| mixed_256 | mixed | 3075 | 5917 | 6500 | 1.10x | 69 | 394 |
| table_fill_1024 | table | 104 | 7042 | 8958 | 1.27x | 53 | 345 |
| table_copy_512 | table | 526 | 792 | 834 | 1.05x | 54 | 347 |
| table_grow_8 | table | 104 | 958 | 1000 | 1.04x | 50 | 342 |
| small_const | small | 1 | 667 | 708 | 1.06x | 36 | 327 |

## Percentiles (instrumented, ns)

| workload | p50 | p95 | p99 |
| --- | --- | --- | --- |
| arith_loop_1000 | 3500 | 23167 | 23167 |
| mem_store_512 | 7416 | 27000 | 27000 |
| bulk_fill_1024 | 6042 | 40666 | 40666 |
| control_branch_1000 | 3459 | 22708 | 22708 |
| call_loop_100 | 1084 | 21209 | 21209 |
| bulk_copy_512 | 750 | 29334 | 29334 |
| mixed_256 | 6500 | 26208 | 26208 |
| table_fill_1024 | 8958 | 32000 | 32000 |
| table_copy_512 | 834 | 32917 | 32917 |
| table_grow_8 | 1000 | 18833 | 18833 |
| small_const | 708 | 14541 | 14541 |

## How to read this

- A high `fuel` with a low wall-clock time (or vice versa) is **not** a defect:
  `cost-v1` prices logical work, not CPU cycles.
- Large `overhead` on tiny modules is fixed ABI cost, not per-instruction cost.
- To propose a cost change, follow Calibration Report -> Cost Model Proposal
  -> cost-v2 Design -> Independent Verification -> New Rule Identity.
