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
| arith_loop_1000 | arithmetic | 7003 | 2958 | 3125 | 1.06x | 57 | 382 |
| mem_store_512 | memory | 6147 | 5709 | 6500 | 1.14x | 69 | 394 |
| bulk_fill_1024 | bulk-memory | 142 | 4834 | 5250 | 1.09x | 51 | 344 |
| control_branch_1000 | control-flow | 7003 | 2958 | 3084 | 1.04x | 57 | 382 |
| call_loop_100 | function | 703 | 875 | 875 | 1.00x | 57 | 382 |
| bulk_copy_512 | bulk-memory | 78 | 708 | 750 | 1.06x | 52 | 345 |
| mixed_256 | mixed | 3075 | 5417 | 5583 | 1.03x | 69 | 394 |
| table_fill_1024 | table | 104 | 6459 | 7875 | 1.22x | 53 | 345 |
| table_copy_512 | table | 526 | 709 | 750 | 1.06x | 54 | 347 |
| table_grow_8 | table | 104 | 1166 | 1292 | 1.11x | 50 | 342 |
| small_const | small | 1 | 541 | 625 | 1.16x | 36 | 327 |

## Percentiles (instrumented, ns)

| workload | p50 | p95 | p99 |
| --- | --- | --- | --- |
| arith_loop_1000 | 3125 | 20583 | 20583 |
| mem_store_512 | 6500 | 24291 | 24291 |
| bulk_fill_1024 | 5250 | 34125 | 34125 |
| control_branch_1000 | 3084 | 22333 | 22333 |
| call_loop_100 | 875 | 17750 | 17750 |
| bulk_copy_512 | 750 | 32750 | 32750 |
| mixed_256 | 5583 | 23292 | 23292 |
| table_fill_1024 | 7875 | 25958 | 25958 |
| table_copy_512 | 750 | 28458 | 28458 |
| table_grow_8 | 1292 | 19000 | 19000 |
| small_const | 625 | 12792 | 12792 |

## How to read this

- A high `fuel` with a low wall-clock time (or vice versa) is **not** a defect:
  `cost-v1` prices logical work, not CPU cycles.
- Large `overhead` on tiny modules is fixed ABI cost, not per-instruction cost.
- To propose a cost change, follow Calibration Report -> Cost Model Proposal
  -> cost-v2 Design -> Independent Verification -> New Rule Identity.
