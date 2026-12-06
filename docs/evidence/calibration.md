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
| arith_loop_1000 | arithmetic | 7003 | 2000 | 2292 | 1.15x | 57 | 382 |
| mem_store_512 | memory | 6147 | 4042 | 3791 | 0.94x | 69 | 394 |
| bulk_fill_1024 | bulk-memory | 142 | 2916 | 3167 | 1.09x | 51 | 344 |
| control_branch_1000 | control-flow | 7003 | 2083 | 2084 | 1.00x | 57 | 382 |
| call_loop_100 | function | 703 | 541 | 542 | 1.00x | 57 | 382 |
| bulk_copy_512 | bulk-memory | 78 | 458 | 458 | 1.00x | 52 | 345 |
| mixed_256 | mixed | 3075 | 3167 | 3417 | 1.08x | 69 | 394 |
| table_fill_1024 | table | 104 | 4000 | 3917 | 0.98x | 53 | 345 |
| table_copy_512 | table | 526 | 417 | 417 | 1.00x | 54 | 347 |
| table_grow_8 | table | 104 | 500 | 583 | 1.17x | 50 | 342 |
| small_const | small | 1 | 375 | 333 | 0.89x | 36 | 327 |

## Percentiles (instrumented, ns)

| workload | p50 | p95 | p99 |
| --- | --- | --- | --- |
| arith_loop_1000 | 2292 | 13666 | 13666 |
| mem_store_512 | 3791 | 19042 | 19042 |
| bulk_fill_1024 | 3167 | 22292 | 22292 |
| control_branch_1000 | 2084 | 13000 | 13000 |
| call_loop_100 | 542 | 12667 | 12667 |
| bulk_copy_512 | 458 | 19667 | 19667 |
| mixed_256 | 3417 | 14500 | 14500 |
| table_fill_1024 | 3917 | 15291 | 15291 |
| table_copy_512 | 417 | 18584 | 18584 |
| table_grow_8 | 583 | 11709 | 11709 |
| small_const | 333 | 8292 | 8292 |

## How to read this

- A high `fuel` with a low wall-clock time (or vice versa) is **not** a defect:
  `cost-v1` prices logical work, not CPU cycles.
- Large `overhead` on tiny modules is fixed ABI cost, not per-instruction cost.
- To propose a cost change, follow Calibration Report -> Cost Model Proposal
  -> cost-v2 Design -> Independent Verification -> New Rule Identity.
