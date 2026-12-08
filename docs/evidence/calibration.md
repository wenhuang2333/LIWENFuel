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
| arith_loop_1000 | arithmetic | 7003 | 2584 | 2708 | 1.05x | 57 | 382 |
| mem_store_512 | memory | 6147 | 4750 | 4458 | 0.94x | 69 | 394 |
| bulk_fill_1024 | bulk-memory | 142 | 3458 | 3500 | 1.01x | 51 | 344 |
| control_branch_1000 | control-flow | 7003 | 2458 | 2541 | 1.03x | 57 | 382 |
| call_loop_100 | function | 703 | 667 | 583 | 0.87x | 57 | 382 |
| bulk_copy_512 | bulk-memory | 78 | 500 | 458 | 0.92x | 52 | 345 |
| mixed_256 | mixed | 3075 | 3625 | 3542 | 0.98x | 69 | 394 |
| table_fill_1024 | table | 104 | 4333 | 4459 | 1.03x | 53 | 345 |
| table_copy_512 | table | 526 | 500 | 459 | 0.92x | 54 | 347 |
| table_grow_8 | table | 104 | 666 | 792 | 1.19x | 50 | 342 |
| small_const | small | 1 | 458 | 417 | 0.91x | 36 | 327 |

## Percentiles (instrumented, ns)

| workload | p50 | p95 | p99 |
| --- | --- | --- | --- |
| arith_loop_1000 | 2708 | 18333 | 18333 |
| mem_store_512 | 4458 | 21708 | 21708 |
| bulk_fill_1024 | 3500 | 25250 | 25250 |
| control_branch_1000 | 2541 | 14916 | 14916 |
| call_loop_100 | 583 | 14500 | 14500 |
| bulk_copy_512 | 458 | 21833 | 21833 |
| mixed_256 | 3542 | 17833 | 17833 |
| table_fill_1024 | 4459 | 16666 | 16666 |
| table_copy_512 | 459 | 19667 | 19667 |
| table_grow_8 | 792 | 14084 | 14084 |
| small_const | 417 | 9750 | 9750 |

## How to read this

- A high `fuel` with a low wall-clock time (or vice versa) is **not** a defect:
  `cost-v1` prices logical work, not CPU cycles.
- Large `overhead` on tiny modules is fixed ABI cost, not per-instruction cost.
- To propose a cost change, follow Calibration Report -> Cost Model Proposal
  -> cost-v2 Design -> Independent Verification -> New Rule Identity.
