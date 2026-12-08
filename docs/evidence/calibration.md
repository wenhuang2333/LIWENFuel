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
| arith_loop_1000 | arithmetic | 7003 | 2958 | 3250 | 1.10x | 57 | 382 |
| mem_store_512 | memory | 6147 | 4875 | 7625 | 1.56x | 69 | 394 |
| bulk_fill_1024 | bulk-memory | 142 | 4834 | 5458 | 1.13x | 51 | 344 |
| control_branch_1000 | control-flow | 7003 | 2875 | 3250 | 1.13x | 57 | 382 |
| call_loop_100 | function | 703 | 917 | 958 | 1.04x | 57 | 382 |
| bulk_copy_512 | bulk-memory | 78 | 750 | 625 | 0.83x | 52 | 345 |
| mixed_256 | mixed | 3075 | 5416 | 5792 | 1.07x | 69 | 394 |
| table_fill_1024 | table | 104 | 5833 | 7875 | 1.35x | 53 | 345 |
| table_copy_512 | table | 526 | 709 | 791 | 1.12x | 54 | 347 |
| table_grow_8 | table | 104 | 791 | 1042 | 1.32x | 50 | 342 |
| small_const | small | 1 | 583 | 666 | 1.14x | 36 | 327 |

## Percentiles (instrumented, ns)

| workload | p50 | p95 | p99 |
| --- | --- | --- | --- |
| arith_loop_1000 | 3250 | 21000 | 21000 |
| mem_store_512 | 7625 | 25333 | 25333 |
| bulk_fill_1024 | 5458 | 36500 | 36500 |
| control_branch_1000 | 3250 | 24583 | 24583 |
| call_loop_100 | 958 | 18500 | 18500 |
| bulk_copy_512 | 625 | 26375 | 26375 |
| mixed_256 | 5792 | 23209 | 23209 |
| table_fill_1024 | 7875 | 24458 | 24458 |
| table_copy_512 | 791 | 29167 | 29167 |
| table_grow_8 | 1042 | 17958 | 17958 |
| small_const | 666 | 13750 | 13750 |

## How to read this

- A high `fuel` with a low wall-clock time (or vice versa) is **not** a defect:
  `cost-v1` prices logical work, not CPU cycles.
- Large `overhead` on tiny modules is fixed ABI cost, not per-instruction cost.
- To propose a cost change, follow Calibration Report -> Cost Model Proposal
  -> cost-v2 Design -> Independent Verification -> New Rule Identity.
