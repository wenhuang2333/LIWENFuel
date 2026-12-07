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
| arith_loop_1000 | arithmetic | 7003 | 2583 | 2750 | 1.06x | 57 | 382 |
| mem_store_512 | memory | 6147 | 4250 | 4667 | 1.10x | 69 | 394 |
| bulk_fill_1024 | bulk-memory | 142 | 3625 | 3375 | 0.93x | 51 | 344 |
| control_branch_1000 | control-flow | 7003 | 2750 | 3000 | 1.09x | 57 | 382 |
| call_loop_100 | function | 703 | 667 | 709 | 1.06x | 57 | 382 |
| bulk_copy_512 | bulk-memory | 78 | 584 | 583 | 1.00x | 52 | 345 |
| mixed_256 | mixed | 3075 | 4209 | 4542 | 1.08x | 69 | 394 |
| table_fill_1024 | table | 104 | 5625 | 6667 | 1.19x | 53 | 345 |
| table_copy_512 | table | 526 | 583 | 541 | 0.93x | 54 | 347 |
| table_grow_8 | table | 104 | 750 | 833 | 1.11x | 50 | 342 |
| small_const | small | 1 | 792 | 500 | 0.63x | 36 | 327 |

## Percentiles (instrumented, ns)

| workload | p50 | p95 | p99 |
| --- | --- | --- | --- |
| arith_loop_1000 | 2750 | 17084 | 17084 |
| mem_store_512 | 4667 | 19875 | 19875 |
| bulk_fill_1024 | 3375 | 28333 | 28333 |
| control_branch_1000 | 3000 | 17375 | 17375 |
| call_loop_100 | 709 | 15500 | 15500 |
| bulk_copy_512 | 583 | 24167 | 24167 |
| mixed_256 | 4542 | 20958 | 20958 |
| table_fill_1024 | 6667 | 24792 | 24792 |
| table_copy_512 | 541 | 27542 | 27542 |
| table_grow_8 | 833 | 19250 | 19250 |
| small_const | 500 | 12167 | 12167 |

## How to read this

- A high `fuel` with a low wall-clock time (or vice versa) is **not** a defect:
  `cost-v1` prices logical work, not CPU cycles.
- Large `overhead` on tiny modules is fixed ABI cost, not per-instruction cost.
- To propose a cost change, follow Calibration Report -> Cost Model Proposal
  -> cost-v2 Design -> Independent Verification -> New Rule Identity.
