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
| coverage_control | small(<1KiB) | 259 | 775 | 6.71 / 9.71 | 4.23 / 4.70 | 3.77 / 4.27 |
| coverage_memory | small(<1KiB) | 260 | 562 | 6.04 / 6.51 | 4.32 / 4.57 | 3.72 / 4.09 |
| coverage_numeric | medium(1-8KiB) | 1197 | 1491 | 6.75 / 7.60 | 4.83 / 5.11 | 4.19 / 5.02 |
| coverage_table | small(<1KiB) | 148 | 447 | 6.56 / 13.14 | 4.59 / 8.59 | 4.10 / 4.31 |
| global_counter | small(<1KiB) | 68 | 356 | 6.49 / 6.87 | 4.61 / 5.60 | 4.16 / 4.98 |
| memory_hello | small(<1KiB) | 60 | 351 | 6.33 / 8.47 | 4.59 / 6.49 | 3.95 / 5.52 |
| simple_add | small(<1KiB) | 56 | 347 | 5.84 / 12.82 | 4.12 / 4.83 | 3.66 / 4.64 |
| validate_smith_alpha | small(<1KiB) | 154 | 428 | 5.58 / 6.39 | 3.97 / 4.71 | 3.55 / 3.78 |
| validate_smith_bravo | small(<1KiB) | 169 | 447 | 5.72 / 5.91 | 3.86 / 4.20 | 3.47 / 3.66 |
| validate_smith_charlie | small(<1KiB) | 283 | 605 | 5.98 / 6.39 | 4.12 / 8.66 | 3.76 / 7.59 |
| validate_smith_delta | small(<1KiB) | 323 | 603 | 5.98 / 6.17 | 4.21 / 4.51 | 3.61 / 3.99 |
| validate_smith_echo | small(<1KiB) | 166 | 449 | 6.41 / 12.49 | 4.44 / 55.69 | 4.00 / 7.24 |
| validate_smith_foxtrot | small(<1KiB) | 463 | 743 | 5.70 / 6.11 | 4.31 / 6.28 | 3.70 / 4.37 |
| validate_smith_golf | small(<1KiB) | 516 | 796 | 5.91 / 6.39 | 4.13 / 5.32 | 3.42 / 4.09 |
| validate_smith_hotel | small(<1KiB) | 649 | 933 | 5.96 / 8.87 | 4.01 / 4.59 | 3.56 / 3.92 |
| validate_smith_india | small(<1KiB) | 685 | 965 | 5.79 / 6.45 | 3.92 / 4.93 | 3.44 / 3.94 |
| validate_smith_juliet | small(<1KiB) | 903 | 1186 | 6.17 / 6.80 | 4.13 / 4.77 | 3.69 / 3.99 |
| validate_smith_kilo | small(<1KiB) | 571 | 854 | 6.22 / 6.65 | 4.13 / 4.43 | 3.53 / 4.13 |
| validate_smith_lima | medium(1-8KiB) | 1158 | 1441 | 5.83 / 10.60 | 4.07 / 4.50 | 3.54 / 6.64 |
| add42 | small(<1KiB) | 80 | 365 | 5.95 / 9.53 | 4.52 / 4.83 | 4.17 / 4.43 |
| fib | small(<1KiB) | 141 | 494 | 7.03 / 22.02 | 5.02 / 10.78 | 4.29 / 5.73 |
| fib_slow | small(<1KiB) | 125 | 461 | 10.08 / 14.89 | 6.39 / 13.43 | 4.45 / 6.71 |
| import_side_effect | small(<1KiB) | 86 | 377 | 7.82 / 14.76 | 5.69 / 9.84 | 4.52 / 7.44 |
| print42 | medium(1-8KiB) | 7192 | 13276 | 28.11 / 37.62 | 9.31 / 12.74 | 6.27 / 11.77 |
| print_str | medium(1-8KiB) | 1693 | 3564 | 13.35 / 14.86 | 5.67 / 8.38 | 4.45 / 6.16 |
| large_1mib | large(>8KiB) | 1070954 | 1113032 | 683.83 / 710.97 | 404.02 / 412.70 | 105.11 / 110.23 |

**Overall (p50 of per-module p50):** instrument 6.22 ms, verify 4.32 ms, bound 3.77 ms over 26 modules

| bucket | modules | instrument p50 | verify p50 | bound p50 |
| --- | --- | --- | --- | --- |
| large(>8KiB) | 1 | 683.83 ms | 404.02 ms | 105.11 ms |
| medium(1-8KiB) | 4 | 6.75 ms | 4.83 ms | 4.19 ms |
| small(<1KiB) | 21 | 6.04 ms | 4.23 ms | 3.72 ms |

**Peak RSS** on largest module `large_1mib.wasm` (1070954 B):

- instrument: 78304 KiB
- verify: 124800 KiB
- bound: 57728 KiB

**Long-run stability** on the same module: 40 consecutive instrument runs, first-quarter p50 678.24 ms, last-quarter p50 690.90 ms, drift +1.9%

## 运行时开销（V8，Phase 3）

```
runtime overhead (V8, 1000000 calls, each doing 10 i32.add):
  original: 14.2 ms
  metered:  28.9 ms
  ratio:    2.03x
```
