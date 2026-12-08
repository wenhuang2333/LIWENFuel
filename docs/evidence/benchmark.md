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
| coverage_control | small(<1KiB) | 259 | 775 | 6.55 / 6.79 | 4.08 / 4.29 | 3.62 / 3.91 |
| coverage_memory | small(<1KiB) | 260 | 562 | 5.90 / 6.56 | 4.07 / 4.51 | 3.63 / 3.93 |
| coverage_numeric | medium(1-8KiB) | 1197 | 1491 | 6.63 / 7.89 | 4.70 / 6.32 | 4.07 / 6.03 |
| coverage_table | small(<1KiB) | 148 | 447 | 5.75 / 6.08 | 4.02 / 4.42 | 3.64 / 4.04 |
| global_counter | small(<1KiB) | 68 | 356 | 6.19 / 7.01 | 4.38 / 4.73 | 3.84 / 4.87 |
| memory_hello | small(<1KiB) | 60 | 351 | 6.44 / 6.72 | 4.46 / 4.71 | 4.12 / 4.54 |
| simple_add | small(<1KiB) | 56 | 347 | 6.52 / 7.53 | 4.63 / 5.54 | 4.18 / 4.66 |
| validate_smith_alpha | small(<1KiB) | 154 | 428 | 6.02 / 7.20 | 4.56 / 4.96 | 3.86 / 4.70 |
| validate_smith_bravo | small(<1KiB) | 169 | 447 | 5.65 / 6.20 | 3.93 / 4.15 | 3.56 / 4.25 |
| validate_smith_charlie | small(<1KiB) | 283 | 605 | 6.10 / 6.43 | 4.53 / 5.76 | 4.00 / 7.29 |
| validate_smith_delta | small(<1KiB) | 323 | 603 | 5.71 / 6.11 | 3.98 / 4.78 | 3.51 / 3.90 |
| validate_smith_echo | small(<1KiB) | 166 | 449 | 6.05 / 7.57 | 4.14 / 5.10 | 3.65 / 3.96 |
| validate_smith_foxtrot | small(<1KiB) | 463 | 743 | 6.23 / 7.24 | 3.80 / 4.71 | 3.87 / 4.08 |
| validate_smith_golf | small(<1KiB) | 516 | 796 | 5.81 / 6.30 | 3.91 / 4.29 | 3.42 / 4.25 |
| validate_smith_hotel | small(<1KiB) | 649 | 933 | 6.07 / 10.42 | 4.17 / 4.53 | 3.70 / 3.91 |
| validate_smith_india | small(<1KiB) | 685 | 965 | 6.52 / 8.24 | 4.43 / 5.24 | 3.95 / 4.20 |
| validate_smith_juliet | small(<1KiB) | 903 | 1186 | 6.63 / 7.01 | 4.55 / 6.12 | 3.99 / 4.72 |
| validate_smith_kilo | small(<1KiB) | 571 | 854 | 5.90 / 9.03 | 4.02 / 5.27 | 3.58 / 4.19 |
| validate_smith_lima | medium(1-8KiB) | 1158 | 1441 | 6.52 / 9.52 | 4.27 / 5.19 | 4.16 / 4.96 |
| add42 | small(<1KiB) | 80 | 365 | 5.82 / 6.25 | 3.90 / 4.49 | 3.60 / 4.21 |
| fib | small(<1KiB) | 141 | 494 | 6.02 / 6.49 | 4.16 / 4.57 | 3.61 / 3.86 |
| fib_slow | small(<1KiB) | 125 | 461 | 6.78 / 7.65 | 4.68 / 5.09 | 4.33 / 4.63 |
| import_side_effect | small(<1KiB) | 86 | 377 | 6.65 / 6.91 | 4.51 / 4.67 | 4.03 / 4.95 |
| print42 | medium(1-8KiB) | 7192 | 13276 | 25.13 / 28.42 | 8.19 / 13.09 | 5.04 / 6.10 |
| print_str | medium(1-8KiB) | 1693 | 3564 | 12.46 / 13.02 | 5.33 / 6.21 | 4.37 / 4.78 |
| large_1mib | large(>8KiB) | 1070954 | 1113032 | 688.06 / 699.15 | 399.21 / 419.45 | 106.47 / 112.48 |

**Overall (p50 of per-module p50):** instrument 6.23 ms, verify 4.38 ms, bound 3.87 ms over 26 modules

| bucket | modules | instrument p50 | verify p50 | bound p50 |
| --- | --- | --- | --- | --- |
| large(>8KiB) | 1 | 688.06 ms | 399.21 ms | 106.47 ms |
| medium(1-8KiB) | 4 | 6.63 ms | 4.70 ms | 4.16 ms |
| small(<1KiB) | 21 | 6.07 ms | 4.16 ms | 3.70 ms |

**Peak RSS** on largest module `large_1mib.wasm` (1070954 B):

- instrument: 78304 KiB
- verify: 124816 KiB
- bound: 57760 KiB

**Long-run stability** on the same module: 40 consecutive instrument runs, first-quarter p50 687.38 ms, last-quarter p50 669.14 ms, drift -2.7%

## 运行时开销（V8，Phase 3）

```
runtime overhead (V8, 1000000 calls, each doing 10 i32.add):
  original: 14.1 ms
  metered:  24.7 ms
  ratio:    1.76x
```
