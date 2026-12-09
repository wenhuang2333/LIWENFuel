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
| arith_loop_1000 | arithmetic | 7003 | 1917 | 2167 | 1.13x | 57 | 382 |
| mem_store_512 | memory | 6147 | 3666 | 3709 | 1.01x | 69 | 394 |
| bulk_fill_1024 | bulk-memory | 142 | 2791 | 2875 | 1.03x | 51 | 344 |
| control_branch_1000 | control-flow | 7003 | 2000 | 2083 | 1.04x | 57 | 382 |
| call_loop_100 | function | 703 | 500 | 542 | 1.08x | 57 | 382 |
| bulk_copy_512 | bulk-memory | 78 | 417 | 416 | 1.00x | 52 | 345 |
| mixed_256 | mixed | 3075 | 3708 | 3083 | 0.83x | 69 | 394 |
| table_fill_1024 | table | 104 | 3833 | 3875 | 1.01x | 53 | 345 |
| table_copy_512 | table | 526 | 458 | 416 | 0.91x | 54 | 347 |
| table_grow_8 | table | 104 | 625 | 625 | 1.00x | 50 | 342 |
| small_const | small | 1 | 333 | 333 | 1.00x | 36 | 327 |

## Percentiles (instrumented, ns)

| workload | p50 | p95 | p99 |
| --- | --- | --- | --- |
| arith_loop_1000 | 2167 | 12708 | 12708 |
| mem_store_512 | 3709 | 18042 | 18042 |
| bulk_fill_1024 | 2875 | 18917 | 18917 |
| control_branch_1000 | 2083 | 14291 | 14291 |
| call_loop_100 | 542 | 12125 | 12125 |
| bulk_copy_512 | 416 | 18667 | 18667 |
| mixed_256 | 3083 | 16459 | 16459 |
| table_fill_1024 | 3875 | 14875 | 14875 |
| table_copy_512 | 416 | 16958 | 16958 |
| table_grow_8 | 625 | 10958 | 10958 |
| small_const | 333 | 8084 | 8084 |

## How to read this

- A high `fuel` with a low wall-clock time (or vice versa) is **not** a defect:
  `cost-v1` prices logical work, not CPU cycles.
- Large `overhead` on tiny modules is fixed ABI cost, not per-instruction cost.
- To propose a cost change, follow Calibration Report -> Cost Model Proposal
  -> cost-v2 Design -> Independent Verification -> New Rule Identity.
