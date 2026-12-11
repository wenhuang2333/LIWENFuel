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
| arith_loop_1000 | arithmetic | 7003 | 2000 | 2125 | 1.06x | 57 | 382 |
| mem_store_512 | memory | 6147 | 3834 | 3584 | 0.93x | 69 | 394 |
| bulk_fill_1024 | bulk-memory | 142 | 2958 | 3000 | 1.01x | 51 | 344 |
| control_branch_1000 | control-flow | 7003 | 2042 | 2125 | 1.04x | 57 | 382 |
| call_loop_100 | function | 703 | 667 | 542 | 0.81x | 57 | 382 |
| bulk_copy_512 | bulk-memory | 78 | 417 | 417 | 1.00x | 52 | 345 |
| mixed_256 | mixed | 3075 | 4166 | 3250 | 0.78x | 69 | 394 |
| table_fill_1024 | table | 104 | 4208 | 3875 | 0.92x | 53 | 345 |
| table_copy_512 | table | 526 | 416 | 333 | 0.80x | 54 | 347 |
| table_grow_8 | table | 104 | 625 | 583 | 0.93x | 50 | 342 |
| small_const | small | 1 | 333 | 334 | 1.00x | 36 | 327 |

## Percentiles (instrumented, ns)

| workload | p50 | p95 | p99 |
| --- | --- | --- | --- |
| arith_loop_1000 | 2125 | 12625 | 12625 |
| mem_store_512 | 3584 | 15375 | 15375 |
| bulk_fill_1024 | 3000 | 21000 | 21000 |
| control_branch_1000 | 2125 | 13333 | 13333 |
| call_loop_100 | 542 | 11708 | 11708 |
| bulk_copy_512 | 417 | 19125 | 19125 |
| mixed_256 | 3250 | 15667 | 15667 |
| table_fill_1024 | 3875 | 15375 | 15375 |
| table_copy_512 | 333 | 18375 | 18375 |
| table_grow_8 | 583 | 13833 | 13833 |
| small_const | 334 | 10375 | 10375 |

## How to read this

- A high `fuel` with a low wall-clock time (or vice versa) is **not** a defect:
  `cost-v1` prices logical work, not CPU cycles.
- Large `overhead` on tiny modules is fixed ABI cost, not per-instruction cost.
- To propose a cost change, follow Calibration Report -> Cost Model Proposal
  -> cost-v2 Design -> Independent Verification -> New Rule Identity.
