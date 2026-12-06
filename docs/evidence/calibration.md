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
| arith_loop_1000 | arithmetic | 7003 | 3292 | 3625 | 1.10x | 57 | 382 |
| mem_store_512 | memory | 6147 | 6541 | 7375 | 1.13x | 69 | 394 |
| bulk_fill_1024 | bulk-memory | 142 | 6125 | 5459 | 0.89x | 51 | 344 |
| control_branch_1000 | control-flow | 7003 | 3375 | 3542 | 1.05x | 57 | 382 |
| call_loop_100 | function | 703 | 958 | 1041 | 1.09x | 57 | 382 |
| bulk_copy_512 | bulk-memory | 78 | 666 | 750 | 1.13x | 52 | 345 |
| mixed_256 | mixed | 3075 | 4958 | 5000 | 1.01x | 69 | 394 |
| table_fill_1024 | table | 104 | 6083 | 6500 | 1.07x | 53 | 345 |
| table_copy_512 | table | 526 | 583 | 625 | 1.07x | 54 | 347 |
| table_grow_8 | table | 104 | 1000 | 875 | 0.88x | 50 | 342 |
| small_const | small | 1 | 458 | 458 | 1.00x | 36 | 327 |

## Percentiles (instrumented, ns)

| workload | p50 | p95 | p99 |
| --- | --- | --- | --- |
| arith_loop_1000 | 3625 | 23875 | 23875 |
| mem_store_512 | 7375 | 28292 | 28292 |
| bulk_fill_1024 | 5459 | 37958 | 37958 |
| control_branch_1000 | 3542 | 22500 | 22500 |
| call_loop_100 | 1041 | 21000 | 21000 |
| bulk_copy_512 | 750 | 32667 | 32667 |
| mixed_256 | 5000 | 23625 | 23625 |
| table_fill_1024 | 6500 | 26500 | 26500 |
| table_copy_512 | 625 | 27458 | 27458 |
| table_grow_8 | 875 | 18750 | 18750 |
| small_const | 458 | 11291 | 11291 |

## How to read this

- A high `fuel` with a low wall-clock time (or vice versa) is **not** a defect:
  `cost-v1` prices logical work, not CPU cycles.
- Large `overhead` on tiny modules is fixed ABI cost, not per-instruction cost.
- To propose a cost change, follow Calibration Report -> Cost Model Proposal
  -> cost-v2 Design -> Independent Verification -> New Rule Identity.
