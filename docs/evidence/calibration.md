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
| arith_loop_1000 | arithmetic | 7003 | 3333 | 3459 | 1.04x | 57 | 382 |
| mem_store_512 | memory | 6147 | 7167 | 7875 | 1.10x | 69 | 394 |
| bulk_fill_1024 | bulk-memory | 142 | 5583 | 6333 | 1.13x | 51 | 344 |
| control_branch_1000 | control-flow | 7003 | 4500 | 4083 | 0.91x | 57 | 382 |
| call_loop_100 | function | 703 | 1083 | 1083 | 1.00x | 57 | 382 |
| bulk_copy_512 | bulk-memory | 78 | 791 | 875 | 1.11x | 52 | 345 |
| mixed_256 | mixed | 3075 | 5833 | 6125 | 1.05x | 69 | 394 |
| table_fill_1024 | table | 104 | 10334 | 8958 | 0.87x | 53 | 345 |
| table_copy_512 | table | 526 | 833 | 1000 | 1.20x | 54 | 347 |
| table_grow_8 | table | 104 | 1500 | 1500 | 1.00x | 50 | 342 |
| small_const | small | 1 | 792 | 750 | 0.95x | 36 | 327 |

## Percentiles (instrumented, ns)

| workload | p50 | p95 | p99 |
| --- | --- | --- | --- |
| arith_loop_1000 | 3459 | 24750 | 24750 |
| mem_store_512 | 7875 | 28584 | 28584 |
| bulk_fill_1024 | 6333 | 42458 | 42458 |
| control_branch_1000 | 4083 | 24916 | 24916 |
| call_loop_100 | 1083 | 22959 | 22959 |
| bulk_copy_512 | 875 | 35166 | 35166 |
| mixed_256 | 6125 | 28167 | 28167 |
| table_fill_1024 | 8958 | 29333 | 29333 |
| table_copy_512 | 1000 | 115917 | 115917 |
| table_grow_8 | 1500 | 23583 | 23583 |
| small_const | 750 | 16125 | 16125 |

## How to read this

- A high `fuel` with a low wall-clock time (or vice versa) is **not** a defect:
  `cost-v1` prices logical work, not CPU cycles.
- Large `overhead` on tiny modules is fixed ABI cost, not per-instruction cost.
- To propose a cost change, follow Calibration Report -> Cost Model Proposal
  -> cost-v2 Design -> Independent Verification -> New Rule Identity.
