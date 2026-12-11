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
| arith_loop_1000 | arithmetic | 7003 | 2000 | 1959 | 0.98x | 57 | 382 |
| mem_store_512 | memory | 6147 | 3708 | 4083 | 1.10x | 69 | 394 |
| bulk_fill_1024 | bulk-memory | 142 | 3250 | 2792 | 0.86x | 51 | 344 |
| control_branch_1000 | control-flow | 7003 | 2000 | 2083 | 1.04x | 57 | 382 |
| call_loop_100 | function | 703 | 583 | 459 | 0.79x | 57 | 382 |
| bulk_copy_512 | bulk-memory | 78 | 458 | 416 | 0.91x | 52 | 345 |
| mixed_256 | mixed | 3075 | 3292 | 3167 | 0.96x | 69 | 394 |
| table_fill_1024 | table | 104 | 3792 | 3791 | 1.00x | 53 | 345 |
| table_copy_512 | table | 526 | 417 | 417 | 1.00x | 54 | 347 |
| table_grow_8 | table | 104 | 583 | 583 | 1.00x | 50 | 342 |
| small_const | small | 1 | 417 | 333 | 0.80x | 36 | 327 |

## Percentiles (instrumented, ns)

| workload | p50 | p95 | p99 |
| --- | --- | --- | --- |
| arith_loop_1000 | 1959 | 11875 | 11875 |
| mem_store_512 | 4083 | 15250 | 15250 |
| bulk_fill_1024 | 2792 | 22375 | 22375 |
| control_branch_1000 | 2083 | 14084 | 14084 |
| call_loop_100 | 459 | 12292 | 12292 |
| bulk_copy_512 | 416 | 17959 | 17959 |
| mixed_256 | 3167 | 14792 | 14792 |
| table_fill_1024 | 3791 | 16417 | 16417 |
| table_copy_512 | 417 | 18666 | 18666 |
| table_grow_8 | 583 | 13125 | 13125 |
| small_const | 333 | 8500 | 8500 |

## How to read this

- A high `fuel` with a low wall-clock time (or vice versa) is **not** a defect:
  `cost-v1` prices logical work, not CPU cycles.
- Large `overhead` on tiny modules is fixed ABI cost, not per-instruction cost.
- To propose a cost change, follow Calibration Report -> Cost Model Proposal
  -> cost-v2 Design -> Independent Verification -> New Rule Identity.
