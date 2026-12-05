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
| arith_loop_1000 | arithmetic | 7003 | 1958 | 2167 | 1.11x | 57 | 382 |
| mem_store_512 | memory | 6147 | 3875 | 3833 | 0.99x | 69 | 394 |
| bulk_fill_1024 | bulk-memory | 142 | 3000 | 3000 | 1.00x | 51 | 344 |
| control_branch_1000 | control-flow | 7003 | 1959 | 2084 | 1.06x | 57 | 382 |
| call_loop_100 | function | 703 | 541 | 500 | 0.92x | 57 | 382 |
| bulk_copy_512 | bulk-memory | 78 | 417 | 417 | 1.00x | 52 | 345 |
| mixed_256 | mixed | 3075 | 4125 | 4167 | 1.01x | 69 | 394 |
| table_fill_1024 | table | 104 | 3834 | 3625 | 0.95x | 53 | 345 |
| table_copy_512 | table | 526 | 416 | 459 | 1.10x | 54 | 347 |
| table_grow_8 | table | 104 | 583 | 542 | 0.93x | 50 | 342 |
| small_const | small | 1 | 334 | 375 | 1.12x | 36 | 327 |

## Percentiles (instrumented, ns)

| workload | p50 | p95 | p99 |
| --- | --- | --- | --- |
| arith_loop_1000 | 2167 | 13292 | 13292 |
| mem_store_512 | 3833 | 15791 | 15791 |
| bulk_fill_1024 | 3000 | 23500 | 23500 |
| control_branch_1000 | 2084 | 20917 | 20917 |
| call_loop_100 | 500 | 11208 | 11208 |
| bulk_copy_512 | 417 | 19708 | 19708 |
| mixed_256 | 4167 | 16208 | 16208 |
| table_fill_1024 | 3625 | 14541 | 14541 |
| table_copy_512 | 459 | 17042 | 17042 |
| table_grow_8 | 542 | 12250 | 12250 |
| small_const | 375 | 8708 | 8708 |

## How to read this

- A high `fuel` with a low wall-clock time (or vice versa) is **not** a defect:
  `cost-v1` prices logical work, not CPU cycles.
- Large `overhead` on tiny modules is fixed ABI cost, not per-instruction cost.
- To propose a cost change, follow Calibration Report -> Cost Model Proposal
  -> cost-v2 Design -> Independent Verification -> New Rule Identity.
