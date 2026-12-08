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
| arith_loop_1000 | arithmetic | 7003 | 2292 | 2458 | 1.07x | 57 | 382 |
| mem_store_512 | memory | 6147 | 4500 | 4792 | 1.06x | 69 | 394 |
| bulk_fill_1024 | bulk-memory | 142 | 3334 | 3250 | 0.97x | 51 | 344 |
| control_branch_1000 | control-flow | 7003 | 2291 | 2375 | 1.04x | 57 | 382 |
| call_loop_100 | function | 703 | 625 | 583 | 0.93x | 57 | 382 |
| bulk_copy_512 | bulk-memory | 78 | 542 | 500 | 0.92x | 52 | 345 |
| mixed_256 | mixed | 3075 | 3916 | 3416 | 0.87x | 69 | 394 |
| table_fill_1024 | table | 104 | 4167 | 4291 | 1.03x | 53 | 345 |
| table_copy_512 | table | 526 | 500 | 459 | 0.92x | 54 | 347 |
| table_grow_8 | table | 104 | 750 | 583 | 0.78x | 50 | 342 |
| small_const | small | 1 | 375 | 416 | 1.11x | 36 | 327 |

## Percentiles (instrumented, ns)

| workload | p50 | p95 | p99 |
| --- | --- | --- | --- |
| arith_loop_1000 | 2458 | 16375 | 16375 |
| mem_store_512 | 4792 | 20333 | 20333 |
| bulk_fill_1024 | 3250 | 24000 | 24000 |
| control_branch_1000 | 2375 | 16417 | 16417 |
| call_loop_100 | 583 | 14167 | 14167 |
| bulk_copy_512 | 500 | 21917 | 21917 |
| mixed_256 | 3416 | 18416 | 18416 |
| table_fill_1024 | 4291 | 16583 | 16583 |
| table_copy_512 | 459 | 19375 | 19375 |
| table_grow_8 | 583 | 14166 | 14166 |
| small_const | 416 | 9167 | 9167 |

## How to read this

- A high `fuel` with a low wall-clock time (or vice versa) is **not** a defect:
  `cost-v1` prices logical work, not CPU cycles.
- Large `overhead` on tiny modules is fixed ABI cost, not per-instruction cost.
- To propose a cost change, follow Calibration Report -> Cost Model Proposal
  -> cost-v2 Design -> Independent Verification -> New Rule Identity.
