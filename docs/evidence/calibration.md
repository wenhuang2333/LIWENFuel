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
| arith_loop_1000 | arithmetic | 7003 | 2417 | 2541 | 1.05x | 57 | 382 |
| mem_store_512 | memory | 6147 | 4250 | 4333 | 1.02x | 69 | 394 |
| bulk_fill_1024 | bulk-memory | 142 | 4125 | 3375 | 0.82x | 51 | 344 |
| control_branch_1000 | control-flow | 7003 | 2416 | 2542 | 1.05x | 57 | 382 |
| call_loop_100 | function | 703 | 667 | 584 | 0.88x | 57 | 382 |
| bulk_copy_512 | bulk-memory | 78 | 458 | 542 | 1.18x | 52 | 345 |
| mixed_256 | mixed | 3075 | 4334 | 4000 | 0.92x | 69 | 394 |
| table_fill_1024 | table | 104 | 4500 | 4584 | 1.02x | 53 | 345 |
| table_copy_512 | table | 526 | 500 | 542 | 1.08x | 54 | 347 |
| table_grow_8 | table | 104 | 666 | 584 | 0.88x | 50 | 342 |
| small_const | small | 1 | 458 | 417 | 0.91x | 36 | 327 |

## Percentiles (instrumented, ns)

| workload | p50 | p95 | p99 |
| --- | --- | --- | --- |
| arith_loop_1000 | 2541 | 15875 | 15875 |
| mem_store_512 | 4333 | 20083 | 20083 |
| bulk_fill_1024 | 3375 | 25416 | 25416 |
| control_branch_1000 | 2542 | 15458 | 15458 |
| call_loop_100 | 584 | 13750 | 13750 |
| bulk_copy_512 | 542 | 22125 | 22125 |
| mixed_256 | 4000 | 17625 | 17625 |
| table_fill_1024 | 4584 | 17042 | 17042 |
| table_copy_512 | 542 | 21666 | 21666 |
| table_grow_8 | 584 | 13833 | 13833 |
| small_const | 417 | 11000 | 11000 |

## How to read this

- A high `fuel` with a low wall-clock time (or vice versa) is **not** a defect:
  `cost-v1` prices logical work, not CPU cycles.
- Large `overhead` on tiny modules is fixed ABI cost, not per-instruction cost.
- To propose a cost change, follow Calibration Report -> Cost Model Proposal
  -> cost-v2 Design -> Independent Verification -> New Rule Identity.
