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
| arith_loop_1000 | arithmetic | 7003 | 2042 | 1959 | 0.96x | 57 | 382 |
| mem_store_512 | memory | 6147 | 4041 | 4166 | 1.03x | 69 | 394 |
| bulk_fill_1024 | bulk-memory | 142 | 3000 | 3542 | 1.18x | 51 | 344 |
| control_branch_1000 | control-flow | 7003 | 2000 | 2083 | 1.04x | 57 | 382 |
| call_loop_100 | function | 703 | 500 | 458 | 0.92x | 57 | 382 |
| bulk_copy_512 | bulk-memory | 78 | 459 | 459 | 1.00x | 52 | 345 |
| mixed_256 | mixed | 3075 | 3958 | 3458 | 0.87x | 69 | 394 |
| table_fill_1024 | table | 104 | 3875 | 3875 | 1.00x | 53 | 345 |
| table_copy_512 | table | 526 | 417 | 458 | 1.10x | 54 | 347 |
| table_grow_8 | table | 104 | 667 | 625 | 0.94x | 50 | 342 |
| small_const | small | 1 | 375 | 375 | 1.00x | 36 | 327 |

## Percentiles (instrumented, ns)

| workload | p50 | p95 | p99 |
| --- | --- | --- | --- |
| arith_loop_1000 | 1959 | 13542 | 13542 |
| mem_store_512 | 4166 | 16792 | 16792 |
| bulk_fill_1024 | 3542 | 22166 | 22166 |
| control_branch_1000 | 2083 | 14000 | 14000 |
| call_loop_100 | 458 | 12209 | 12209 |
| bulk_copy_512 | 459 | 22291 | 22291 |
| mixed_256 | 3458 | 16209 | 16209 |
| table_fill_1024 | 3875 | 16042 | 16042 |
| table_copy_512 | 458 | 17000 | 17000 |
| table_grow_8 | 625 | 12166 | 12166 |
| small_const | 375 | 9000 | 9000 |

## How to read this

- A high `fuel` with a low wall-clock time (or vice versa) is **not** a defect:
  `cost-v1` prices logical work, not CPU cycles.
- Large `overhead` on tiny modules is fixed ABI cost, not per-instruction cost.
- To propose a cost change, follow Calibration Report -> Cost Model Proposal
  -> cost-v2 Design -> Independent Verification -> New Rule Identity.
