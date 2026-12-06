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
| arith_loop_1000 | arithmetic | 7003 | 2208 | 2417 | 1.09x | 57 | 382 |
| mem_store_512 | memory | 6147 | 4250 | 3958 | 0.93x | 69 | 394 |
| bulk_fill_1024 | bulk-memory | 142 | 3417 | 3125 | 0.91x | 51 | 344 |
| control_branch_1000 | control-flow | 7003 | 2291 | 2333 | 1.02x | 57 | 382 |
| call_loop_100 | function | 703 | 625 | 583 | 0.93x | 57 | 382 |
| bulk_copy_512 | bulk-memory | 78 | 500 | 459 | 0.92x | 52 | 345 |
| mixed_256 | mixed | 3075 | 4625 | 3625 | 0.78x | 69 | 394 |
| table_fill_1024 | table | 104 | 4125 | 4167 | 1.01x | 53 | 345 |
| table_copy_512 | table | 526 | 458 | 458 | 1.00x | 54 | 347 |
| table_grow_8 | table | 104 | 750 | 1000 | 1.33x | 50 | 342 |
| small_const | small | 1 | 458 | 375 | 0.82x | 36 | 327 |

## Percentiles (instrumented, ns)

| workload | p50 | p95 | p99 |
| --- | --- | --- | --- |
| arith_loop_1000 | 2417 | 14292 | 14292 |
| mem_store_512 | 3958 | 17000 | 17000 |
| bulk_fill_1024 | 3125 | 25250 | 25250 |
| control_branch_1000 | 2333 | 14292 | 14292 |
| call_loop_100 | 583 | 12709 | 12709 |
| bulk_copy_512 | 459 | 20167 | 20167 |
| mixed_256 | 3625 | 17416 | 17416 |
| table_fill_1024 | 4167 | 16250 | 16250 |
| table_copy_512 | 458 | 18417 | 18417 |
| table_grow_8 | 1000 | 13875 | 13875 |
| small_const | 375 | 9125 | 9125 |

## How to read this

- A high `fuel` with a low wall-clock time (or vice versa) is **not** a defect:
  `cost-v1` prices logical work, not CPU cycles.
- Large `overhead` on tiny modules is fixed ABI cost, not per-instruction cost.
- To propose a cost change, follow Calibration Report -> Cost Model Proposal
  -> cost-v2 Design -> Independent Verification -> New Rule Identity.
