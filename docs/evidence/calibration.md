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
| arith_loop_1000 | arithmetic | 7003 | 2125 | 2250 | 1.06x | 57 | 382 |
| mem_store_512 | memory | 6147 | 3583 | 4041 | 1.13x | 69 | 394 |
| bulk_fill_1024 | bulk-memory | 142 | 3583 | 3541 | 0.99x | 51 | 344 |
| control_branch_1000 | control-flow | 7003 | 2166 | 2333 | 1.08x | 57 | 382 |
| call_loop_100 | function | 703 | 541 | 583 | 1.08x | 57 | 382 |
| bulk_copy_512 | bulk-memory | 78 | 458 | 375 | 0.82x | 52 | 345 |
| mixed_256 | mixed | 3075 | 3542 | 4042 | 1.14x | 69 | 394 |
| table_fill_1024 | table | 104 | 4083 | 4083 | 1.00x | 53 | 345 |
| table_copy_512 | table | 526 | 417 | 375 | 0.90x | 54 | 347 |
| table_grow_8 | table | 104 | 584 | 667 | 1.14x | 50 | 342 |
| small_const | small | 1 | 416 | 375 | 0.90x | 36 | 327 |

## Percentiles (instrumented, ns)

| workload | p50 | p95 | p99 |
| --- | --- | --- | --- |
| arith_loop_1000 | 2250 | 14083 | 14083 |
| mem_store_512 | 4041 | 16375 | 16375 |
| bulk_fill_1024 | 3541 | 23333 | 23333 |
| control_branch_1000 | 2333 | 13459 | 13459 |
| call_loop_100 | 583 | 13000 | 13000 |
| bulk_copy_512 | 375 | 20458 | 20458 |
| mixed_256 | 4042 | 17125 | 17125 |
| table_fill_1024 | 4083 | 18542 | 18542 |
| table_copy_512 | 375 | 18584 | 18584 |
| table_grow_8 | 667 | 13250 | 13250 |
| small_const | 375 | 9208 | 9208 |

## How to read this

- A high `fuel` with a low wall-clock time (or vice versa) is **not** a defect:
  `cost-v1` prices logical work, not CPU cycles.
- Large `overhead` on tiny modules is fixed ABI cost, not per-instruction cost.
- To propose a cost change, follow Calibration Report -> Cost Model Proposal
  -> cost-v2 Design -> Independent Verification -> New Rule Identity.
