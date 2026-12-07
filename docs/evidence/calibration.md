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
| arith_loop_1000 | arithmetic | 7003 | 3125 | 3542 | 1.13x | 57 | 382 |
| mem_store_512 | memory | 6147 | 6500 | 7125 | 1.10x | 69 | 394 |
| bulk_fill_1024 | bulk-memory | 142 | 5375 | 5500 | 1.02x | 51 | 344 |
| control_branch_1000 | control-flow | 7003 | 3375 | 4291 | 1.27x | 57 | 382 |
| call_loop_100 | function | 703 | 1042 | 1083 | 1.04x | 57 | 382 |
| bulk_copy_512 | bulk-memory | 78 | 917 | 1042 | 1.14x | 52 | 345 |
| mixed_256 | mixed | 3075 | 6791 | 7167 | 1.06x | 69 | 394 |
| table_fill_1024 | table | 104 | 10250 | 10291 | 1.00x | 53 | 345 |
| table_copy_512 | table | 526 | 917 | 875 | 0.95x | 54 | 347 |
| table_grow_8 | table | 104 | 1292 | 1458 | 1.13x | 50 | 342 |
| small_const | small | 1 | 875 | 834 | 0.95x | 36 | 327 |

## Percentiles (instrumented, ns)

| workload | p50 | p95 | p99 |
| --- | --- | --- | --- |
| arith_loop_1000 | 3542 | 23208 | 23208 |
| mem_store_512 | 7125 | 27750 | 27750 |
| bulk_fill_1024 | 5500 | 37792 | 37792 |
| control_branch_1000 | 4291 | 26250 | 26250 |
| call_loop_100 | 1083 | 22792 | 22792 |
| bulk_copy_512 | 1042 | 45416 | 45416 |
| mixed_256 | 7167 | 35917 | 35917 |
| table_fill_1024 | 10291 | 31417 | 31417 |
| table_copy_512 | 875 | 34166 | 34166 |
| table_grow_8 | 1458 | 22791 | 22791 |
| small_const | 834 | 18334 | 18334 |

## How to read this

- A high `fuel` with a low wall-clock time (or vice versa) is **not** a defect:
  `cost-v1` prices logical work, not CPU cycles.
- Large `overhead` on tiny modules is fixed ABI cost, not per-instruction cost.
- To propose a cost change, follow Calibration Report -> Cost Model Proposal
  -> cost-v2 Design -> Independent Verification -> New Rule Identity.
