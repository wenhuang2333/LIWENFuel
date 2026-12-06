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
| arith_loop_1000 | arithmetic | 7003 | 2083 | 2250 | 1.08x | 57 | 382 |
| mem_store_512 | memory | 6147 | 4375 | 4084 | 0.93x | 69 | 394 |
| bulk_fill_1024 | bulk-memory | 142 | 3541 | 3084 | 0.87x | 51 | 344 |
| control_branch_1000 | control-flow | 7003 | 1958 | 2084 | 1.06x | 57 | 382 |
| call_loop_100 | function | 703 | 542 | 459 | 0.85x | 57 | 382 |
| bulk_copy_512 | bulk-memory | 78 | 334 | 417 | 1.25x | 52 | 345 |
| mixed_256 | mixed | 3075 | 3375 | 3375 | 1.00x | 69 | 394 |
| table_fill_1024 | table | 104 | 4000 | 3792 | 0.95x | 53 | 345 |
| table_copy_512 | table | 526 | 416 | 458 | 1.10x | 54 | 347 |
| table_grow_8 | table | 104 | 667 | 542 | 0.81x | 50 | 342 |
| small_const | small | 1 | 333 | 333 | 1.00x | 36 | 327 |

## Percentiles (instrumented, ns)

| workload | p50 | p95 | p99 |
| --- | --- | --- | --- |
| arith_loop_1000 | 2250 | 13458 | 13458 |
| mem_store_512 | 4084 | 16375 | 16375 |
| bulk_fill_1024 | 3084 | 22917 | 22917 |
| control_branch_1000 | 2084 | 13084 | 13084 |
| call_loop_100 | 459 | 12375 | 12375 |
| bulk_copy_512 | 417 | 22833 | 22833 |
| mixed_256 | 3375 | 15166 | 15166 |
| table_fill_1024 | 3792 | 15084 | 15084 |
| table_copy_512 | 458 | 17417 | 17417 |
| table_grow_8 | 542 | 11625 | 11625 |
| small_const | 333 | 8416 | 8416 |

## How to read this

- A high `fuel` with a low wall-clock time (or vice versa) is **not** a defect:
  `cost-v1` prices logical work, not CPU cycles.
- Large `overhead` on tiny modules is fixed ABI cost, not per-instruction cost.
- To propose a cost change, follow Calibration Report -> Cost Model Proposal
  -> cost-v2 Design -> Independent Verification -> New Rule Identity.
