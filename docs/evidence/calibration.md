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
| arith_loop_1000 | arithmetic | 7003 | 2459 | 2750 | 1.12x | 57 | 382 |
| mem_store_512 | memory | 6147 | 4292 | 4500 | 1.05x | 69 | 394 |
| bulk_fill_1024 | bulk-memory | 142 | 3334 | 3042 | 0.91x | 51 | 344 |
| control_branch_1000 | control-flow | 7003 | 2458 | 2583 | 1.05x | 57 | 382 |
| call_loop_100 | function | 703 | 667 | 625 | 0.94x | 57 | 382 |
| bulk_copy_512 | bulk-memory | 78 | 459 | 541 | 1.18x | 52 | 345 |
| mixed_256 | mixed | 3075 | 4250 | 3541 | 0.83x | 69 | 394 |
| table_fill_1024 | table | 104 | 4458 | 4625 | 1.04x | 53 | 345 |
| table_copy_512 | table | 526 | 500 | 500 | 1.00x | 54 | 347 |
| table_grow_8 | table | 104 | 667 | 708 | 1.06x | 50 | 342 |
| small_const | small | 1 | 500 | 375 | 0.75x | 36 | 327 |

## Percentiles (instrumented, ns)

| workload | p50 | p95 | p99 |
| --- | --- | --- | --- |
| arith_loop_1000 | 2750 | 16750 | 16750 |
| mem_store_512 | 4500 | 18583 | 18583 |
| bulk_fill_1024 | 3042 | 26792 | 26792 |
| control_branch_1000 | 2583 | 15625 | 15625 |
| call_loop_100 | 625 | 13833 | 13833 |
| bulk_copy_512 | 541 | 24791 | 24791 |
| mixed_256 | 3541 | 17083 | 17083 |
| table_fill_1024 | 4625 | 17667 | 17667 |
| table_copy_512 | 500 | 21416 | 21416 |
| table_grow_8 | 708 | 13458 | 13458 |
| small_const | 375 | 9625 | 9625 |

## How to read this

- A high `fuel` with a low wall-clock time (or vice versa) is **not** a defect:
  `cost-v1` prices logical work, not CPU cycles.
- Large `overhead` on tiny modules is fixed ABI cost, not per-instruction cost.
- To propose a cost change, follow Calibration Report -> Cost Model Proposal
  -> cost-v2 Design -> Independent Verification -> New Rule Identity.
