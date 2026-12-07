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
| arith_loop_1000 | arithmetic | 7003 | 3334 | 3666 | 1.10x | 57 | 382 |
| mem_store_512 | memory | 6147 | 5666 | 5625 | 0.99x | 69 | 394 |
| bulk_fill_1024 | bulk-memory | 142 | 5167 | 4125 | 0.80x | 51 | 344 |
| control_branch_1000 | control-flow | 7003 | 3041 | 3042 | 1.00x | 57 | 382 |
| call_loop_100 | function | 703 | 792 | 708 | 0.89x | 57 | 382 |
| bulk_copy_512 | bulk-memory | 78 | 459 | 541 | 1.18x | 52 | 345 |
| mixed_256 | mixed | 3075 | 4125 | 4041 | 0.98x | 69 | 394 |
| table_fill_1024 | table | 104 | 5458 | 5375 | 0.98x | 53 | 345 |
| table_copy_512 | table | 526 | 416 | 625 | 1.50x | 54 | 347 |
| table_grow_8 | table | 104 | 792 | 833 | 1.05x | 50 | 342 |
| small_const | small | 1 | 500 | 459 | 0.92x | 36 | 327 |

## Percentiles (instrumented, ns)

| workload | p50 | p95 | p99 |
| --- | --- | --- | --- |
| arith_loop_1000 | 3666 | 25334 | 25334 |
| mem_store_512 | 5625 | 24292 | 24292 |
| bulk_fill_1024 | 4125 | 30000 | 30000 |
| control_branch_1000 | 3042 | 19292 | 19292 |
| call_loop_100 | 708 | 15292 | 15292 |
| bulk_copy_512 | 541 | 26708 | 26708 |
| mixed_256 | 4041 | 19500 | 19500 |
| table_fill_1024 | 5375 | 19500 | 19500 |
| table_copy_512 | 625 | 24875 | 24875 |
| table_grow_8 | 833 | 14875 | 14875 |
| small_const | 459 | 10666 | 10666 |

## How to read this

- A high `fuel` with a low wall-clock time (or vice versa) is **not** a defect:
  `cost-v1` prices logical work, not CPU cycles.
- Large `overhead` on tiny modules is fixed ABI cost, not per-instruction cost.
- To propose a cost change, follow Calibration Report -> Cost Model Proposal
  -> cost-v2 Design -> Independent Verification -> New Rule Identity.
