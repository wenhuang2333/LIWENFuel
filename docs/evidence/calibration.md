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
| arith_loop_1000 | arithmetic | 7003 | 2209 | 2208 | 1.00x | 57 | 382 |
| mem_store_512 | memory | 6147 | 4125 | 3958 | 0.96x | 69 | 394 |
| bulk_fill_1024 | bulk-memory | 142 | 3083 | 3167 | 1.03x | 51 | 344 |
| control_branch_1000 | control-flow | 7003 | 2125 | 2333 | 1.10x | 57 | 382 |
| call_loop_100 | function | 703 | 583 | 584 | 1.00x | 57 | 382 |
| bulk_copy_512 | bulk-memory | 78 | 500 | 500 | 1.00x | 52 | 345 |
| mixed_256 | mixed | 3075 | 3750 | 3958 | 1.06x | 69 | 394 |
| table_fill_1024 | table | 104 | 4250 | 4208 | 0.99x | 53 | 345 |
| table_copy_512 | table | 526 | 458 | 458 | 1.00x | 54 | 347 |
| table_grow_8 | table | 104 | 625 | 708 | 1.13x | 50 | 342 |
| small_const | small | 1 | 417 | 375 | 0.90x | 36 | 327 |

## Percentiles (instrumented, ns)

| workload | p50 | p95 | p99 |
| --- | --- | --- | --- |
| arith_loop_1000 | 2208 | 14250 | 14250 |
| mem_store_512 | 3958 | 16542 | 16542 |
| bulk_fill_1024 | 3167 | 21959 | 21959 |
| control_branch_1000 | 2333 | 13792 | 13792 |
| call_loop_100 | 584 | 12375 | 12375 |
| bulk_copy_512 | 500 | 19500 | 19500 |
| mixed_256 | 3958 | 15375 | 15375 |
| table_fill_1024 | 4208 | 16000 | 16000 |
| table_copy_512 | 458 | 19875 | 19875 |
| table_grow_8 | 708 | 12584 | 12584 |
| small_const | 375 | 9125 | 9125 |

## How to read this

- A high `fuel` with a low wall-clock time (or vice versa) is **not** a defect:
  `cost-v1` prices logical work, not CPU cycles.
- Large `overhead` on tiny modules is fixed ABI cost, not per-instruction cost.
- To propose a cost change, follow Calibration Report -> Cost Model Proposal
  -> cost-v2 Design -> Independent Verification -> New Rule Identity.
