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
| arith_loop_1000 | arithmetic | 7003 | 2375 | 2625 | 1.11x | 57 | 382 |
| mem_store_512 | memory | 6147 | 4417 | 4292 | 0.97x | 69 | 394 |
| bulk_fill_1024 | bulk-memory | 142 | 4209 | 3708 | 0.88x | 51 | 344 |
| control_branch_1000 | control-flow | 7003 | 2416 | 2500 | 1.03x | 57 | 382 |
| call_loop_100 | function | 703 | 667 | 583 | 0.87x | 57 | 382 |
| bulk_copy_512 | bulk-memory | 78 | 542 | 500 | 0.92x | 52 | 345 |
| mixed_256 | mixed | 3075 | 3875 | 3667 | 0.95x | 69 | 394 |
| table_fill_1024 | table | 104 | 4584 | 4958 | 1.08x | 53 | 345 |
| table_copy_512 | table | 526 | 500 | 500 | 1.00x | 54 | 347 |
| table_grow_8 | table | 104 | 875 | 750 | 0.86x | 50 | 342 |
| small_const | small | 1 | 417 | 375 | 0.90x | 36 | 327 |

## Percentiles (instrumented, ns)

| workload | p50 | p95 | p99 |
| --- | --- | --- | --- |
| arith_loop_1000 | 2625 | 15709 | 15709 |
| mem_store_512 | 4292 | 18125 | 18125 |
| bulk_fill_1024 | 3708 | 26584 | 26584 |
| control_branch_1000 | 2500 | 15792 | 15792 |
| call_loop_100 | 583 | 13083 | 13083 |
| bulk_copy_512 | 500 | 21459 | 21459 |
| mixed_256 | 3667 | 19209 | 19209 |
| table_fill_1024 | 4958 | 17209 | 17209 |
| table_copy_512 | 500 | 20792 | 20792 |
| table_grow_8 | 750 | 14208 | 14208 |
| small_const | 375 | 9209 | 9209 |

## How to read this

- A high `fuel` with a low wall-clock time (or vice versa) is **not** a defect:
  `cost-v1` prices logical work, not CPU cycles.
- Large `overhead` on tiny modules is fixed ABI cost, not per-instruction cost.
- To propose a cost change, follow Calibration Report -> Cost Model Proposal
  -> cost-v2 Design -> Independent Verification -> New Rule Identity.
