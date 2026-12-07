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
| arith_loop_1000 | arithmetic | 7003 | 3041 | 3208 | 1.05x | 57 | 382 |
| mem_store_512 | memory | 6147 | 6166 | 6542 | 1.06x | 69 | 394 |
| bulk_fill_1024 | bulk-memory | 142 | 4875 | 4875 | 1.00x | 51 | 344 |
| control_branch_1000 | control-flow | 7003 | 2958 | 3208 | 1.08x | 57 | 382 |
| call_loop_100 | function | 703 | 833 | 916 | 1.10x | 57 | 382 |
| bulk_copy_512 | bulk-memory | 78 | 709 | 709 | 1.00x | 52 | 345 |
| mixed_256 | mixed | 3075 | 5583 | 6333 | 1.13x | 69 | 394 |
| table_fill_1024 | table | 104 | 7958 | 7875 | 0.99x | 53 | 345 |
| table_copy_512 | table | 526 | 708 | 708 | 1.00x | 54 | 347 |
| table_grow_8 | table | 104 | 1083 | 1084 | 1.00x | 50 | 342 |
| small_const | small | 1 | 583 | 708 | 1.21x | 36 | 327 |

## Percentiles (instrumented, ns)

| workload | p50 | p95 | p99 |
| --- | --- | --- | --- |
| arith_loop_1000 | 3208 | 21125 | 21125 |
| mem_store_512 | 6542 | 25000 | 25000 |
| bulk_fill_1024 | 4875 | 35125 | 35125 |
| control_branch_1000 | 3208 | 21083 | 21083 |
| call_loop_100 | 916 | 17792 | 17792 |
| bulk_copy_512 | 709 | 32667 | 32667 |
| mixed_256 | 6333 | 26667 | 26667 |
| table_fill_1024 | 7875 | 25416 | 25416 |
| table_copy_512 | 708 | 28125 | 28125 |
| table_grow_8 | 1084 | 18041 | 18041 |
| small_const | 708 | 14000 | 14000 |

## How to read this

- A high `fuel` with a low wall-clock time (or vice versa) is **not** a defect:
  `cost-v1` prices logical work, not CPU cycles.
- Large `overhead` on tiny modules is fixed ABI cost, not per-instruction cost.
- To propose a cost change, follow Calibration Report -> Cost Model Proposal
  -> cost-v2 Design -> Independent Verification -> New Rule Identity.
