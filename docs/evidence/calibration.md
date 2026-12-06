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
| mem_store_512 | memory | 6147 | 3583 | 3917 | 1.09x | 69 | 394 |
| bulk_fill_1024 | bulk-memory | 142 | 3000 | 3125 | 1.04x | 51 | 344 |
| control_branch_1000 | control-flow | 7003 | 1958 | 2083 | 1.06x | 57 | 382 |
| call_loop_100 | function | 703 | 500 | 500 | 1.00x | 57 | 382 |
| bulk_copy_512 | bulk-memory | 78 | 417 | 375 | 0.90x | 52 | 345 |
| mixed_256 | mixed | 3075 | 3334 | 3292 | 0.99x | 69 | 394 |
| table_fill_1024 | table | 104 | 3625 | 3833 | 1.06x | 53 | 345 |
| table_copy_512 | table | 526 | 375 | 417 | 1.11x | 54 | 347 |
| table_grow_8 | table | 104 | 500 | 667 | 1.33x | 50 | 342 |
| small_const | small | 1 | 375 | 375 | 1.00x | 36 | 327 |

## Percentiles (instrumented, ns)

| workload | p50 | p95 | p99 |
| --- | --- | --- | --- |
| arith_loop_1000 | 2125 | 13458 | 13458 |
| mem_store_512 | 3917 | 15333 | 15333 |
| bulk_fill_1024 | 3125 | 20958 | 20958 |
| control_branch_1000 | 2083 | 13500 | 13500 |
| call_loop_100 | 500 | 11875 | 11875 |
| bulk_copy_512 | 375 | 18084 | 18084 |
| mixed_256 | 3292 | 14500 | 14500 |
| table_fill_1024 | 3833 | 15375 | 15375 |
| table_copy_512 | 417 | 18458 | 18458 |
| table_grow_8 | 667 | 11750 | 11750 |
| small_const | 375 | 8250 | 8250 |

## How to read this

- A high `fuel` with a low wall-clock time (or vice versa) is **not** a defect:
  `cost-v1` prices logical work, not CPU cycles.
- Large `overhead` on tiny modules is fixed ABI cost, not per-instruction cost.
- To propose a cost change, follow Calibration Report -> Cost Model Proposal
  -> cost-v2 Design -> Independent Verification -> New Rule Identity.
