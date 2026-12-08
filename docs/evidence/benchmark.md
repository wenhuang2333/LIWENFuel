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
| coverage_control | small(<1KiB) | 259 | 775 | 8.88 / 15.22 | 5.48 / 9.75 | 4.86 / 9.65 |
| coverage_memory | small(<1KiB) | 260 | 562 | 9.23 / 34.59 | 7.95 / 9.38 | 5.48 / 9.38 |
| coverage_numeric | medium(1-8KiB) | 1197 | 1491 | 7.65 / 8.01 | 5.87 / 7.60 | 4.86 / 6.19 |
| coverage_table | small(<1KiB) | 148 | 447 | 7.02 / 7.58 | 5.01 / 6.63 | 4.53 / 11.00 |
| global_counter | small(<1KiB) | 68 | 356 | 6.95 / 7.62 | 4.94 / 18.61 | 4.51 / 13.29 |
| memory_hello | small(<1KiB) | 60 | 351 | 9.61 / 50.24 | 6.32 / 15.01 | 5.92 / 104.94 |
| simple_add | small(<1KiB) | 56 | 347 | 7.21 / 8.73 | 5.33 / 6.68 | 4.54 / 6.32 |
| validate_smith_alpha | small(<1KiB) | 154 | 428 | 7.18 / 8.28 | 5.07 / 5.89 | 4.56 / 7.13 |
| validate_smith_bravo | small(<1KiB) | 169 | 447 | 7.45 / 11.61 | 5.09 / 7.56 | 4.89 / 6.92 |
| validate_smith_charlie | small(<1KiB) | 283 | 605 | 7.81 / 8.76 | 5.71 / 6.40 | 5.10 / 7.22 |
| validate_smith_delta | small(<1KiB) | 323 | 603 | 7.84 / 19.76 | 6.80 / 11.98 | 5.67 / 12.60 |
| validate_smith_echo | small(<1KiB) | 166 | 449 | 10.23 / 17.55 | 6.88 / 12.99 | 4.88 / 10.27 |
| validate_smith_foxtrot | small(<1KiB) | 463 | 743 | 10.17 / 17.34 | 5.63 / 11.47 | 5.21 / 11.24 |
| validate_smith_golf | small(<1KiB) | 516 | 796 | 6.78 / 8.02 | 5.01 / 10.07 | 4.22 / 4.65 |
| validate_smith_hotel | small(<1KiB) | 649 | 933 | 8.30 / 34.85 | 6.04 / 11.55 | 5.05 / 13.01 |
| validate_smith_india | small(<1KiB) | 685 | 965 | 8.16 / 10.08 | 5.23 / 7.53 | 5.66 / 7.99 |
| validate_smith_juliet | small(<1KiB) | 903 | 1186 | 7.66 / 11.11 | 5.36 / 6.23 | 4.47 / 5.58 |
| validate_smith_kilo | small(<1KiB) | 571 | 854 | 6.79 / 13.30 | 4.73 / 7.12 | 4.18 / 5.27 |
| validate_smith_lima | medium(1-8KiB) | 1158 | 1441 | 7.32 / 9.72 | 4.92 / 8.90 | 4.61 / 7.11 |
| add42 | small(<1KiB) | 80 | 365 | 7.88 / 12.56 | 5.26 / 6.36 | 5.20 / 9.12 |
| fib | small(<1KiB) | 141 | 494 | 7.62 / 12.79 | 5.77 / 8.01 | 4.87 / 7.51 |
| fib_slow | small(<1KiB) | 125 | 461 | 7.13 / 8.79 | 5.00 / 8.33 | 4.40 / 8.35 |
| import_side_effect | small(<1KiB) | 86 | 377 | 7.17 / 9.05 | 5.31 / 11.98 | 4.87 / 8.20 |
| print42 | medium(1-8KiB) | 7192 | 13276 | 29.84 / 32.72 | 8.85 / 17.56 | 5.30 / 5.98 |
| print_str | medium(1-8KiB) | 1693 | 3564 | 13.47 / 14.50 | 5.84 / 8.24 | 4.91 / 6.10 |
| large_1mib | large(>8KiB) | 1070954 | 1113032 | 797.49 / 899.64 | 462.34 / 484.08 | 124.34 / 130.92 |

**Overall (p50 of per-module p50):** instrument 7.81 ms, verify 5.48 ms, bound 4.88 ms over 26 modules

| bucket | modules | instrument p50 | verify p50 | bound p50 |
| --- | --- | --- | --- | --- |
| large(>8KiB) | 1 | 797.49 ms | 462.34 ms | 124.34 ms |
| medium(1-8KiB) | 4 | 7.65 ms | 5.84 ms | 4.86 ms |
| small(<1KiB) | 21 | 7.66 ms | 5.33 ms | 4.87 ms |

**Peak RSS** on largest module `large_1mib.wasm` (1070954 B):

- instrument: 78336 KiB
- verify: 124800 KiB
- bound: 57728 KiB

**Long-run stability** on the same module: 40 consecutive instrument runs, first-quarter p50 845.03 ms, last-quarter p50 775.29 ms, drift -8.3%

## 运行时开销（V8，Phase 3）

```
runtime overhead (V8, 1000000 calls, each doing 10 i32.add):
  original: 10.1 ms
  metered:  44.4 ms
  ratio:    4.42x
```
