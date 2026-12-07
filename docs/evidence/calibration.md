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
| arith_loop_1000 | arithmetic | 7003 | 2291 | 2250 | 0.98x | 57 | 382 |
| mem_store_512 | memory | 6147 | 4125 | 4166 | 1.01x | 69 | 394 |
| bulk_fill_1024 | bulk-memory | 142 | 3250 | 3125 | 0.96x | 51 | 344 |
| control_branch_1000 | control-flow | 7003 | 2167 | 2500 | 1.15x | 57 | 382 |
| call_loop_100 | function | 703 | 625 | 500 | 0.80x | 57 | 382 |
| bulk_copy_512 | bulk-memory | 78 | 375 | 541 | 1.44x | 52 | 345 |
| mixed_256 | mixed | 3075 | 3416 | 3667 | 1.07x | 69 | 394 |
| table_fill_1024 | table | 104 | 4458 | 4458 | 1.00x | 53 | 345 |
| table_copy_512 | table | 526 | 500 | 500 | 1.00x | 54 | 347 |
| table_grow_8 | table | 104 | 709 | 583 | 0.82x | 50 | 342 |
| small_const | small | 1 | 417 | 458 | 1.10x | 36 | 327 |

## Percentiles (instrumented, ns)

| workload | p50 | p95 | p99 |
| --- | --- | --- | --- |
| arith_loop_1000 | 2250 | 15583 | 15583 |
| mem_store_512 | 4166 | 16500 | 16500 |
| bulk_fill_1024 | 3125 | 23000 | 23000 |
| control_branch_1000 | 2500 | 15542 | 15542 |
| call_loop_100 | 500 | 13042 | 13042 |
| bulk_copy_512 | 541 | 20792 | 20792 |
| mixed_256 | 3667 | 18791 | 18791 |
| table_fill_1024 | 4458 | 17125 | 17125 |
| table_copy_512 | 500 | 19750 | 19750 |
| table_grow_8 | 583 | 13417 | 13417 |
| small_const | 458 | 9958 | 9958 |

## How to read this

- A high `fuel` with a low wall-clock time (or vice versa) is **not** a defect:
  `cost-v1` prices logical work, not CPU cycles.
- Large `overhead` on tiny modules is fixed ABI cost, not per-instruction cost.
- To propose a cost change, follow Calibration Report -> Cost Model Proposal
  -> cost-v2 Design -> Independent Verification -> New Rule Identity.
