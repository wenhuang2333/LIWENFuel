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
| arith_loop_1000 | arithmetic | 7003 | 1917 | 2292 | 1.20x | 57 | 382 |
| mem_store_512 | memory | 6147 | 3834 | 4042 | 1.05x | 69 | 394 |
| bulk_fill_1024 | bulk-memory | 142 | 3041 | 2791 | 0.92x | 51 | 344 |
| control_branch_1000 | control-flow | 7003 | 1958 | 2083 | 1.06x | 57 | 382 |
| call_loop_100 | function | 703 | 500 | 542 | 1.08x | 57 | 382 |
| bulk_copy_512 | bulk-memory | 78 | 416 | 458 | 1.10x | 52 | 345 |
| mixed_256 | mixed | 3075 | 3875 | 3500 | 0.90x | 69 | 394 |
| table_fill_1024 | table | 104 | 3875 | 4166 | 1.08x | 53 | 345 |
| table_copy_512 | table | 526 | 416 | 416 | 1.00x | 54 | 347 |
| table_grow_8 | table | 104 | 542 | 583 | 1.08x | 50 | 342 |
| small_const | small | 1 | 375 | 334 | 0.89x | 36 | 327 |

## Percentiles (instrumented, ns)

| workload | p50 | p95 | p99 |
| --- | --- | --- | --- |
| arith_loop_1000 | 2292 | 14000 | 14000 |
| mem_store_512 | 4042 | 15375 | 15375 |
| bulk_fill_1024 | 2791 | 22083 | 22083 |
| control_branch_1000 | 2083 | 13416 | 13416 |
| call_loop_100 | 542 | 12042 | 12042 |
| bulk_copy_512 | 458 | 19084 | 19084 |
| mixed_256 | 3500 | 15500 | 15500 |
| table_fill_1024 | 4166 | 17417 | 17417 |
| table_copy_512 | 416 | 18042 | 18042 |
| table_grow_8 | 583 | 12709 | 12709 |
| small_const | 334 | 8667 | 8667 |

## How to read this

- A high `fuel` with a low wall-clock time (or vice versa) is **not** a defect:
  `cost-v1` prices logical work, not CPU cycles.
- Large `overhead` on tiny modules is fixed ABI cost, not per-instruction cost.
- To propose a cost change, follow Calibration Report -> Cost Model Proposal
  -> cost-v2 Design -> Independent Verification -> New Rule Identity.
