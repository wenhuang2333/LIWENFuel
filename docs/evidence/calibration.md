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
| arith_loop_1000 | arithmetic | 7003 | 2000 | 2083 | 1.04x | 57 | 382 |
| mem_store_512 | memory | 6147 | 3708 | 4083 | 1.10x | 69 | 394 |
| bulk_fill_1024 | bulk-memory | 142 | 3208 | 3208 | 1.00x | 51 | 344 |
| control_branch_1000 | control-flow | 7003 | 2125 | 2083 | 0.98x | 57 | 382 |
| call_loop_100 | function | 703 | 500 | 500 | 1.00x | 57 | 382 |
| bulk_copy_512 | bulk-memory | 78 | 500 | 416 | 0.83x | 52 | 345 |
| mixed_256 | mixed | 3075 | 3666 | 3208 | 0.88x | 69 | 394 |
| table_fill_1024 | table | 104 | 3917 | 3875 | 0.99x | 53 | 345 |
| table_copy_512 | table | 526 | 417 | 458 | 1.10x | 54 | 347 |
| table_grow_8 | table | 104 | 583 | 583 | 1.00x | 50 | 342 |
| small_const | small | 1 | 375 | 333 | 0.89x | 36 | 327 |

## Percentiles (instrumented, ns)

| workload | p50 | p95 | p99 |
| --- | --- | --- | --- |
| arith_loop_1000 | 2083 | 12917 | 12917 |
| mem_store_512 | 4083 | 19167 | 19167 |
| bulk_fill_1024 | 3208 | 21750 | 21750 |
| control_branch_1000 | 2083 | 13583 | 13583 |
| call_loop_100 | 500 | 11542 | 11542 |
| bulk_copy_512 | 416 | 18292 | 18292 |
| mixed_256 | 3208 | 15458 | 15458 |
| table_fill_1024 | 3875 | 16792 | 16792 |
| table_copy_512 | 458 | 17666 | 17666 |
| table_grow_8 | 583 | 12375 | 12375 |
| small_const | 333 | 8750 | 8750 |

## How to read this

- A high `fuel` with a low wall-clock time (or vice versa) is **not** a defect:
  `cost-v1` prices logical work, not CPU cycles.
- Large `overhead` on tiny modules is fixed ABI cost, not per-instruction cost.
- To propose a cost change, follow Calibration Report -> Cost Model Proposal
  -> cost-v2 Design -> Independent Verification -> New Rule Identity.
