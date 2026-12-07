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
| arith_loop_1000 | arithmetic | 7003 | 2166 | 2334 | 1.08x | 57 | 382 |
| mem_store_512 | memory | 6147 | 4291 | 4875 | 1.14x | 69 | 394 |
| bulk_fill_1024 | bulk-memory | 142 | 3334 | 2875 | 0.86x | 51 | 344 |
| control_branch_1000 | control-flow | 7003 | 2166 | 2375 | 1.10x | 57 | 382 |
| call_loop_100 | function | 703 | 583 | 625 | 1.07x | 57 | 382 |
| bulk_copy_512 | bulk-memory | 78 | 458 | 458 | 1.00x | 52 | 345 |
| mixed_256 | mixed | 3075 | 3583 | 3667 | 1.02x | 69 | 394 |
| table_fill_1024 | table | 104 | 4292 | 4208 | 0.98x | 53 | 345 |
| table_copy_512 | table | 526 | 458 | 500 | 1.09x | 54 | 347 |
| table_grow_8 | table | 104 | 709 | 667 | 0.94x | 50 | 342 |
| small_const | small | 1 | 417 | 375 | 0.90x | 36 | 327 |

## Percentiles (instrumented, ns)

| workload | p50 | p95 | p99 |
| --- | --- | --- | --- |
| arith_loop_1000 | 2334 | 14416 | 14416 |
| mem_store_512 | 4875 | 16708 | 16708 |
| bulk_fill_1024 | 2875 | 21833 | 21833 |
| control_branch_1000 | 2375 | 14833 | 14833 |
| call_loop_100 | 625 | 12792 | 12792 |
| bulk_copy_512 | 458 | 20542 | 20542 |
| mixed_256 | 3667 | 18625 | 18625 |
| table_fill_1024 | 4208 | 16000 | 16000 |
| table_copy_512 | 500 | 20416 | 20416 |
| table_grow_8 | 667 | 13458 | 13458 |
| small_const | 375 | 9000 | 9000 |

## How to read this

- A high `fuel` with a low wall-clock time (or vice versa) is **not** a defect:
  `cost-v1` prices logical work, not CPU cycles.
- Large `overhead` on tiny modules is fixed ABI cost, not per-instruction cost.
- To propose a cost change, follow Calibration Report -> Cost Model Proposal
  -> cost-v2 Design -> Independent Verification -> New Rule Identity.
