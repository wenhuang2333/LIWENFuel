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
| coverage_control | small(<1KiB) | 259 | 775 | 5.61 / 5.91 | 3.52 / 3.79 | 3.22 / 3.44 |
| coverage_memory | small(<1KiB) | 260 | 562 | 5.13 / 5.47 | 3.48 / 3.55 | 3.10 / 3.49 |
| coverage_numeric | medium(1-8KiB) | 1197 | 1491 | 5.51 / 5.72 | 3.79 / 3.95 | 3.28 / 3.52 |
| coverage_table | small(<1KiB) | 148 | 447 | 4.69 / 5.14 | 3.14 / 3.69 | 2.90 / 3.19 |
| global_counter | small(<1KiB) | 68 | 356 | 4.42 / 4.64 | 3.06 / 3.27 | 2.70 / 2.83 |
| memory_hello | small(<1KiB) | 60 | 351 | 4.09 / 4.33 | 2.80 / 2.87 | 2.58 / 2.64 |
| simple_add | small(<1KiB) | 56 | 347 | 4.12 / 4.39 | 2.80 / 2.86 | 2.60 / 2.62 |
| validate_smith_alpha | small(<1KiB) | 154 | 428 | 4.10 / 4.32 | 2.86 / 3.05 | 2.64 / 2.73 |
| validate_smith_bravo | small(<1KiB) | 169 | 447 | 4.07 / 4.48 | 2.74 / 2.87 | 2.44 / 2.70 |
| validate_smith_charlie | small(<1KiB) | 283 | 605 | 4.23 / 7.72 | 2.88 / 2.96 | 2.60 / 2.91 |
| validate_smith_delta | small(<1KiB) | 323 | 603 | 4.13 / 7.94 | 2.72 / 3.17 | 2.44 / 2.76 |
| validate_smith_echo | small(<1KiB) | 166 | 449 | 4.18 / 4.45 | 2.77 / 3.04 | 2.57 / 2.82 |
| validate_smith_foxtrot | small(<1KiB) | 463 | 743 | 4.15 / 4.39 | 2.79 / 3.05 | 2.52 / 2.81 |
| validate_smith_golf | small(<1KiB) | 516 | 796 | 3.99 / 4.19 | 2.67 / 2.83 | 2.39 / 2.58 |
| validate_smith_hotel | small(<1KiB) | 649 | 933 | 3.93 / 4.13 | 2.62 / 2.77 | 2.37 / 2.48 |
| validate_smith_india | small(<1KiB) | 685 | 965 | 3.91 / 4.09 | 2.60 / 2.77 | 2.39 / 2.55 |
| validate_smith_juliet | small(<1KiB) | 903 | 1186 | 4.34 / 4.61 | 2.84 / 3.28 | 2.60 / 2.73 |
| validate_smith_kilo | small(<1KiB) | 571 | 854 | 4.21 / 4.42 | 2.83 / 2.97 | 2.49 / 2.54 |
| validate_smith_lima | medium(1-8KiB) | 1158 | 1441 | 4.00 / 4.29 | 2.69 / 2.86 | 2.38 / 2.52 |
| add42 | small(<1KiB) | 80 | 365 | 4.05 / 4.19 | 2.68 / 3.19 | 2.52 / 2.71 |
| fib | small(<1KiB) | 141 | 494 | 4.10 / 4.23 | 2.69 / 2.88 | 2.51 / 2.74 |
| fib_slow | small(<1KiB) | 125 | 461 | 4.10 / 4.66 | 2.73 / 3.11 | 2.47 / 2.99 |
| import_side_effect | small(<1KiB) | 86 | 377 | 3.95 / 4.02 | 2.68 / 2.73 | 2.43 / 2.56 |
| print42 | medium(1-8KiB) | 7192 | 13276 | 17.75 / 18.74 | 5.20 / 5.71 | 3.08 / 3.37 |
| print_str | medium(1-8KiB) | 1693 | 3564 | 7.51 / 7.90 | 3.25 / 3.44 | 2.65 / 2.71 |
| large_1mib | large(>8KiB) | 1070954 | 1113032 | 523.09 / 614.06 | 301.64 / 321.23 | 79.81 / 94.28 |

**Overall (p50 of per-module p50):** instrument 4.15 ms, verify 2.80 ms, bound 2.58 ms over 26 modules

| bucket | modules | instrument p50 | verify p50 | bound p50 |
| --- | --- | --- | --- | --- |
| large(>8KiB) | 1 | 523.09 ms | 301.64 ms | 79.81 ms |
| medium(1-8KiB) | 4 | 5.51 ms | 3.25 ms | 2.65 ms |
| small(<1KiB) | 21 | 4.12 ms | 2.79 ms | 2.52 ms |

**Peak RSS** on largest module `large_1mib.wasm` (1070954 B):

- instrument: 78272 KiB
- verify: 124784 KiB
- bound: 57712 KiB

**Long-run stability** on the same module: 40 consecutive instrument runs, first-quarter p50 518.82 ms, last-quarter p50 734.48 ms, drift +41.6%

## 运行时开销（V8，Phase 3）

```
runtime overhead (V8, 1000000 calls, each doing 10 i32.add):
  original: 8.6 ms
  metered:  25.9 ms
  ratio:    3.02x
```
