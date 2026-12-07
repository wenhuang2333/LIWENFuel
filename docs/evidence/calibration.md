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
| arith_loop_1000 | arithmetic | 7003 | 2416 | 2542 | 1.05x | 57 | 382 |
| mem_store_512 | memory | 6147 | 4042 | 4250 | 1.05x | 69 | 394 |
| bulk_fill_1024 | bulk-memory | 142 | 3250 | 3167 | 0.97x | 51 | 344 |
| control_branch_1000 | control-flow | 7003 | 2416 | 2583 | 1.07x | 57 | 382 |
| call_loop_100 | function | 703 | 667 | 583 | 0.87x | 57 | 382 |
| bulk_copy_512 | bulk-memory | 78 | 500 | 500 | 1.00x | 52 | 345 |
| mixed_256 | mixed | 3075 | 3792 | 3667 | 0.97x | 69 | 394 |
| table_fill_1024 | table | 104 | 4500 | 4458 | 0.99x | 53 | 345 |
| table_copy_512 | table | 526 | 500 | 542 | 1.08x | 54 | 347 |
| table_grow_8 | table | 104 | 667 | 625 | 0.94x | 50 | 342 |
| small_const | small | 1 | 458 | 375 | 0.82x | 36 | 327 |

## Percentiles (instrumented, ns)

| workload | p50 | p95 | p99 |
| --- | --- | --- | --- |
| arith_loop_1000 | 2542 | 15542 | 15542 |
| mem_store_512 | 4250 | 17708 | 17708 |
| bulk_fill_1024 | 3167 | 24542 | 24542 |
| control_branch_1000 | 2583 | 15458 | 15458 |
| call_loop_100 | 583 | 13375 | 13375 |
| bulk_copy_512 | 500 | 20333 | 20333 |
| mixed_256 | 3667 | 16084 | 16084 |
| table_fill_1024 | 4458 | 15541 | 15541 |
| table_copy_512 | 542 | 19375 | 19375 |
| table_grow_8 | 625 | 13542 | 13542 |
| small_const | 375 | 8875 | 8875 |

## How to read this

- A high `fuel` with a low wall-clock time (or vice versa) is **not** a defect:
  `cost-v1` prices logical work, not CPU cycles.
- Large `overhead` on tiny modules is fixed ABI cost, not per-instruction cost.
- To propose a cost change, follow Calibration Report -> Cost Model Proposal
  -> cost-v2 Design -> Independent Verification -> New Rule Identity.
