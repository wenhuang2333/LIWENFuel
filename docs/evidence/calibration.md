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
| arith_loop_1000 | arithmetic | 7003 | 2750 | 2750 | 1.00x | 57 | 382 |
| mem_store_512 | memory | 6147 | 4625 | 4542 | 0.98x | 69 | 394 |
| bulk_fill_1024 | bulk-memory | 142 | 4167 | 4209 | 1.01x | 51 | 344 |
| control_branch_1000 | control-flow | 7003 | 2709 | 2916 | 1.08x | 57 | 382 |
| call_loop_100 | function | 703 | 750 | 708 | 0.94x | 57 | 382 |
| bulk_copy_512 | bulk-memory | 78 | 667 | 542 | 0.81x | 52 | 345 |
| mixed_256 | mixed | 3075 | 4500 | 4250 | 0.94x | 69 | 394 |
| table_fill_1024 | table | 104 | 5417 | 5250 | 0.97x | 53 | 345 |
| table_copy_512 | table | 526 | 584 | 459 | 0.79x | 54 | 347 |
| table_grow_8 | table | 104 | 708 | 667 | 0.94x | 50 | 342 |
| small_const | small | 1 | 500 | 458 | 0.92x | 36 | 327 |

## Percentiles (instrumented, ns)

| workload | p50 | p95 | p99 |
| --- | --- | --- | --- |
| arith_loop_1000 | 2750 | 16708 | 16708 |
| mem_store_512 | 4542 | 19708 | 19708 |
| bulk_fill_1024 | 4209 | 27958 | 27958 |
| control_branch_1000 | 2916 | 19833 | 19833 |
| call_loop_100 | 708 | 14958 | 14958 |
| bulk_copy_512 | 542 | 25292 | 25292 |
| mixed_256 | 4250 | 19833 | 19833 |
| table_fill_1024 | 5250 | 19500 | 19500 |
| table_copy_512 | 459 | 22250 | 22250 |
| table_grow_8 | 667 | 15583 | 15583 |
| small_const | 458 | 11042 | 11042 |

## How to read this

- A high `fuel` with a low wall-clock time (or vice versa) is **not** a defect:
  `cost-v1` prices logical work, not CPU cycles.
- Large `overhead` on tiny modules is fixed ABI cost, not per-instruction cost.
- To propose a cost change, follow Calibration Report -> Cost Model Proposal
  -> cost-v2 Design -> Independent Verification -> New Rule Identity.
