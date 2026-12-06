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
| coverage_control | small(<1KiB) | 259 | 775 | 4.16 / 4.38 | 2.58 / 2.70 | 2.31 / 2.45 |
| coverage_memory | small(<1KiB) | 260 | 562 | 3.76 / 3.84 | 2.55 / 2.73 | 2.28 / 2.48 |
| coverage_numeric | medium(1-8KiB) | 1197 | 1491 | 3.94 / 4.06 | 2.68 / 2.76 | 2.36 / 2.52 |
| coverage_table | small(<1KiB) | 148 | 447 | 3.71 / 3.84 | 2.49 / 2.64 | 2.25 / 2.40 |
| global_counter | small(<1KiB) | 68 | 356 | 3.63 / 4.04 | 2.44 / 2.52 | 2.22 / 2.50 |
| memory_hello | small(<1KiB) | 60 | 351 | 3.87 / 4.17 | 2.73 / 2.85 | 2.51 / 2.58 |
| simple_add | small(<1KiB) | 56 | 347 | 3.96 / 4.25 | 2.74 / 2.93 | 2.46 / 2.59 |
| validate_smith_alpha | small(<1KiB) | 154 | 428 | 3.89 / 3.99 | 2.56 / 2.73 | 2.45 / 2.58 |
| validate_smith_bravo | small(<1KiB) | 169 | 447 | 3.81 / 4.08 | 2.51 / 2.68 | 2.34 / 2.50 |
| validate_smith_charlie | small(<1KiB) | 283 | 605 | 3.92 / 4.04 | 2.62 / 2.65 | 2.42 / 2.52 |
| validate_smith_delta | small(<1KiB) | 323 | 603 | 3.61 / 3.87 | 2.43 / 2.59 | 2.16 / 2.50 |
| validate_smith_echo | small(<1KiB) | 166 | 449 | 3.63 / 3.81 | 2.39 / 2.50 | 2.18 / 2.26 |
| validate_smith_foxtrot | small(<1KiB) | 463 | 743 | 3.62 / 3.67 | 2.41 / 2.51 | 2.16 / 2.20 |
| validate_smith_golf | small(<1KiB) | 516 | 796 | 3.72 / 3.81 | 2.44 / 2.62 | 2.16 / 2.26 |
| validate_smith_hotel | small(<1KiB) | 649 | 933 | 3.66 / 3.81 | 2.45 / 2.64 | 2.17 / 2.33 |
| validate_smith_india | small(<1KiB) | 685 | 965 | 3.66 / 3.86 | 2.46 / 2.56 | 2.19 / 2.30 |
| validate_smith_juliet | small(<1KiB) | 903 | 1186 | 3.70 / 3.84 | 2.43 / 2.69 | 2.17 / 2.32 |
| validate_smith_kilo | small(<1KiB) | 571 | 854 | 3.64 / 3.93 | 2.44 / 2.64 | 2.16 / 2.24 |
| validate_smith_lima | medium(1-8KiB) | 1158 | 1441 | 3.71 / 3.87 | 2.46 / 2.65 | 2.13 / 2.26 |
| add42 | small(<1KiB) | 80 | 365 | 3.64 / 3.74 | 2.49 / 2.54 | 2.26 / 2.34 |
| fib | small(<1KiB) | 141 | 494 | 3.73 / 3.86 | 2.47 / 2.60 | 2.30 / 2.31 |
| fib_slow | small(<1KiB) | 125 | 461 | 3.78 / 3.96 | 2.50 / 2.66 | 2.26 / 2.37 |
| import_side_effect | small(<1KiB) | 86 | 377 | 3.71 / 3.81 | 2.48 / 2.55 | 2.27 / 2.40 |
| print42 | medium(1-8KiB) | 7192 | 13276 | 16.17 / 16.69 | 4.57 / 4.89 | 2.83 / 3.14 |
| print_str | medium(1-8KiB) | 1693 | 3564 | 6.95 / 7.46 | 2.98 / 3.19 | 2.41 / 2.58 |
| large_1mib | large(>8KiB) | 1070954 | 1113032 | 478.55 / 494.97 | 278.28 / 291.98 | 73.67 / 75.47 |

**Overall (p50 of per-module p50):** instrument 3.73 ms, verify 2.49 ms, bound 2.27 ms over 26 modules

| bucket | modules | instrument p50 | verify p50 | bound p50 |
| --- | --- | --- | --- | --- |
| large(>8KiB) | 1 | 478.55 ms | 278.28 ms | 73.67 ms |
| medium(1-8KiB) | 4 | 3.94 ms | 2.68 ms | 2.36 ms |
| small(<1KiB) | 21 | 3.71 ms | 2.48 ms | 2.26 ms |

**Peak RSS** on largest module `large_1mib.wasm` (1070954 B):

- instrument: 78272 KiB
- verify: 124720 KiB
- bound: 57712 KiB

**Long-run stability** on the same module: 40 consecutive instrument runs, first-quarter p50 479.63 ms, last-quarter p50 476.65 ms, drift -0.6%

## 运行时开销（V8，Phase 3）

```
runtime overhead (V8, 1000000 calls, each doing 10 i32.add):
  original: 7.1 ms
  metered:  18.7 ms
  ratio:    2.65x
```
