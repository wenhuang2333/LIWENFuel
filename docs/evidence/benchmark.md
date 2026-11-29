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
| coverage_control | small(<1KiB) | 259 | 775 | 3.75 / 4.21 | 2.49 / 2.72 | 2.14 / 2.30 |
| coverage_memory | small(<1KiB) | 260 | 562 | 3.58 / 3.87 | 2.32 / 2.51 | 2.02 / 2.20 |
| coverage_numeric | medium(1-8KiB) | 1197 | 1491 | 3.57 / 3.96 | 2.59 / 2.71 | 2.09 / 2.18 |
| coverage_reference | small(<1KiB) | 128 | 456 | 3.32 / 3.55 | 2.28 / 2.50 | 2.06 / 2.16 |
| coverage_table | small(<1KiB) | 148 | 447 | 3.54 / 3.89 | 2.33 / 2.64 | 2.01 / 2.17 |
| global_counter | small(<1KiB) | 68 | 356 | 3.34 / 3.52 | 2.31 / 2.50 | 2.07 / 2.23 |
| memory_hello | small(<1KiB) | 60 | 351 | 3.19 / 3.42 | 2.30 / 2.52 | 2.08 / 2.14 |
| simple_add | small(<1KiB) | 56 | 347 | 3.23 / 3.39 | 2.21 / 2.36 | 2.05 / 2.29 |
| validate_smith_alpha | small(<1KiB) | 154 | 428 | 3.24 / 3.39 | 2.29 / 2.61 | 2.01 / 2.20 |
| validate_smith_bravo | small(<1KiB) | 169 | 447 | 3.22 / 3.31 | 2.15 / 2.39 | 1.96 / 2.08 |
| validate_smith_charlie | small(<1KiB) | 283 | 605 | 3.30 / 3.39 | 2.30 / 2.50 | 2.04 / 2.51 |
| validate_smith_delta | small(<1KiB) | 323 | 603 | 3.16 / 3.44 | 2.20 / 2.23 | 1.93 / 2.18 |
| validate_smith_echo | small(<1KiB) | 166 | 449 | 3.16 / 3.39 | 2.18 / 2.29 | 1.95 / 2.00 |
| validate_smith_foxtrot | small(<1KiB) | 463 | 743 | 3.20 / 3.62 | 2.16 / 2.61 | 1.96 / 2.27 |
| validate_smith_golf | small(<1KiB) | 516 | 796 | 3.29 / 3.43 | 2.27 / 2.60 | 2.05 / 2.13 |
| validate_smith_hotel | small(<1KiB) | 649 | 933 | 3.21 / 3.63 | 2.20 / 2.50 | 1.92 / 2.11 |
| validate_smith_india | small(<1KiB) | 685 | 965 | 3.15 / 3.39 | 2.17 / 2.27 | 1.90 / 2.04 |
| validate_smith_juliet | small(<1KiB) | 903 | 1186 | 3.28 / 3.73 | 2.18 / 2.78 | 1.97 / 2.25 |
| validate_smith_kilo | small(<1KiB) | 571 | 854 | 3.19 / 3.57 | 2.24 / 2.43 | 2.03 / 2.10 |
| validate_smith_lima | medium(1-8KiB) | 1158 | 1441 | 3.37 / 3.42 | 2.30 / 2.71 | 1.96 / 2.18 |
| add42 | small(<1KiB) | 80 | 365 | 3.26 / 3.69 | 2.33 / 2.47 | 2.04 / 2.13 |
| fib | small(<1KiB) | 141 | 494 | 3.34 / 3.52 | 2.27 / 2.50 | 2.03 / 2.21 |
| fib_slow | small(<1KiB) | 125 | 461 | 3.35 / 3.69 | 2.27 / 2.62 | 2.02 / 2.24 |
| import_side_effect | small(<1KiB) | 86 | 377 | 3.25 / 3.45 | 2.27 / 2.56 | 2.05 / 2.19 |
| print42 | medium(1-8KiB) | 7192 | 13276 | 14.71 / 14.96 | 4.19 / 4.69 | 2.50 / 2.86 |
| print_str | medium(1-8KiB) | 1693 | 3564 | 6.33 / 6.59 | 2.81 / 3.19 | 2.19 / 2.31 |
| large_1mib | large(>8KiB) | 1070954 | 1113032 | 413.64 / 420.46 | 238.54 / 240.35 | 62.62 / 63.38 |

**Overall (p50 of per-module p50):** instrument 3.29 ms, verify 2.28 ms, bound 2.03 ms over 27 modules

| bucket | modules | instrument p50 | verify p50 | bound p50 |
| --- | --- | --- | --- | --- |
| large(>8KiB) | 1 | 413.64 ms | 238.54 ms | 62.62 ms |
| medium(1-8KiB) | 4 | 3.57 ms | 2.59 ms | 2.09 ms |
| small(<1KiB) | 22 | 3.26 ms | 2.27 ms | 2.03 ms |

**Peak RSS** on largest module `large_1mib.wasm` (1070954 B):

- instrument: 76528 KiB
- verify: 123936 KiB
- bound: 56960 KiB

**Long-run stability** on the same module: 40 consecutive instrument runs, first-quarter p50 415.47 ms, last-quarter p50 413.96 ms, drift -0.4%

## 运行时开销（V8，Phase 3）

```
runtime overhead (V8, 1000000 calls, each doing 10 i32.add):
  original: 5.9 ms
  metered:  16.7 ms
  ratio:    2.85x
```
