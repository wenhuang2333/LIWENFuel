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
| coverage_control | small(<1KiB) | 259 | 775 | 12.03 / 12.81 | 8.81 / 10.06 | 6.41 / 8.69 |
| coverage_memory | small(<1KiB) | 260 | 562 | 9.07 / 10.18 | 6.54 / 7.00 | 5.81 / 8.76 |
| coverage_numeric | medium(1-8KiB) | 1197 | 1491 | 9.42 / 12.34 | 6.92 / 7.56 | 5.89 / 6.10 |
| coverage_table | small(<1KiB) | 148 | 447 | 9.00 / 9.45 | 6.36 / 6.69 | 5.72 / 6.66 |
| global_counter | small(<1KiB) | 68 | 356 | 8.93 / 10.11 | 6.14 / 6.52 | 5.17 / 5.93 |
| memory_hello | small(<1KiB) | 60 | 351 | 7.89 / 9.33 | 5.43 / 6.14 | 5.04 / 5.32 |
| simple_add | small(<1KiB) | 56 | 347 | 7.82 / 8.42 | 5.64 / 5.91 | 4.96 / 5.24 |
| validate_smith_alpha | small(<1KiB) | 154 | 428 | 6.72 / 7.83 | 4.56 / 5.57 | 4.12 / 5.07 |
| validate_smith_bravo | small(<1KiB) | 169 | 447 | 6.56 / 9.34 | 4.55 / 6.71 | 4.10 / 5.58 |
| validate_smith_charlie | small(<1KiB) | 283 | 605 | 6.76 / 7.26 | 4.58 / 4.70 | 4.20 / 4.31 |
| validate_smith_delta | small(<1KiB) | 323 | 603 | 6.53 / 6.92 | 4.48 / 4.87 | 4.07 / 5.13 |
| validate_smith_echo | small(<1KiB) | 166 | 449 | 6.31 / 9.65 | 4.35 / 9.38 | 4.03 / 5.82 |
| validate_smith_foxtrot | small(<1KiB) | 463 | 743 | 8.31 / 13.36 | 6.23 / 10.68 | 5.55 / 9.55 |
| validate_smith_golf | small(<1KiB) | 516 | 796 | 9.55 / 13.89 | 6.75 / 12.07 | 6.70 / 9.34 |
| validate_smith_hotel | small(<1KiB) | 649 | 933 | 9.02 / 13.87 | 6.42 / 9.53 | 6.25 / 7.05 |
| validate_smith_india | small(<1KiB) | 685 | 965 | 8.68 / 11.61 | 7.83 / 9.51 | 6.02 / 8.44 |
| validate_smith_juliet | small(<1KiB) | 903 | 1186 | 10.05 / 16.86 | 7.13 / 12.15 | 6.34 / 9.80 |
| validate_smith_kilo | small(<1KiB) | 571 | 854 | 8.95 / 9.60 | 6.48 / 7.59 | 5.67 / 6.86 |
| validate_smith_lima | medium(1-8KiB) | 1158 | 1441 | 9.59 / 10.86 | 6.78 / 9.47 | 6.11 / 8.02 |
| add42 | small(<1KiB) | 80 | 365 | 10.65 / 12.09 | 6.33 / 8.11 | 5.92 / 8.67 |
| fib | small(<1KiB) | 141 | 494 | 9.13 / 11.97 | 6.36 / 9.77 | 5.82 / 8.59 |
| fib_slow | small(<1KiB) | 125 | 461 | 10.35 / 11.55 | 6.74 / 9.29 | 6.01 / 6.32 |
| import_side_effect | small(<1KiB) | 86 | 377 | 8.42 / 10.52 | 6.00 / 8.09 | 5.62 / 7.33 |
| print42 | medium(1-8KiB) | 7192 | 13276 | 41.79 / 46.03 | 11.40 / 12.79 | 7.16 / 8.02 |
| print_str | medium(1-8KiB) | 1693 | 3564 | 14.61 / 17.66 | 6.70 / 7.41 | 5.28 / 5.92 |
| large_1mib | large(>8KiB) | 1070954 | 1113032 | 893.94 / 1035.85 | 477.85 / 627.13 | 122.45 / 167.95 |

**Overall (p50 of per-module p50):** instrument 9.02 ms, verify 6.42 ms, bound 5.81 ms over 26 modules

| bucket | modules | instrument p50 | verify p50 | bound p50 |
| --- | --- | --- | --- | --- |
| large(>8KiB) | 1 | 893.94 ms | 477.85 ms | 122.45 ms |
| medium(1-8KiB) | 4 | 9.59 ms | 6.78 ms | 5.89 ms |
| small(<1KiB) | 21 | 8.93 ms | 6.33 ms | 5.67 ms |

**Peak RSS** on largest module `large_1mib.wasm` (1070954 B):

- instrument: 78288 KiB
- verify: 124800 KiB
- bound: 57712 KiB

**Long-run stability** on the same module: 40 consecutive instrument runs, first-quarter p50 992.42 ms, last-quarter p50 800.62 ms, drift -19.3%

## 运行时开销（V8，Phase 3）

```
runtime overhead (V8, 1000000 calls, each doing 10 i32.add):
  original: 15.5 ms
  metered:  40.4 ms
  ratio:    2.60x
```
