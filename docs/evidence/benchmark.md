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
| coverage_control | small(<1KiB) | 259 | 775 | 3.70 / 3.93 | 2.29 / 2.37 | 2.04 / 2.22 |
| coverage_memory | small(<1KiB) | 260 | 562 | 3.34 / 3.45 | 2.29 / 2.33 | 2.04 / 2.10 |
| coverage_numeric | medium(1-8KiB) | 1197 | 1491 | 3.54 / 3.57 | 2.36 / 2.47 | 2.03 / 2.10 |
| coverage_table | small(<1KiB) | 148 | 447 | 3.28 / 3.81 | 2.27 / 2.48 | 2.08 / 2.45 |
| global_counter | small(<1KiB) | 68 | 356 | 3.27 / 3.43 | 2.20 / 2.42 | 2.02 / 2.12 |
| memory_hello | small(<1KiB) | 60 | 351 | 3.23 / 3.29 | 2.20 / 2.26 | 2.00 / 2.02 |
| simple_add | small(<1KiB) | 56 | 347 | 3.26 / 3.50 | 2.26 / 2.43 | 2.03 / 2.22 |
| validate_smith_alpha | small(<1KiB) | 154 | 428 | 3.25 / 3.31 | 2.19 / 2.52 | 2.03 / 2.18 |
| validate_smith_bravo | small(<1KiB) | 169 | 447 | 3.16 / 3.30 | 2.11 / 2.27 | 1.91 / 2.02 |
| validate_smith_charlie | small(<1KiB) | 283 | 605 | 3.38 / 17.34 | 2.23 / 2.40 | 1.97 / 2.15 |
| validate_smith_delta | small(<1KiB) | 323 | 603 | 3.15 / 3.23 | 2.10 / 2.20 | 1.86 / 1.99 |
| validate_smith_echo | small(<1KiB) | 166 | 449 | 3.13 / 3.22 | 2.13 / 2.29 | 1.95 / 1.98 |
| validate_smith_foxtrot | small(<1KiB) | 463 | 743 | 3.18 / 3.31 | 2.19 / 2.26 | 1.90 / 1.98 |
| validate_smith_golf | small(<1KiB) | 516 | 796 | 3.22 / 3.32 | 2.15 / 2.52 | 1.92 / 2.10 |
| validate_smith_hotel | small(<1KiB) | 649 | 933 | 3.23 / 3.25 | 2.17 / 2.28 | 1.91 / 1.97 |
| validate_smith_india | small(<1KiB) | 685 | 965 | 3.26 / 3.46 | 2.22 / 2.42 | 1.91 / 2.07 |
| validate_smith_juliet | small(<1KiB) | 903 | 1186 | 3.21 / 3.25 | 2.16 / 2.23 | 1.87 / 2.01 |
| validate_smith_kilo | small(<1KiB) | 571 | 854 | 3.21 / 3.43 | 2.16 / 2.30 | 1.95 / 2.07 |
| validate_smith_lima | medium(1-8KiB) | 1158 | 1441 | 3.36 / 3.54 | 2.20 / 2.37 | 2.01 / 2.07 |
| add42 | small(<1KiB) | 80 | 365 | 3.26 / 3.41 | 2.20 / 2.26 | 2.03 / 2.12 |
| fib | small(<1KiB) | 141 | 494 | 3.34 / 3.44 | 2.22 / 2.62 | 2.02 / 2.19 |
| fib_slow | small(<1KiB) | 125 | 461 | 3.41 / 3.69 | 2.17 / 2.30 | 2.02 / 2.10 |
| import_side_effect | small(<1KiB) | 86 | 377 | 3.28 / 3.87 | 2.27 / 2.32 | 2.03 / 2.13 |
| print42 | medium(1-8KiB) | 7192 | 13276 | 14.01 / 14.14 | 4.02 / 4.12 | 2.48 / 2.53 |
| print_str | medium(1-8KiB) | 1693 | 3564 | 6.18 / 6.29 | 2.73 / 2.78 | 2.22 / 2.45 |
| large_1mib | large(>8KiB) | 1070954 | 1113032 | 413.14 / 416.30 | 241.35 / 246.30 | 64.38 / 65.52 |

**Overall (p50 of per-module p50):** instrument 3.27 ms, verify 2.20 ms, bound 2.02 ms over 26 modules

| bucket | modules | instrument p50 | verify p50 | bound p50 |
| --- | --- | --- | --- | --- |
| large(>8KiB) | 1 | 413.14 ms | 241.35 ms | 64.38 ms |
| medium(1-8KiB) | 4 | 3.54 ms | 2.36 ms | 2.03 ms |
| small(<1KiB) | 21 | 3.26 ms | 2.20 ms | 2.00 ms |

**Peak RSS** on largest module `large_1mib.wasm` (1070954 B):

- instrument: 78192 KiB
- verify: 124672 KiB
- bound: 57632 KiB

**Long-run stability** on the same module: 40 consecutive instrument runs, first-quarter p50 415.26 ms, last-quarter p50 414.11 ms, drift -0.3%

## 运行时开销（V8，Phase 3）

```
runtime overhead (V8, 1000000 calls, each doing 10 i32.add):
  original: 5.8 ms
  metered:  16.3 ms
  ratio:    2.83x
```
