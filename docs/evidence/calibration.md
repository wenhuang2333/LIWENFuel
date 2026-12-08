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
| arith_loop_1000 | arithmetic | 7003 | 3000 | 3041 | 1.01x | 57 | 382 |
| mem_store_512 | memory | 6147 | 5875 | 6417 | 1.09x | 69 | 394 |
| bulk_fill_1024 | bulk-memory | 142 | 3667 | 5084 | 1.39x | 51 | 344 |
| control_branch_1000 | control-flow | 7003 | 3000 | 3167 | 1.06x | 57 | 382 |
| call_loop_100 | function | 703 | 833 | 1000 | 1.20x | 57 | 382 |
| bulk_copy_512 | bulk-memory | 78 | 708 | 834 | 1.18x | 52 | 345 |
| mixed_256 | mixed | 3075 | 5375 | 6125 | 1.14x | 69 | 394 |
| table_fill_1024 | table | 104 | 7875 | 7875 | 1.00x | 53 | 345 |
| table_copy_512 | table | 526 | 667 | 709 | 1.06x | 54 | 347 |
| table_grow_8 | table | 104 | 1125 | 875 | 0.78x | 50 | 342 |
| small_const | small | 1 | 625 | 709 | 1.13x | 36 | 327 |

## Percentiles (instrumented, ns)

| workload | p50 | p95 | p99 |
| --- | --- | --- | --- |
| arith_loop_1000 | 3041 | 20625 | 20625 |
| mem_store_512 | 6417 | 24875 | 24875 |
| bulk_fill_1024 | 5084 | 36042 | 36042 |
| control_branch_1000 | 3167 | 20083 | 20083 |
| call_loop_100 | 1000 | 18667 | 18667 |
| bulk_copy_512 | 834 | 30292 | 30292 |
| mixed_256 | 6125 | 24083 | 24083 |
| table_fill_1024 | 7875 | 25583 | 25583 |
| table_copy_512 | 709 | 29167 | 29167 |
| table_grow_8 | 875 | 17375 | 17375 |
| small_const | 709 | 13917 | 13917 |

## How to read this

- A high `fuel` with a low wall-clock time (or vice versa) is **not** a defect:
  `cost-v1` prices logical work, not CPU cycles.
- Large `overhead` on tiny modules is fixed ABI cost, not per-instruction cost.
- To propose a cost change, follow Calibration Report -> Cost Model Proposal
  -> cost-v2 Design -> Independent Verification -> New Rule Identity.
