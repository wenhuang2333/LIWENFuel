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
| arith_loop_1000 | arithmetic | 7003 | 2500 | 2584 | 1.03x | 57 | 382 |
| mem_store_512 | memory | 6147 | 4667 | 4791 | 1.03x | 69 | 394 |
| bulk_fill_1024 | bulk-memory | 142 | 3291 | 3041 | 0.92x | 51 | 344 |
| control_branch_1000 | control-flow | 7003 | 2417 | 2542 | 1.05x | 57 | 382 |
| call_loop_100 | function | 703 | 625 | 584 | 0.93x | 57 | 382 |
| bulk_copy_512 | bulk-memory | 78 | 500 | 500 | 1.00x | 52 | 345 |
| mixed_256 | mixed | 3075 | 3709 | 3708 | 1.00x | 69 | 394 |
| table_fill_1024 | table | 104 | 4791 | 4417 | 0.92x | 53 | 345 |
| table_copy_512 | table | 526 | 500 | 500 | 1.00x | 54 | 347 |
| table_grow_8 | table | 104 | 667 | 709 | 1.06x | 50 | 342 |
| small_const | small | 1 | 458 | 375 | 0.82x | 36 | 327 |

## Percentiles (instrumented, ns)

| workload | p50 | p95 | p99 |
| --- | --- | --- | --- |
| arith_loop_1000 | 2584 | 15750 | 15750 |
| mem_store_512 | 4791 | 21333 | 21333 |
| bulk_fill_1024 | 3041 | 23500 | 23500 |
| control_branch_1000 | 2542 | 15417 | 15417 |
| call_loop_100 | 584 | 13375 | 13375 |
| bulk_copy_512 | 500 | 24375 | 24375 |
| mixed_256 | 3708 | 34083 | 34083 |
| table_fill_1024 | 4417 | 17625 | 17625 |
| table_copy_512 | 500 | 21208 | 21208 |
| table_grow_8 | 709 | 14042 | 14042 |
| small_const | 375 | 9375 | 9375 |

## How to read this

- A high `fuel` with a low wall-clock time (or vice versa) is **not** a defect:
  `cost-v1` prices logical work, not CPU cycles.
- Large `overhead` on tiny modules is fixed ABI cost, not per-instruction cost.
- To propose a cost change, follow Calibration Report -> Cost Model Proposal
  -> cost-v2 Design -> Independent Verification -> New Rule Identity.
