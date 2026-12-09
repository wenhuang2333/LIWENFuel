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
| arith_loop_1000 | arithmetic | 7003 | 1958 | 2084 | 1.06x | 57 | 382 |
| mem_store_512 | memory | 6147 | 3834 | 4708 | 1.23x | 69 | 394 |
| bulk_fill_1024 | bulk-memory | 142 | 3000 | 3125 | 1.04x | 51 | 344 |
| control_branch_1000 | control-flow | 7003 | 2000 | 1959 | 0.98x | 57 | 382 |
| call_loop_100 | function | 703 | 583 | 500 | 0.86x | 57 | 382 |
| bulk_copy_512 | bulk-memory | 78 | 458 | 417 | 0.91x | 52 | 345 |
| mixed_256 | mixed | 3075 | 3167 | 3416 | 1.08x | 69 | 394 |
| table_fill_1024 | table | 104 | 3875 | 3667 | 0.95x | 53 | 345 |
| table_copy_512 | table | 526 | 458 | 375 | 0.82x | 54 | 347 |
| table_grow_8 | table | 104 | 584 | 583 | 1.00x | 50 | 342 |
| small_const | small | 1 | 333 | 333 | 1.00x | 36 | 327 |

## Percentiles (instrumented, ns)

| workload | p50 | p95 | p99 |
| --- | --- | --- | --- |
| arith_loop_1000 | 2084 | 12958 | 12958 |
| mem_store_512 | 4708 | 16750 | 16750 |
| bulk_fill_1024 | 3125 | 22041 | 22041 |
| control_branch_1000 | 1959 | 13208 | 13208 |
| call_loop_100 | 500 | 11417 | 11417 |
| bulk_copy_512 | 417 | 20042 | 20042 |
| mixed_256 | 3416 | 15250 | 15250 |
| table_fill_1024 | 3667 | 15333 | 15333 |
| table_copy_512 | 375 | 17042 | 17042 |
| table_grow_8 | 583 | 12750 | 12750 |
| small_const | 333 | 7791 | 7791 |

## How to read this

- A high `fuel` with a low wall-clock time (or vice versa) is **not** a defect:
  `cost-v1` prices logical work, not CPU cycles.
- Large `overhead` on tiny modules is fixed ABI cost, not per-instruction cost.
- To propose a cost change, follow Calibration Report -> Cost Model Proposal
  -> cost-v2 Design -> Independent Verification -> New Rule Identity.
