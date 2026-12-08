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
| arith_loop_1000 | arithmetic | 7003 | 1958 | 2167 | 1.11x | 57 | 382 |
| mem_store_512 | memory | 6147 | 3667 | 4667 | 1.27x | 69 | 394 |
| bulk_fill_1024 | bulk-memory | 142 | 3166 | 2625 | 0.83x | 51 | 344 |
| control_branch_1000 | control-flow | 7003 | 1959 | 2125 | 1.08x | 57 | 382 |
| call_loop_100 | function | 703 | 541 | 458 | 0.85x | 57 | 382 |
| bulk_copy_512 | bulk-memory | 78 | 459 | 417 | 0.91x | 52 | 345 |
| mixed_256 | mixed | 3075 | 3709 | 3208 | 0.86x | 69 | 394 |
| table_fill_1024 | table | 104 | 3625 | 3833 | 1.06x | 53 | 345 |
| table_copy_512 | table | 526 | 375 | 417 | 1.11x | 54 | 347 |
| table_grow_8 | table | 104 | 541 | 542 | 1.00x | 50 | 342 |
| small_const | small | 1 | 375 | 333 | 0.89x | 36 | 327 |

## Percentiles (instrumented, ns)

| workload | p50 | p95 | p99 |
| --- | --- | --- | --- |
| arith_loop_1000 | 2167 | 13750 | 13750 |
| mem_store_512 | 4667 | 18083 | 18083 |
| bulk_fill_1024 | 2625 | 20458 | 20458 |
| control_branch_1000 | 2125 | 14833 | 14833 |
| call_loop_100 | 458 | 15417 | 15417 |
| bulk_copy_512 | 417 | 19000 | 19000 |
| mixed_256 | 3208 | 15166 | 15166 |
| table_fill_1024 | 3833 | 14916 | 14916 |
| table_copy_512 | 417 | 18542 | 18542 |
| table_grow_8 | 542 | 12416 | 12416 |
| small_const | 333 | 8792 | 8792 |

## How to read this

- A high `fuel` with a low wall-clock time (or vice versa) is **not** a defect:
  `cost-v1` prices logical work, not CPU cycles.
- Large `overhead` on tiny modules is fixed ABI cost, not per-instruction cost.
- To propose a cost change, follow Calibration Report -> Cost Model Proposal
  -> cost-v2 Design -> Independent Verification -> New Rule Identity.
