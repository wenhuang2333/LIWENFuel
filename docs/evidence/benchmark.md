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
| coverage_control | small(<1KiB) | 259 | 775 | 3.68 / 3.87 | 2.28 / 2.35 | 2.08 / 2.15 |
| coverage_memory | small(<1KiB) | 260 | 562 | 3.32 / 3.43 | 2.29 / 2.41 | 2.09 / 2.12 |
| coverage_numeric | medium(1-8KiB) | 1197 | 1491 | 3.58 / 3.71 | 2.44 / 2.56 | 2.11 / 2.16 |
| coverage_table | small(<1KiB) | 148 | 447 | 3.28 / 3.34 | 2.20 / 2.30 | 2.01 / 2.18 |
| global_counter | small(<1KiB) | 68 | 356 | 3.22 / 3.29 | 2.22 / 2.29 | 2.01 / 2.14 |
| memory_hello | small(<1KiB) | 60 | 351 | 3.27 / 3.66 | 2.37 / 2.85 | 2.09 / 2.65 |
| simple_add | small(<1KiB) | 56 | 347 | 3.66 / 9.15 | 2.59 / 8.42 | 2.39 / 4.69 |
| validate_smith_alpha | small(<1KiB) | 154 | 428 | 3.48 / 3.86 | 2.41 / 2.76 | 2.06 / 2.15 |
| validate_smith_bravo | small(<1KiB) | 169 | 447 | 3.28 / 3.66 | 2.28 / 2.67 | 2.00 / 2.07 |
| validate_smith_charlie | small(<1KiB) | 283 | 605 | 3.44 / 3.62 | 2.30 / 2.58 | 2.09 / 2.17 |
| validate_smith_delta | small(<1KiB) | 323 | 603 | 3.23 / 3.30 | 2.21 / 2.25 | 1.95 / 2.07 |
| validate_smith_echo | small(<1KiB) | 166 | 449 | 3.17 / 3.28 | 2.13 / 2.24 | 1.91 / 1.99 |
| validate_smith_foxtrot | small(<1KiB) | 463 | 743 | 3.35 / 4.21 | 2.26 / 2.47 | 2.07 / 2.80 |
| validate_smith_golf | small(<1KiB) | 516 | 796 | 3.33 / 3.63 | 2.24 / 2.76 | 1.97 / 2.11 |
| validate_smith_hotel | small(<1KiB) | 649 | 933 | 3.21 / 3.39 | 2.13 / 2.18 | 1.90 / 2.03 |
| validate_smith_india | small(<1KiB) | 685 | 965 | 3.27 / 3.40 | 2.20 / 2.31 | 1.93 / 2.00 |
| validate_smith_juliet | small(<1KiB) | 903 | 1186 | 3.31 / 3.46 | 2.24 / 2.26 | 1.98 / 2.06 |
| validate_smith_kilo | small(<1KiB) | 571 | 854 | 3.23 / 3.44 | 2.20 / 2.29 | 1.93 / 2.14 |
| validate_smith_lima | medium(1-8KiB) | 1158 | 1441 | 3.29 / 3.39 | 2.17 / 2.25 | 1.93 / 1.99 |
| add42 | small(<1KiB) | 80 | 365 | 3.24 / 3.41 | 2.22 / 2.28 | 1.99 / 2.07 |
| fib | small(<1KiB) | 141 | 494 | 3.37 / 3.40 | 2.22 / 2.31 | 2.04 / 2.08 |
| fib_slow | small(<1KiB) | 125 | 461 | 3.37 / 3.51 | 2.20 / 2.27 | 2.04 / 2.08 |
| import_side_effect | small(<1KiB) | 86 | 377 | 3.24 / 3.35 | 2.21 / 2.27 | 2.03 / 2.10 |
| print42 | medium(1-8KiB) | 7192 | 13276 | 13.98 / 16.98 | 4.06 / 5.77 | 2.46 / 2.76 |
| print_str | medium(1-8KiB) | 1693 | 3564 | 6.61 / 7.73 | 2.98 / 3.40 | 2.46 / 2.79 |
| large_1mib | large(>8KiB) | 1070954 | 1113032 | 416.88 / 469.78 | 242.28 / 310.87 | 66.11 / 80.18 |

**Overall (p50 of per-module p50):** instrument 3.32 ms, verify 2.24 ms, bound 2.04 ms over 26 modules

| bucket | modules | instrument p50 | verify p50 | bound p50 |
| --- | --- | --- | --- | --- |
| large(>8KiB) | 1 | 416.88 ms | 242.28 ms | 66.11 ms |
| medium(1-8KiB) | 4 | 3.58 ms | 2.44 ms | 2.11 ms |
| small(<1KiB) | 21 | 3.28 ms | 2.22 ms | 2.01 ms |

**Peak RSS** on largest module `large_1mib.wasm` (1070954 B):

- instrument: 78320 KiB
- verify: 124768 KiB
- bound: 57744 KiB

**Long-run stability** on the same module: 40 consecutive instrument runs, first-quarter p50 438.42 ms, last-quarter p50 416.00 ms, drift -5.1%

## 运行时开销（V8，Phase 3）

```
runtime overhead (V8, 1000000 calls, each doing 10 i32.add):
  original: 5.9 ms
  metered:  17.6 ms
  ratio:    2.98x
```
