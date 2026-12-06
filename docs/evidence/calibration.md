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
| arith_loop_1000 | arithmetic | 7003 | 2000 | 2083 | 1.04x | 57 | 382 |
| mem_store_512 | memory | 6147 | 3583 | 3792 | 1.06x | 69 | 394 |
| bulk_fill_1024 | bulk-memory | 142 | 3042 | 2875 | 0.95x | 51 | 344 |
| control_branch_1000 | control-flow | 7003 | 2209 | 2166 | 0.98x | 57 | 382 |
| call_loop_100 | function | 703 | 583 | 500 | 0.86x | 57 | 382 |
| bulk_copy_512 | bulk-memory | 78 | 458 | 500 | 1.09x | 52 | 345 |
| mixed_256 | mixed | 3075 | 3208 | 4334 | 1.35x | 69 | 394 |
| table_fill_1024 | table | 104 | 3625 | 4083 | 1.13x | 53 | 345 |
| table_copy_512 | table | 526 | 500 | 458 | 0.92x | 54 | 347 |
| table_grow_8 | table | 104 | 625 | 625 | 1.00x | 50 | 342 |
| small_const | small | 1 | 375 | 417 | 1.11x | 36 | 327 |

## Percentiles (instrumented, ns)

| workload | p50 | p95 | p99 |
| --- | --- | --- | --- |
| arith_loop_1000 | 2083 | 12666 | 12666 |
| mem_store_512 | 3792 | 14958 | 14958 |
| bulk_fill_1024 | 2875 | 22500 | 22500 |
| control_branch_1000 | 2166 | 13792 | 13792 |
| call_loop_100 | 500 | 12167 | 12167 |
| bulk_copy_512 | 500 | 19875 | 19875 |
| mixed_256 | 4334 | 19209 | 19209 |
| table_fill_1024 | 4083 | 16292 | 16292 |
| table_copy_512 | 458 | 18750 | 18750 |
| table_grow_8 | 625 | 12250 | 12250 |
| small_const | 417 | 8625 | 8625 |

## How to read this

- A high `fuel` with a low wall-clock time (or vice versa) is **not** a defect:
  `cost-v1` prices logical work, not CPU cycles.
- Large `overhead` on tiny modules is fixed ABI cost, not per-instruction cost.
- To propose a cost change, follow Calibration Report -> Cost Model Proposal
  -> cost-v2 Design -> Independent Verification -> New Rule Identity.
