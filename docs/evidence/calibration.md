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
| arith_loop_1000 | arithmetic | 7003 | 2917 | 3000 | 1.03x | 57 | 382 |
| mem_store_512 | memory | 6147 | 4834 | 6250 | 1.29x | 69 | 394 |
| bulk_fill_1024 | bulk-memory | 142 | 3833 | 4292 | 1.12x | 51 | 344 |
| control_branch_1000 | control-flow | 7003 | 2875 | 3166 | 1.10x | 57 | 382 |
| call_loop_100 | function | 703 | 833 | 1084 | 1.30x | 57 | 382 |
| bulk_copy_512 | bulk-memory | 78 | 667 | 750 | 1.12x | 52 | 345 |
| mixed_256 | mixed | 3075 | 5500 | 5541 | 1.01x | 69 | 394 |
| table_fill_1024 | table | 104 | 5709 | 7834 | 1.37x | 53 | 345 |
| table_copy_512 | table | 526 | 667 | 708 | 1.06x | 54 | 347 |
| table_grow_8 | table | 104 | 916 | 1084 | 1.18x | 50 | 342 |
| small_const | small | 1 | 459 | 708 | 1.54x | 36 | 327 |

## Percentiles (instrumented, ns)

| workload | p50 | p95 | p99 |
| --- | --- | --- | --- |
| arith_loop_1000 | 3000 | 20125 | 20125 |
| mem_store_512 | 6250 | 24416 | 24416 |
| bulk_fill_1024 | 4292 | 33834 | 33834 |
| control_branch_1000 | 3166 | 20833 | 20833 |
| call_loop_100 | 1084 | 18292 | 18292 |
| bulk_copy_512 | 750 | 29958 | 29958 |
| mixed_256 | 5541 | 22917 | 22917 |
| table_fill_1024 | 7834 | 24292 | 24292 |
| table_copy_512 | 708 | 29083 | 29083 |
| table_grow_8 | 1084 | 17541 | 17541 |
| small_const | 708 | 12917 | 12917 |

## How to read this

- A high `fuel` with a low wall-clock time (or vice versa) is **not** a defect:
  `cost-v1` prices logical work, not CPU cycles.
- Large `overhead` on tiny modules is fixed ABI cost, not per-instruction cost.
- To propose a cost change, follow Calibration Report -> Cost Model Proposal
  -> cost-v2 Design -> Independent Verification -> New Rule Identity.
