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
| coverage_control | small(<1KiB) | 259 | 775 | 7.38 / 15.61 | 4.25 / 4.83 | 3.56 / 4.51 |
| coverage_memory | small(<1KiB) | 260 | 562 | 6.85 / 10.53 | 4.65 / 4.94 | 4.09 / 5.10 |
| coverage_numeric | medium(1-8KiB) | 1197 | 1491 | 7.09 / 7.74 | 4.72 / 5.29 | 3.55 / 4.52 |
| coverage_table | small(<1KiB) | 148 | 447 | 6.79 / 7.25 | 3.82 / 4.84 | 3.45 / 4.36 |
| global_counter | small(<1KiB) | 68 | 356 | 6.01 / 7.11 | 4.52 / 5.33 | 3.87 / 5.60 |
| memory_hello | small(<1KiB) | 60 | 351 | 6.68 / 7.28 | 4.55 / 4.95 | 3.56 / 4.31 |
| simple_add | small(<1KiB) | 56 | 347 | 6.27 / 6.80 | 4.12 / 4.85 | 4.11 / 4.73 |
| validate_smith_alpha | small(<1KiB) | 154 | 428 | 6.54 / 7.25 | 4.27 / 5.97 | 4.13 / 4.89 |
| validate_smith_bravo | small(<1KiB) | 169 | 447 | 6.66 / 6.92 | 4.25 / 7.73 | 4.10 / 4.63 |
| validate_smith_charlie | small(<1KiB) | 283 | 605 | 6.92 / 7.39 | 4.54 / 4.81 | 3.53 / 4.44 |
| validate_smith_delta | small(<1KiB) | 323 | 603 | 6.12 / 7.18 | 4.16 / 4.73 | 4.05 / 4.57 |
| validate_smith_echo | small(<1KiB) | 166 | 449 | 6.42 / 7.04 | 4.31 / 5.18 | 4.04 / 5.26 |
| validate_smith_foxtrot | small(<1KiB) | 463 | 743 | 6.82 / 12.87 | 4.38 / 5.32 | 4.01 / 4.59 |
| validate_smith_golf | small(<1KiB) | 516 | 796 | 6.54 / 7.04 | 4.00 / 8.61 | 4.04 / 4.69 |
| validate_smith_hotel | small(<1KiB) | 649 | 933 | 6.01 / 7.31 | 4.48 / 4.85 | 3.97 / 4.64 |
| validate_smith_india | small(<1KiB) | 685 | 965 | 6.07 / 7.09 | 3.77 / 4.70 | 4.12 / 4.55 |
| validate_smith_juliet | small(<1KiB) | 903 | 1186 | 6.01 / 6.83 | 3.63 / 5.09 | 3.19 / 4.29 |
| validate_smith_kilo | small(<1KiB) | 571 | 854 | 6.20 / 8.53 | 4.08 / 5.78 | 4.14 / 4.70 |
| validate_smith_lima | medium(1-8KiB) | 1158 | 1441 | 6.38 / 7.96 | 4.34 / 5.80 | 4.23 / 5.29 |
| add42 | small(<1KiB) | 80 | 365 | 6.15 / 8.46 | 4.05 / 4.89 | 3.79 / 4.46 |
| fib | small(<1KiB) | 141 | 494 | 6.35 / 6.75 | 4.18 / 5.69 | 3.73 / 3.98 |
| fib_slow | small(<1KiB) | 125 | 461 | 6.47 / 7.18 | 4.69 / 5.59 | 3.86 / 4.68 |
| import_side_effect | small(<1KiB) | 86 | 377 | 6.82 / 7.24 | 4.15 / 4.75 | 4.16 / 6.00 |
| print42 | medium(1-8KiB) | 7192 | 13276 | 27.25 / 28.88 | 7.32 / 8.92 | 5.19 / 5.39 |
| print_str | medium(1-8KiB) | 1693 | 3564 | 13.24 / 14.98 | 5.36 / 7.18 | 3.71 / 4.83 |
| large_1mib | large(>8KiB) | 1070954 | 1113032 | 767.58 / 850.07 | 432.28 / 453.39 | 117.10 / 122.63 |

**Overall (p50 of per-module p50):** instrument 6.54 ms, verify 4.31 ms, bound 4.04 ms over 26 modules

| bucket | modules | instrument p50 | verify p50 | bound p50 |
| --- | --- | --- | --- | --- |
| large(>8KiB) | 1 | 767.58 ms | 432.28 ms | 117.10 ms |
| medium(1-8KiB) | 4 | 7.09 ms | 4.72 ms | 3.71 ms |
| small(<1KiB) | 21 | 6.47 ms | 4.25 ms | 4.01 ms |

**Peak RSS** on largest module `large_1mib.wasm` (1070954 B):

- instrument: 78272 KiB
- verify: 124784 KiB
- bound: 57712 KiB

**Long-run stability** on the same module: 40 consecutive instrument runs, first-quarter p50 772.43 ms, last-quarter p50 773.74 ms, drift +0.2%

## 运行时开销（V8，Phase 3）

```
runtime overhead (V8, 1000000 calls, each doing 10 i32.add):
  original: 14.1 ms
  metered:  33.4 ms
  ratio:    2.36x
```
