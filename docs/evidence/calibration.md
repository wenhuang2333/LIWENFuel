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
| arith_loop_1000 | arithmetic | 7003 | 2291 | 2417 | 1.05x | 57 | 382 |
| mem_store_512 | memory | 6147 | 4083 | 4250 | 1.04x | 69 | 394 |
| bulk_fill_1024 | bulk-memory | 142 | 3167 | 3000 | 0.95x | 51 | 344 |
| control_branch_1000 | control-flow | 7003 | 2292 | 2375 | 1.04x | 57 | 382 |
| call_loop_100 | function | 703 | 583 | 500 | 0.86x | 57 | 382 |
| bulk_copy_512 | bulk-memory | 78 | 500 | 500 | 1.00x | 52 | 345 |
| mixed_256 | mixed | 3075 | 3709 | 3541 | 0.95x | 69 | 394 |
| table_fill_1024 | table | 104 | 4292 | 4000 | 0.93x | 53 | 345 |
| table_copy_512 | table | 526 | 416 | 458 | 1.10x | 54 | 347 |
| table_grow_8 | table | 104 | 750 | 584 | 0.78x | 50 | 342 |
| small_const | small | 1 | 375 | 416 | 1.11x | 36 | 327 |

## Percentiles (instrumented, ns)

| workload | p50 | p95 | p99 |
| --- | --- | --- | --- |
| arith_loop_1000 | 2417 | 15125 | 15125 |
| mem_store_512 | 4250 | 17083 | 17083 |
| bulk_fill_1024 | 3000 | 23291 | 23291 |
| control_branch_1000 | 2375 | 13833 | 13833 |
| call_loop_100 | 500 | 12375 | 12375 |
| bulk_copy_512 | 500 | 20625 | 20625 |
| mixed_256 | 3541 | 18833 | 18833 |
| table_fill_1024 | 4000 | 15333 | 15333 |
| table_copy_512 | 458 | 20208 | 20208 |
| table_grow_8 | 584 | 12334 | 12334 |
| small_const | 416 | 9209 | 9209 |

## How to read this

- A high `fuel` with a low wall-clock time (or vice versa) is **not** a defect:
  `cost-v1` prices logical work, not CPU cycles.
- Large `overhead` on tiny modules is fixed ABI cost, not per-instruction cost.
- To propose a cost change, follow Calibration Report -> Cost Model Proposal
  -> cost-v2 Design -> Independent Verification -> New Rule Identity.
