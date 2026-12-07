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
| arith_loop_1000 | arithmetic | 7003 | 3375 | 3542 | 1.05x | 57 | 382 |
| mem_store_512 | memory | 6147 | 5291 | 6625 | 1.25x | 69 | 394 |
| bulk_fill_1024 | bulk-memory | 142 | 4542 | 3791 | 0.83x | 51 | 344 |
| control_branch_1000 | control-flow | 7003 | 3083 | 3083 | 1.00x | 57 | 382 |
| call_loop_100 | function | 703 | 750 | 792 | 1.06x | 57 | 382 |
| bulk_copy_512 | bulk-memory | 78 | 625 | 666 | 1.07x | 52 | 345 |
| mixed_256 | mixed | 3075 | 4583 | 7000 | 1.53x | 69 | 394 |
| table_fill_1024 | table | 104 | 5916 | 5791 | 0.98x | 53 | 345 |
| table_copy_512 | table | 526 | 625 | 666 | 1.07x | 54 | 347 |
| table_grow_8 | table | 104 | 958 | 750 | 0.78x | 50 | 342 |
| small_const | small | 1 | 541 | 542 | 1.00x | 36 | 327 |

## Percentiles (instrumented, ns)

| workload | p50 | p95 | p99 |
| --- | --- | --- | --- |
| arith_loop_1000 | 3542 | 20042 | 20042 |
| mem_store_512 | 6625 | 23584 | 23584 |
| bulk_fill_1024 | 3791 | 28542 | 28542 |
| control_branch_1000 | 3083 | 19292 | 19292 |
| call_loop_100 | 792 | 16084 | 16084 |
| bulk_copy_512 | 666 | 27583 | 27583 |
| mixed_256 | 7000 | 22083 | 22083 |
| table_fill_1024 | 5791 | 22167 | 22167 |
| table_copy_512 | 666 | 28416 | 28416 |
| table_grow_8 | 750 | 16917 | 16917 |
| small_const | 542 | 11917 | 11917 |

## How to read this

- A high `fuel` with a low wall-clock time (or vice versa) is **not** a defect:
  `cost-v1` prices logical work, not CPU cycles.
- Large `overhead` on tiny modules is fixed ABI cost, not per-instruction cost.
- To propose a cost change, follow Calibration Report -> Cost Model Proposal
  -> cost-v2 Design -> Independent Verification -> New Rule Identity.
