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
| arith_loop_1000 | arithmetic | 7003 | 3375 | 3125 | 0.93x | 57 | 382 |
| mem_store_512 | memory | 6147 | 6083 | 6583 | 1.08x | 69 | 394 |
| bulk_fill_1024 | bulk-memory | 142 | 3584 | 4833 | 1.35x | 51 | 344 |
| control_branch_1000 | control-flow | 7003 | 2916 | 3083 | 1.06x | 57 | 382 |
| call_loop_100 | function | 703 | 833 | 875 | 1.05x | 57 | 382 |
| bulk_copy_512 | bulk-memory | 78 | 750 | 792 | 1.06x | 52 | 345 |
| mixed_256 | mixed | 3075 | 5417 | 5583 | 1.03x | 69 | 394 |
| table_fill_1024 | table | 104 | 8000 | 7959 | 0.99x | 53 | 345 |
| table_copy_512 | table | 526 | 750 | 667 | 0.89x | 54 | 347 |
| table_grow_8 | table | 104 | 875 | 1084 | 1.24x | 50 | 342 |
| small_const | small | 1 | 667 | 667 | 1.00x | 36 | 327 |

## Percentiles (instrumented, ns)

| workload | p50 | p95 | p99 |
| --- | --- | --- | --- |
| arith_loop_1000 | 3125 | 20542 | 20542 |
| mem_store_512 | 6583 | 25042 | 25042 |
| bulk_fill_1024 | 4833 | 36500 | 36500 |
| control_branch_1000 | 3083 | 20500 | 20500 |
| call_loop_100 | 875 | 18208 | 18208 |
| bulk_copy_512 | 792 | 32000 | 32000 |
| mixed_256 | 5583 | 23500 | 23500 |
| table_fill_1024 | 7959 | 24167 | 24167 |
| table_copy_512 | 667 | 29167 | 29167 |
| table_grow_8 | 1084 | 20875 | 20875 |
| small_const | 667 | 14042 | 14042 |

## How to read this

- A high `fuel` with a low wall-clock time (or vice versa) is **not** a defect:
  `cost-v1` prices logical work, not CPU cycles.
- Large `overhead` on tiny modules is fixed ABI cost, not per-instruction cost.
- To propose a cost change, follow Calibration Report -> Cost Model Proposal
  -> cost-v2 Design -> Independent Verification -> New Rule Identity.
