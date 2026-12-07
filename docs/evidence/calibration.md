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
| arith_loop_1000 | arithmetic | 7003 | 2958 | 3208 | 1.08x | 57 | 382 |
| mem_store_512 | memory | 6147 | 4958 | 6583 | 1.33x | 69 | 394 |
| bulk_fill_1024 | bulk-memory | 142 | 4916 | 6083 | 1.24x | 51 | 344 |
| control_branch_1000 | control-flow | 7003 | 2958 | 3125 | 1.06x | 57 | 382 |
| call_loop_100 | function | 703 | 750 | 875 | 1.17x | 57 | 382 |
| bulk_copy_512 | bulk-memory | 78 | 750 | 750 | 1.00x | 52 | 345 |
| mixed_256 | mixed | 3075 | 5458 | 5417 | 0.99x | 69 | 394 |
| table_fill_1024 | table | 104 | 7875 | 6459 | 0.82x | 53 | 345 |
| table_copy_512 | table | 526 | 708 | 750 | 1.06x | 54 | 347 |
| table_grow_8 | table | 104 | 1250 | 1292 | 1.03x | 50 | 342 |
| small_const | small | 1 | 459 | 500 | 1.09x | 36 | 327 |

## Percentiles (instrumented, ns)

| workload | p50 | p95 | p99 |
| --- | --- | --- | --- |
| arith_loop_1000 | 3208 | 17583 | 17583 |
| mem_store_512 | 6583 | 26292 | 26292 |
| bulk_fill_1024 | 6083 | 39083 | 39083 |
| control_branch_1000 | 3125 | 21208 | 21208 |
| call_loop_100 | 875 | 17334 | 17334 |
| bulk_copy_512 | 750 | 31875 | 31875 |
| mixed_256 | 5417 | 23459 | 23459 |
| table_fill_1024 | 6459 | 22917 | 22917 |
| table_copy_512 | 750 | 30125 | 30125 |
| table_grow_8 | 1292 | 22958 | 22958 |
| small_const | 500 | 13417 | 13417 |

## How to read this

- A high `fuel` with a low wall-clock time (or vice versa) is **not** a defect:
  `cost-v1` prices logical work, not CPU cycles.
- Large `overhead` on tiny modules is fixed ABI cost, not per-instruction cost.
- To propose a cost change, follow Calibration Report -> Cost Model Proposal
  -> cost-v2 Design -> Independent Verification -> New Rule Identity.
