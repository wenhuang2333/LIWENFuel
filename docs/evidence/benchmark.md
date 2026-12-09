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
| coverage_control | small(<1KiB) | 259 | 775 | 3.65 / 3.75 | 2.29 / 2.41 | 2.06 / 2.18 |
| coverage_memory | small(<1KiB) | 260 | 562 | 3.34 / 3.50 | 2.26 / 2.32 | 2.00 / 2.06 |
| coverage_numeric | medium(1-8KiB) | 1197 | 1491 | 3.50 / 3.56 | 2.38 / 2.44 | 2.05 / 2.09 |
| coverage_table | small(<1KiB) | 148 | 447 | 3.23 / 3.35 | 2.19 / 2.27 | 2.00 / 2.07 |
| global_counter | small(<1KiB) | 68 | 356 | 3.24 / 3.37 | 2.18 / 2.28 | 1.98 / 2.12 |
| memory_hello | small(<1KiB) | 60 | 351 | 3.20 / 3.26 | 2.15 / 2.18 | 1.98 / 2.26 |
| simple_add | small(<1KiB) | 56 | 347 | 3.19 / 3.30 | 2.20 / 2.26 | 2.00 / 2.03 |
| validate_smith_alpha | small(<1KiB) | 154 | 428 | 3.20 / 3.34 | 2.17 / 2.27 | 1.98 / 2.17 |
| validate_smith_bravo | small(<1KiB) | 169 | 447 | 3.14 / 3.17 | 2.09 / 2.21 | 1.89 / 1.91 |
| validate_smith_charlie | small(<1KiB) | 283 | 605 | 3.24 / 3.34 | 2.20 / 2.25 | 1.99 / 2.04 |
| validate_smith_delta | small(<1KiB) | 323 | 603 | 3.14 / 3.21 | 2.13 / 2.32 | 1.89 / 1.93 |
| validate_smith_echo | small(<1KiB) | 166 | 449 | 3.12 / 3.23 | 2.12 / 2.17 | 1.92 / 2.06 |
| validate_smith_foxtrot | small(<1KiB) | 463 | 743 | 3.15 / 3.25 | 2.10 / 2.20 | 1.87 / 2.02 |
| validate_smith_golf | small(<1KiB) | 516 | 796 | 3.20 / 3.23 | 2.16 / 2.25 | 1.89 / 1.92 |
| validate_smith_hotel | small(<1KiB) | 649 | 933 | 3.20 / 3.34 | 2.15 / 2.25 | 1.88 / 2.04 |
| validate_smith_india | small(<1KiB) | 685 | 965 | 3.21 / 3.29 | 2.16 / 2.28 | 1.89 / 2.01 |
| validate_smith_juliet | small(<1KiB) | 903 | 1186 | 3.23 / 3.29 | 2.14 / 2.42 | 1.87 / 1.94 |
| validate_smith_kilo | small(<1KiB) | 571 | 854 | 3.22 / 3.32 | 2.13 / 2.18 | 1.90 / 1.92 |
| validate_smith_lima | medium(1-8KiB) | 1158 | 1441 | 3.26 / 3.45 | 2.15 / 2.20 | 1.95 / 2.02 |
| add42 | small(<1KiB) | 80 | 365 | 3.23 / 3.30 | 2.18 / 2.25 | 1.97 / 2.13 |
| fib | small(<1KiB) | 141 | 494 | 3.31 / 3.38 | 2.21 / 2.23 | 2.01 / 2.14 |
| fib_slow | small(<1KiB) | 125 | 461 | 3.34 / 3.45 | 2.21 / 2.28 | 2.00 / 2.15 |
| import_side_effect | small(<1KiB) | 86 | 377 | 3.22 / 3.30 | 2.17 / 2.22 | 1.97 / 2.09 |
| print42 | medium(1-8KiB) | 7192 | 13276 | 13.90 / 14.10 | 3.96 / 4.06 | 2.41 / 2.48 |
| print_str | medium(1-8KiB) | 1693 | 3564 | 6.07 / 6.14 | 2.67 / 2.77 | 2.09 / 2.13 |
| large_1mib | large(>8KiB) | 1070954 | 1113032 | 411.77 / 418.36 | 240.87 / 242.52 | 63.93 / 64.63 |

**Overall (p50 of per-module p50):** instrument 3.23 ms, verify 2.18 ms, bound 1.98 ms over 26 modules

| bucket | modules | instrument p50 | verify p50 | bound p50 |
| --- | --- | --- | --- | --- |
| large(>8KiB) | 1 | 411.77 ms | 240.87 ms | 63.93 ms |
| medium(1-8KiB) | 4 | 3.50 ms | 2.38 ms | 2.05 ms |
| small(<1KiB) | 21 | 3.22 ms | 2.17 ms | 1.97 ms |

**Peak RSS** on largest module `large_1mib.wasm` (1070954 B):

- instrument: 78288 KiB
- verify: 124768 KiB
- bound: 57712 KiB

**Long-run stability** on the same module: 40 consecutive instrument runs, first-quarter p50 413.46 ms, last-quarter p50 409.51 ms, drift -1.0%

## 运行时开销（V8，Phase 3）

```
runtime overhead (V8, 1000000 calls, each doing 10 i32.add):
  original: 5.8 ms
  metered:  16.3 ms
  ratio:    2.81x
```
