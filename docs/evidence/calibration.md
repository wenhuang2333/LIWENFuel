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
| arith_loop_1000 | arithmetic | 7003 | 1958 | 2041 | 1.04x | 57 | 382 |
| mem_store_512 | memory | 6147 | 3917 | 3709 | 0.95x | 69 | 394 |
| bulk_fill_1024 | bulk-memory | 142 | 3041 | 2875 | 0.95x | 51 | 344 |
| control_branch_1000 | control-flow | 7003 | 2000 | 2083 | 1.04x | 57 | 382 |
| call_loop_100 | function | 703 | 500 | 458 | 0.92x | 57 | 382 |
| bulk_copy_512 | bulk-memory | 78 | 417 | 416 | 1.00x | 52 | 345 |
| mixed_256 | mixed | 3075 | 3334 | 3500 | 1.05x | 69 | 394 |
| table_fill_1024 | table | 104 | 3833 | 3875 | 1.01x | 53 | 345 |
| table_copy_512 | table | 526 | 417 | 416 | 1.00x | 54 | 347 |
| table_grow_8 | table | 104 | 666 | 583 | 0.88x | 50 | 342 |
| small_const | small | 1 | 375 | 416 | 1.11x | 36 | 327 |

## Percentiles (instrumented, ns)

| workload | p50 | p95 | p99 |
| --- | --- | --- | --- |
| arith_loop_1000 | 2041 | 12458 | 12458 |
| mem_store_512 | 3709 | 14875 | 14875 |
| bulk_fill_1024 | 2875 | 20708 | 20708 |
| control_branch_1000 | 2083 | 13834 | 13834 |
| call_loop_100 | 458 | 11709 | 11709 |
| bulk_copy_512 | 416 | 18125 | 18125 |
| mixed_256 | 3500 | 15791 | 15791 |
| table_fill_1024 | 3875 | 15375 | 15375 |
| table_copy_512 | 416 | 17084 | 17084 |
| table_grow_8 | 583 | 12708 | 12708 |
| small_const | 416 | 8125 | 8125 |

## How to read this

- A high `fuel` with a low wall-clock time (or vice versa) is **not** a defect:
  `cost-v1` prices logical work, not CPU cycles.
- Large `overhead` on tiny modules is fixed ABI cost, not per-instruction cost.
- To propose a cost change, follow Calibration Report -> Cost Model Proposal
  -> cost-v2 Design -> Independent Verification -> New Rule Identity.
