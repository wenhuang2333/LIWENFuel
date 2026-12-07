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
| arith_loop_1000 | arithmetic | 7003 | 2583 | 2750 | 1.06x | 57 | 382 |
| mem_store_512 | memory | 6147 | 4542 | 4667 | 1.03x | 69 | 394 |
| bulk_fill_1024 | bulk-memory | 142 | 3750 | 3583 | 0.96x | 51 | 344 |
| control_branch_1000 | control-flow | 7003 | 2750 | 2958 | 1.08x | 57 | 382 |
| call_loop_100 | function | 703 | 708 | 666 | 0.94x | 57 | 382 |
| bulk_copy_512 | bulk-memory | 78 | 625 | 583 | 0.93x | 52 | 345 |
| mixed_256 | mixed | 3075 | 3834 | 4042 | 1.05x | 69 | 394 |
| table_fill_1024 | table | 104 | 5000 | 4666 | 0.93x | 53 | 345 |
| table_copy_512 | table | 526 | 584 | 500 | 0.86x | 54 | 347 |
| table_grow_8 | table | 104 | 708 | 834 | 1.18x | 50 | 342 |
| small_const | small | 1 | 500 | 459 | 0.92x | 36 | 327 |

## Percentiles (instrumented, ns)

| workload | p50 | p95 | p99 |
| --- | --- | --- | --- |
| arith_loop_1000 | 2750 | 16292 | 16292 |
| mem_store_512 | 4667 | 18667 | 18667 |
| bulk_fill_1024 | 3583 | 26625 | 26625 |
| control_branch_1000 | 2958 | 16917 | 16917 |
| call_loop_100 | 666 | 13875 | 13875 |
| bulk_copy_512 | 583 | 25417 | 25417 |
| mixed_256 | 4042 | 21667 | 21667 |
| table_fill_1024 | 4666 | 17833 | 17833 |
| table_copy_512 | 500 | 24833 | 24833 |
| table_grow_8 | 834 | 14250 | 14250 |
| small_const | 459 | 10416 | 10416 |

## How to read this

- A high `fuel` with a low wall-clock time (or vice versa) is **not** a defect:
  `cost-v1` prices logical work, not CPU cycles.
- Large `overhead` on tiny modules is fixed ABI cost, not per-instruction cost.
- To propose a cost change, follow Calibration Report -> Cost Model Proposal
  -> cost-v2 Design -> Independent Verification -> New Rule Identity.
