## 环境

```
os:   Darwin 25.5.0 arm64
cpu:  Apple M5
moon: moon 0.1.20261126 (ccd306a 2026-11-26)
bin:  _build/native/debug/build/cmd/liwenfuel/liwenfuel.exe (debug target, native)
samples: 9 per stage, p50/p95
```

| module | bucket | in(B) | out(B) | instrument p50/p95 | verify p50/p95 | bound p50/p95 |
| --- | --- | --- | --- | --- | --- | --- |
| coverage_control | small(<1KiB) | 259 | 775 | 8.41 / 10.45 | 5.41 / 5.62 | 4.85 / 5.83 |
| coverage_memory | small(<1KiB) | 260 | 562 | 6.99 / 7.65 | 4.82 / 5.43 | 4.30 / 4.78 |
| coverage_numeric | medium(1-8KiB) | 1197 | 1491 | 7.58 / 7.85 | 5.40 / 5.56 | 4.52 / 5.32 |
| coverage_table | small(<1KiB) | 148 | 447 | 6.98 / 7.14 | 4.69 / 5.47 | 4.46 / 4.93 |
| global_counter | small(<1KiB) | 68 | 356 | 6.84 / 8.75 | 5.08 / 5.80 | 4.52 / 6.61 |
| memory_hello | small(<1KiB) | 60 | 351 | 8.15 / 9.08 | 5.81 / 7.29 | 5.03 / 6.64 |
| simple_add | small(<1KiB) | 56 | 347 | 9.31 / 10.25 | 7.57 / 7.91 | 6.74 / 7.26 |
| validate_smith_alpha | small(<1KiB) | 154 | 428 | 9.51 / 10.24 | 7.19 / 7.71 | 6.69 / 7.13 |
| validate_smith_bravo | small(<1KiB) | 169 | 447 | 9.46 / 9.89 | 7.05 / 7.20 | 6.60 / 7.02 |
| validate_smith_charlie | small(<1KiB) | 283 | 605 | 10.00 / 11.91 | 7.38 / 7.75 | 6.87 / 7.08 |
| validate_smith_delta | small(<1KiB) | 323 | 603 | 9.77 / 10.24 | 7.32 / 10.16 | 6.75 / 7.94 |
| validate_smith_echo | small(<1KiB) | 166 | 449 | 9.51 / 12.01 | 7.16 / 7.51 | 6.62 / 6.86 |
| validate_smith_foxtrot | small(<1KiB) | 463 | 743 | 9.47 / 9.62 | 7.07 / 7.27 | 6.69 / 10.61 |
| validate_smith_golf | small(<1KiB) | 516 | 796 | 9.81 / 15.36 | 7.21 / 8.52 | 6.84 / 9.26 |
| validate_smith_hotel | small(<1KiB) | 649 | 933 | 9.60 / 9.69 | 7.15 / 7.28 | 6.67 / 6.77 |
| validate_smith_india | small(<1KiB) | 685 | 965 | 9.72 / 26.93 | 7.35 / 19.98 | 6.64 / 13.23 |
| validate_smith_juliet | small(<1KiB) | 903 | 1186 | 9.68 / 12.02 | 6.39 / 10.61 | 6.79 / 9.00 |
| validate_smith_kilo | small(<1KiB) | 571 | 854 | 10.52 / 19.59 | 8.45 / 17.19 | 8.51 / 14.53 |
| validate_smith_lima | medium(1-8KiB) | 1158 | 1441 | 8.81 / 10.45 | 7.06 / 8.06 | 6.37 / 7.36 |
| add42 | small(<1KiB) | 80 | 365 | 10.14 / 10.64 | 6.76 / 8.29 | 6.41 / 7.62 |
| fib | small(<1KiB) | 141 | 494 | 7.65 / 10.14 | 5.31 / 5.64 | 4.90 / 5.16 |
| fib_slow | small(<1KiB) | 125 | 461 | 6.80 / 7.20 | 4.39 / 4.98 | 4.00 / 4.78 |
| import_side_effect | small(<1KiB) | 86 | 377 | 5.86 / 6.22 | 3.95 / 4.21 | 3.51 / 3.68 |
| print42 | medium(1-8KiB) | 7192 | 13276 | 21.82 / 24.48 | 6.44 / 7.05 | 3.88 / 4.39 |
| print_str | medium(1-8KiB) | 1693 | 3564 | 8.61 / 8.86 | 3.77 / 3.88 | 3.02 / 3.35 |
| large_1mib | large(>8KiB) | 1070954 | 1113032 | 619.71 / 992.70 | 346.78 / 569.56 | 89.33 / 163.55 |

**Overall (p50 of per-module p50):** instrument 9.47 ms, verify 7.05 ms, bound 6.60 ms over 26 modules

| bucket | modules | instrument p50 | verify p50 | bound p50 |
| --- | --- | --- | --- | --- |
| large(>8KiB) | 1 | 619.71 ms | 346.78 ms | 89.33 ms |
| medium(1-8KiB) | 4 | 8.61 ms | 5.40 ms | 3.88 ms |
| small(<1KiB) | 21 | 9.47 ms | 7.05 ms | 6.62 ms |

**Peak RSS** on largest module `large_1mib.wasm` (1070954 B):

- instrument: 78240 KiB
- verify: 124688 KiB
- bound: 57664 KiB

**Long-run stability** on the same module: 40 consecutive instrument runs, first-quarter p50 576.79 ms, last-quarter p50 560.44 ms, drift -2.8%

## 运行时开销（V8，Phase 3）

```
runtime overhead (V8, 1000000 calls, each doing 10 i32.add):
  original: 8.6 ms
  metered:  23.9 ms
  ratio:    2.78x
```
