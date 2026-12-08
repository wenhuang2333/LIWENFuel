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
| coverage_control | small(<1KiB) | 259 | 775 | 6.68 / 7.54 | 4.48 / 9.31 | 3.95 / 5.99 |
| coverage_memory | small(<1KiB) | 260 | 562 | 5.89 / 6.31 | 3.73 / 4.41 | 3.67 / 4.22 |
| coverage_numeric | medium(1-8KiB) | 1197 | 1491 | 6.24 / 6.98 | 4.02 / 4.84 | 4.04 / 4.89 |
| coverage_table | small(<1KiB) | 148 | 447 | 6.50 / 9.71 | 4.70 / 5.12 | 3.94 / 4.24 |
| global_counter | small(<1KiB) | 68 | 356 | 6.62 / 7.72 | 3.82 / 5.40 | 4.25 / 4.87 |
| memory_hello | small(<1KiB) | 60 | 351 | 6.55 / 8.93 | 4.09 / 7.12 | 4.27 / 4.70 |
| simple_add | small(<1KiB) | 56 | 347 | 6.60 / 7.07 | 4.09 / 4.70 | 3.87 / 4.62 |
| validate_smith_alpha | small(<1KiB) | 154 | 428 | 6.71 / 10.34 | 4.25 / 4.91 | 4.04 / 4.53 |
| validate_smith_bravo | small(<1KiB) | 169 | 447 | 6.33 / 6.64 | 3.83 / 4.39 | 3.91 / 4.50 |
| validate_smith_charlie | small(<1KiB) | 283 | 605 | 6.73 / 7.11 | 4.10 / 4.99 | 3.61 / 4.47 |
| validate_smith_delta | small(<1KiB) | 323 | 603 | 6.26 / 7.07 | 4.16 / 4.76 | 3.66 / 4.48 |
| validate_smith_echo | small(<1KiB) | 166 | 449 | 6.54 / 7.06 | 3.77 / 4.64 | 3.99 / 6.59 |
| validate_smith_foxtrot | small(<1KiB) | 463 | 743 | 6.48 / 6.93 | 3.97 / 8.49 | 3.98 / 4.19 |
| validate_smith_golf | small(<1KiB) | 516 | 796 | 6.27 / 8.00 | 3.89 / 4.86 | 3.91 / 4.81 |
| validate_smith_hotel | small(<1KiB) | 649 | 933 | 6.67 / 8.64 | 4.38 / 4.82 | 3.84 / 5.85 |
| validate_smith_india | small(<1KiB) | 685 | 965 | 6.82 / 8.72 | 3.83 / 4.62 | 3.47 / 4.24 |
| validate_smith_juliet | small(<1KiB) | 903 | 1186 | 6.03 / 14.38 | 4.42 / 4.67 | 3.85 / 4.51 |
| validate_smith_kilo | small(<1KiB) | 571 | 854 | 6.53 / 7.07 | 4.23 / 4.61 | 3.81 / 4.16 |
| validate_smith_lima | medium(1-8KiB) | 1158 | 1441 | 6.79 / 8.63 | 4.37 / 5.60 | 3.79 / 4.43 |
| add42 | small(<1KiB) | 80 | 365 | 6.52 / 8.95 | 3.69 / 5.77 | 3.98 / 4.28 |
| fib | small(<1KiB) | 141 | 494 | 6.23 / 7.34 | 3.79 / 4.90 | 4.29 / 10.29 |
| fib_slow | small(<1KiB) | 125 | 461 | 6.49 / 7.36 | 3.67 / 4.61 | 4.09 / 4.41 |
| import_side_effect | small(<1KiB) | 86 | 377 | 6.50 / 6.88 | 3.59 / 4.87 | 4.10 / 4.35 |
| print42 | medium(1-8KiB) | 7192 | 13276 | 26.81 / 27.90 | 7.06 / 10.17 | 5.29 / 6.14 |
| print_str | medium(1-8KiB) | 1693 | 3564 | 13.36 / 14.56 | 5.55 / 5.81 | 4.68 / 6.77 |
| large_1mib | large(>8KiB) | 1070954 | 1113032 | 750.99 / 767.01 | 432.25 / 451.56 | 117.62 / 121.03 |

**Overall (p50 of per-module p50):** instrument 6.54 ms, verify 4.09 ms, bound 3.98 ms over 26 modules

| bucket | modules | instrument p50 | verify p50 | bound p50 |
| --- | --- | --- | --- | --- |
| large(>8KiB) | 1 | 750.99 ms | 432.25 ms | 117.62 ms |
| medium(1-8KiB) | 4 | 6.79 ms | 4.37 ms | 4.04 ms |
| small(<1KiB) | 21 | 6.52 ms | 3.97 ms | 3.94 ms |

**Peak RSS** on largest module `large_1mib.wasm` (1070954 B):

- instrument: 78256 KiB
- verify: 124736 KiB
- bound: 57712 KiB

**Long-run stability** on the same module: 40 consecutive instrument runs, first-quarter p50 746.27 ms, last-quarter p50 807.99 ms, drift +8.3%

## 运行时开销（V8，Phase 3）

```
runtime overhead (V8, 1000000 calls, each doing 10 i32.add):
  original: 15.0 ms
  metered:  40.7 ms
  ratio:    2.72x
```
