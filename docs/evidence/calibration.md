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
| arith_loop_1000 | arithmetic | 7003 | 2125 | 2292 | 1.08x | 57 | 382 |
| mem_store_512 | memory | 6147 | 4083 | 4042 | 0.99x | 69 | 394 |
| bulk_fill_1024 | bulk-memory | 142 | 3167 | 3000 | 0.95x | 51 | 344 |
| control_branch_1000 | control-flow | 7003 | 2083 | 2125 | 1.02x | 57 | 382 |
| call_loop_100 | function | 703 | 583 | 541 | 0.93x | 57 | 382 |
| bulk_copy_512 | bulk-memory | 78 | 375 | 416 | 1.11x | 52 | 345 |
| mixed_256 | mixed | 3075 | 3500 | 3375 | 0.96x | 69 | 394 |
| table_fill_1024 | table | 104 | 3917 | 4125 | 1.05x | 53 | 345 |
| table_copy_512 | table | 526 | 459 | 416 | 0.91x | 54 | 347 |
| table_grow_8 | table | 104 | 625 | 667 | 1.07x | 50 | 342 |
| small_const | small | 1 | 334 | 333 | 1.00x | 36 | 327 |

## Percentiles (instrumented, ns)

| workload | p50 | p95 | p99 |
| --- | --- | --- | --- |
| arith_loop_1000 | 2292 | 14208 | 14208 |
| mem_store_512 | 4042 | 15792 | 15792 |
| bulk_fill_1024 | 3000 | 21500 | 21500 |
| control_branch_1000 | 2125 | 13208 | 13208 |
| call_loop_100 | 541 | 11625 | 11625 |
| bulk_copy_512 | 416 | 18958 | 18958 |
| mixed_256 | 3375 | 14625 | 14625 |
| table_fill_1024 | 4125 | 16084 | 16084 |
| table_copy_512 | 416 | 17542 | 17542 |
| table_grow_8 | 667 | 13083 | 13083 |
| small_const | 333 | 8916 | 8916 |

## How to read this

- A high `fuel` with a low wall-clock time (or vice versa) is **not** a defect:
  `cost-v1` prices logical work, not CPU cycles.
- Large `overhead` on tiny modules is fixed ABI cost, not per-instruction cost.
- To propose a cost change, follow Calibration Report -> Cost Model Proposal
  -> cost-v2 Design -> Independent Verification -> New Rule Identity.
