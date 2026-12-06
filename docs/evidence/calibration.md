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
| arith_loop_1000 | arithmetic | 7003 | 1959 | 2125 | 1.08x | 57 | 382 |
| mem_store_512 | memory | 6147 | 3917 | 4375 | 1.12x | 69 | 394 |
| bulk_fill_1024 | bulk-memory | 142 | 3250 | 2916 | 0.90x | 51 | 344 |
| control_branch_1000 | control-flow | 7003 | 1958 | 2083 | 1.06x | 57 | 382 |
| call_loop_100 | function | 703 | 541 | 459 | 0.85x | 57 | 382 |
| bulk_copy_512 | bulk-memory | 78 | 458 | 417 | 0.91x | 52 | 345 |
| mixed_256 | mixed | 3075 | 3458 | 3542 | 1.02x | 69 | 394 |
| table_fill_1024 | table | 104 | 3833 | 8167 | 2.13x | 53 | 345 |
| table_copy_512 | table | 526 | 375 | 416 | 1.11x | 54 | 347 |
| table_grow_8 | table | 104 | 625 | 583 | 0.93x | 50 | 342 |
| small_const | small | 1 | 417 | 292 | 0.70x | 36 | 327 |

## Percentiles (instrumented, ns)

| workload | p50 | p95 | p99 |
| --- | --- | --- | --- |
| arith_loop_1000 | 2125 | 13125 | 13125 |
| mem_store_512 | 4375 | 15958 | 15958 |
| bulk_fill_1024 | 2916 | 20125 | 20125 |
| control_branch_1000 | 2083 | 13542 | 13542 |
| call_loop_100 | 459 | 11833 | 11833 |
| bulk_copy_512 | 417 | 20167 | 20167 |
| mixed_256 | 3542 | 14833 | 14833 |
| table_fill_1024 | 8167 | 29708 | 29708 |
| table_copy_512 | 416 | 16708 | 16708 |
| table_grow_8 | 583 | 13417 | 13417 |
| small_const | 292 | 10416 | 10416 |

## How to read this

- A high `fuel` with a low wall-clock time (or vice versa) is **not** a defect:
  `cost-v1` prices logical work, not CPU cycles.
- Large `overhead` on tiny modules is fixed ABI cost, not per-instruction cost.
- To propose a cost change, follow Calibration Report -> Cost Model Proposal
  -> cost-v2 Design -> Independent Verification -> New Rule Identity.
