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
| arith_loop_1000 | arithmetic | 7003 | 2291 | 2459 | 1.07x | 57 | 382 |
| mem_store_512 | memory | 6147 | 4458 | 5083 | 1.14x | 69 | 394 |
| bulk_fill_1024 | bulk-memory | 142 | 3458 | 3583 | 1.04x | 51 | 344 |
| control_branch_1000 | control-flow | 7003 | 2292 | 2292 | 1.00x | 57 | 382 |
| call_loop_100 | function | 703 | 625 | 542 | 0.87x | 57 | 382 |
| bulk_copy_512 | bulk-memory | 78 | 500 | 459 | 0.92x | 52 | 345 |
| mixed_256 | mixed | 3075 | 3583 | 3791 | 1.06x | 69 | 394 |
| table_fill_1024 | table | 104 | 4250 | 4167 | 0.98x | 53 | 345 |
| table_copy_512 | table | 526 | 500 | 500 | 1.00x | 54 | 347 |
| table_grow_8 | table | 104 | 584 | 666 | 1.14x | 50 | 342 |
| small_const | small | 1 | 416 | 458 | 1.10x | 36 | 327 |

## Percentiles (instrumented, ns)

| workload | p50 | p95 | p99 |
| --- | --- | --- | --- |
| arith_loop_1000 | 2459 | 17000 | 17000 |
| mem_store_512 | 5083 | 22833 | 22833 |
| bulk_fill_1024 | 3583 | 22875 | 22875 |
| control_branch_1000 | 2292 | 15459 | 15459 |
| call_loop_100 | 542 | 14958 | 14958 |
| bulk_copy_512 | 459 | 20167 | 20167 |
| mixed_256 | 3791 | 21042 | 21042 |
| table_fill_1024 | 4167 | 17750 | 17750 |
| table_copy_512 | 500 | 19208 | 19208 |
| table_grow_8 | 666 | 16042 | 16042 |
| small_const | 458 | 9792 | 9792 |

## How to read this

- A high `fuel` with a low wall-clock time (or vice versa) is **not** a defect:
  `cost-v1` prices logical work, not CPU cycles.
- Large `overhead` on tiny modules is fixed ABI cost, not per-instruction cost.
- To propose a cost change, follow Calibration Report -> Cost Model Proposal
  -> cost-v2 Design -> Independent Verification -> New Rule Identity.
