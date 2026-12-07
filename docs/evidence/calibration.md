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
| arith_loop_1000 | arithmetic | 7003 | 2334 | 2417 | 1.04x | 57 | 382 |
| mem_store_512 | memory | 6147 | 4167 | 5083 | 1.22x | 69 | 394 |
| bulk_fill_1024 | bulk-memory | 142 | 3167 | 3167 | 1.00x | 51 | 344 |
| control_branch_1000 | control-flow | 7003 | 2250 | 2417 | 1.07x | 57 | 382 |
| call_loop_100 | function | 703 | 625 | 584 | 0.93x | 57 | 382 |
| bulk_copy_512 | bulk-memory | 78 | 458 | 542 | 1.18x | 52 | 345 |
| mixed_256 | mixed | 3075 | 3417 | 3458 | 1.01x | 69 | 394 |
| table_fill_1024 | table | 104 | 4375 | 4208 | 0.96x | 53 | 345 |
| table_copy_512 | table | 526 | 417 | 500 | 1.20x | 54 | 347 |
| table_grow_8 | table | 104 | 625 | 583 | 0.93x | 50 | 342 |
| small_const | small | 1 | 375 | 375 | 1.00x | 36 | 327 |

## Percentiles (instrumented, ns)

| workload | p50 | p95 | p99 |
| --- | --- | --- | --- |
| arith_loop_1000 | 2417 | 16084 | 16084 |
| mem_store_512 | 5083 | 17625 | 17625 |
| bulk_fill_1024 | 3167 | 23000 | 23000 |
| control_branch_1000 | 2417 | 15125 | 15125 |
| call_loop_100 | 584 | 13250 | 13250 |
| bulk_copy_512 | 542 | 21333 | 21333 |
| mixed_256 | 3458 | 16834 | 16834 |
| table_fill_1024 | 4208 | 16209 | 16209 |
| table_copy_512 | 500 | 20125 | 20125 |
| table_grow_8 | 583 | 12333 | 12333 |
| small_const | 375 | 8958 | 8958 |

## How to read this

- A high `fuel` with a low wall-clock time (or vice versa) is **not** a defect:
  `cost-v1` prices logical work, not CPU cycles.
- Large `overhead` on tiny modules is fixed ABI cost, not per-instruction cost.
- To propose a cost change, follow Calibration Report -> Cost Model Proposal
  -> cost-v2 Design -> Independent Verification -> New Rule Identity.
