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
| coverage_control | small(<1KiB) | 259 | 775 | 3.77 / 3.95 | 2.40 / 2.45 | 2.14 / 2.31 |
| coverage_memory | small(<1KiB) | 260 | 562 | 3.36 / 3.48 | 2.32 / 2.39 | 2.11 / 2.20 |
| coverage_numeric | medium(1-8KiB) | 1197 | 1491 | 3.58 / 3.70 | 2.47 / 2.61 | 2.16 / 2.22 |
| coverage_table | small(<1KiB) | 148 | 447 | 3.33 / 3.37 | 2.30 / 2.38 | 2.10 / 2.20 |
| global_counter | small(<1KiB) | 68 | 356 | 3.30 / 3.35 | 2.29 / 2.33 | 2.11 / 2.15 |
| memory_hello | small(<1KiB) | 60 | 351 | 3.31 / 3.41 | 2.28 / 2.35 | 2.10 / 2.22 |
| simple_add | small(<1KiB) | 56 | 347 | 3.32 / 3.43 | 2.31 / 2.39 | 2.16 / 2.22 |
| validate_smith_alpha | small(<1KiB) | 154 | 428 | 3.28 / 3.44 | 2.29 / 2.36 | 2.09 / 2.13 |
| validate_smith_bravo | small(<1KiB) | 169 | 447 | 3.21 / 3.46 | 2.22 / 2.36 | 2.01 / 2.11 |
| validate_smith_charlie | small(<1KiB) | 283 | 605 | 3.40 / 3.50 | 2.33 / 2.53 | 2.10 / 2.13 |
| validate_smith_delta | small(<1KiB) | 323 | 603 | 3.23 / 3.33 | 2.22 / 2.25 | 2.00 / 2.03 |
| validate_smith_echo | small(<1KiB) | 166 | 449 | 3.24 / 3.30 | 2.19 / 2.28 | 2.00 / 2.04 |
| validate_smith_foxtrot | small(<1KiB) | 463 | 743 | 3.22 / 3.30 | 2.19 / 2.29 | 1.92 / 1.99 |
| validate_smith_golf | small(<1KiB) | 516 | 796 | 3.23 / 3.28 | 2.19 / 2.25 | 1.93 / 2.00 |
| validate_smith_hotel | small(<1KiB) | 649 | 933 | 3.26 / 3.31 | 2.16 / 2.20 | 1.95 / 2.00 |
| validate_smith_india | small(<1KiB) | 685 | 965 | 3.29 / 6.07 | 2.23 / 2.36 | 1.96 / 2.13 |
| validate_smith_juliet | small(<1KiB) | 903 | 1186 | 3.41 / 3.56 | 2.26 / 2.45 | 2.04 / 2.07 |
| validate_smith_kilo | small(<1KiB) | 571 | 854 | 3.37 / 5.28 | 2.31 / 2.40 | 2.05 / 2.20 |
| validate_smith_lima | medium(1-8KiB) | 1158 | 1441 | 3.43 / 3.49 | 2.31 / 2.37 | 2.02 / 2.08 |
| add42 | small(<1KiB) | 80 | 365 | 3.41 / 3.53 | 2.31 / 2.51 | 2.10 / 2.37 |
| fib | small(<1KiB) | 141 | 494 | 3.45 / 3.57 | 2.33 / 2.40 | 2.08 / 2.13 |
| fib_slow | small(<1KiB) | 125 | 461 | 3.51 / 3.64 | 2.31 / 2.44 | 2.15 / 2.21 |
| import_side_effect | small(<1KiB) | 86 | 377 | 3.42 / 3.54 | 2.34 / 2.47 | 2.14 / 2.22 |
| print42 | medium(1-8KiB) | 7192 | 13276 | 14.74 / 34.74 | 4.19 / 4.50 | 2.55 / 2.76 |
| print_str | medium(1-8KiB) | 1693 | 3564 | 6.67 / 8.60 | 2.95 / 2.99 | 2.34 / 2.40 |
| large_1mib | large(>8KiB) | 1070954 | 1113032 | 428.36 / 443.98 | 251.63 / 323.04 | 67.73 / 99.95 |

**Overall (p50 of per-module p50):** instrument 3.37 ms, verify 2.31 ms, bound 2.10 ms over 26 modules

| bucket | modules | instrument p50 | verify p50 | bound p50 |
| --- | --- | --- | --- | --- |
| large(>8KiB) | 1 | 428.36 ms | 251.63 ms | 67.73 ms |
| medium(1-8KiB) | 4 | 3.58 ms | 2.47 ms | 2.16 ms |
| small(<1KiB) | 21 | 3.32 ms | 2.29 ms | 2.09 ms |

**Peak RSS** on largest module `large_1mib.wasm` (1070954 B):

- instrument: 78416 KiB
- verify: 124880 KiB
- bound: 57824 KiB

**Long-run stability** on the same module: 40 consecutive instrument runs, first-quarter p50 669.31 ms, last-quarter p50 413.97 ms, drift -38.1%

## 运行时开销（V8，Phase 3）

```
runtime overhead (V8, 1000000 calls, each doing 10 i32.add):
  original: 6.3 ms
  metered:  17.0 ms
  ratio:    2.69x
```
