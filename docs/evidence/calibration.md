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
| arith_loop_1000 | arithmetic | 7003 | 3833 | 4208 | 1.10x | 57 | 382 |
| mem_store_512 | memory | 6147 | 7667 | 7833 | 1.02x | 69 | 394 |
| bulk_fill_1024 | bulk-memory | 142 | 6500 | 6667 | 1.03x | 51 | 344 |
| control_branch_1000 | control-flow | 7003 | 3834 | 4250 | 1.11x | 57 | 382 |
| call_loop_100 | function | 703 | 1083 | 1167 | 1.08x | 57 | 382 |
| bulk_copy_512 | bulk-memory | 78 | 708 | 917 | 1.30x | 52 | 345 |
| mixed_256 | mixed | 3075 | 6958 | 7416 | 1.07x | 69 | 394 |
| table_fill_1024 | table | 104 | 10208 | 10209 | 1.00x | 53 | 345 |
| table_copy_512 | table | 526 | 917 | 1042 | 1.14x | 54 | 347 |
| table_grow_8 | table | 104 | 1375 | 1416 | 1.03x | 50 | 342 |
| small_const | small | 1 | 875 | 833 | 0.95x | 36 | 327 |

## Percentiles (instrumented, ns)

| workload | p50 | p95 | p99 |
| --- | --- | --- | --- |
| arith_loop_1000 | 4208 | 25959 | 25959 |
| mem_store_512 | 7833 | 33167 | 33167 |
| bulk_fill_1024 | 6667 | 43875 | 43875 |
| control_branch_1000 | 4250 | 29167 | 29167 |
| call_loop_100 | 1167 | 25083 | 25083 |
| bulk_copy_512 | 917 | 42291 | 42291 |
| mixed_256 | 7416 | 33667 | 33667 |
| table_fill_1024 | 10209 | 31625 | 31625 |
| table_copy_512 | 1042 | 39000 | 39000 |
| table_grow_8 | 1416 | 25000 | 25000 |
| small_const | 833 | 16083 | 16083 |

## How to read this

- A high `fuel` with a low wall-clock time (or vice versa) is **not** a defect:
  `cost-v1` prices logical work, not CPU cycles.
- Large `overhead` on tiny modules is fixed ABI cost, not per-instruction cost.
- To propose a cost change, follow Calibration Report -> Cost Model Proposal
  -> cost-v2 Design -> Independent Verification -> New Rule Identity.
