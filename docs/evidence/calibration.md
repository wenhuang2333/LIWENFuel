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
| arith_loop_1000 | arithmetic | 7003 | 2625 | 2750 | 1.05x | 57 | 382 |
| mem_store_512 | memory | 6147 | 5125 | 4458 | 0.87x | 69 | 394 |
| bulk_fill_1024 | bulk-memory | 142 | 3750 | 3583 | 0.96x | 51 | 344 |
| control_branch_1000 | control-flow | 7003 | 2584 | 2709 | 1.05x | 57 | 382 |
| call_loop_100 | function | 703 | 625 | 667 | 1.07x | 57 | 382 |
| bulk_copy_512 | bulk-memory | 78 | 584 | 542 | 0.93x | 52 | 345 |
| mixed_256 | mixed | 3075 | 4791 | 4167 | 0.87x | 69 | 394 |
| table_fill_1024 | table | 104 | 5083 | 4709 | 0.93x | 53 | 345 |
| table_copy_512 | table | 526 | 541 | 500 | 0.92x | 54 | 347 |
| table_grow_8 | table | 104 | 791 | 709 | 0.90x | 50 | 342 |
| small_const | small | 1 | 458 | 375 | 0.82x | 36 | 327 |

## Percentiles (instrumented, ns)

| workload | p50 | p95 | p99 |
| --- | --- | --- | --- |
| arith_loop_1000 | 2750 | 17833 | 17833 |
| mem_store_512 | 4458 | 21542 | 21542 |
| bulk_fill_1024 | 3583 | 25458 | 25458 |
| control_branch_1000 | 2709 | 18042 | 18042 |
| call_loop_100 | 667 | 18125 | 18125 |
| bulk_copy_512 | 542 | 23583 | 23583 |
| mixed_256 | 4167 | 20291 | 20291 |
| table_fill_1024 | 4709 | 17875 | 17875 |
| table_copy_512 | 500 | 21125 | 21125 |
| table_grow_8 | 709 | 14834 | 14834 |
| small_const | 375 | 9625 | 9625 |

## How to read this

- A high `fuel` with a low wall-clock time (or vice versa) is **not** a defect:
  `cost-v1` prices logical work, not CPU cycles.
- Large `overhead` on tiny modules is fixed ABI cost, not per-instruction cost.
- To propose a cost change, follow Calibration Report -> Cost Model Proposal
  -> cost-v2 Design -> Independent Verification -> New Rule Identity.
