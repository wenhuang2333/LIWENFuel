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
| arith_loop_1000 | arithmetic | 7003 | 2958 | 3208 | 1.08x | 57 | 382 |
| mem_store_512 | memory | 6147 | 6333 | 6292 | 0.99x | 69 | 394 |
| bulk_fill_1024 | bulk-memory | 142 | 5333 | 5333 | 1.00x | 51 | 344 |
| control_branch_1000 | control-flow | 7003 | 3000 | 3167 | 1.06x | 57 | 382 |
| call_loop_100 | function | 703 | 916 | 917 | 1.00x | 57 | 382 |
| bulk_copy_512 | bulk-memory | 78 | 792 | 750 | 0.95x | 52 | 345 |
| mixed_256 | mixed | 3075 | 5834 | 5708 | 0.98x | 69 | 394 |
| table_fill_1024 | table | 104 | 8167 | 7958 | 0.97x | 53 | 345 |
| table_copy_512 | table | 526 | 666 | 750 | 1.13x | 54 | 347 |
| table_grow_8 | table | 104 | 1167 | 1125 | 0.96x | 50 | 342 |
| small_const | small | 1 | 625 | 667 | 1.07x | 36 | 327 |

## Percentiles (instrumented, ns)

| workload | p50 | p95 | p99 |
| --- | --- | --- | --- |
| arith_loop_1000 | 3208 | 20708 | 20708 |
| mem_store_512 | 6292 | 24709 | 24709 |
| bulk_fill_1024 | 5333 | 34334 | 34334 |
| control_branch_1000 | 3167 | 20500 | 20500 |
| call_loop_100 | 917 | 18209 | 18209 |
| bulk_copy_512 | 750 | 30958 | 30958 |
| mixed_256 | 5708 | 23416 | 23416 |
| table_fill_1024 | 7958 | 26375 | 26375 |
| table_copy_512 | 750 | 31000 | 31000 |
| table_grow_8 | 1125 | 19833 | 19833 |
| small_const | 667 | 14000 | 14000 |

## How to read this

- A high `fuel` with a low wall-clock time (or vice versa) is **not** a defect:
  `cost-v1` prices logical work, not CPU cycles.
- Large `overhead` on tiny modules is fixed ABI cost, not per-instruction cost.
- To propose a cost change, follow Calibration Report -> Cost Model Proposal
  -> cost-v2 Design -> Independent Verification -> New Rule Identity.
