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
| arith_loop_1000 | arithmetic | 7003 | 2209 | 2292 | 1.04x | 57 | 382 |
| mem_store_512 | memory | 6147 | 3791 | 3750 | 0.99x | 69 | 394 |
| bulk_fill_1024 | bulk-memory | 142 | 3250 | 2834 | 0.87x | 51 | 344 |
| control_branch_1000 | control-flow | 7003 | 2167 | 2291 | 1.06x | 57 | 382 |
| call_loop_100 | function | 703 | 625 | 542 | 0.87x | 57 | 382 |
| bulk_copy_512 | bulk-memory | 78 | 417 | 417 | 1.00x | 52 | 345 |
| mixed_256 | mixed | 3075 | 3458 | 3333 | 0.96x | 69 | 394 |
| table_fill_1024 | table | 104 | 4208 | 3959 | 0.94x | 53 | 345 |
| table_copy_512 | table | 526 | 459 | 500 | 1.09x | 54 | 347 |
| table_grow_8 | table | 104 | 500 | 583 | 1.17x | 50 | 342 |
| small_const | small | 1 | 417 | 375 | 0.90x | 36 | 327 |

## Percentiles (instrumented, ns)

| workload | p50 | p95 | p99 |
| --- | --- | --- | --- |
| arith_loop_1000 | 2292 | 14417 | 14417 |
| mem_store_512 | 3750 | 14084 | 14084 |
| bulk_fill_1024 | 2834 | 22083 | 22083 |
| control_branch_1000 | 2291 | 14125 | 14125 |
| call_loop_100 | 542 | 13000 | 13000 |
| bulk_copy_512 | 417 | 21542 | 21542 |
| mixed_256 | 3333 | 15125 | 15125 |
| table_fill_1024 | 3959 | 15709 | 15709 |
| table_copy_512 | 500 | 18500 | 18500 |
| table_grow_8 | 583 | 11916 | 11916 |
| small_const | 375 | 8541 | 8541 |

## How to read this

- A high `fuel` with a low wall-clock time (or vice versa) is **not** a defect:
  `cost-v1` prices logical work, not CPU cycles.
- Large `overhead` on tiny modules is fixed ABI cost, not per-instruction cost.
- To propose a cost change, follow Calibration Report -> Cost Model Proposal
  -> cost-v2 Design -> Independent Verification -> New Rule Identity.
