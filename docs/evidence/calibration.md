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
| arith_loop_1000 | arithmetic | 7003 | 2000 | 2084 | 1.04x | 57 | 382 |
| mem_store_512 | memory | 6147 | 3667 | 3750 | 1.02x | 69 | 394 |
| bulk_fill_1024 | bulk-memory | 142 | 3083 | 3292 | 1.07x | 51 | 344 |
| control_branch_1000 | control-flow | 7003 | 1959 | 2083 | 1.06x | 57 | 382 |
| call_loop_100 | function | 703 | 584 | 583 | 1.00x | 57 | 382 |
| bulk_copy_512 | bulk-memory | 78 | 417 | 417 | 1.00x | 52 | 345 |
| mixed_256 | mixed | 3075 | 3292 | 3750 | 1.14x | 69 | 394 |
| table_fill_1024 | table | 104 | 3875 | 3625 | 0.94x | 53 | 345 |
| table_copy_512 | table | 526 | 375 | 417 | 1.11x | 54 | 347 |
| table_grow_8 | table | 104 | 666 | 583 | 0.88x | 50 | 342 |
| small_const | small | 1 | 375 | 292 | 0.78x | 36 | 327 |

## Percentiles (instrumented, ns)

| workload | p50 | p95 | p99 |
| --- | --- | --- | --- |
| arith_loop_1000 | 2084 | 14416 | 14416 |
| mem_store_512 | 3750 | 16750 | 16750 |
| bulk_fill_1024 | 3292 | 21500 | 21500 |
| control_branch_1000 | 2083 | 12875 | 12875 |
| call_loop_100 | 583 | 12541 | 12541 |
| bulk_copy_512 | 417 | 18875 | 18875 |
| mixed_256 | 3750 | 16542 | 16542 |
| table_fill_1024 | 3625 | 16500 | 16500 |
| table_copy_512 | 417 | 17291 | 17291 |
| table_grow_8 | 583 | 19208 | 19208 |
| small_const | 292 | 7834 | 7834 |

## How to read this

- A high `fuel` with a low wall-clock time (or vice versa) is **not** a defect:
  `cost-v1` prices logical work, not CPU cycles.
- Large `overhead` on tiny modules is fixed ABI cost, not per-instruction cost.
- To propose a cost change, follow Calibration Report -> Cost Model Proposal
  -> cost-v2 Design -> Independent Verification -> New Rule Identity.
