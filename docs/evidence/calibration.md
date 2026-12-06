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
| arith_loop_1000 | arithmetic | 7003 | 1958 | 2042 | 1.04x | 57 | 382 |
| mem_store_512 | memory | 6147 | 4375 | 3542 | 0.81x | 69 | 394 |
| bulk_fill_1024 | bulk-memory | 142 | 2500 | 2875 | 1.15x | 51 | 344 |
| control_branch_1000 | control-flow | 7003 | 1958 | 2083 | 1.06x | 57 | 382 |
| call_loop_100 | function | 703 | 542 | 500 | 0.92x | 57 | 382 |
| bulk_copy_512 | bulk-memory | 78 | 458 | 375 | 0.82x | 52 | 345 |
| mixed_256 | mixed | 3075 | 3292 | 4084 | 1.24x | 69 | 394 |
| table_fill_1024 | table | 104 | 3834 | 3833 | 1.00x | 53 | 345 |
| table_copy_512 | table | 526 | 375 | 416 | 1.11x | 54 | 347 |
| table_grow_8 | table | 104 | 500 | 500 | 1.00x | 50 | 342 |
| small_const | small | 1 | 375 | 334 | 0.89x | 36 | 327 |

## Percentiles (instrumented, ns)

| workload | p50 | p95 | p99 |
| --- | --- | --- | --- |
| arith_loop_1000 | 2042 | 13292 | 13292 |
| mem_store_512 | 3542 | 17541 | 17541 |
| bulk_fill_1024 | 2875 | 21708 | 21708 |
| control_branch_1000 | 2083 | 13209 | 13209 |
| call_loop_100 | 500 | 13000 | 13000 |
| bulk_copy_512 | 375 | 19083 | 19083 |
| mixed_256 | 4084 | 14667 | 14667 |
| table_fill_1024 | 3833 | 14958 | 14958 |
| table_copy_512 | 416 | 17542 | 17542 |
| table_grow_8 | 500 | 11708 | 11708 |
| small_const | 334 | 7792 | 7792 |

## How to read this

- A high `fuel` with a low wall-clock time (or vice versa) is **not** a defect:
  `cost-v1` prices logical work, not CPU cycles.
- Large `overhead` on tiny modules is fixed ABI cost, not per-instruction cost.
- To propose a cost change, follow Calibration Report -> Cost Model Proposal
  -> cost-v2 Design -> Independent Verification -> New Rule Identity.
