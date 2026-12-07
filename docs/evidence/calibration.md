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
| arith_loop_1000 | arithmetic | 7003 | 2917 | 3542 | 1.21x | 57 | 382 |
| mem_store_512 | memory | 6147 | 4875 | 6375 | 1.31x | 69 | 394 |
| bulk_fill_1024 | bulk-memory | 142 | 4209 | 5042 | 1.20x | 51 | 344 |
| control_branch_1000 | control-flow | 7003 | 2917 | 3250 | 1.11x | 57 | 382 |
| call_loop_100 | function | 703 | 875 | 916 | 1.05x | 57 | 382 |
| bulk_copy_512 | bulk-memory | 78 | 708 | 750 | 1.06x | 52 | 345 |
| mixed_256 | mixed | 3075 | 5416 | 5708 | 1.05x | 69 | 394 |
| table_fill_1024 | table | 104 | 8917 | 7916 | 0.89x | 53 | 345 |
| table_copy_512 | table | 526 | 667 | 708 | 1.06x | 54 | 347 |
| table_grow_8 | table | 104 | 1083 | 1083 | 1.00x | 50 | 342 |
| small_const | small | 1 | 625 | 625 | 1.00x | 36 | 327 |

## Percentiles (instrumented, ns)

| workload | p50 | p95 | p99 |
| --- | --- | --- | --- |
| arith_loop_1000 | 3542 | 20375 | 20375 |
| mem_store_512 | 6375 | 24334 | 24334 |
| bulk_fill_1024 | 5042 | 33958 | 33958 |
| control_branch_1000 | 3250 | 21209 | 21209 |
| call_loop_100 | 916 | 18583 | 18583 |
| bulk_copy_512 | 750 | 32583 | 32583 |
| mixed_256 | 5708 | 26750 | 26750 |
| table_fill_1024 | 7916 | 25458 | 25458 |
| table_copy_512 | 708 | 28375 | 28375 |
| table_grow_8 | 1083 | 20750 | 20750 |
| small_const | 625 | 12875 | 12875 |

## How to read this

- A high `fuel` with a low wall-clock time (or vice versa) is **not** a defect:
  `cost-v1` prices logical work, not CPU cycles.
- Large `overhead` on tiny modules is fixed ABI cost, not per-instruction cost.
- To propose a cost change, follow Calibration Report -> Cost Model Proposal
  -> cost-v2 Design -> Independent Verification -> New Rule Identity.
