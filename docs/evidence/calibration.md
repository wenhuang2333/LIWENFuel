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
| arith_loop_1000 | arithmetic | 7003 | 2167 | 2375 | 1.10x | 57 | 382 |
| mem_store_512 | memory | 6147 | 3792 | 4042 | 1.07x | 69 | 394 |
| bulk_fill_1024 | bulk-memory | 142 | 2709 | 2916 | 1.08x | 51 | 344 |
| control_branch_1000 | control-flow | 7003 | 2167 | 2208 | 1.02x | 57 | 382 |
| call_loop_100 | function | 703 | 583 | 542 | 0.93x | 57 | 382 |
| bulk_copy_512 | bulk-memory | 78 | 375 | 458 | 1.22x | 52 | 345 |
| mixed_256 | mixed | 3075 | 3375 | 3250 | 0.96x | 69 | 394 |
| table_fill_1024 | table | 104 | 3750 | 3875 | 1.03x | 53 | 345 |
| table_copy_512 | table | 526 | 417 | 500 | 1.20x | 54 | 347 |
| table_grow_8 | table | 104 | 542 | 542 | 1.00x | 50 | 342 |
| small_const | small | 1 | 375 | 333 | 0.89x | 36 | 327 |

## Percentiles (instrumented, ns)

| workload | p50 | p95 | p99 |
| --- | --- | --- | --- |
| arith_loop_1000 | 2375 | 15583 | 15583 |
| mem_store_512 | 4042 | 17958 | 17958 |
| bulk_fill_1024 | 2916 | 25458 | 25458 |
| control_branch_1000 | 2208 | 14750 | 14750 |
| call_loop_100 | 542 | 14208 | 14208 |
| bulk_copy_512 | 458 | 19708 | 19708 |
| mixed_256 | 3250 | 19500 | 19500 |
| table_fill_1024 | 3875 | 17417 | 17417 |
| table_copy_512 | 500 | 18791 | 18791 |
| table_grow_8 | 542 | 13708 | 13708 |
| small_const | 333 | 11833 | 11833 |

## How to read this

- A high `fuel` with a low wall-clock time (or vice versa) is **not** a defect:
  `cost-v1` prices logical work, not CPU cycles.
- Large `overhead` on tiny modules is fixed ABI cost, not per-instruction cost.
- To propose a cost change, follow Calibration Report -> Cost Model Proposal
  -> cost-v2 Design -> Independent Verification -> New Rule Identity.
