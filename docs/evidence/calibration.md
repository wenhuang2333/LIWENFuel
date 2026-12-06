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
| mem_store_512 | memory | 6147 | 4125 | 4459 | 1.08x | 69 | 394 |
| bulk_fill_1024 | bulk-memory | 142 | 3375 | 3542 | 1.05x | 51 | 344 |
| control_branch_1000 | control-flow | 7003 | 2250 | 2375 | 1.06x | 57 | 382 |
| call_loop_100 | function | 703 | 625 | 542 | 0.87x | 57 | 382 |
| bulk_copy_512 | bulk-memory | 78 | 542 | 458 | 0.85x | 52 | 345 |
| mixed_256 | mixed | 3075 | 3625 | 4083 | 1.13x | 69 | 394 |
| table_fill_1024 | table | 104 | 4291 | 4291 | 1.00x | 53 | 345 |
| table_copy_512 | table | 526 | 458 | 458 | 1.00x | 54 | 347 |
| table_grow_8 | table | 104 | 750 | 708 | 0.94x | 50 | 342 |
| small_const | small | 1 | 458 | 416 | 0.91x | 36 | 327 |

## Percentiles (instrumented, ns)

| workload | p50 | p95 | p99 |
| --- | --- | --- | --- |
| arith_loop_1000 | 2333 | 14500 | 14500 |
| mem_store_512 | 4459 | 17541 | 17541 |
| bulk_fill_1024 | 3542 | 26084 | 26084 |
| control_branch_1000 | 2375 | 15834 | 15834 |
| call_loop_100 | 542 | 12709 | 12709 |
| bulk_copy_512 | 458 | 21792 | 21792 |
| mixed_256 | 4083 | 17000 | 17000 |
| table_fill_1024 | 4291 | 17584 | 17584 |
| table_copy_512 | 458 | 20250 | 20250 |
| table_grow_8 | 708 | 14250 | 14250 |
| small_const | 416 | 9084 | 9084 |

## How to read this

- A high `fuel` with a low wall-clock time (or vice versa) is **not** a defect:
  `cost-v1` prices logical work, not CPU cycles.
- Large `overhead` on tiny modules is fixed ABI cost, not per-instruction cost.
- To propose a cost change, follow Calibration Report -> Cost Model Proposal
  -> cost-v2 Design -> Independent Verification -> New Rule Identity.
