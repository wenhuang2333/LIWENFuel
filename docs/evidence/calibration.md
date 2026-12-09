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
| arith_loop_1000 | arithmetic | 7003 | 2000 | 2083 | 1.04x | 57 | 382 |
| mem_store_512 | memory | 6147 | 3750 | 3458 | 0.92x | 69 | 394 |
| bulk_fill_1024 | bulk-memory | 142 | 3583 | 3042 | 0.85x | 51 | 344 |
| control_branch_1000 | control-flow | 7003 | 2000 | 2125 | 1.06x | 57 | 382 |
| call_loop_100 | function | 703 | 417 | 500 | 1.20x | 57 | 382 |
| bulk_copy_512 | bulk-memory | 78 | 375 | 417 | 1.11x | 52 | 345 |
| mixed_256 | mixed | 3075 | 3167 | 3708 | 1.17x | 69 | 394 |
| table_fill_1024 | table | 104 | 3667 | 3833 | 1.05x | 53 | 345 |
| table_copy_512 | table | 526 | 458 | 417 | 0.91x | 54 | 347 |
| table_grow_8 | table | 104 | 584 | 625 | 1.07x | 50 | 342 |
| small_const | small | 1 | 333 | 333 | 1.00x | 36 | 327 |

## Percentiles (instrumented, ns)

| workload | p50 | p95 | p99 |
| --- | --- | --- | --- |
| arith_loop_1000 | 2083 | 13583 | 13583 |
| mem_store_512 | 3458 | 14791 | 14791 |
| bulk_fill_1024 | 3042 | 21416 | 21416 |
| control_branch_1000 | 2125 | 14375 | 14375 |
| call_loop_100 | 500 | 12125 | 12125 |
| bulk_copy_512 | 417 | 17791 | 17791 |
| mixed_256 | 3708 | 14333 | 14333 |
| table_fill_1024 | 3833 | 15084 | 15084 |
| table_copy_512 | 417 | 17250 | 17250 |
| table_grow_8 | 625 | 10959 | 10959 |
| small_const | 333 | 7875 | 7875 |

## How to read this

- A high `fuel` with a low wall-clock time (or vice versa) is **not** a defect:
  `cost-v1` prices logical work, not CPU cycles.
- Large `overhead` on tiny modules is fixed ABI cost, not per-instruction cost.
- To propose a cost change, follow Calibration Report -> Cost Model Proposal
  -> cost-v2 Design -> Independent Verification -> New Rule Identity.
