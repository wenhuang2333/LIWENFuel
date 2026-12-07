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
| arith_loop_1000 | arithmetic | 7003 | 2417 | 2583 | 1.07x | 57 | 382 |
| mem_store_512 | memory | 6147 | 4125 | 4375 | 1.06x | 69 | 394 |
| bulk_fill_1024 | bulk-memory | 142 | 3542 | 3292 | 0.93x | 51 | 344 |
| control_branch_1000 | control-flow | 7003 | 2458 | 2500 | 1.02x | 57 | 382 |
| call_loop_100 | function | 703 | 584 | 583 | 1.00x | 57 | 382 |
| bulk_copy_512 | bulk-memory | 78 | 458 | 541 | 1.18x | 52 | 345 |
| mixed_256 | mixed | 3075 | 4041 | 10542 | 2.61x | 69 | 394 |
| table_fill_1024 | table | 104 | 4917 | 4750 | 0.97x | 53 | 345 |
| table_copy_512 | table | 526 | 458 | 500 | 1.09x | 54 | 347 |
| table_grow_8 | table | 104 | 625 | 708 | 1.13x | 50 | 342 |
| small_const | small | 1 | 458 | 375 | 0.82x | 36 | 327 |

## Percentiles (instrumented, ns)

| workload | p50 | p95 | p99 |
| --- | --- | --- | --- |
| arith_loop_1000 | 2583 | 15542 | 15542 |
| mem_store_512 | 4375 | 18000 | 18000 |
| bulk_fill_1024 | 3292 | 27333 | 27333 |
| control_branch_1000 | 2500 | 15666 | 15666 |
| call_loop_100 | 583 | 12750 | 12750 |
| bulk_copy_512 | 541 | 22000 | 22000 |
| mixed_256 | 10542 | 27875 | 27875 |
| table_fill_1024 | 4750 | 17458 | 17458 |
| table_copy_512 | 500 | 21959 | 21959 |
| table_grow_8 | 708 | 14125 | 14125 |
| small_const | 375 | 10166 | 10166 |

## How to read this

- A high `fuel` with a low wall-clock time (or vice versa) is **not** a defect:
  `cost-v1` prices logical work, not CPU cycles.
- Large `overhead` on tiny modules is fixed ABI cost, not per-instruction cost.
- To propose a cost change, follow Calibration Report -> Cost Model Proposal
  -> cost-v2 Design -> Independent Verification -> New Rule Identity.
