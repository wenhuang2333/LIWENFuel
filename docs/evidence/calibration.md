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
| arith_loop_1000 | arithmetic | 7003 | 3000 | 3125 | 1.04x | 57 | 382 |
| mem_store_512 | memory | 6147 | 6333 | 6833 | 1.08x | 69 | 394 |
| bulk_fill_1024 | bulk-memory | 142 | 5042 | 4709 | 0.93x | 51 | 344 |
| control_branch_1000 | control-flow | 7003 | 2958 | 3083 | 1.04x | 57 | 382 |
| call_loop_100 | function | 703 | 833 | 875 | 1.05x | 57 | 382 |
| bulk_copy_512 | bulk-memory | 78 | 667 | 667 | 1.00x | 52 | 345 |
| mixed_256 | mixed | 3075 | 5667 | 6167 | 1.09x | 69 | 394 |
| table_fill_1024 | table | 104 | 8000 | 7834 | 0.98x | 53 | 345 |
| table_copy_512 | table | 526 | 708 | 791 | 1.12x | 54 | 347 |
| table_grow_8 | table | 104 | 1166 | 1084 | 0.93x | 50 | 342 |
| small_const | small | 1 | 708 | 708 | 1.00x | 36 | 327 |

## Percentiles (instrumented, ns)

| workload | p50 | p95 | p99 |
| --- | --- | --- | --- |
| arith_loop_1000 | 3125 | 21500 | 21500 |
| mem_store_512 | 6833 | 24250 | 24250 |
| bulk_fill_1024 | 4709 | 35917 | 35917 |
| control_branch_1000 | 3083 | 21625 | 21625 |
| call_loop_100 | 875 | 18583 | 18583 |
| bulk_copy_512 | 667 | 30833 | 30833 |
| mixed_256 | 6167 | 23166 | 23166 |
| table_fill_1024 | 7834 | 24250 | 24250 |
| table_copy_512 | 791 | 28209 | 28209 |
| table_grow_8 | 1084 | 18167 | 18167 |
| small_const | 708 | 13583 | 13583 |

## How to read this

- A high `fuel` with a low wall-clock time (or vice versa) is **not** a defect:
  `cost-v1` prices logical work, not CPU cycles.
- Large `overhead` on tiny modules is fixed ABI cost, not per-instruction cost.
- To propose a cost change, follow Calibration Report -> Cost Model Proposal
  -> cost-v2 Design -> Independent Verification -> New Rule Identity.
