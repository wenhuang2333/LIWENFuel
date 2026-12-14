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
| arith_loop_1000 | arithmetic | 7003 | 2000 | 2084 | 1.04x | 57 | 382 |
| mem_store_512 | memory | 6147 | 3875 | 4000 | 1.03x | 69 | 394 |
| bulk_fill_1024 | bulk-memory | 142 | 2583 | 2834 | 1.10x | 51 | 344 |
| control_branch_1000 | control-flow | 7003 | 2000 | 2083 | 1.04x | 57 | 382 |
| call_loop_100 | function | 703 | 542 | 458 | 0.85x | 57 | 382 |
| bulk_copy_512 | bulk-memory | 78 | 417 | 417 | 1.00x | 52 | 345 |
| mixed_256 | mixed | 3075 | 2875 | 5417 | 1.88x | 69 | 394 |
| table_fill_1024 | table | 104 | 3667 | 3750 | 1.02x | 53 | 345 |
| table_copy_512 | table | 526 | 416 | 459 | 1.10x | 54 | 347 |
| table_grow_8 | table | 104 | 583 | 584 | 1.00x | 50 | 342 |
| small_const | small | 1 | 333 | 333 | 1.00x | 36 | 327 |

## Percentiles (instrumented, ns)

| workload | p50 | p95 | p99 |
| --- | --- | --- | --- |
| arith_loop_1000 | 2084 | 14250 | 14250 |
| mem_store_512 | 4000 | 15625 | 15625 |
| bulk_fill_1024 | 2834 | 21000 | 21000 |
| control_branch_1000 | 2083 | 13041 | 13041 |
| call_loop_100 | 458 | 11542 | 11542 |
| bulk_copy_512 | 417 | 18917 | 18917 |
| mixed_256 | 5417 | 14959 | 14959 |
| table_fill_1024 | 3750 | 16041 | 16041 |
| table_copy_512 | 459 | 17917 | 17917 |
| table_grow_8 | 584 | 13750 | 13750 |
| small_const | 333 | 9125 | 9125 |

## How to read this

- A high `fuel` with a low wall-clock time (or vice versa) is **not** a defect:
  `cost-v1` prices logical work, not CPU cycles.
- Large `overhead` on tiny modules is fixed ABI cost, not per-instruction cost.
- To propose a cost change, follow Calibration Report -> Cost Model Proposal
  -> cost-v2 Design -> Independent Verification -> New Rule Identity.
