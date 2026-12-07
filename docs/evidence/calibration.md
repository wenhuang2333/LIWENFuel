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
| arith_loop_1000 | arithmetic | 7003 | 2542 | 2791 | 1.10x | 57 | 382 |
| mem_store_512 | memory | 6147 | 4250 | 4541 | 1.07x | 69 | 394 |
| bulk_fill_1024 | bulk-memory | 142 | 3875 | 3916 | 1.01x | 51 | 344 |
| control_branch_1000 | control-flow | 7003 | 2667 | 2708 | 1.02x | 57 | 382 |
| call_loop_100 | function | 703 | 625 | 625 | 1.00x | 57 | 382 |
| bulk_copy_512 | bulk-memory | 78 | 542 | 583 | 1.08x | 52 | 345 |
| mixed_256 | mixed | 3075 | 4583 | 4042 | 0.88x | 69 | 394 |
| table_fill_1024 | table | 104 | 5084 | 4959 | 0.98x | 53 | 345 |
| table_copy_512 | table | 526 | 542 | 583 | 1.08x | 54 | 347 |
| table_grow_8 | table | 104 | 834 | 791 | 0.95x | 50 | 342 |
| small_const | small | 1 | 541 | 417 | 0.77x | 36 | 327 |

## Percentiles (instrumented, ns)

| workload | p50 | p95 | p99 |
| --- | --- | --- | --- |
| arith_loop_1000 | 2791 | 16292 | 16292 |
| mem_store_512 | 4541 | 18542 | 18542 |
| bulk_fill_1024 | 3916 | 28292 | 28292 |
| control_branch_1000 | 2708 | 16833 | 16833 |
| call_loop_100 | 625 | 13875 | 13875 |
| bulk_copy_512 | 583 | 24500 | 24500 |
| mixed_256 | 4042 | 19167 | 19167 |
| table_fill_1024 | 4959 | 18709 | 18709 |
| table_copy_512 | 583 | 22625 | 22625 |
| table_grow_8 | 791 | 15000 | 15000 |
| small_const | 417 | 10250 | 10250 |

## How to read this

- A high `fuel` with a low wall-clock time (or vice versa) is **not** a defect:
  `cost-v1` prices logical work, not CPU cycles.
- Large `overhead` on tiny modules is fixed ABI cost, not per-instruction cost.
- To propose a cost change, follow Calibration Report -> Cost Model Proposal
  -> cost-v2 Design -> Independent Verification -> New Rule Identity.
