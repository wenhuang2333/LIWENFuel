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
| coverage_control | small(<1KiB) | 259 | 775 | 6.69 / 7.43 | 4.22 / 4.75 | 3.71 / 3.93 |
| coverage_memory | small(<1KiB) | 260 | 562 | 6.37 / 6.75 | 4.27 / 4.50 | 3.82 / 4.54 |
| coverage_numeric | medium(1-8KiB) | 1197 | 1491 | 7.43 / 8.28 | 5.12 / 5.38 | 4.18 / 4.81 |
| coverage_table | small(<1KiB) | 148 | 447 | 6.88 / 7.33 | 4.59 / 4.88 | 4.38 / 4.49 |
| global_counter | small(<1KiB) | 68 | 356 | 6.50 / 6.84 | 4.41 / 5.13 | 4.21 / 4.57 |
| memory_hello | small(<1KiB) | 60 | 351 | 6.00 / 6.43 | 4.26 / 4.38 | 3.89 / 4.41 |
| simple_add | small(<1KiB) | 56 | 347 | 5.55 / 5.73 | 3.78 / 4.14 | 3.46 / 3.75 |
| validate_smith_alpha | small(<1KiB) | 154 | 428 | 5.53 / 6.02 | 3.73 / 4.00 | 3.40 / 3.71 |
| validate_smith_bravo | small(<1KiB) | 169 | 447 | 5.52 / 5.78 | 3.68 / 4.05 | 3.33 / 3.46 |
| validate_smith_charlie | small(<1KiB) | 283 | 605 | 5.65 / 5.80 | 3.83 / 3.93 | 3.44 / 3.57 |
| validate_smith_delta | small(<1KiB) | 323 | 603 | 5.44 / 5.59 | 3.62 / 3.81 | 3.29 / 3.80 |
| validate_smith_echo | small(<1KiB) | 166 | 449 | 5.34 / 5.44 | 3.62 / 3.82 | 3.27 / 3.41 |
| validate_smith_foxtrot | small(<1KiB) | 463 | 743 | 5.36 / 5.53 | 3.40 / 3.66 | 3.20 / 3.30 |
| validate_smith_golf | small(<1KiB) | 516 | 796 | 4.99 / 5.56 | 3.29 / 3.71 | 2.99 / 3.61 |
| validate_smith_hotel | small(<1KiB) | 649 | 933 | 5.50 / 5.85 | 3.62 / 4.31 | 3.24 / 3.51 |
| validate_smith_india | small(<1KiB) | 685 | 965 | 4.96 / 5.51 | 3.42 / 4.00 | 3.02 / 3.31 |
| validate_smith_juliet | small(<1KiB) | 903 | 1186 | 4.98 / 5.29 | 3.36 / 3.82 | 2.96 / 3.49 |
| validate_smith_kilo | small(<1KiB) | 571 | 854 | 4.54 / 4.96 | 3.04 / 3.33 | 2.75 / 2.97 |
| validate_smith_lima | medium(1-8KiB) | 1158 | 1441 | 4.61 / 4.77 | 3.08 / 3.21 | 2.71 / 2.91 |
| add42 | small(<1KiB) | 80 | 365 | 4.53 / 4.85 | 3.11 / 3.22 | 2.87 / 2.95 |
| fib | small(<1KiB) | 141 | 494 | 4.63 / 4.85 | 3.16 / 3.38 | 2.84 / 2.94 |
| fib_slow | small(<1KiB) | 125 | 461 | 4.69 / 4.86 | 3.18 / 3.31 | 2.90 / 3.01 |
| import_side_effect | small(<1KiB) | 86 | 377 | 4.62 / 5.02 | 3.24 / 3.59 | 2.86 / 3.74 |
| print42 | medium(1-8KiB) | 7192 | 13276 | 19.71 / 20.17 | 5.91 / 6.08 | 3.55 / 4.00 |
| print_str | medium(1-8KiB) | 1693 | 3564 | 8.63 / 8.70 | 3.80 / 3.94 | 3.04 / 3.19 |
| large_1mib | large(>8KiB) | 1070954 | 1113032 | 649.85 / 1012.56 | 366.36 / 559.10 | 97.00 / 159.52 |

**Overall (p50 of per-module p50):** instrument 5.52 ms, verify 3.68 ms, bound 3.29 ms over 26 modules

| bucket | modules | instrument p50 | verify p50 | bound p50 |
| --- | --- | --- | --- | --- |
| large(>8KiB) | 1 | 649.85 ms | 366.36 ms | 97.00 ms |
| medium(1-8KiB) | 4 | 7.43 ms | 3.80 ms | 3.04 ms |
| small(<1KiB) | 21 | 5.44 ms | 3.62 ms | 3.27 ms |

**Peak RSS** on largest module `large_1mib.wasm` (1070954 B):

- instrument: 78256 KiB
- verify: 124816 KiB
- bound: 57728 KiB

**Long-run stability** on the same module: 40 consecutive instrument runs, first-quarter p50 684.19 ms, last-quarter p50 649.74 ms, drift -5.0%

## 运行时开销（V8，Phase 3）

```
runtime overhead (V8, 1000000 calls, each doing 10 i32.add):
  original: 8.0 ms
  metered:  22.7 ms
  ratio:    2.86x
```
