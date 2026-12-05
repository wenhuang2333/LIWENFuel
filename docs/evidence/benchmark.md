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
| coverage_control | small(<1KiB) | 259 | 775 | 3.73 / 3.90 | 2.30 / 2.61 | 2.11 / 2.25 |
| coverage_memory | small(<1KiB) | 260 | 562 | 3.41 / 3.85 | 2.29 / 2.43 | 2.09 / 2.50 |
| coverage_numeric | medium(1-8KiB) | 1197 | 1491 | 3.62 / 3.87 | 2.46 / 2.69 | 2.10 / 2.50 |
| coverage_table | small(<1KiB) | 148 | 447 | 3.50 / 3.81 | 2.29 / 2.69 | 2.11 / 2.24 |
| global_counter | small(<1KiB) | 68 | 356 | 3.38 / 3.60 | 2.35 / 2.45 | 2.22 / 2.46 |
| memory_hello | small(<1KiB) | 60 | 351 | 3.37 / 3.68 | 2.35 / 2.59 | 2.11 / 2.48 |
| simple_add | small(<1KiB) | 56 | 347 | 3.30 / 3.62 | 2.33 / 2.45 | 2.21 / 2.57 |
| validate_smith_alpha | small(<1KiB) | 154 | 428 | 3.28 / 3.69 | 2.36 / 2.56 | 2.16 / 2.60 |
| validate_smith_bravo | small(<1KiB) | 169 | 447 | 3.37 / 3.87 | 2.21 / 2.49 | 1.97 / 2.09 |
| validate_smith_charlie | small(<1KiB) | 283 | 605 | 3.58 / 3.87 | 2.39 / 2.87 | 2.08 / 2.14 |
| validate_smith_delta | small(<1KiB) | 323 | 603 | 3.34 / 3.61 | 2.22 / 2.55 | 1.93 / 2.34 |
| validate_smith_echo | small(<1KiB) | 166 | 449 | 3.35 / 3.68 | 2.25 / 2.30 | 1.99 / 2.32 |
| validate_smith_foxtrot | small(<1KiB) | 463 | 743 | 3.41 / 3.68 | 2.24 / 2.85 | 1.98 / 2.08 |
| validate_smith_golf | small(<1KiB) | 516 | 796 | 3.29 / 3.47 | 2.23 / 2.61 | 1.99 / 2.14 |
| validate_smith_hotel | small(<1KiB) | 649 | 933 | 3.31 / 3.69 | 2.20 / 2.80 | 2.00 / 2.32 |
| validate_smith_india | small(<1KiB) | 685 | 965 | 3.29 / 3.56 | 2.16 / 2.46 | 1.98 / 2.34 |
| validate_smith_juliet | small(<1KiB) | 903 | 1186 | 3.24 / 3.43 | 2.15 / 2.38 | 1.93 / 2.26 |
| validate_smith_kilo | small(<1KiB) | 571 | 854 | 3.25 / 3.36 | 2.21 / 2.43 | 1.97 / 2.31 |
| validate_smith_lima | medium(1-8KiB) | 1158 | 1441 | 3.35 / 3.52 | 2.20 / 2.49 | 1.94 / 2.24 |
| add42 | small(<1KiB) | 80 | 365 | 3.44 / 3.75 | 2.31 / 2.64 | 2.07 / 2.47 |
| fib | small(<1KiB) | 141 | 494 | 3.63 / 3.85 | 2.43 / 2.57 | 2.42 / 2.66 |
| fib_slow | small(<1KiB) | 125 | 461 | 3.44 / 3.97 | 2.30 / 2.44 | 2.14 / 2.28 |
| import_side_effect | small(<1KiB) | 86 | 377 | 3.23 / 3.35 | 2.18 / 2.31 | 2.01 / 2.16 |
| print42 | medium(1-8KiB) | 7192 | 13276 | 14.15 / 14.49 | 4.21 / 4.58 | 2.56 / 2.98 |
| print_str | medium(1-8KiB) | 1693 | 3564 | 6.36 / 6.52 | 2.83 / 3.08 | 2.23 / 2.65 |
| large_1mib | large(>8KiB) | 1070954 | 1113032 | 413.70 / 427.13 | 240.95 / 243.94 | 64.72 / 65.46 |

**Overall (p50 of per-module p50):** instrument 3.38 ms, verify 2.30 ms, bound 2.09 ms over 26 modules

| bucket | modules | instrument p50 | verify p50 | bound p50 |
| --- | --- | --- | --- | --- |
| large(>8KiB) | 1 | 413.70 ms | 240.95 ms | 64.72 ms |
| medium(1-8KiB) | 4 | 3.62 ms | 2.46 ms | 2.10 ms |
| small(<1KiB) | 21 | 3.37 ms | 2.29 ms | 2.07 ms |

**Peak RSS** on largest module `large_1mib.wasm` (1070954 B):

- instrument: 78176 KiB
- verify: 124688 KiB
- bound: 57600 KiB

**Long-run stability** on the same module: 40 consecutive instrument runs, first-quarter p50 412.48 ms, last-quarter p50 437.70 ms, drift +6.1%

## 运行时开销（V8，Phase 3）

```
runtime overhead (V8, 1000000 calls, each doing 10 i32.add):
  original: 6.3 ms
  metered:  17.6 ms
  ratio:    2.80x
```
