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
| coverage_control | small(<1KiB) | 259 | 775 | 3.58 / 3.72 | 2.27 / 2.38 | 1.99 / 2.07 |
| coverage_memory | small(<1KiB) | 260 | 562 | 3.46 / 3.53 | 2.19 / 2.26 | 1.98 / 2.05 |
| coverage_numeric | medium(1-8KiB) | 1197 | 1491 | 3.39 / 3.56 | 2.37 / 2.51 | 2.03 / 2.23 |
| coverage_reference | small(<1KiB) | 128 | 456 | 3.31 / 3.68 | 2.32 / 2.65 | 2.10 / 2.33 |
| coverage_table | small(<1KiB) | 148 | 447 | 3.47 / 4.00 | 2.21 / 2.40 | 2.01 / 2.20 |
| global_counter | small(<1KiB) | 68 | 356 | 3.11 / 3.20 | 2.17 / 2.24 | 1.95 / 2.07 |
| memory_hello | small(<1KiB) | 60 | 351 | 3.12 / 3.23 | 2.13 / 2.23 | 1.94 / 2.10 |
| simple_add | small(<1KiB) | 56 | 347 | 3.10 / 3.23 | 2.12 / 2.16 | 1.92 / 2.00 |
| validate_smith_alpha | small(<1KiB) | 154 | 428 | 3.15 / 3.19 | 2.14 / 2.19 | 1.97 / 2.00 |
| validate_smith_bravo | small(<1KiB) | 169 | 447 | 3.01 / 3.09 | 2.11 / 2.14 | 1.85 / 2.00 |
| validate_smith_charlie | small(<1KiB) | 283 | 605 | 3.23 / 3.37 | 2.21 / 2.34 | 1.95 / 2.02 |
| validate_smith_delta | small(<1KiB) | 323 | 603 | 2.99 / 3.03 | 2.07 / 2.14 | 1.85 / 1.95 |
| validate_smith_echo | small(<1KiB) | 166 | 449 | 3.05 / 3.15 | 2.08 / 2.14 | 1.87 / 2.02 |
| validate_smith_foxtrot | small(<1KiB) | 463 | 743 | 3.03 / 3.08 | 2.08 / 2.17 | 1.85 / 1.91 |
| validate_smith_golf | small(<1KiB) | 516 | 796 | 3.08 / 3.15 | 2.07 / 2.15 | 1.86 / 1.94 |
| validate_smith_hotel | small(<1KiB) | 649 | 933 | 3.15 / 3.27 | 2.13 / 2.23 | 1.92 / 2.04 |
| validate_smith_india | small(<1KiB) | 685 | 965 | 3.04 / 3.21 | 2.10 / 2.19 | 1.88 / 2.02 |
| validate_smith_juliet | small(<1KiB) | 903 | 1186 | 3.10 / 3.18 | 2.09 / 2.20 | 1.89 / 1.92 |
| validate_smith_kilo | small(<1KiB) | 571 | 854 | 3.11 / 3.38 | 2.14 / 2.41 | 1.93 / 2.04 |
| validate_smith_lima | medium(1-8KiB) | 1158 | 1441 | 3.16 / 3.46 | 2.14 / 2.34 | 1.88 / 1.95 |
| add42 | small(<1KiB) | 80 | 365 | 3.07 / 3.23 | 2.14 / 2.21 | 1.97 / 2.13 |
| fib | small(<1KiB) | 141 | 494 | 3.24 / 3.36 | 2.18 / 2.39 | 2.03 / 2.14 |
| fib_slow | small(<1KiB) | 125 | 461 | 3.21 / 3.25 | 2.17 / 2.23 | 1.96 / 2.05 |
| import_side_effect | small(<1KiB) | 86 | 377 | 3.13 / 3.20 | 2.17 / 2.28 | 1.95 / 1.99 |
| print42 | medium(1-8KiB) | 7192 | 13276 | 14.50 / 14.82 | 3.96 / 4.39 | 2.41 / 2.84 |
| print_str | medium(1-8KiB) | 1693 | 3564 | 6.13 / 6.19 | 2.70 / 2.80 | 2.13 / 2.22 |
| large_1mib | large(>8KiB) | 1070954 | 1113032 | 409.20 / 413.80 | 235.81 / 238.14 | 61.87 / 62.32 |

**Overall (p50 of per-module p50):** instrument 3.15 ms, verify 2.14 ms, bound 1.95 ms over 27 modules

| bucket | modules | instrument p50 | verify p50 | bound p50 |
| --- | --- | --- | --- | --- |
| large(>8KiB) | 1 | 409.20 ms | 235.81 ms | 61.87 ms |
| medium(1-8KiB) | 4 | 3.39 ms | 2.37 ms | 2.03 ms |
| small(<1KiB) | 22 | 3.12 ms | 2.14 ms | 1.95 ms |

**Peak RSS** on largest module `large_1mib.wasm` (1070954 B):

- instrument: 76544 KiB
- verify: 123936 KiB
- bound: 56960 KiB

**Long-run stability** on the same module: 40 consecutive instrument runs, first-quarter p50 411.70 ms, last-quarter p50 409.21 ms, drift -0.6%

## 运行时开销（V8，Phase 3）

```
runtime overhead (V8, 1000000 calls, each doing 10 i32.add):
  original: 5.9 ms
  metered:  16.3 ms
  ratio:    2.76x
```
