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
| arith_loop_1000 | arithmetic | 7003 | 2417 | 2584 | 1.07x | 57 | 382 |
| mem_store_512 | memory | 6147 | 4666 | 4583 | 0.98x | 69 | 394 |
| bulk_fill_1024 | bulk-memory | 142 | 3292 | 3208 | 0.97x | 51 | 344 |
| control_branch_1000 | control-flow | 7003 | 2375 | 2542 | 1.07x | 57 | 382 |
| call_loop_100 | function | 703 | 625 | 667 | 1.07x | 57 | 382 |
| bulk_copy_512 | bulk-memory | 78 | 500 | 583 | 1.17x | 52 | 345 |
| mixed_256 | mixed | 3075 | 4000 | 3667 | 0.92x | 69 | 394 |
| table_fill_1024 | table | 104 | 4625 | 4416 | 0.95x | 53 | 345 |
| table_copy_512 | table | 526 | 458 | 542 | 1.18x | 54 | 347 |
| table_grow_8 | table | 104 | 792 | 709 | 0.90x | 50 | 342 |
| small_const | small | 1 | 416 | 416 | 1.00x | 36 | 327 |

## Percentiles (instrumented, ns)

| workload | p50 | p95 | p99 |
| --- | --- | --- | --- |
| arith_loop_1000 | 2584 | 15542 | 15542 |
| mem_store_512 | 4583 | 18583 | 18583 |
| bulk_fill_1024 | 3208 | 25583 | 25583 |
| control_branch_1000 | 2542 | 15375 | 15375 |
| call_loop_100 | 667 | 13958 | 13958 |
| bulk_copy_512 | 583 | 21000 | 21000 |
| mixed_256 | 3667 | 19792 | 19792 |
| table_fill_1024 | 4416 | 17041 | 17041 |
| table_copy_512 | 542 | 22541 | 22541 |
| table_grow_8 | 709 | 12917 | 12917 |
| small_const | 416 | 9042 | 9042 |

## How to read this

- A high `fuel` with a low wall-clock time (or vice versa) is **not** a defect:
  `cost-v1` prices logical work, not CPU cycles.
- Large `overhead` on tiny modules is fixed ABI cost, not per-instruction cost.
- To propose a cost change, follow Calibration Report -> Cost Model Proposal
  -> cost-v2 Design -> Independent Verification -> New Rule Identity.
