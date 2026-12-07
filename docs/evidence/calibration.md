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
| arith_loop_1000 | arithmetic | 7003 | 2417 | 2417 | 1.00x | 57 | 382 |
| mem_store_512 | memory | 6147 | 4750 | 4959 | 1.04x | 69 | 394 |
| bulk_fill_1024 | bulk-memory | 142 | 3667 | 3417 | 0.93x | 51 | 344 |
| control_branch_1000 | control-flow | 7003 | 2667 | 2791 | 1.05x | 57 | 382 |
| call_loop_100 | function | 703 | 625 | 708 | 1.13x | 57 | 382 |
| bulk_copy_512 | bulk-memory | 78 | 542 | 667 | 1.23x | 52 | 345 |
| mixed_256 | mixed | 3075 | 4542 | 5833 | 1.28x | 69 | 394 |
| table_fill_1024 | table | 104 | 5875 | 5833 | 0.99x | 53 | 345 |
| table_copy_512 | table | 526 | 583 | 583 | 1.00x | 54 | 347 |
| table_grow_8 | table | 104 | 959 | 792 | 0.83x | 50 | 342 |
| small_const | small | 1 | 459 | 458 | 1.00x | 36 | 327 |

## Percentiles (instrumented, ns)

| workload | p50 | p95 | p99 |
| --- | --- | --- | --- |
| arith_loop_1000 | 2417 | 15625 | 15625 |
| mem_store_512 | 4959 | 19833 | 19833 |
| bulk_fill_1024 | 3417 | 27875 | 27875 |
| control_branch_1000 | 2791 | 17709 | 17709 |
| call_loop_100 | 708 | 15209 | 15209 |
| bulk_copy_512 | 667 | 26500 | 26500 |
| mixed_256 | 5833 | 21417 | 21417 |
| table_fill_1024 | 5833 | 21667 | 21667 |
| table_copy_512 | 583 | 25625 | 25625 |
| table_grow_8 | 792 | 15625 | 15625 |
| small_const | 458 | 10500 | 10500 |

## How to read this

- A high `fuel` with a low wall-clock time (or vice versa) is **not** a defect:
  `cost-v1` prices logical work, not CPU cycles.
- Large `overhead` on tiny modules is fixed ABI cost, not per-instruction cost.
- To propose a cost change, follow Calibration Report -> Cost Model Proposal
  -> cost-v2 Design -> Independent Verification -> New Rule Identity.
