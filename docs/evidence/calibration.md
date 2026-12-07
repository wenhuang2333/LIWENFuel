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
| arith_loop_1000 | arithmetic | 7003 | 2458 | 2375 | 0.97x | 57 | 382 |
| mem_store_512 | memory | 6147 | 4333 | 4542 | 1.05x | 69 | 394 |
| bulk_fill_1024 | bulk-memory | 142 | 4083 | 3333 | 0.82x | 51 | 344 |
| control_branch_1000 | control-flow | 7003 | 2416 | 2500 | 1.03x | 57 | 382 |
| call_loop_100 | function | 703 | 666 | 625 | 0.94x | 57 | 382 |
| bulk_copy_512 | bulk-memory | 78 | 500 | 542 | 1.08x | 52 | 345 |
| mixed_256 | mixed | 3075 | 4000 | 3791 | 0.95x | 69 | 394 |
| table_fill_1024 | table | 104 | 4458 | 4792 | 1.07x | 53 | 345 |
| table_copy_512 | table | 526 | 458 | 417 | 0.91x | 54 | 347 |
| table_grow_8 | table | 104 | 708 | 667 | 0.94x | 50 | 342 |
| small_const | small | 1 | 500 | 375 | 0.75x | 36 | 327 |

## Percentiles (instrumented, ns)

| workload | p50 | p95 | p99 |
| --- | --- | --- | --- |
| arith_loop_1000 | 2375 | 15583 | 15583 |
| mem_store_512 | 4542 | 18750 | 18750 |
| bulk_fill_1024 | 3333 | 24750 | 24750 |
| control_branch_1000 | 2500 | 15541 | 15541 |
| call_loop_100 | 625 | 13500 | 13500 |
| bulk_copy_512 | 542 | 22584 | 22584 |
| mixed_256 | 3791 | 17167 | 17167 |
| table_fill_1024 | 4792 | 18292 | 18292 |
| table_copy_512 | 417 | 22292 | 22292 |
| table_grow_8 | 667 | 14584 | 14584 |
| small_const | 375 | 10208 | 10208 |

## How to read this

- A high `fuel` with a low wall-clock time (or vice versa) is **not** a defect:
  `cost-v1` prices logical work, not CPU cycles.
- Large `overhead` on tiny modules is fixed ABI cost, not per-instruction cost.
- To propose a cost change, follow Calibration Report -> Cost Model Proposal
  -> cost-v2 Design -> Independent Verification -> New Rule Identity.
