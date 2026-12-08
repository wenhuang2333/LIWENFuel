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
| coverage_control | small(<1KiB) | 259 | 775 | 6.89 / 7.59 | 4.17 / 4.56 | 3.64 / 4.00 |
| coverage_memory | small(<1KiB) | 260 | 562 | 6.64 / 14.73 | 4.64 / 4.94 | 4.13 / 5.78 |
| coverage_numeric | medium(1-8KiB) | 1197 | 1491 | 7.17 / 13.05 | 4.87 / 5.24 | 4.28 / 4.51 |
| coverage_table | small(<1KiB) | 148 | 447 | 6.55 / 7.23 | 4.57 / 4.83 | 4.14 / 4.72 |
| global_counter | small(<1KiB) | 68 | 356 | 6.34 / 11.42 | 4.62 / 5.28 | 4.19 / 4.40 |
| memory_hello | small(<1KiB) | 60 | 351 | 6.47 / 7.27 | 4.56 / 5.04 | 4.07 / 4.22 |
| simple_add | small(<1KiB) | 56 | 347 | 6.42 / 11.25 | 4.59 / 5.62 | 4.29 / 4.45 |
| validate_smith_alpha | small(<1KiB) | 154 | 428 | 6.03 / 6.36 | 4.12 / 4.89 | 3.67 / 5.83 |
| validate_smith_bravo | small(<1KiB) | 169 | 447 | 6.06 / 6.58 | 4.50 / 8.27 | 3.73 / 3.93 |
| validate_smith_charlie | small(<1KiB) | 283 | 605 | 6.55 / 14.01 | 4.59 / 5.45 | 3.85 / 4.46 |
| validate_smith_delta | small(<1KiB) | 323 | 603 | 6.15 / 7.27 | 4.12 / 4.90 | 3.57 / 4.61 |
| validate_smith_echo | small(<1KiB) | 166 | 449 | 5.72 / 6.13 | 3.91 / 4.66 | 3.61 / 4.17 |
| validate_smith_foxtrot | small(<1KiB) | 463 | 743 | 6.23 / 6.72 | 4.47 / 4.80 | 3.91 / 4.22 |
| validate_smith_golf | small(<1KiB) | 516 | 796 | 5.99 / 6.70 | 3.98 / 4.56 | 3.45 / 4.59 |
| validate_smith_hotel | small(<1KiB) | 649 | 933 | 6.38 / 10.61 | 4.49 / 8.15 | 3.79 / 6.46 |
| validate_smith_india | small(<1KiB) | 685 | 965 | 6.60 / 6.83 | 4.64 / 4.74 | 3.97 / 4.20 |
| validate_smith_juliet | small(<1KiB) | 903 | 1186 | 6.53 / 6.69 | 4.53 / 4.98 | 4.00 / 4.23 |
| validate_smith_kilo | small(<1KiB) | 571 | 854 | 6.44 / 7.00 | 4.42 / 5.44 | 3.94 / 4.51 |
| validate_smith_lima | medium(1-8KiB) | 1158 | 1441 | 6.34 / 6.85 | 4.19 / 5.45 | 3.74 / 4.26 |
| add42 | small(<1KiB) | 80 | 365 | 6.57 / 7.51 | 4.68 / 6.70 | 4.24 / 5.27 |
| fib | small(<1KiB) | 141 | 494 | 6.06 / 6.90 | 4.04 / 4.54 | 3.70 / 3.94 |
| fib_slow | small(<1KiB) | 125 | 461 | 6.63 / 7.66 | 4.46 / 5.35 | 4.12 / 7.65 |
| import_side_effect | small(<1KiB) | 86 | 377 | 6.61 / 11.12 | 4.63 / 5.03 | 4.29 / 4.51 |
| print42 | medium(1-8KiB) | 7192 | 13276 | 24.76 / 26.02 | 8.27 / 16.16 | 5.09 / 5.28 |
| print_str | medium(1-8KiB) | 1693 | 3564 | 12.39 / 12.63 | 5.43 / 6.07 | 4.40 / 4.74 |
| large_1mib | large(>8KiB) | 1070954 | 1113032 | 693.91 / 709.89 | 399.16 / 408.20 | 105.36 / 109.55 |

**Overall (p50 of per-module p50):** instrument 6.53 ms, verify 4.56 ms, bound 4.00 ms over 26 modules

| bucket | modules | instrument p50 | verify p50 | bound p50 |
| --- | --- | --- | --- | --- |
| large(>8KiB) | 1 | 693.91 ms | 399.16 ms | 105.36 ms |
| medium(1-8KiB) | 4 | 7.17 ms | 4.87 ms | 4.28 ms |
| small(<1KiB) | 21 | 6.44 ms | 4.50 ms | 3.94 ms |

**Peak RSS** on largest module `large_1mib.wasm` (1070954 B):

- instrument: 78272 KiB
- verify: 124784 KiB
- bound: 57712 KiB

**Long-run stability** on the same module: 40 consecutive instrument runs, first-quarter p50 699.35 ms, last-quarter p50 668.79 ms, drift -4.4%

## 运行时开销（V8，Phase 3）

```
runtime overhead (V8, 1000000 calls, each doing 10 i32.add):
  original: 14.1 ms
  metered:  28.3 ms
  ratio:    2.01x
```
