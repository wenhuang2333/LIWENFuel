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
| arith_loop_1000 | arithmetic | 7003 | 1959 | 2083 | 1.06x | 57 | 382 |
| mem_store_512 | memory | 6147 | 3833 | 3667 | 0.96x | 69 | 394 |
| bulk_fill_1024 | bulk-memory | 142 | 2959 | 2792 | 0.94x | 51 | 344 |
| control_branch_1000 | control-flow | 7003 | 1958 | 2042 | 1.04x | 57 | 382 |
| call_loop_100 | function | 703 | 500 | 458 | 0.92x | 57 | 382 |
| bulk_copy_512 | bulk-memory | 78 | 416 | 417 | 1.00x | 52 | 345 |
| mixed_256 | mixed | 3075 | 3083 | 3750 | 1.22x | 69 | 394 |
| table_fill_1024 | table | 104 | 3791 | 3750 | 0.99x | 53 | 345 |
| table_copy_512 | table | 526 | 375 | 416 | 1.11x | 54 | 347 |
| table_grow_8 | table | 104 | 500 | 625 | 1.25x | 50 | 342 |
| small_const | small | 1 | 333 | 292 | 0.88x | 36 | 327 |

## Percentiles (instrumented, ns)

| workload | p50 | p95 | p99 |
| --- | --- | --- | --- |
| arith_loop_1000 | 2083 | 12750 | 12750 |
| mem_store_512 | 3667 | 15500 | 15500 |
| bulk_fill_1024 | 2792 | 23209 | 23209 |
| control_branch_1000 | 2042 | 13083 | 13083 |
| call_loop_100 | 458 | 13541 | 13541 |
| bulk_copy_512 | 417 | 18083 | 18083 |
| mixed_256 | 3750 | 15417 | 15417 |
| table_fill_1024 | 3750 | 14375 | 14375 |
| table_copy_512 | 416 | 17000 | 17000 |
| table_grow_8 | 625 | 11833 | 11833 |
| small_const | 292 | 7458 | 7458 |

## How to read this

- A high `fuel` with a low wall-clock time (or vice versa) is **not** a defect:
  `cost-v1` prices logical work, not CPU cycles.
- Large `overhead` on tiny modules is fixed ABI cost, not per-instruction cost.
- To propose a cost change, follow Calibration Report -> Cost Model Proposal
  -> cost-v2 Design -> Independent Verification -> New Rule Identity.
