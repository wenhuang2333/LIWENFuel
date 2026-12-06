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
| arith_loop_1000 | arithmetic | 7003 | 1958 | 2125 | 1.09x | 57 | 382 |
| mem_store_512 | memory | 6147 | 3542 | 3666 | 1.04x | 69 | 394 |
| bulk_fill_1024 | bulk-memory | 142 | 3125 | 3084 | 0.99x | 51 | 344 |
| control_branch_1000 | control-flow | 7003 | 1834 | 2083 | 1.14x | 57 | 382 |
| call_loop_100 | function | 703 | 542 | 500 | 0.92x | 57 | 382 |
| bulk_copy_512 | bulk-memory | 78 | 375 | 417 | 1.11x | 52 | 345 |
| mixed_256 | mixed | 3075 | 3500 | 3583 | 1.02x | 69 | 394 |
| table_fill_1024 | table | 104 | 3792 | 3792 | 1.00x | 53 | 345 |
| table_copy_512 | table | 526 | 417 | 417 | 1.00x | 54 | 347 |
| table_grow_8 | table | 104 | 625 | 500 | 0.80x | 50 | 342 |
| small_const | small | 1 | 333 | 292 | 0.88x | 36 | 327 |

## Percentiles (instrumented, ns)

| workload | p50 | p95 | p99 |
| --- | --- | --- | --- |
| arith_loop_1000 | 2125 | 13125 | 13125 |
| mem_store_512 | 3666 | 16541 | 16541 |
| bulk_fill_1024 | 3084 | 20958 | 20958 |
| control_branch_1000 | 2083 | 13709 | 13709 |
| call_loop_100 | 500 | 12042 | 12042 |
| bulk_copy_512 | 417 | 20000 | 20000 |
| mixed_256 | 3583 | 15000 | 15000 |
| table_fill_1024 | 3792 | 15750 | 15750 |
| table_copy_512 | 417 | 17833 | 17833 |
| table_grow_8 | 500 | 11875 | 11875 |
| small_const | 292 | 8917 | 8917 |

## How to read this

- A high `fuel` with a low wall-clock time (or vice versa) is **not** a defect:
  `cost-v1` prices logical work, not CPU cycles.
- Large `overhead` on tiny modules is fixed ABI cost, not per-instruction cost.
- To propose a cost change, follow Calibration Report -> Cost Model Proposal
  -> cost-v2 Design -> Independent Verification -> New Rule Identity.
