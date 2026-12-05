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
| coverage_control | small(<1KiB) | 259 | 775 | 3.72 / 3.76 | 2.26 / 2.41 | 2.03 / 2.10 |
| coverage_memory | small(<1KiB) | 260 | 562 | 3.28 / 3.37 | 2.21 / 2.37 | 2.02 / 2.12 |
| coverage_numeric | medium(1-8KiB) | 1197 | 1491 | 3.54 / 3.76 | 2.43 / 2.63 | 2.10 / 2.25 |
| coverage_table | small(<1KiB) | 148 | 447 | 3.30 / 3.37 | 2.24 / 2.30 | 2.00 / 2.09 |
| global_counter | small(<1KiB) | 68 | 356 | 3.19 / 3.26 | 2.22 / 2.25 | 2.01 / 2.07 |
| memory_hello | small(<1KiB) | 60 | 351 | 3.23 / 3.93 | 2.20 / 2.94 | 2.01 / 2.14 |
| simple_add | small(<1KiB) | 56 | 347 | 3.21 / 3.31 | 2.18 / 2.26 | 1.97 / 2.17 |
| validate_smith_alpha | small(<1KiB) | 154 | 428 | 3.23 / 3.38 | 2.21 / 2.25 | 1.99 / 2.06 |
| validate_smith_bravo | small(<1KiB) | 169 | 447 | 3.12 / 3.40 | 2.10 / 2.16 | 1.89 / 1.96 |
| validate_smith_charlie | small(<1KiB) | 283 | 605 | 3.32 / 3.42 | 2.22 / 2.32 | 2.05 / 2.12 |
| validate_smith_delta | small(<1KiB) | 323 | 603 | 3.15 / 3.26 | 2.11 / 2.25 | 1.93 / 1.99 |
| validate_smith_echo | small(<1KiB) | 166 | 449 | 3.17 / 3.23 | 2.13 / 2.17 | 1.94 / 2.05 |
| validate_smith_foxtrot | small(<1KiB) | 463 | 743 | 3.41 / 4.07 | 2.39 / 3.11 | 1.98 / 2.42 |
| validate_smith_golf | small(<1KiB) | 516 | 796 | 3.29 / 3.43 | 2.31 / 2.39 | 1.97 / 2.08 |
| validate_smith_hotel | small(<1KiB) | 649 | 933 | 3.24 / 3.31 | 2.15 / 2.25 | 1.93 / 1.97 |
| validate_smith_india | small(<1KiB) | 685 | 965 | 3.22 / 3.34 | 2.19 / 2.25 | 1.91 / 1.97 |
| validate_smith_juliet | small(<1KiB) | 903 | 1186 | 3.26 / 3.45 | 2.20 / 2.71 | 1.94 / 2.22 |
| validate_smith_kilo | small(<1KiB) | 571 | 854 | 3.56 / 3.74 | 2.42 / 2.54 | 2.17 / 2.22 |
| validate_smith_lima | medium(1-8KiB) | 1158 | 1441 | 3.56 / 3.74 | 2.37 / 2.55 | 2.12 / 2.22 |
| add42 | small(<1KiB) | 80 | 365 | 3.37 / 3.73 | 2.31 / 2.90 | 2.09 / 2.30 |
| fib | small(<1KiB) | 141 | 494 | 3.33 / 3.43 | 2.28 / 2.39 | 2.05 / 2.12 |
| fib_slow | small(<1KiB) | 125 | 461 | 3.38 / 3.46 | 2.25 / 2.34 | 2.06 / 2.12 |
| import_side_effect | small(<1KiB) | 86 | 377 | 3.28 / 3.42 | 2.27 / 2.40 | 2.03 / 2.09 |
| print42 | medium(1-8KiB) | 7192 | 13276 | 14.03 / 14.54 | 4.05 / 4.21 | 2.45 / 2.60 |
| print_str | medium(1-8KiB) | 1693 | 3564 | 6.10 / 6.35 | 2.71 / 2.92 | 2.15 / 2.44 |
| large_1mib | large(>8KiB) | 1070954 | 1113032 | 413.26 / 444.79 | 241.41 / 243.41 | 64.02 / 64.53 |

**Overall (p50 of per-module p50):** instrument 3.30 ms, verify 2.25 ms, bound 2.02 ms over 26 modules

| bucket | modules | instrument p50 | verify p50 | bound p50 |
| --- | --- | --- | --- | --- |
| large(>8KiB) | 1 | 413.26 ms | 241.41 ms | 64.02 ms |
| medium(1-8KiB) | 4 | 3.56 ms | 2.43 ms | 2.12 ms |
| small(<1KiB) | 21 | 3.28 ms | 2.22 ms | 2.00 ms |

**Peak RSS** on largest module `large_1mib.wasm` (1070954 B):

- instrument: 78192 KiB
- verify: 124672 KiB
- bound: 57632 KiB

**Long-run stability** on the same module: 40 consecutive instrument runs, first-quarter p50 414.77 ms, last-quarter p50 412.84 ms, drift -0.5%

## 运行时开销（V8，Phase 3）

```
runtime overhead (V8, 1000000 calls, each doing 10 i32.add):
  original: 6.2 ms
  metered:  16.4 ms
  ratio:    2.65x
```
