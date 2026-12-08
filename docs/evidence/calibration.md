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
| arith_loop_1000 | arithmetic | 7003 | 1958 | 2125 | 1.09x | 57 | 382 |
| mem_store_512 | memory | 6147 | 4167 | 3583 | 0.86x | 69 | 394 |
| bulk_fill_1024 | bulk-memory | 142 | 2958 | 3125 | 1.06x | 51 | 344 |
| control_branch_1000 | control-flow | 7003 | 1958 | 2041 | 1.04x | 57 | 382 |
| call_loop_100 | function | 703 | 459 | 542 | 1.18x | 57 | 382 |
| bulk_copy_512 | bulk-memory | 78 | 458 | 375 | 0.82x | 52 | 345 |
| mixed_256 | mixed | 3075 | 3291 | 3083 | 0.94x | 69 | 394 |
| table_fill_1024 | table | 104 | 3917 | 3833 | 0.98x | 53 | 345 |
| table_copy_512 | table | 526 | 458 | 458 | 1.00x | 54 | 347 |
| table_grow_8 | table | 104 | 583 | 625 | 1.07x | 50 | 342 |
| small_const | small | 1 | 292 | 375 | 1.28x | 36 | 327 |

## Percentiles (instrumented, ns)

| workload | p50 | p95 | p99 |
| --- | --- | --- | --- |
| arith_loop_1000 | 2125 | 15125 | 15125 |
| mem_store_512 | 3583 | 17666 | 17666 |
| bulk_fill_1024 | 3125 | 21416 | 21416 |
| control_branch_1000 | 2041 | 15625 | 15625 |
| call_loop_100 | 542 | 12916 | 12916 |
| bulk_copy_512 | 375 | 18750 | 18750 |
| mixed_256 | 3083 | 15625 | 15625 |
| table_fill_1024 | 3833 | 14750 | 14750 |
| table_copy_512 | 458 | 18875 | 18875 |
| table_grow_8 | 625 | 12833 | 12833 |
| small_const | 375 | 8458 | 8458 |

## How to read this

- A high `fuel` with a low wall-clock time (or vice versa) is **not** a defect:
  `cost-v1` prices logical work, not CPU cycles.
- Large `overhead` on tiny modules is fixed ABI cost, not per-instruction cost.
- To propose a cost change, follow Calibration Report -> Cost Model Proposal
  -> cost-v2 Design -> Independent Verification -> New Rule Identity.
