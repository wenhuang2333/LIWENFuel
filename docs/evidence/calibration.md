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
| mem_store_512 | memory | 6147 | 3375 | 3916 | 1.16x | 69 | 394 |
| bulk_fill_1024 | bulk-memory | 142 | 3375 | 3084 | 0.91x | 51 | 344 |
| control_branch_1000 | control-flow | 7003 | 1958 | 2125 | 1.09x | 57 | 382 |
| call_loop_100 | function | 703 | 541 | 416 | 0.77x | 57 | 382 |
| bulk_copy_512 | bulk-memory | 78 | 459 | 458 | 1.00x | 52 | 345 |
| mixed_256 | mixed | 3075 | 3125 | 3750 | 1.20x | 69 | 394 |
| table_fill_1024 | table | 104 | 3875 | 3834 | 0.99x | 53 | 345 |
| table_copy_512 | table | 526 | 833 | 459 | 0.55x | 54 | 347 |
| table_grow_8 | table | 104 | 625 | 625 | 1.00x | 50 | 342 |
| small_const | small | 1 | 333 | 333 | 1.00x | 36 | 327 |

## Percentiles (instrumented, ns)

| workload | p50 | p95 | p99 |
| --- | --- | --- | --- |
| arith_loop_1000 | 2125 | 13000 | 13000 |
| mem_store_512 | 3916 | 18125 | 18125 |
| bulk_fill_1024 | 3084 | 23041 | 23041 |
| control_branch_1000 | 2125 | 12542 | 12542 |
| call_loop_100 | 416 | 13375 | 13375 |
| bulk_copy_512 | 458 | 18209 | 18209 |
| mixed_256 | 3750 | 15500 | 15500 |
| table_fill_1024 | 3834 | 15500 | 15500 |
| table_copy_512 | 459 | 18917 | 18917 |
| table_grow_8 | 625 | 11042 | 11042 |
| small_const | 333 | 7875 | 7875 |

## How to read this

- A high `fuel` with a low wall-clock time (or vice versa) is **not** a defect:
  `cost-v1` prices logical work, not CPU cycles.
- Large `overhead` on tiny modules is fixed ABI cost, not per-instruction cost.
- To propose a cost change, follow Calibration Report -> Cost Model Proposal
  -> cost-v2 Design -> Independent Verification -> New Rule Identity.
