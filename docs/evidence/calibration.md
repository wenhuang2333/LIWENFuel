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
| arith_loop_1000 | arithmetic | 7003 | 1917 | 2083 | 1.09x | 57 | 382 |
| mem_store_512 | memory | 6147 | 3708 | 3583 | 0.97x | 69 | 394 |
| bulk_fill_1024 | bulk-memory | 142 | 3042 | 3209 | 1.05x | 51 | 344 |
| control_branch_1000 | control-flow | 7003 | 2000 | 2125 | 1.06x | 57 | 382 |
| call_loop_100 | function | 703 | 584 | 541 | 0.93x | 57 | 382 |
| bulk_copy_512 | bulk-memory | 78 | 417 | 417 | 1.00x | 52 | 345 |
| mixed_256 | mixed | 3075 | 3500 | 3625 | 1.04x | 69 | 394 |
| table_fill_1024 | table | 104 | 3584 | 3833 | 1.07x | 53 | 345 |
| table_copy_512 | table | 526 | 416 | 416 | 1.00x | 54 | 347 |
| table_grow_8 | table | 104 | 583 | 625 | 1.07x | 50 | 342 |
| small_const | small | 1 | 334 | 375 | 1.12x | 36 | 327 |

## Percentiles (instrumented, ns)

| workload | p50 | p95 | p99 |
| --- | --- | --- | --- |
| arith_loop_1000 | 2083 | 13750 | 13750 |
| mem_store_512 | 3583 | 14792 | 14792 |
| bulk_fill_1024 | 3209 | 25750 | 25750 |
| control_branch_1000 | 2125 | 13500 | 13500 |
| call_loop_100 | 541 | 11375 | 11375 |
| bulk_copy_512 | 417 | 18625 | 18625 |
| mixed_256 | 3625 | 17625 | 17625 |
| table_fill_1024 | 3833 | 14166 | 14166 |
| table_copy_512 | 416 | 16625 | 16625 |
| table_grow_8 | 625 | 11583 | 11583 |
| small_const | 375 | 8583 | 8583 |

## How to read this

- A high `fuel` with a low wall-clock time (or vice versa) is **not** a defect:
  `cost-v1` prices logical work, not CPU cycles.
- Large `overhead` on tiny modules is fixed ABI cost, not per-instruction cost.
- To propose a cost change, follow Calibration Report -> Cost Model Proposal
  -> cost-v2 Design -> Independent Verification -> New Rule Identity.
