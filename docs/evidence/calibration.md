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
| arith_loop_1000 | arithmetic | 7003 | 1958 | 1917 | 0.98x | 57 | 382 |
| mem_store_512 | memory | 6147 | 3917 | 3750 | 0.96x | 69 | 394 |
| bulk_fill_1024 | bulk-memory | 142 | 2792 | 3292 | 1.18x | 51 | 344 |
| control_branch_1000 | control-flow | 7003 | 2041 | 2083 | 1.02x | 57 | 382 |
| call_loop_100 | function | 703 | 500 | 458 | 0.92x | 57 | 382 |
| bulk_copy_512 | bulk-memory | 78 | 417 | 458 | 1.10x | 52 | 345 |
| mixed_256 | mixed | 3075 | 3292 | 3750 | 1.14x | 69 | 394 |
| table_fill_1024 | table | 104 | 4167 | 3792 | 0.91x | 53 | 345 |
| table_copy_512 | table | 526 | 417 | 458 | 1.10x | 54 | 347 |
| table_grow_8 | table | 104 | 625 | 666 | 1.07x | 50 | 342 |
| small_const | small | 1 | 416 | 333 | 0.80x | 36 | 327 |

## Percentiles (instrumented, ns)

| workload | p50 | p95 | p99 |
| --- | --- | --- | --- |
| arith_loop_1000 | 1917 | 12875 | 12875 |
| mem_store_512 | 3750 | 14833 | 14833 |
| bulk_fill_1024 | 3292 | 21000 | 21000 |
| control_branch_1000 | 2083 | 13500 | 13500 |
| call_loop_100 | 458 | 12000 | 12000 |
| bulk_copy_512 | 458 | 19833 | 19833 |
| mixed_256 | 3750 | 15125 | 15125 |
| table_fill_1024 | 3792 | 15125 | 15125 |
| table_copy_512 | 458 | 17083 | 17083 |
| table_grow_8 | 666 | 11875 | 11875 |
| small_const | 333 | 8542 | 8542 |

## How to read this

- A high `fuel` with a low wall-clock time (or vice versa) is **not** a defect:
  `cost-v1` prices logical work, not CPU cycles.
- Large `overhead` on tiny modules is fixed ABI cost, not per-instruction cost.
- To propose a cost change, follow Calibration Report -> Cost Model Proposal
  -> cost-v2 Design -> Independent Verification -> New Rule Identity.
