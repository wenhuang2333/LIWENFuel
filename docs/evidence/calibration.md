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
| arith_loop_1000 | arithmetic | 7003 | 2750 | 3000 | 1.09x | 57 | 382 |
| mem_store_512 | memory | 6147 | 6500 | 5959 | 0.92x | 69 | 394 |
| bulk_fill_1024 | bulk-memory | 142 | 4208 | 4834 | 1.15x | 51 | 344 |
| control_branch_1000 | control-flow | 7003 | 3416 | 3625 | 1.06x | 57 | 382 |
| call_loop_100 | function | 703 | 875 | 875 | 1.00x | 57 | 382 |
| bulk_copy_512 | bulk-memory | 78 | 750 | 833 | 1.11x | 52 | 345 |
| mixed_256 | mixed | 3075 | 5500 | 5583 | 1.02x | 69 | 394 |
| table_fill_1024 | table | 104 | 8333 | 7875 | 0.95x | 53 | 345 |
| table_copy_512 | table | 526 | 875 | 917 | 1.05x | 54 | 347 |
| table_grow_8 | table | 104 | 1042 | 1208 | 1.16x | 50 | 342 |
| small_const | small | 1 | 875 | 875 | 1.00x | 36 | 327 |

## Percentiles (instrumented, ns)

| workload | p50 | p95 | p99 |
| --- | --- | --- | --- |
| arith_loop_1000 | 3000 | 19333 | 19333 |
| mem_store_512 | 5959 | 25375 | 25375 |
| bulk_fill_1024 | 4834 | 33209 | 33209 |
| control_branch_1000 | 3625 | 21625 | 21625 |
| call_loop_100 | 875 | 17584 | 17584 |
| bulk_copy_512 | 833 | 33750 | 33750 |
| mixed_256 | 5583 | 26792 | 26792 |
| table_fill_1024 | 7875 | 30209 | 30209 |
| table_copy_512 | 917 | 64084 | 64084 |
| table_grow_8 | 1208 | 25542 | 25542 |
| small_const | 875 | 18625 | 18625 |

## How to read this

- A high `fuel` with a low wall-clock time (or vice versa) is **not** a defect:
  `cost-v1` prices logical work, not CPU cycles.
- Large `overhead` on tiny modules is fixed ABI cost, not per-instruction cost.
- To propose a cost change, follow Calibration Report -> Cost Model Proposal
  -> cost-v2 Design -> Independent Verification -> New Rule Identity.
