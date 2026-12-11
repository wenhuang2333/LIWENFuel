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
| coverage_control | small(<1KiB) | 259 | 775 | 3.79 / 3.89 | 2.33 / 2.38 | 2.14 / 2.25 |
| coverage_memory | small(<1KiB) | 260 | 562 | 3.34 / 3.45 | 2.33 / 2.39 | 2.08 / 2.12 |
| coverage_numeric | medium(1-8KiB) | 1197 | 1491 | 3.55 / 3.57 | 2.45 / 2.57 | 2.11 / 2.18 |
| coverage_table | small(<1KiB) | 148 | 447 | 3.41 / 3.60 | 2.44 / 2.78 | 2.29 / 2.54 |
| global_counter | small(<1KiB) | 68 | 356 | 3.61 / 3.78 | 2.50 / 2.62 | 2.27 / 2.39 |
| memory_hello | small(<1KiB) | 60 | 351 | 3.32 / 3.43 | 2.28 / 2.37 | 2.14 / 2.18 |
| simple_add | small(<1KiB) | 56 | 347 | 3.29 / 3.41 | 2.23 / 2.28 | 2.07 / 2.31 |
| validate_smith_alpha | small(<1KiB) | 154 | 428 | 3.27 / 3.37 | 2.27 / 2.37 | 2.02 / 2.07 |
| validate_smith_bravo | small(<1KiB) | 169 | 447 | 3.20 / 3.29 | 2.16 / 2.52 | 1.94 / 2.03 |
| validate_smith_charlie | small(<1KiB) | 283 | 605 | 3.36 / 3.41 | 2.26 / 2.34 | 2.04 / 2.21 |
| validate_smith_delta | small(<1KiB) | 323 | 603 | 3.27 / 3.42 | 2.18 / 2.26 | 2.00 / 2.08 |
| validate_smith_echo | small(<1KiB) | 166 | 449 | 3.24 / 3.41 | 2.17 / 2.23 | 1.98 / 2.10 |
| validate_smith_foxtrot | small(<1KiB) | 463 | 743 | 3.22 / 3.31 | 2.17 / 2.22 | 1.95 / 2.14 |
| validate_smith_golf | small(<1KiB) | 516 | 796 | 3.27 / 3.35 | 2.19 / 2.31 | 1.94 / 2.06 |
| validate_smith_hotel | small(<1KiB) | 649 | 933 | 3.28 / 3.31 | 2.20 / 2.24 | 1.96 / 1.99 |
| validate_smith_india | small(<1KiB) | 685 | 965 | 3.28 / 3.32 | 2.20 / 2.26 | 1.94 / 2.01 |
| validate_smith_juliet | small(<1KiB) | 903 | 1186 | 3.30 / 3.40 | 2.21 / 2.51 | 1.95 / 2.06 |
| validate_smith_kilo | small(<1KiB) | 571 | 854 | 3.25 / 3.32 | 2.20 / 2.25 | 1.96 / 1.98 |
| validate_smith_lima | medium(1-8KiB) | 1158 | 1441 | 3.30 / 3.35 | 2.20 / 2.42 | 1.96 / 2.00 |
| add42 | small(<1KiB) | 80 | 365 | 3.33 / 3.43 | 2.24 / 2.32 | 2.03 / 2.09 |
| fib | small(<1KiB) | 141 | 494 | 3.40 / 3.56 | 2.29 / 2.39 | 2.09 / 2.24 |
| fib_slow | small(<1KiB) | 125 | 461 | 3.40 / 3.51 | 2.24 / 2.35 | 2.09 / 2.15 |
| import_side_effect | small(<1KiB) | 86 | 377 | 3.33 / 3.50 | 2.24 / 2.42 | 2.03 / 2.15 |
| print42 | medium(1-8KiB) | 7192 | 13276 | 14.20 / 14.32 | 4.04 / 4.12 | 2.49 / 2.54 |
| print_str | medium(1-8KiB) | 1693 | 3564 | 6.22 / 6.92 | 2.71 / 2.79 | 2.18 / 2.29 |
| large_1mib | large(>8KiB) | 1070954 | 1113032 | 413.43 / 417.21 | 241.15 / 244.72 | 63.78 / 64.62 |

**Overall (p50 of per-module p50):** instrument 3.33 ms, verify 2.24 ms, bound 2.04 ms over 26 modules

| bucket | modules | instrument p50 | verify p50 | bound p50 |
| --- | --- | --- | --- | --- |
| large(>8KiB) | 1 | 413.43 ms | 241.15 ms | 63.78 ms |
| medium(1-8KiB) | 4 | 3.55 ms | 2.45 ms | 2.11 ms |
| small(<1KiB) | 21 | 3.30 ms | 2.24 ms | 2.03 ms |

**Peak RSS** on largest module `large_1mib.wasm` (1070954 B):

- instrument: 78432 KiB
- verify: 124864 KiB
- bound: 57824 KiB

**Long-run stability** on the same module: 40 consecutive instrument runs, first-quarter p50 414.70 ms, last-quarter p50 411.96 ms, drift -0.7%

## 运行时开销（V8，Phase 3）

```
runtime overhead (V8, 1000000 calls, each doing 10 i32.add):
  original: 6.1 ms
  metered:  18.7 ms
  ratio:    3.06x
```
