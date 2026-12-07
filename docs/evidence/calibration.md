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
| arith_loop_1000 | arithmetic | 7003 | 3542 | 3625 | 1.02x | 57 | 382 |
| mem_store_512 | memory | 6147 | 5917 | 7625 | 1.29x | 69 | 394 |
| bulk_fill_1024 | bulk-memory | 142 | 6125 | 6167 | 1.01x | 51 | 344 |
| control_branch_1000 | control-flow | 7003 | 3833 | 3500 | 0.91x | 57 | 382 |
| call_loop_100 | function | 703 | 917 | 1167 | 1.27x | 57 | 382 |
| bulk_copy_512 | bulk-memory | 78 | 709 | 834 | 1.18x | 52 | 345 |
| mixed_256 | mixed | 3075 | 6167 | 6584 | 1.07x | 69 | 394 |
| table_fill_1024 | table | 104 | 8958 | 9000 | 1.00x | 53 | 345 |
| table_copy_512 | table | 526 | 792 | 791 | 1.00x | 54 | 347 |
| table_grow_8 | table | 104 | 1209 | 1292 | 1.07x | 50 | 342 |
| small_const | small | 1 | 708 | 709 | 1.00x | 36 | 327 |

## Percentiles (instrumented, ns)

| workload | p50 | p95 | p99 |
| --- | --- | --- | --- |
| arith_loop_1000 | 3625 | 19792 | 19792 |
| mem_store_512 | 7625 | 29083 | 29083 |
| bulk_fill_1024 | 6167 | 39916 | 39916 |
| control_branch_1000 | 3500 | 24458 | 24458 |
| call_loop_100 | 1167 | 23166 | 23166 |
| bulk_copy_512 | 834 | 33792 | 33792 |
| mixed_256 | 6584 | 27750 | 27750 |
| table_fill_1024 | 9000 | 32667 | 32667 |
| table_copy_512 | 791 | 59916 | 59916 |
| table_grow_8 | 1292 | 20459 | 20459 |
| small_const | 709 | 14375 | 14375 |

## How to read this

- A high `fuel` with a low wall-clock time (or vice versa) is **not** a defect:
  `cost-v1` prices logical work, not CPU cycles.
- Large `overhead` on tiny modules is fixed ABI cost, not per-instruction cost.
- To propose a cost change, follow Calibration Report -> Cost Model Proposal
  -> cost-v2 Design -> Independent Verification -> New Rule Identity.
