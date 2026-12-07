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
| arith_loop_1000 | arithmetic | 7003 | 2292 | 2416 | 1.05x | 57 | 382 |
| mem_store_512 | memory | 6147 | 3916 | 4125 | 1.05x | 69 | 394 |
| bulk_fill_1024 | bulk-memory | 142 | 3000 | 3084 | 1.03x | 51 | 344 |
| control_branch_1000 | control-flow | 7003 | 2250 | 2250 | 1.00x | 57 | 382 |
| call_loop_100 | function | 703 | 584 | 541 | 0.93x | 57 | 382 |
| bulk_copy_512 | bulk-memory | 78 | 500 | 417 | 0.83x | 52 | 345 |
| mixed_256 | mixed | 3075 | 3583 | 3500 | 0.98x | 69 | 394 |
| table_fill_1024 | table | 104 | 4417 | 4250 | 0.96x | 53 | 345 |
| table_copy_512 | table | 526 | 417 | 500 | 1.20x | 54 | 347 |
| table_grow_8 | table | 104 | 666 | 625 | 0.94x | 50 | 342 |
| small_const | small | 1 | 500 | 417 | 0.83x | 36 | 327 |

## Percentiles (instrumented, ns)

| workload | p50 | p95 | p99 |
| --- | --- | --- | --- |
| arith_loop_1000 | 2416 | 13750 | 13750 |
| mem_store_512 | 4125 | 17292 | 17292 |
| bulk_fill_1024 | 3084 | 25708 | 25708 |
| control_branch_1000 | 2250 | 14208 | 14208 |
| call_loop_100 | 541 | 12750 | 12750 |
| bulk_copy_512 | 417 | 20625 | 20625 |
| mixed_256 | 3500 | 16458 | 16458 |
| table_fill_1024 | 4250 | 15583 | 15583 |
| table_copy_512 | 500 | 19084 | 19084 |
| table_grow_8 | 625 | 12209 | 12209 |
| small_const | 417 | 9000 | 9000 |

## How to read this

- A high `fuel` with a low wall-clock time (or vice versa) is **not** a defect:
  `cost-v1` prices logical work, not CPU cycles.
- Large `overhead` on tiny modules is fixed ABI cost, not per-instruction cost.
- To propose a cost change, follow Calibration Report -> Cost Model Proposal
  -> cost-v2 Design -> Independent Verification -> New Rule Identity.
