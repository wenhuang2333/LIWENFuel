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
| arith_loop_1000 | arithmetic | 7003 | 4250 | 4334 | 1.02x | 57 | 382 |
| mem_store_512 | memory | 6147 | 8250 | 8750 | 1.06x | 69 | 394 |
| bulk_fill_1024 | bulk-memory | 142 | 7125 | 6833 | 0.96x | 51 | 344 |
| control_branch_1000 | control-flow | 7003 | 5291 | 4542 | 0.86x | 57 | 382 |
| call_loop_100 | function | 703 | 1083 | 1167 | 1.08x | 57 | 382 |
| bulk_copy_512 | bulk-memory | 78 | 917 | 833 | 0.91x | 52 | 345 |
| mixed_256 | mixed | 3075 | 7458 | 7208 | 0.97x | 69 | 394 |
| table_fill_1024 | table | 104 | 10292 | 10291 | 1.00x | 53 | 345 |
| table_copy_512 | table | 526 | 833 | 1000 | 1.20x | 54 | 347 |
| table_grow_8 | table | 104 | 1541 | 1500 | 0.97x | 50 | 342 |
| small_const | small | 1 | 750 | 833 | 1.11x | 36 | 327 |

## Percentiles (instrumented, ns)

| workload | p50 | p95 | p99 |
| --- | --- | --- | --- |
| arith_loop_1000 | 4334 | 27000 | 27000 |
| mem_store_512 | 8750 | 48916 | 48916 |
| bulk_fill_1024 | 6833 | 44959 | 44959 |
| control_branch_1000 | 4542 | 27375 | 27375 |
| call_loop_100 | 1167 | 22209 | 22209 |
| bulk_copy_512 | 833 | 38584 | 38584 |
| mixed_256 | 7208 | 32000 | 32000 |
| table_fill_1024 | 10291 | 32917 | 32917 |
| table_copy_512 | 1000 | 42792 | 42792 |
| table_grow_8 | 1500 | 22833 | 22833 |
| small_const | 833 | 16542 | 16542 |

## How to read this

- A high `fuel` with a low wall-clock time (or vice versa) is **not** a defect:
  `cost-v1` prices logical work, not CPU cycles.
- Large `overhead` on tiny modules is fixed ABI cost, not per-instruction cost.
- To propose a cost change, follow Calibration Report -> Cost Model Proposal
  -> cost-v2 Design -> Independent Verification -> New Rule Identity.
