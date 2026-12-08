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
| arith_loop_1000 | arithmetic | 7003 | 2917 | 3625 | 1.24x | 57 | 382 |
| mem_store_512 | memory | 6147 | 4917 | 5334 | 1.08x | 69 | 394 |
| bulk_fill_1024 | bulk-memory | 142 | 3833 | 4375 | 1.14x | 51 | 344 |
| control_branch_1000 | control-flow | 7003 | 3000 | 3584 | 1.19x | 57 | 382 |
| call_loop_100 | function | 703 | 916 | 750 | 0.82x | 57 | 382 |
| bulk_copy_512 | bulk-memory | 78 | 667 | 708 | 1.06x | 52 | 345 |
| mixed_256 | mixed | 3075 | 4250 | 4459 | 1.05x | 69 | 394 |
| table_fill_1024 | table | 104 | 6541 | 5541 | 0.85x | 53 | 345 |
| table_copy_512 | table | 526 | 708 | 708 | 1.00x | 54 | 347 |
| table_grow_8 | table | 104 | 916 | 875 | 0.96x | 50 | 342 |
| small_const | small | 1 | 542 | 459 | 0.85x | 36 | 327 |

## Percentiles (instrumented, ns)

| workload | p50 | p95 | p99 |
| --- | --- | --- | --- |
| arith_loop_1000 | 3625 | 22459 | 22459 |
| mem_store_512 | 5334 | 23416 | 23416 |
| bulk_fill_1024 | 4375 | 30542 | 30542 |
| control_branch_1000 | 3584 | 25500 | 25500 |
| call_loop_100 | 750 | 16333 | 16333 |
| bulk_copy_512 | 708 | 29417 | 29417 |
| mixed_256 | 4459 | 23875 | 23875 |
| table_fill_1024 | 5541 | 22000 | 22000 |
| table_copy_512 | 708 | 26708 | 26708 |
| table_grow_8 | 875 | 17542 | 17542 |
| small_const | 459 | 11375 | 11375 |

## How to read this

- A high `fuel` with a low wall-clock time (or vice versa) is **not** a defect:
  `cost-v1` prices logical work, not CPU cycles.
- Large `overhead` on tiny modules is fixed ABI cost, not per-instruction cost.
- To propose a cost change, follow Calibration Report -> Cost Model Proposal
  -> cost-v2 Design -> Independent Verification -> New Rule Identity.
