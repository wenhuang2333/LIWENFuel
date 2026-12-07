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
| arith_loop_1000 | arithmetic | 7003 | 2166 | 2333 | 1.08x | 57 | 382 |
| mem_store_512 | memory | 6147 | 4083 | 4208 | 1.03x | 69 | 394 |
| bulk_fill_1024 | bulk-memory | 142 | 4042 | 3041 | 0.75x | 51 | 344 |
| control_branch_1000 | control-flow | 7003 | 2250 | 2208 | 0.98x | 57 | 382 |
| call_loop_100 | function | 703 | 583 | 625 | 1.07x | 57 | 382 |
| bulk_copy_512 | bulk-memory | 78 | 458 | 417 | 0.91x | 52 | 345 |
| mixed_256 | mixed | 3075 | 3417 | 4167 | 1.22x | 69 | 394 |
| table_fill_1024 | table | 104 | 4125 | 4250 | 1.03x | 53 | 345 |
| table_copy_512 | table | 526 | 500 | 500 | 1.00x | 54 | 347 |
| table_grow_8 | table | 104 | 666 | 708 | 1.06x | 50 | 342 |
| small_const | small | 1 | 375 | 375 | 1.00x | 36 | 327 |

## Percentiles (instrumented, ns)

| workload | p50 | p95 | p99 |
| --- | --- | --- | --- |
| arith_loop_1000 | 2333 | 13750 | 13750 |
| mem_store_512 | 4208 | 16708 | 16708 |
| bulk_fill_1024 | 3041 | 24792 | 24792 |
| control_branch_1000 | 2208 | 14167 | 14167 |
| call_loop_100 | 625 | 12792 | 12792 |
| bulk_copy_512 | 417 | 22375 | 22375 |
| mixed_256 | 4167 | 16334 | 16334 |
| table_fill_1024 | 4250 | 15209 | 15209 |
| table_copy_512 | 500 | 18459 | 18459 |
| table_grow_8 | 708 | 12250 | 12250 |
| small_const | 375 | 8959 | 8959 |

## How to read this

- A high `fuel` with a low wall-clock time (or vice versa) is **not** a defect:
  `cost-v1` prices logical work, not CPU cycles.
- Large `overhead` on tiny modules is fixed ABI cost, not per-instruction cost.
- To propose a cost change, follow Calibration Report -> Cost Model Proposal
  -> cost-v2 Design -> Independent Verification -> New Rule Identity.
