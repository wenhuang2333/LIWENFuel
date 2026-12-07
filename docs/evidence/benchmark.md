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
| coverage_control | small(<1KiB) | 259 | 775 | 4.23 / 4.61 | 2.62 / 2.76 | 2.41 / 2.69 |
| coverage_memory | small(<1KiB) | 260 | 562 | 3.72 / 4.01 | 2.58 / 2.69 | 2.32 / 2.46 |
| coverage_numeric | medium(1-8KiB) | 1197 | 1491 | 4.00 / 4.24 | 2.71 / 2.89 | 2.35 / 2.53 |
| coverage_table | small(<1KiB) | 148 | 447 | 3.67 / 3.76 | 2.56 / 2.63 | 2.29 / 2.39 |
| global_counter | small(<1KiB) | 68 | 356 | 3.68 / 4.06 | 2.52 / 2.73 | 2.35 / 2.83 |
| memory_hello | small(<1KiB) | 60 | 351 | 3.73 / 3.97 | 2.58 / 2.71 | 2.29 / 2.55 |
| simple_add | small(<1KiB) | 56 | 347 | 3.67 / 3.90 | 2.59 / 2.64 | 2.29 / 2.60 |
| validate_smith_alpha | small(<1KiB) | 154 | 428 | 3.65 / 3.93 | 2.48 / 2.58 | 2.26 / 2.36 |
| validate_smith_bravo | small(<1KiB) | 169 | 447 | 3.60 / 3.73 | 2.41 / 2.51 | 2.23 / 2.31 |
| validate_smith_charlie | small(<1KiB) | 283 | 605 | 3.78 / 4.01 | 2.54 / 2.64 | 2.28 / 2.42 |
| validate_smith_delta | small(<1KiB) | 323 | 603 | 3.60 / 3.95 | 2.41 / 2.74 | 2.18 / 2.66 |
| validate_smith_echo | small(<1KiB) | 166 | 449 | 3.69 / 3.86 | 2.45 / 2.61 | 2.24 / 2.28 |
| validate_smith_foxtrot | small(<1KiB) | 463 | 743 | 3.63 / 3.98 | 2.50 / 2.58 | 2.21 / 2.39 |
| validate_smith_golf | small(<1KiB) | 516 | 796 | 3.67 / 3.95 | 2.48 / 2.60 | 2.20 / 2.33 |
| validate_smith_hotel | small(<1KiB) | 649 | 933 | 3.70 / 3.89 | 2.48 / 2.59 | 2.20 / 2.34 |
| validate_smith_india | small(<1KiB) | 685 | 965 | 3.68 / 3.77 | 2.48 / 2.61 | 2.15 / 2.26 |
| validate_smith_juliet | small(<1KiB) | 903 | 1186 | 3.89 / 3.96 | 2.49 / 2.84 | 2.27 / 2.44 |
| validate_smith_kilo | small(<1KiB) | 571 | 854 | 3.69 / 4.00 | 2.50 / 2.60 | 2.27 / 2.41 |
| validate_smith_lima | medium(1-8KiB) | 1158 | 1441 | 3.83 / 3.96 | 2.54 / 2.77 | 2.24 / 2.35 |
| add42 | small(<1KiB) | 80 | 365 | 3.75 / 3.93 | 2.55 / 2.80 | 2.35 / 2.55 |
| fib | small(<1KiB) | 141 | 494 | 3.87 / 4.02 | 2.58 / 2.73 | 2.37 / 2.45 |
| fib_slow | small(<1KiB) | 125 | 461 | 3.84 / 3.96 | 2.53 / 2.65 | 2.28 / 2.43 |
| import_side_effect | small(<1KiB) | 86 | 377 | 3.71 / 3.86 | 2.48 / 2.66 | 2.31 / 2.48 |
| print42 | medium(1-8KiB) | 7192 | 13276 | 16.58 / 17.10 | 4.61 / 4.91 | 2.81 / 3.02 |
| print_str | medium(1-8KiB) | 1693 | 3564 | 7.01 / 7.33 | 3.05 / 3.17 | 2.43 / 2.51 |
| large_1mib | large(>8KiB) | 1070954 | 1113032 | 489.82 / 498.12 | 283.88 / 288.22 | 74.69 / 75.61 |

**Overall (p50 of per-module p50):** instrument 3.72 ms, verify 2.54 ms, bound 2.29 ms over 26 modules

| bucket | modules | instrument p50 | verify p50 | bound p50 |
| --- | --- | --- | --- | --- |
| large(>8KiB) | 1 | 489.82 ms | 283.88 ms | 74.69 ms |
| medium(1-8KiB) | 4 | 4.00 ms | 2.71 ms | 2.35 ms |
| small(<1KiB) | 21 | 3.69 ms | 2.50 ms | 2.28 ms |

**Peak RSS** on largest module `large_1mib.wasm` (1070954 B):

- instrument: 78304 KiB
- verify: 124768 KiB
- bound: 57728 KiB

**Long-run stability** on the same module: 40 consecutive instrument runs, first-quarter p50 484.83 ms, last-quarter p50 481.10 ms, drift -0.8%

## 运行时开销（V8，Phase 3）

```
runtime overhead (V8, 1000000 calls, each doing 10 i32.add):
  original: 7.3 ms
  metered:  18.7 ms
  ratio:    2.58x
```
