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
| arith_loop_1000 | arithmetic | 7003 | 1959 | 2042 | 1.04x | 57 | 382 |
| mem_store_512 | memory | 6147 | 4375 | 4417 | 1.01x | 69 | 394 |
| bulk_fill_1024 | bulk-memory | 142 | 3209 | 3209 | 1.00x | 51 | 344 |
| control_branch_1000 | control-flow | 7003 | 1958 | 2500 | 1.28x | 57 | 382 |
| call_loop_100 | function | 703 | 500 | 500 | 1.00x | 57 | 382 |
| bulk_copy_512 | bulk-memory | 78 | 458 | 459 | 1.00x | 52 | 345 |
| mixed_256 | mixed | 3075 | 3791 | 3583 | 0.95x | 69 | 394 |
| table_fill_1024 | table | 104 | 3875 | 3583 | 0.92x | 53 | 345 |
| table_copy_512 | table | 526 | 417 | 500 | 1.20x | 54 | 347 |
| table_grow_8 | table | 104 | 625 | 625 | 1.00x | 50 | 342 |
| small_const | small | 1 | 333 | 334 | 1.00x | 36 | 327 |

## Percentiles (instrumented, ns)

| workload | p50 | p95 | p99 |
| --- | --- | --- | --- |
| arith_loop_1000 | 2042 | 13166 | 13166 |
| mem_store_512 | 4417 | 15917 | 15917 |
| bulk_fill_1024 | 3209 | 25041 | 25041 |
| control_branch_1000 | 2500 | 16000 | 16000 |
| call_loop_100 | 500 | 11917 | 11917 |
| bulk_copy_512 | 459 | 20500 | 20500 |
| mixed_256 | 3583 | 15875 | 15875 |
| table_fill_1024 | 3583 | 14833 | 14833 |
| table_copy_512 | 500 | 17667 | 17667 |
| table_grow_8 | 625 | 13291 | 13291 |
| small_const | 334 | 10042 | 10042 |

## How to read this

- A high `fuel` with a low wall-clock time (or vice versa) is **not** a defect:
  `cost-v1` prices logical work, not CPU cycles.
- Large `overhead` on tiny modules is fixed ABI cost, not per-instruction cost.
- To propose a cost change, follow Calibration Report -> Cost Model Proposal
  -> cost-v2 Design -> Independent Verification -> New Rule Identity.
