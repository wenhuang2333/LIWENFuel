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
| arith_loop_1000 | arithmetic | 7003 | 2416 | 2458 | 1.02x | 57 | 382 |
| mem_store_512 | memory | 6147 | 3958 | 4458 | 1.13x | 69 | 394 |
| bulk_fill_1024 | bulk-memory | 142 | 3458 | 3125 | 0.90x | 51 | 344 |
| control_branch_1000 | control-flow | 7003 | 2416 | 2667 | 1.10x | 57 | 382 |
| call_loop_100 | function | 703 | 625 | 625 | 1.00x | 57 | 382 |
| bulk_copy_512 | bulk-memory | 78 | 458 | 500 | 1.09x | 52 | 345 |
| mixed_256 | mixed | 3075 | 3917 | 3542 | 0.90x | 69 | 394 |
| table_fill_1024 | table | 104 | 4667 | 4625 | 0.99x | 53 | 345 |
| table_copy_512 | table | 526 | 500 | 459 | 0.92x | 54 | 347 |
| table_grow_8 | table | 104 | 625 | 792 | 1.27x | 50 | 342 |
| small_const | small | 1 | 458 | 375 | 0.82x | 36 | 327 |

## Percentiles (instrumented, ns)

| workload | p50 | p95 | p99 |
| --- | --- | --- | --- |
| arith_loop_1000 | 2458 | 15208 | 15208 |
| mem_store_512 | 4458 | 17666 | 17666 |
| bulk_fill_1024 | 3125 | 26334 | 26334 |
| control_branch_1000 | 2667 | 15542 | 15542 |
| call_loop_100 | 625 | 13833 | 13833 |
| bulk_copy_512 | 500 | 22250 | 22250 |
| mixed_256 | 3542 | 16667 | 16667 |
| table_fill_1024 | 4625 | 17333 | 17333 |
| table_copy_512 | 459 | 21667 | 21667 |
| table_grow_8 | 792 | 13875 | 13875 |
| small_const | 375 | 9709 | 9709 |

## How to read this

- A high `fuel` with a low wall-clock time (or vice versa) is **not** a defect:
  `cost-v1` prices logical work, not CPU cycles.
- Large `overhead` on tiny modules is fixed ABI cost, not per-instruction cost.
- To propose a cost change, follow Calibration Report -> Cost Model Proposal
  -> cost-v2 Design -> Independent Verification -> New Rule Identity.
