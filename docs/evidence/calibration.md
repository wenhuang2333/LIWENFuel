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
| arith_loop_1000 | arithmetic | 7003 | 2417 | 2583 | 1.07x | 57 | 382 |
| mem_store_512 | memory | 6147 | 4542 | 5375 | 1.18x | 69 | 394 |
| bulk_fill_1024 | bulk-memory | 142 | 3708 | 3458 | 0.93x | 51 | 344 |
| control_branch_1000 | control-flow | 7003 | 2375 | 2583 | 1.09x | 57 | 382 |
| call_loop_100 | function | 703 | 708 | 584 | 0.82x | 57 | 382 |
| bulk_copy_512 | bulk-memory | 78 | 458 | 583 | 1.27x | 52 | 345 |
| mixed_256 | mixed | 3075 | 4125 | 3833 | 0.93x | 69 | 394 |
| table_fill_1024 | table | 104 | 4750 | 4417 | 0.93x | 53 | 345 |
| table_copy_512 | table | 526 | 541 | 500 | 0.92x | 54 | 347 |
| table_grow_8 | table | 104 | 750 | 667 | 0.89x | 50 | 342 |
| small_const | small | 1 | 417 | 417 | 1.00x | 36 | 327 |

## Percentiles (instrumented, ns)

| workload | p50 | p95 | p99 |
| --- | --- | --- | --- |
| arith_loop_1000 | 2583 | 15500 | 15500 |
| mem_store_512 | 5375 | 19333 | 19333 |
| bulk_fill_1024 | 3458 | 24583 | 24583 |
| control_branch_1000 | 2583 | 16125 | 16125 |
| call_loop_100 | 584 | 14584 | 14584 |
| bulk_copy_512 | 583 | 23417 | 23417 |
| mixed_256 | 3833 | 17333 | 17333 |
| table_fill_1024 | 4417 | 18166 | 18166 |
| table_copy_512 | 500 | 20500 | 20500 |
| table_grow_8 | 667 | 14000 | 14000 |
| small_const | 417 | 9500 | 9500 |

## How to read this

- A high `fuel` with a low wall-clock time (or vice versa) is **not** a defect:
  `cost-v1` prices logical work, not CPU cycles.
- Large `overhead` on tiny modules is fixed ABI cost, not per-instruction cost.
- To propose a cost change, follow Calibration Report -> Cost Model Proposal
  -> cost-v2 Design -> Independent Verification -> New Rule Identity.
