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
| arith_loop_1000 | arithmetic | 7003 | 2000 | 2209 | 1.10x | 57 | 382 |
| mem_store_512 | memory | 6147 | 3958 | 4000 | 1.01x | 69 | 394 |
| bulk_fill_1024 | bulk-memory | 142 | 3209 | 3084 | 0.96x | 51 | 344 |
| control_branch_1000 | control-flow | 7003 | 1959 | 2166 | 1.11x | 57 | 382 |
| call_loop_100 | function | 703 | 542 | 459 | 0.85x | 57 | 382 |
| bulk_copy_512 | bulk-memory | 78 | 417 | 459 | 1.10x | 52 | 345 |
| mixed_256 | mixed | 3075 | 3250 | 3375 | 1.04x | 69 | 394 |
| table_fill_1024 | table | 104 | 3667 | 3917 | 1.07x | 53 | 345 |
| table_copy_512 | table | 526 | 416 | 500 | 1.20x | 54 | 347 |
| table_grow_8 | table | 104 | 584 | 625 | 1.07x | 50 | 342 |
| small_const | small | 1 | 334 | 333 | 1.00x | 36 | 327 |

## Percentiles (instrumented, ns)

| workload | p50 | p95 | p99 |
| --- | --- | --- | --- |
| arith_loop_1000 | 2209 | 13625 | 13625 |
| mem_store_512 | 4000 | 16125 | 16125 |
| bulk_fill_1024 | 3084 | 21625 | 21625 |
| control_branch_1000 | 2166 | 15917 | 15917 |
| call_loop_100 | 459 | 11667 | 11667 |
| bulk_copy_512 | 459 | 19000 | 19000 |
| mixed_256 | 3375 | 14959 | 14959 |
| table_fill_1024 | 3917 | 15584 | 15584 |
| table_copy_512 | 500 | 19458 | 19458 |
| table_grow_8 | 625 | 11791 | 11791 |
| small_const | 333 | 8292 | 8292 |

## How to read this

- A high `fuel` with a low wall-clock time (or vice versa) is **not** a defect:
  `cost-v1` prices logical work, not CPU cycles.
- Large `overhead` on tiny modules is fixed ABI cost, not per-instruction cost.
- To propose a cost change, follow Calibration Report -> Cost Model Proposal
  -> cost-v2 Design -> Independent Verification -> New Rule Identity.
