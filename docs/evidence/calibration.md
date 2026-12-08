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
| mem_store_512 | memory | 6147 | 3708 | 3958 | 1.07x | 69 | 394 |
| bulk_fill_1024 | bulk-memory | 142 | 2959 | 3250 | 1.10x | 51 | 344 |
| control_branch_1000 | control-flow | 7003 | 1958 | 2125 | 1.09x | 57 | 382 |
| call_loop_100 | function | 703 | 542 | 542 | 1.00x | 57 | 382 |
| bulk_copy_512 | bulk-memory | 78 | 375 | 459 | 1.22x | 52 | 345 |
| mixed_256 | mixed | 3075 | 3417 | 3917 | 1.15x | 69 | 394 |
| table_fill_1024 | table | 104 | 3625 | 3625 | 1.00x | 53 | 345 |
| table_copy_512 | table | 526 | 416 | 416 | 1.00x | 54 | 347 |
| table_grow_8 | table | 104 | 625 | 584 | 0.93x | 50 | 342 |
| small_const | small | 1 | 333 | 333 | 1.00x | 36 | 327 |

## Percentiles (instrumented, ns)

| workload | p50 | p95 | p99 |
| --- | --- | --- | --- |
| arith_loop_1000 | 2083 | 14458 | 14458 |
| mem_store_512 | 3958 | 15208 | 15208 |
| bulk_fill_1024 | 3250 | 22083 | 22083 |
| control_branch_1000 | 2125 | 14959 | 14959 |
| call_loop_100 | 542 | 12875 | 12875 |
| bulk_copy_512 | 459 | 18958 | 18958 |
| mixed_256 | 3917 | 29583 | 29583 |
| table_fill_1024 | 3625 | 14583 | 14583 |
| table_copy_512 | 416 | 16708 | 16708 |
| table_grow_8 | 584 | 12833 | 12833 |
| small_const | 333 | 8541 | 8541 |

## How to read this

- A high `fuel` with a low wall-clock time (or vice versa) is **not** a defect:
  `cost-v1` prices logical work, not CPU cycles.
- Large `overhead` on tiny modules is fixed ABI cost, not per-instruction cost.
- To propose a cost change, follow Calibration Report -> Cost Model Proposal
  -> cost-v2 Design -> Independent Verification -> New Rule Identity.
