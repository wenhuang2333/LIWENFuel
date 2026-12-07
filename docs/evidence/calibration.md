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
| arith_loop_1000 | arithmetic | 7003 | 3750 | 3583 | 0.96x | 57 | 382 |
| mem_store_512 | memory | 6147 | 6291 | 7875 | 1.25x | 69 | 394 |
| bulk_fill_1024 | bulk-memory | 142 | 5541 | 8250 | 1.49x | 51 | 344 |
| control_branch_1000 | control-flow | 7003 | 3791 | 4042 | 1.07x | 57 | 382 |
| call_loop_100 | function | 703 | 1000 | 1083 | 1.08x | 57 | 382 |
| bulk_copy_512 | bulk-memory | 78 | 833 | 959 | 1.15x | 52 | 345 |
| mixed_256 | mixed | 3075 | 7042 | 6834 | 0.97x | 69 | 394 |
| table_fill_1024 | table | 104 | 7166 | 8000 | 1.12x | 53 | 345 |
| table_copy_512 | table | 526 | 834 | 834 | 1.00x | 54 | 347 |
| table_grow_8 | table | 104 | 1167 | 1125 | 0.96x | 50 | 342 |
| small_const | small | 1 | 792 | 875 | 1.10x | 36 | 327 |

## Percentiles (instrumented, ns)

| workload | p50 | p95 | p99 |
| --- | --- | --- | --- |
| arith_loop_1000 | 3583 | 23833 | 23833 |
| mem_store_512 | 7875 | 30250 | 30250 |
| bulk_fill_1024 | 8250 | 43833 | 43833 |
| control_branch_1000 | 4042 | 22417 | 22417 |
| call_loop_100 | 1083 | 23500 | 23500 |
| bulk_copy_512 | 959 | 43791 | 43791 |
| mixed_256 | 6834 | 27583 | 27583 |
| table_fill_1024 | 8000 | 29541 | 29541 |
| table_copy_512 | 834 | 33916 | 33916 |
| table_grow_8 | 1125 | 21916 | 21916 |
| small_const | 875 | 18500 | 18500 |

## How to read this

- A high `fuel` with a low wall-clock time (or vice versa) is **not** a defect:
  `cost-v1` prices logical work, not CPU cycles.
- Large `overhead` on tiny modules is fixed ABI cost, not per-instruction cost.
- To propose a cost change, follow Calibration Report -> Cost Model Proposal
  -> cost-v2 Design -> Independent Verification -> New Rule Identity.
