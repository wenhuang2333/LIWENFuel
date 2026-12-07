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
| coverage_control | small(<1KiB) | 259 | 775 | 6.83 / 7.38 | 4.01 / 4.85 | 3.60 / 4.20 |
| coverage_memory | small(<1KiB) | 260 | 562 | 5.81 / 6.42 | 3.79 / 3.97 | 3.51 / 4.04 |
| coverage_numeric | medium(1-8KiB) | 1197 | 1491 | 6.06 / 7.08 | 3.91 / 4.66 | 3.14 / 4.04 |
| coverage_table | small(<1KiB) | 148 | 447 | 5.56 / 6.25 | 3.71 / 4.75 | 3.37 / 4.47 |
| global_counter | small(<1KiB) | 68 | 356 | 5.54 / 7.23 | 3.58 / 4.09 | 3.30 / 4.07 |
| memory_hello | small(<1KiB) | 60 | 351 | 5.23 / 6.29 | 3.58 / 3.69 | 3.33 / 3.82 |
| simple_add | small(<1KiB) | 56 | 347 | 5.29 / 7.21 | 3.62 / 3.87 | 3.10 / 4.01 |
| validate_smith_alpha | small(<1KiB) | 154 | 428 | 5.73 / 6.59 | 3.62 / 4.77 | 3.27 / 4.16 |
| validate_smith_bravo | small(<1KiB) | 169 | 447 | 5.52 / 6.06 | 3.51 / 3.76 | 3.21 / 3.76 |
| validate_smith_charlie | small(<1KiB) | 283 | 605 | 5.80 / 6.52 | 3.85 / 4.49 | 3.41 / 3.99 |
| validate_smith_delta | small(<1KiB) | 323 | 603 | 5.71 / 6.45 | 3.57 / 4.02 | 3.27 / 3.95 |
| validate_smith_echo | small(<1KiB) | 166 | 449 | 5.61 / 6.06 | 3.57 / 4.43 | 3.36 / 4.21 |
| validate_smith_foxtrot | small(<1KiB) | 463 | 743 | 5.47 / 6.02 | 3.23 / 3.61 | 2.90 / 3.95 |
| validate_smith_golf | small(<1KiB) | 516 | 796 | 5.43 / 6.16 | 3.24 / 3.59 | 3.14 / 4.32 |
| validate_smith_hotel | small(<1KiB) | 649 | 933 | 6.50 / 6.71 | 4.20 / 4.62 | 3.70 / 4.06 |
| validate_smith_india | small(<1KiB) | 685 | 965 | 6.37 / 6.57 | 4.10 / 4.88 | 3.82 / 5.37 |
| validate_smith_juliet | small(<1KiB) | 903 | 1186 | 5.64 / 6.28 | 3.43 / 4.24 | 3.00 / 4.19 |
| validate_smith_kilo | small(<1KiB) | 571 | 854 | 6.04 / 7.04 | 4.15 / 4.57 | 3.70 / 4.14 |
| validate_smith_lima | medium(1-8KiB) | 1158 | 1441 | 6.33 / 11.70 | 4.28 / 5.10 | 3.99 / 4.60 |
| add42 | small(<1KiB) | 80 | 365 | 6.29 / 7.31 | 4.18 / 4.62 | 3.74 / 4.13 |
| fib | small(<1KiB) | 141 | 494 | 6.16 / 6.96 | 4.02 / 4.66 | 3.96 / 4.30 |
| fib_slow | small(<1KiB) | 125 | 461 | 6.55 / 7.31 | 4.45 / 4.97 | 4.04 / 4.31 |
| import_side_effect | small(<1KiB) | 86 | 377 | 5.99 / 6.43 | 3.81 / 4.10 | 3.75 / 4.29 |
| print42 | medium(1-8KiB) | 7192 | 13276 | 24.70 / 27.29 | 6.79 / 9.07 | 4.43 / 5.49 |
| print_str | medium(1-8KiB) | 1693 | 3564 | 10.51 / 11.89 | 4.42 / 5.51 | 3.55 / 4.42 |
| large_1mib | large(>8KiB) | 1070954 | 1113032 | 699.52 / 723.65 | 403.44 / 422.86 | 107.17 / 112.19 |

**Overall (p50 of per-module p50):** instrument 5.99 ms, verify 3.85 ms, bound 3.51 ms over 26 modules

| bucket | modules | instrument p50 | verify p50 | bound p50 |
| --- | --- | --- | --- | --- |
| large(>8KiB) | 1 | 699.52 ms | 403.44 ms | 107.17 ms |
| medium(1-8KiB) | 4 | 6.33 ms | 4.28 ms | 3.55 ms |
| small(<1KiB) | 21 | 5.73 ms | 3.71 ms | 3.37 ms |

**Peak RSS** on largest module `large_1mib.wasm` (1070954 B):

- instrument: 78272 KiB
- verify: 124768 KiB
- bound: 57728 KiB

**Long-run stability** on the same module: 40 consecutive instrument runs, first-quarter p50 680.42 ms, last-quarter p50 680.66 ms, drift +0.0%

## 运行时开销（V8，Phase 3）

```
runtime overhead (V8, 1000000 calls, each doing 10 i32.add):
  original: 10.0 ms
  metered:  35.6 ms
  ratio:    3.58x
```
