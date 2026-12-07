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
| arith_loop_1000 | arithmetic | 7003 | 2792 | 2958 | 1.06x | 57 | 382 |
| mem_store_512 | memory | 6147 | 4708 | 5292 | 1.12x | 69 | 394 |
| bulk_fill_1024 | bulk-memory | 142 | 4125 | 5208 | 1.26x | 51 | 344 |
| control_branch_1000 | control-flow | 7003 | 2750 | 2792 | 1.02x | 57 | 382 |
| call_loop_100 | function | 703 | 833 | 666 | 0.80x | 57 | 382 |
| bulk_copy_512 | bulk-memory | 78 | 791 | 708 | 0.90x | 52 | 345 |
| mixed_256 | mixed | 3075 | 5125 | 4542 | 0.89x | 69 | 394 |
| table_fill_1024 | table | 104 | 6541 | 5792 | 0.89x | 53 | 345 |
| table_copy_512 | table | 526 | 625 | 584 | 0.93x | 54 | 347 |
| table_grow_8 | table | 104 | 958 | 833 | 0.87x | 50 | 342 |
| small_const | small | 1 | 584 | 500 | 0.86x | 36 | 327 |

## Percentiles (instrumented, ns)

| workload | p50 | p95 | p99 |
| --- | --- | --- | --- |
| arith_loop_1000 | 2958 | 17792 | 17792 |
| mem_store_512 | 5292 | 19791 | 19791 |
| bulk_fill_1024 | 5208 | 32042 | 32042 |
| control_branch_1000 | 2792 | 16709 | 16709 |
| call_loop_100 | 666 | 15458 | 15458 |
| bulk_copy_512 | 708 | 30833 | 30833 |
| mixed_256 | 4542 | 20167 | 20167 |
| table_fill_1024 | 5792 | 20916 | 20916 |
| table_copy_512 | 584 | 25709 | 25709 |
| table_grow_8 | 833 | 16500 | 16500 |
| small_const | 500 | 11625 | 11625 |

## How to read this

- A high `fuel` with a low wall-clock time (or vice versa) is **not** a defect:
  `cost-v1` prices logical work, not CPU cycles.
- Large `overhead` on tiny modules is fixed ABI cost, not per-instruction cost.
- To propose a cost change, follow Calibration Report -> Cost Model Proposal
  -> cost-v2 Design -> Independent Verification -> New Rule Identity.
