## 环境

```
os:   Darwin 25.5.0 arm64
cpu:  Apple M5
moon: moon 0.1.20261207 (454d7df 2026-12-07)
bin:  _build/native/debug/build/cmd/liwenfuel/liwenfuel.exe (debug target, native)
samples: 9 per stage, p50/p95
```

| module | bucket | in(B) | out(B) | instrument p50/p95 | verify p50/p95 | bound p50/p95 |
| --- | --- | --- | --- | --- | --- | --- |
| coverage_control | small(<1KiB) | 259 | 775 | 4.13 / 4.32 | 2.68 / 2.88 | 2.32 / 2.59 |
| coverage_memory | small(<1KiB) | 260 | 562 | 3.65 / 3.82 | 2.57 / 2.77 | 2.31 / 2.40 |
| coverage_numeric | medium(1-8KiB) | 1197 | 1491 | 3.82 / 5.03 | 2.69 / 3.25 | 2.29 / 2.51 |
| coverage_table | small(<1KiB) | 148 | 447 | 3.50 / 3.92 | 2.43 / 2.66 | 2.20 / 2.31 |
| global_counter | small(<1KiB) | 68 | 356 | 3.63 / 4.19 | 2.42 / 2.95 | 2.27 / 2.67 |
| memory_hello | small(<1KiB) | 60 | 351 | 3.79 / 4.46 | 2.54 / 3.64 | 2.28 / 2.82 |
| simple_add | small(<1KiB) | 56 | 347 | 3.72 / 4.05 | 2.60 / 3.04 | 2.48 / 2.63 |
| validate_smith_alpha | small(<1KiB) | 154 | 428 | 3.66 / 4.01 | 2.62 / 3.01 | 2.36 / 2.61 |
| validate_smith_bravo | small(<1KiB) | 169 | 447 | 3.58 / 3.90 | 2.41 / 3.00 | 2.31 / 2.56 |
| validate_smith_charlie | small(<1KiB) | 283 | 605 | 3.94 / 4.19 | 2.78 / 3.06 | 2.44 / 3.42 |
| validate_smith_delta | small(<1KiB) | 323 | 603 | 3.73 / 4.00 | 2.44 / 3.11 | 2.35 / 2.55 |
| validate_smith_echo | small(<1KiB) | 166 | 449 | 3.58 / 3.95 | 2.42 / 2.62 | 2.15 / 2.34 |
| validate_smith_foxtrot | small(<1KiB) | 463 | 743 | 3.57 / 3.95 | 2.44 / 2.92 | 2.31 / 2.65 |
| validate_smith_golf | small(<1KiB) | 516 | 796 | 3.57 / 4.06 | 2.63 / 2.99 | 2.16 / 2.64 |
| validate_smith_hotel | small(<1KiB) | 649 | 933 | 3.89 / 4.35 | 2.86 / 3.73 | 2.67 / 3.00 |
| validate_smith_india | small(<1KiB) | 685 | 965 | 3.70 / 4.16 | 2.45 / 2.81 | 2.20 / 2.36 |
| validate_smith_juliet | small(<1KiB) | 903 | 1186 | 3.53 / 3.59 | 2.35 / 2.52 | 2.13 / 2.26 |
| validate_smith_kilo | small(<1KiB) | 571 | 854 | 3.48 / 3.58 | 2.38 / 2.56 | 2.09 / 2.23 |
| validate_smith_lima | medium(1-8KiB) | 1158 | 1441 | 3.83 / 4.21 | 2.63 / 3.03 | 2.39 / 2.79 |
| add42 | small(<1KiB) | 80 | 365 | 3.73 / 5.48 | 2.56 / 5.52 | 2.29 / 5.03 |
| fib | small(<1KiB) | 141 | 494 | 3.81 / 4.20 | 2.53 / 3.51 | 2.26 / 2.72 |
| fib_slow | small(<1KiB) | 125 | 461 | 3.59 / 3.67 | 2.40 / 2.48 | 2.18 / 2.31 |
| import_side_effect | small(<1KiB) | 86 | 377 | 3.50 / 3.66 | 2.38 / 2.42 | 2.14 / 2.24 |
| print42 | medium(1-8KiB) | 7192 | 13276 | 14.91 / 15.13 | 4.24 / 4.41 | 2.55 / 2.80 |
| print_str | medium(1-8KiB) | 1693 | 3564 | 6.44 / 6.59 | 2.84 / 3.11 | 2.26 / 2.36 |
| large_1mib | large(>8KiB) | 1070954 | 1113032 | 423.91 / 452.17 | 248.27 / 262.67 | 66.03 / 81.35 |

**Overall (p50 of per-module p50):** instrument 3.72 ms, verify 2.56 ms, bound 2.29 ms over 26 modules

| bucket | modules | instrument p50 | verify p50 | bound p50 |
| --- | --- | --- | --- | --- |
| large(>8KiB) | 1 | 423.91 ms | 248.27 ms | 66.03 ms |
| medium(1-8KiB) | 4 | 3.83 ms | 2.69 ms | 2.29 ms |
| small(<1KiB) | 21 | 3.65 ms | 2.45 ms | 2.28 ms |

**Peak RSS** on largest module `large_1mib.wasm` (1070954 B):

- instrument: 78400 KiB
- verify: 124864 KiB
- bound: 57808 KiB

**Long-run stability** on the same module: 40 consecutive instrument runs, first-quarter p50 428.92 ms, last-quarter p50 428.49 ms, drift -0.1%

## 运行时开销（V8，Phase 3）

```
runtime overhead (V8, 1000000 calls, each doing 10 i32.add):
  original: 6.3 ms
  metered:  17.0 ms
  ratio:    2.71x
```
