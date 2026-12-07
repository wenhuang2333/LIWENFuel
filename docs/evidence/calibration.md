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
| arith_loop_1000 | arithmetic | 7003 | 2208 | 2333 | 1.06x | 57 | 382 |
| mem_store_512 | memory | 6147 | 3917 | 4000 | 1.02x | 69 | 394 |
| bulk_fill_1024 | bulk-memory | 142 | 3167 | 3292 | 1.04x | 51 | 344 |
| control_branch_1000 | control-flow | 7003 | 2333 | 2208 | 0.95x | 57 | 382 |
| call_loop_100 | function | 703 | 625 | 542 | 0.87x | 57 | 382 |
| bulk_copy_512 | bulk-memory | 78 | 458 | 458 | 1.00x | 52 | 345 |
| mixed_256 | mixed | 3075 | 4000 | 4417 | 1.10x | 69 | 394 |
| table_fill_1024 | table | 104 | 4334 | 4042 | 0.93x | 53 | 345 |
| table_copy_512 | table | 526 | 417 | 458 | 1.10x | 54 | 347 |
| table_grow_8 | table | 104 | 666 | 708 | 1.06x | 50 | 342 |
| small_const | small | 1 | 417 | 375 | 0.90x | 36 | 327 |

## Percentiles (instrumented, ns)

| workload | p50 | p95 | p99 |
| --- | --- | --- | --- |
| arith_loop_1000 | 2333 | 14584 | 14584 |
| mem_store_512 | 4000 | 17291 | 17291 |
| bulk_fill_1024 | 3292 | 24125 | 24125 |
| control_branch_1000 | 2208 | 14125 | 14125 |
| call_loop_100 | 542 | 12584 | 12584 |
| bulk_copy_512 | 458 | 20125 | 20125 |
| mixed_256 | 4417 | 17042 | 17042 |
| table_fill_1024 | 4042 | 15667 | 15667 |
| table_copy_512 | 458 | 17959 | 17959 |
| table_grow_8 | 708 | 12958 | 12958 |
| small_const | 375 | 9333 | 9333 |

## How to read this

- A high `fuel` with a low wall-clock time (or vice versa) is **not** a defect:
  `cost-v1` prices logical work, not CPU cycles.
- Large `overhead` on tiny modules is fixed ABI cost, not per-instruction cost.
- To propose a cost change, follow Calibration Report -> Cost Model Proposal
  -> cost-v2 Design -> Independent Verification -> New Rule Identity.
