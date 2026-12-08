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
| arith_loop_1000 | arithmetic | 7003 | 2958 | 3125 | 1.06x | 57 | 382 |
| mem_store_512 | memory | 6147 | 6167 | 6167 | 1.00x | 69 | 394 |
| bulk_fill_1024 | bulk-memory | 142 | 4875 | 5250 | 1.08x | 51 | 344 |
| control_branch_1000 | control-flow | 7003 | 2875 | 3250 | 1.13x | 57 | 382 |
| call_loop_100 | function | 703 | 709 | 917 | 1.29x | 57 | 382 |
| bulk_copy_512 | bulk-memory | 78 | 833 | 750 | 0.90x | 52 | 345 |
| mixed_256 | mixed | 3075 | 4333 | 4416 | 1.02x | 69 | 394 |
| table_fill_1024 | table | 104 | 8167 | 7875 | 0.96x | 53 | 345 |
| table_copy_512 | table | 526 | 791 | 833 | 1.05x | 54 | 347 |
| table_grow_8 | table | 104 | 1083 | 1125 | 1.04x | 50 | 342 |
| small_const | small | 1 | 708 | 583 | 0.82x | 36 | 327 |

## Percentiles (instrumented, ns)

| workload | p50 | p95 | p99 |
| --- | --- | --- | --- |
| arith_loop_1000 | 3125 | 20250 | 20250 |
| mem_store_512 | 6167 | 24208 | 24208 |
| bulk_fill_1024 | 5250 | 34834 | 34834 |
| control_branch_1000 | 3250 | 21584 | 21584 |
| call_loop_100 | 917 | 21083 | 21083 |
| bulk_copy_512 | 750 | 30708 | 30708 |
| mixed_256 | 4416 | 19500 | 19500 |
| table_fill_1024 | 7875 | 24250 | 24250 |
| table_copy_512 | 833 | 28959 | 28959 |
| table_grow_8 | 1125 | 18291 | 18291 |
| small_const | 583 | 13084 | 13084 |

## How to read this

- A high `fuel` with a low wall-clock time (or vice versa) is **not** a defect:
  `cost-v1` prices logical work, not CPU cycles.
- Large `overhead` on tiny modules is fixed ABI cost, not per-instruction cost.
- To propose a cost change, follow Calibration Report -> Cost Model Proposal
  -> cost-v2 Design -> Independent Verification -> New Rule Identity.
