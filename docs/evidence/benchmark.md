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
| coverage_control | small(<1KiB) | 259 | 775 | 4.10 / 4.43 | 2.49 / 2.62 | 2.32 / 2.40 |
| coverage_memory | small(<1KiB) | 260 | 562 | 3.68 / 3.76 | 2.53 / 2.65 | 2.31 / 2.41 |
| coverage_numeric | medium(1-8KiB) | 1197 | 1491 | 3.92 / 4.00 | 2.63 / 2.70 | 2.31 / 2.36 |
| coverage_table | small(<1KiB) | 148 | 447 | 3.68 / 3.73 | 2.49 / 2.70 | 2.26 / 2.41 |
| global_counter | small(<1KiB) | 68 | 356 | 3.58 / 3.67 | 2.46 / 2.56 | 2.27 / 2.33 |
| memory_hello | small(<1KiB) | 60 | 351 | 3.62 / 3.91 | 2.45 / 2.57 | 2.23 / 2.62 |
| simple_add | small(<1KiB) | 56 | 347 | 3.58 / 3.70 | 2.46 / 2.59 | 2.24 / 2.35 |
| validate_smith_alpha | small(<1KiB) | 154 | 428 | 3.56 / 3.90 | 2.47 / 2.58 | 2.24 / 2.58 |
| validate_smith_bravo | small(<1KiB) | 169 | 447 | 3.54 / 3.59 | 2.38 / 2.44 | 2.15 / 2.29 |
| validate_smith_charlie | small(<1KiB) | 283 | 605 | 3.72 / 3.81 | 2.50 / 2.66 | 2.28 / 2.39 |
| validate_smith_delta | small(<1KiB) | 323 | 603 | 3.54 / 3.65 | 2.38 / 2.41 | 2.14 / 2.34 |
| validate_smith_echo | small(<1KiB) | 166 | 449 | 3.53 / 3.60 | 2.41 / 2.49 | 2.14 / 2.22 |
| validate_smith_foxtrot | small(<1KiB) | 463 | 743 | 3.58 / 3.66 | 2.40 / 2.53 | 2.21 / 2.36 |
| validate_smith_golf | small(<1KiB) | 516 | 796 | 3.54 / 3.65 | 2.39 / 2.59 | 2.13 / 2.19 |
| validate_smith_hotel | small(<1KiB) | 649 | 933 | 3.62 / 3.69 | 2.40 / 2.45 | 2.15 / 2.24 |
| validate_smith_india | small(<1KiB) | 685 | 965 | 3.61 / 3.77 | 2.44 / 2.50 | 2.17 / 2.29 |
| validate_smith_juliet | small(<1KiB) | 903 | 1186 | 3.65 / 3.71 | 2.40 / 2.47 | 2.10 / 2.26 |
| validate_smith_kilo | small(<1KiB) | 571 | 854 | 3.55 / 3.64 | 2.39 / 2.58 | 2.13 / 2.32 |
| validate_smith_lima | medium(1-8KiB) | 1158 | 1441 | 3.74 / 3.83 | 2.45 / 2.69 | 2.17 / 2.38 |
| add42 | small(<1KiB) | 80 | 365 | 3.62 / 3.72 | 2.46 / 2.65 | 2.19 / 2.32 |
| fib | small(<1KiB) | 141 | 494 | 3.81 / 3.86 | 2.50 / 2.55 | 2.32 / 2.49 |
| fib_slow | small(<1KiB) | 125 | 461 | 3.67 / 3.79 | 2.46 / 2.53 | 2.22 / 2.37 |
| import_side_effect | small(<1KiB) | 86 | 377 | 3.52 / 3.68 | 2.48 / 2.71 | 2.22 / 2.32 |
| print42 | medium(1-8KiB) | 7192 | 13276 | 15.91 / 16.32 | 4.52 / 4.73 | 2.81 / 2.92 |
| print_str | medium(1-8KiB) | 1693 | 3564 | 6.86 / 6.98 | 2.95 / 3.02 | 2.39 / 2.44 |
| large_1mib | large(>8KiB) | 1070954 | 1113032 | 476.24 / 480.90 | 276.54 / 282.23 | 73.25 / 76.58 |

**Overall (p50 of per-module p50):** instrument 3.62 ms, verify 2.46 ms, bound 2.23 ms over 26 modules

| bucket | modules | instrument p50 | verify p50 | bound p50 |
| --- | --- | --- | --- | --- |
| large(>8KiB) | 1 | 476.24 ms | 276.54 ms | 73.25 ms |
| medium(1-8KiB) | 4 | 3.92 ms | 2.63 ms | 2.31 ms |
| small(<1KiB) | 21 | 3.61 ms | 2.46 ms | 2.22 ms |

**Peak RSS** on largest module `large_1mib.wasm` (1070954 B):

- instrument: 78272 KiB
- verify: 124720 KiB
- bound: 57712 KiB

**Long-run stability** on the same module: 40 consecutive instrument runs, first-quarter p50 475.29 ms, last-quarter p50 476.49 ms, drift +0.3%

## 运行时开销（V8，Phase 3）

```
runtime overhead (V8, 1000000 calls, each doing 10 i32.add):
  original: 6.9 ms
  metered:  18.6 ms
  ratio:    2.68x
```
