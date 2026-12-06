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
| arith_loop_1000 | arithmetic | 7003 | 2000 | 2459 | 1.23x | 57 | 382 |
| mem_store_512 | memory | 6147 | 3959 | 4041 | 1.02x | 69 | 394 |
| bulk_fill_1024 | bulk-memory | 142 | 3125 | 3958 | 1.27x | 51 | 344 |
| control_branch_1000 | control-flow | 7003 | 1959 | 2083 | 1.06x | 57 | 382 |
| call_loop_100 | function | 703 | 542 | 500 | 0.92x | 57 | 382 |
| bulk_copy_512 | bulk-memory | 78 | 416 | 458 | 1.10x | 52 | 345 |
| mixed_256 | mixed | 3075 | 3375 | 5708 | 1.69x | 69 | 394 |
| table_fill_1024 | table | 104 | 3875 | 3916 | 1.01x | 53 | 345 |
| table_copy_512 | table | 526 | 458 | 459 | 1.00x | 54 | 347 |
| table_grow_8 | table | 104 | 625 | 584 | 0.93x | 50 | 342 |
| small_const | small | 1 | 375 | 375 | 1.00x | 36 | 327 |

## Percentiles (instrumented, ns)

| workload | p50 | p95 | p99 |
| --- | --- | --- | --- |
| arith_loop_1000 | 2459 | 16041 | 16041 |
| mem_store_512 | 4041 | 16125 | 16125 |
| bulk_fill_1024 | 3958 | 24250 | 24250 |
| control_branch_1000 | 2083 | 13250 | 13250 |
| call_loop_100 | 500 | 13750 | 13750 |
| bulk_copy_512 | 458 | 20542 | 20542 |
| mixed_256 | 5708 | 25167 | 25167 |
| table_fill_1024 | 3916 | 16000 | 16000 |
| table_copy_512 | 459 | 19000 | 19000 |
| table_grow_8 | 584 | 11958 | 11958 |
| small_const | 375 | 9250 | 9250 |

## How to read this

- A high `fuel` with a low wall-clock time (or vice versa) is **not** a defect:
  `cost-v1` prices logical work, not CPU cycles.
- Large `overhead` on tiny modules is fixed ABI cost, not per-instruction cost.
- To propose a cost change, follow Calibration Report -> Cost Model Proposal
  -> cost-v2 Design -> Independent Verification -> New Rule Identity.
