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
| coverage_control | small(<1KiB) | 259 | 775 | 3.74 / 3.80 | 2.32 / 2.44 | 2.07 / 2.27 |
| coverage_memory | small(<1KiB) | 260 | 562 | 3.39 / 3.45 | 2.33 / 2.60 | 2.05 / 2.24 |
| coverage_numeric | medium(1-8KiB) | 1197 | 1491 | 3.56 / 3.63 | 2.38 / 2.48 | 2.05 / 2.11 |
| coverage_table | small(<1KiB) | 148 | 447 | 3.32 / 3.42 | 2.22 / 2.32 | 2.00 / 2.13 |
| global_counter | small(<1KiB) | 68 | 356 | 3.28 / 3.34 | 2.23 / 2.32 | 2.02 / 2.08 |
| memory_hello | small(<1KiB) | 60 | 351 | 3.28 / 3.97 | 2.24 / 2.89 | 2.09 / 3.32 |
| simple_add | small(<1KiB) | 56 | 347 | 3.51 / 4.00 | 2.51 / 2.94 | 2.31 / 2.84 |
| validate_smith_alpha | small(<1KiB) | 154 | 428 | 3.49 / 3.85 | 2.30 / 2.42 | 2.10 / 2.16 |
| validate_smith_bravo | small(<1KiB) | 169 | 447 | 3.25 / 3.64 | 2.18 / 2.43 | 1.97 / 2.21 |
| validate_smith_charlie | small(<1KiB) | 283 | 605 | 3.39 / 3.60 | 2.26 / 2.32 | 2.04 / 2.57 |
| validate_smith_delta | small(<1KiB) | 323 | 603 | 3.19 / 3.30 | 2.20 / 2.33 | 1.92 / 1.98 |
| validate_smith_echo | small(<1KiB) | 166 | 449 | 3.24 / 3.27 | 2.14 / 2.27 | 1.95 / 2.07 |
| validate_smith_foxtrot | small(<1KiB) | 463 | 743 | 3.25 / 3.35 | 2.21 / 2.23 | 1.94 / 2.13 |
| validate_smith_golf | small(<1KiB) | 516 | 796 | 3.24 / 3.42 | 2.15 / 2.22 | 1.92 / 2.09 |
| validate_smith_hotel | small(<1KiB) | 649 | 933 | 3.24 / 3.32 | 2.15 / 2.28 | 1.90 / 2.12 |
| validate_smith_india | small(<1KiB) | 685 | 965 | 3.27 / 3.33 | 2.17 / 2.37 | 1.96 / 2.02 |
| validate_smith_juliet | small(<1KiB) | 903 | 1186 | 3.27 / 3.39 | 2.17 / 2.31 | 1.94 / 2.07 |
| validate_smith_kilo | small(<1KiB) | 571 | 854 | 3.24 / 3.33 | 2.19 / 2.24 | 1.91 / 1.97 |
| validate_smith_lima | medium(1-8KiB) | 1158 | 1441 | 3.31 / 3.49 | 2.19 / 2.30 | 1.89 / 2.02 |
| add42 | small(<1KiB) | 80 | 365 | 3.21 / 3.33 | 2.27 / 2.31 | 2.02 / 2.10 |
| fib | small(<1KiB) | 141 | 494 | 3.37 / 3.45 | 2.24 / 2.34 | 2.01 / 2.08 |
| fib_slow | small(<1KiB) | 125 | 461 | 3.36 / 3.45 | 2.22 / 2.31 | 2.03 / 2.11 |
| import_side_effect | small(<1KiB) | 86 | 377 | 3.27 / 3.39 | 2.23 / 2.31 | 2.02 / 2.14 |
| print42 | medium(1-8KiB) | 7192 | 13276 | 14.20 / 14.30 | 4.06 / 4.13 | 2.51 / 2.57 |
| print_str | medium(1-8KiB) | 1693 | 3564 | 6.17 / 6.26 | 2.72 / 2.92 | 2.15 / 2.19 |
| large_1mib | large(>8KiB) | 1070954 | 1113032 | 413.35 / 439.93 | 240.71 / 269.08 | 63.73 / 68.56 |

**Overall (p50 of per-module p50):** instrument 3.31 ms, verify 2.23 ms, bound 2.02 ms over 26 modules

| bucket | modules | instrument p50 | verify p50 | bound p50 |
| --- | --- | --- | --- | --- |
| large(>8KiB) | 1 | 413.35 ms | 240.71 ms | 63.73 ms |
| medium(1-8KiB) | 4 | 3.56 ms | 2.38 ms | 2.05 ms |
| small(<1KiB) | 21 | 3.27 ms | 2.22 ms | 2.01 ms |

**Peak RSS** on largest module `large_1mib.wasm` (1070954 B):

- instrument: 78352 KiB
- verify: 124768 KiB
- bound: 57744 KiB

**Long-run stability** on the same module: 40 consecutive instrument runs, first-quarter p50 413.69 ms, last-quarter p50 456.14 ms, drift +10.3%

## 运行时开销（V8，Phase 3）

```
runtime overhead (V8, 1000000 calls, each doing 10 i32.add):
  original: 6.1 ms
  metered:  16.7 ms
  ratio:    2.73x
```
