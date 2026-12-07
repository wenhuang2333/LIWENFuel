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
| arith_loop_1000 | arithmetic | 7003 | 2542 | 2708 | 1.07x | 57 | 382 |
| mem_store_512 | memory | 6147 | 4584 | 5083 | 1.11x | 69 | 394 |
| bulk_fill_1024 | bulk-memory | 142 | 3500 | 3416 | 0.98x | 51 | 344 |
| control_branch_1000 | control-flow | 7003 | 2542 | 2791 | 1.10x | 57 | 382 |
| call_loop_100 | function | 703 | 667 | 625 | 0.94x | 57 | 382 |
| bulk_copy_512 | bulk-memory | 78 | 583 | 541 | 0.93x | 52 | 345 |
| mixed_256 | mixed | 3075 | 4125 | 4666 | 1.13x | 69 | 394 |
| table_fill_1024 | table | 104 | 4667 | 4584 | 0.98x | 53 | 345 |
| table_copy_512 | table | 526 | 458 | 500 | 1.09x | 54 | 347 |
| table_grow_8 | table | 104 | 792 | 750 | 0.95x | 50 | 342 |
| small_const | small | 1 | 459 | 375 | 0.82x | 36 | 327 |

## Percentiles (instrumented, ns)

| workload | p50 | p95 | p99 |
| --- | --- | --- | --- |
| arith_loop_1000 | 2708 | 16584 | 16584 |
| mem_store_512 | 5083 | 21042 | 21042 |
| bulk_fill_1024 | 3416 | 26333 | 26333 |
| control_branch_1000 | 2791 | 16500 | 16500 |
| call_loop_100 | 625 | 14750 | 14750 |
| bulk_copy_512 | 541 | 25916 | 25916 |
| mixed_256 | 4666 | 17875 | 17875 |
| table_fill_1024 | 4584 | 18417 | 18417 |
| table_copy_512 | 500 | 24375 | 24375 |
| table_grow_8 | 750 | 13792 | 13792 |
| small_const | 375 | 70542 | 70542 |

## How to read this

- A high `fuel` with a low wall-clock time (or vice versa) is **not** a defect:
  `cost-v1` prices logical work, not CPU cycles.
- Large `overhead` on tiny modules is fixed ABI cost, not per-instruction cost.
- To propose a cost change, follow Calibration Report -> Cost Model Proposal
  -> cost-v2 Design -> Independent Verification -> New Rule Identity.
