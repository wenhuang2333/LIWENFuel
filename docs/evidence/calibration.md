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
| arith_loop_1000 | arithmetic | 7003 | 2542 | 2709 | 1.07x | 57 | 382 |
| mem_store_512 | memory | 6147 | 5459 | 4458 | 0.82x | 69 | 394 |
| bulk_fill_1024 | bulk-memory | 142 | 3834 | 3583 | 0.93x | 51 | 344 |
| control_branch_1000 | control-flow | 7003 | 2625 | 2583 | 0.98x | 57 | 382 |
| call_loop_100 | function | 703 | 709 | 667 | 0.94x | 57 | 382 |
| bulk_copy_512 | bulk-memory | 78 | 500 | 583 | 1.17x | 52 | 345 |
| mixed_256 | mixed | 3075 | 4916 | 4041 | 0.82x | 69 | 394 |
| table_fill_1024 | table | 104 | 5166 | 5208 | 1.01x | 53 | 345 |
| table_copy_512 | table | 526 | 458 | 541 | 1.18x | 54 | 347 |
| table_grow_8 | table | 104 | 875 | 750 | 0.86x | 50 | 342 |
| small_const | small | 1 | 583 | 500 | 0.86x | 36 | 327 |

## Percentiles (instrumented, ns)

| workload | p50 | p95 | p99 |
| --- | --- | --- | --- |
| arith_loop_1000 | 2709 | 16792 | 16792 |
| mem_store_512 | 4458 | 18750 | 18750 |
| bulk_fill_1024 | 3583 | 29667 | 29667 |
| control_branch_1000 | 2583 | 17000 | 17000 |
| call_loop_100 | 667 | 14000 | 14000 |
| bulk_copy_512 | 583 | 24708 | 24708 |
| mixed_256 | 4041 | 21666 | 21666 |
| table_fill_1024 | 5208 | 21459 | 21459 |
| table_copy_512 | 541 | 26917 | 26917 |
| table_grow_8 | 750 | 17417 | 17417 |
| small_const | 500 | 11208 | 11208 |

## How to read this

- A high `fuel` with a low wall-clock time (or vice versa) is **not** a defect:
  `cost-v1` prices logical work, not CPU cycles.
- Large `overhead` on tiny modules is fixed ABI cost, not per-instruction cost.
- To propose a cost change, follow Calibration Report -> Cost Model Proposal
  -> cost-v2 Design -> Independent Verification -> New Rule Identity.
