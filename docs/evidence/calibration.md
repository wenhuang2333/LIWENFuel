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
| arith_loop_1000 | arithmetic | 7003 | 1958 | 2084 | 1.06x | 57 | 382 |
| mem_store_512 | memory | 6147 | 4042 | 4208 | 1.04x | 69 | 394 |
| bulk_fill_1024 | bulk-memory | 142 | 2833 | 3000 | 1.06x | 51 | 344 |
| control_branch_1000 | control-flow | 7003 | 2000 | 2042 | 1.02x | 57 | 382 |
| call_loop_100 | function | 703 | 541 | 542 | 1.00x | 57 | 382 |
| bulk_copy_512 | bulk-memory | 78 | 459 | 458 | 1.00x | 52 | 345 |
| mixed_256 | mixed | 3075 | 4209 | 3417 | 0.81x | 69 | 394 |
| table_fill_1024 | table | 104 | 3583 | 3625 | 1.01x | 53 | 345 |
| table_copy_512 | table | 526 | 417 | 417 | 1.00x | 54 | 347 |
| table_grow_8 | table | 104 | 625 | 625 | 1.00x | 50 | 342 |
| small_const | small | 1 | 333 | 375 | 1.13x | 36 | 327 |

## Percentiles (instrumented, ns)

| workload | p50 | p95 | p99 |
| --- | --- | --- | --- |
| arith_loop_1000 | 2084 | 13250 | 13250 |
| mem_store_512 | 4208 | 16334 | 16334 |
| bulk_fill_1024 | 3000 | 23583 | 23583 |
| control_branch_1000 | 2042 | 13083 | 13083 |
| call_loop_100 | 542 | 12042 | 12042 |
| bulk_copy_512 | 458 | 19250 | 19250 |
| mixed_256 | 3417 | 17500 | 17500 |
| table_fill_1024 | 3625 | 15292 | 15292 |
| table_copy_512 | 417 | 18125 | 18125 |
| table_grow_8 | 625 | 12542 | 12542 |
| small_const | 375 | 8375 | 8375 |

## How to read this

- A high `fuel` with a low wall-clock time (or vice versa) is **not** a defect:
  `cost-v1` prices logical work, not CPU cycles.
- Large `overhead` on tiny modules is fixed ABI cost, not per-instruction cost.
- To propose a cost change, follow Calibration Report -> Cost Model Proposal
  -> cost-v2 Design -> Independent Verification -> New Rule Identity.
