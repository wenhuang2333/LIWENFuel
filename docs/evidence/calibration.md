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
| arith_loop_1000 | arithmetic | 7003 | 3333 | 3583 | 1.08x | 57 | 382 |
| mem_store_512 | memory | 6147 | 6125 | 6917 | 1.13x | 69 | 394 |
| bulk_fill_1024 | bulk-memory | 142 | 3959 | 6250 | 1.58x | 51 | 344 |
| control_branch_1000 | control-flow | 7003 | 3834 | 3584 | 0.93x | 57 | 382 |
| call_loop_100 | function | 703 | 958 | 1042 | 1.09x | 57 | 382 |
| bulk_copy_512 | bulk-memory | 78 | 958 | 792 | 0.83x | 52 | 345 |
| mixed_256 | mixed | 3075 | 6042 | 5083 | 0.84x | 69 | 394 |
| table_fill_1024 | table | 104 | 8916 | 9125 | 1.02x | 53 | 345 |
| table_copy_512 | table | 526 | 666 | 833 | 1.25x | 54 | 347 |
| table_grow_8 | table | 104 | 917 | 1458 | 1.59x | 50 | 342 |
| small_const | small | 1 | 667 | 792 | 1.19x | 36 | 327 |

## Percentiles (instrumented, ns)

| workload | p50 | p95 | p99 |
| --- | --- | --- | --- |
| arith_loop_1000 | 3583 | 24292 | 24292 |
| mem_store_512 | 6917 | 26833 | 26833 |
| bulk_fill_1024 | 6250 | 41209 | 41209 |
| control_branch_1000 | 3584 | 20333 | 20333 |
| call_loop_100 | 1042 | 21209 | 21209 |
| bulk_copy_512 | 792 | 33000 | 33000 |
| mixed_256 | 5083 | 22834 | 22834 |
| table_fill_1024 | 9125 | 28333 | 28333 |
| table_copy_512 | 833 | 32458 | 32458 |
| table_grow_8 | 1458 | 22042 | 22042 |
| small_const | 792 | 15042 | 15042 |

## How to read this

- A high `fuel` with a low wall-clock time (or vice versa) is **not** a defect:
  `cost-v1` prices logical work, not CPU cycles.
- Large `overhead` on tiny modules is fixed ABI cost, not per-instruction cost.
- To propose a cost change, follow Calibration Report -> Cost Model Proposal
  -> cost-v2 Design -> Independent Verification -> New Rule Identity.
