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
| arith_loop_1000 | arithmetic | 7003 | 2000 | 2166 | 1.08x | 57 | 382 |
| mem_store_512 | memory | 6147 | 3708 | 3667 | 0.99x | 69 | 394 |
| bulk_fill_1024 | bulk-memory | 142 | 2792 | 2875 | 1.03x | 51 | 344 |
| control_branch_1000 | control-flow | 7003 | 2000 | 1959 | 0.98x | 57 | 382 |
| call_loop_100 | function | 703 | 542 | 541 | 1.00x | 57 | 382 |
| bulk_copy_512 | bulk-memory | 78 | 417 | 417 | 1.00x | 52 | 345 |
| mixed_256 | mixed | 3075 | 3250 | 3083 | 0.95x | 69 | 394 |
| table_fill_1024 | table | 104 | 3959 | 3791 | 0.96x | 53 | 345 |
| table_copy_512 | table | 526 | 458 | 375 | 0.82x | 54 | 347 |
| table_grow_8 | table | 104 | 584 | 584 | 1.00x | 50 | 342 |
| small_const | small | 1 | 333 | 291 | 0.87x | 36 | 327 |

## Percentiles (instrumented, ns)

| workload | p50 | p95 | p99 |
| --- | --- | --- | --- |
| arith_loop_1000 | 2166 | 14083 | 14083 |
| mem_store_512 | 3667 | 15375 | 15375 |
| bulk_fill_1024 | 2875 | 22208 | 22208 |
| control_branch_1000 | 1959 | 14792 | 14792 |
| call_loop_100 | 541 | 12709 | 12709 |
| bulk_copy_512 | 417 | 17834 | 17834 |
| mixed_256 | 3083 | 15166 | 15166 |
| table_fill_1024 | 3791 | 14792 | 14792 |
| table_copy_512 | 375 | 17334 | 17334 |
| table_grow_8 | 584 | 11375 | 11375 |
| small_const | 291 | 7750 | 7750 |

## How to read this

- A high `fuel` with a low wall-clock time (or vice versa) is **not** a defect:
  `cost-v1` prices logical work, not CPU cycles.
- Large `overhead` on tiny modules is fixed ABI cost, not per-instruction cost.
- To propose a cost change, follow Calibration Report -> Cost Model Proposal
  -> cost-v2 Design -> Independent Verification -> New Rule Identity.
