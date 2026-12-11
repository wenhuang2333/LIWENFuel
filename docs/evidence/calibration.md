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
| arith_loop_1000 | arithmetic | 7003 | 1959 | 2125 | 1.08x | 57 | 382 |
| mem_store_512 | memory | 6147 | 3500 | 3583 | 1.02x | 69 | 394 |
| bulk_fill_1024 | bulk-memory | 142 | 3166 | 3042 | 0.96x | 51 | 344 |
| control_branch_1000 | control-flow | 7003 | 1959 | 2166 | 1.11x | 57 | 382 |
| call_loop_100 | function | 703 | 583 | 583 | 1.00x | 57 | 382 |
| bulk_copy_512 | bulk-memory | 78 | 417 | 417 | 1.00x | 52 | 345 |
| mixed_256 | mixed | 3075 | 3000 | 3500 | 1.17x | 69 | 394 |
| table_fill_1024 | table | 104 | 3875 | 3833 | 0.99x | 53 | 345 |
| table_copy_512 | table | 526 | 417 | 417 | 1.00x | 54 | 347 |
| table_grow_8 | table | 104 | 625 | 583 | 0.93x | 50 | 342 |
| small_const | small | 1 | 333 | 333 | 1.00x | 36 | 327 |

## Percentiles (instrumented, ns)

| workload | p50 | p95 | p99 |
| --- | --- | --- | --- |
| arith_loop_1000 | 2125 | 13375 | 13375 |
| mem_store_512 | 3583 | 17583 | 17583 |
| bulk_fill_1024 | 3042 | 23041 | 23041 |
| control_branch_1000 | 2166 | 13792 | 13792 |
| call_loop_100 | 583 | 12500 | 12500 |
| bulk_copy_512 | 417 | 21250 | 21250 |
| mixed_256 | 3500 | 15291 | 15291 |
| table_fill_1024 | 3833 | 16250 | 16250 |
| table_copy_512 | 417 | 17459 | 17459 |
| table_grow_8 | 583 | 12000 | 12000 |
| small_const | 333 | 8334 | 8334 |

## How to read this

- A high `fuel` with a low wall-clock time (or vice versa) is **not** a defect:
  `cost-v1` prices logical work, not CPU cycles.
- Large `overhead` on tiny modules is fixed ABI cost, not per-instruction cost.
- To propose a cost change, follow Calibration Report -> Cost Model Proposal
  -> cost-v2 Design -> Independent Verification -> New Rule Identity.
