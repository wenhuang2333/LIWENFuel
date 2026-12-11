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
| coverage_control | small(<1KiB) | 259 | 775 | 5.62 / 6.84 | 4.52 / 5.28 | 3.57 / 4.66 |
| coverage_memory | small(<1KiB) | 260 | 562 | 5.64 / 6.71 | 4.08 / 5.25 | 3.71 / 4.24 |
| coverage_numeric | medium(1-8KiB) | 1197 | 1491 | 5.49 / 6.60 | 4.00 / 5.07 | 3.40 / 4.07 |
| coverage_table | small(<1KiB) | 148 | 447 | 5.42 / 6.41 | 3.95 / 4.91 | 3.45 / 3.98 |
| global_counter | small(<1KiB) | 68 | 356 | 5.25 / 5.74 | 3.65 / 4.77 | 3.31 / 4.83 |
| memory_hello | small(<1KiB) | 60 | 351 | 4.98 / 5.44 | 3.61 / 4.91 | 3.29 / 3.43 |
| simple_add | small(<1KiB) | 56 | 347 | 4.74 / 5.35 | 3.33 / 3.70 | 3.06 / 4.34 |
| validate_smith_alpha | small(<1KiB) | 154 | 428 | 4.62 / 4.87 | 3.18 / 3.61 | 2.94 / 3.44 |
| validate_smith_bravo | small(<1KiB) | 169 | 447 | 4.55 / 4.71 | 3.18 / 3.55 | 2.82 / 2.94 |
| validate_smith_charlie | small(<1KiB) | 283 | 605 | 4.52 / 4.74 | 3.10 / 3.35 | 2.90 / 3.12 |
| validate_smith_delta | small(<1KiB) | 323 | 603 | 4.50 / 5.16 | 3.11 / 3.73 | 2.66 / 3.12 |
| validate_smith_echo | small(<1KiB) | 166 | 449 | 4.18 / 4.72 | 2.93 / 3.28 | 2.58 / 3.04 |
| validate_smith_foxtrot | small(<1KiB) | 463 | 743 | 4.30 / 4.48 | 2.90 / 3.23 | 2.69 / 2.86 |
| validate_smith_golf | small(<1KiB) | 516 | 796 | 4.23 / 4.51 | 2.96 / 3.07 | 2.62 / 2.87 |
| validate_smith_hotel | small(<1KiB) | 649 | 933 | 4.25 / 6.48 | 3.04 / 3.73 | 2.74 / 3.40 |
| validate_smith_india | small(<1KiB) | 685 | 965 | 4.22 / 4.79 | 3.07 / 3.37 | 2.55 / 2.92 |
| validate_smith_juliet | small(<1KiB) | 903 | 1186 | 4.41 / 7.25 | 3.21 / 3.47 | 2.64 / 3.56 |
| validate_smith_kilo | small(<1KiB) | 571 | 854 | 4.10 / 4.69 | 2.75 / 3.10 | 2.36 / 3.17 |
| validate_smith_lima | medium(1-8KiB) | 1158 | 1441 | 3.81 / 4.19 | 2.59 / 2.71 | 2.25 / 2.40 |
| add42 | small(<1KiB) | 80 | 365 | 3.66 / 3.99 | 2.55 / 2.68 | 2.31 / 2.59 |
| fib | small(<1KiB) | 141 | 494 | 3.82 / 3.90 | 2.55 / 2.72 | 2.30 / 2.43 |
| fib_slow | small(<1KiB) | 125 | 461 | 3.84 / 3.95 | 2.56 / 2.66 | 2.38 / 2.46 |
| import_side_effect | small(<1KiB) | 86 | 377 | 3.76 / 3.90 | 2.56 / 2.65 | 2.28 / 2.48 |
| print42 | medium(1-8KiB) | 7192 | 13276 | 15.86 / 16.48 | 4.64 / 4.74 | 2.87 / 2.95 |
| print_str | medium(1-8KiB) | 1693 | 3564 | 6.94 / 7.19 | 3.09 / 3.14 | 2.49 / 2.52 |
| large_1mib | large(>8KiB) | 1070954 | 1113032 | 434.15 / 477.00 | 251.54 / 297.24 | 69.11 / 72.09 |

**Overall (p50 of per-module p50):** instrument 4.52 ms, verify 3.11 ms, bound 2.74 ms over 26 modules

| bucket | modules | instrument p50 | verify p50 | bound p50 |
| --- | --- | --- | --- | --- |
| large(>8KiB) | 1 | 434.15 ms | 251.54 ms | 69.11 ms |
| medium(1-8KiB) | 4 | 5.49 ms | 3.09 ms | 2.49 ms |
| small(<1KiB) | 21 | 4.41 ms | 3.10 ms | 2.69 ms |

**Peak RSS** on largest module `large_1mib.wasm` (1070954 B):

- instrument: 78400 KiB
- verify: 124864 KiB
- bound: 57792 KiB

**Long-run stability** on the same module: 40 consecutive instrument runs, first-quarter p50 415.16 ms, last-quarter p50 415.00 ms, drift -0.0%

## 运行时开销（V8，Phase 3）

```
runtime overhead (V8, 1000000 calls, each doing 10 i32.add):
  original: 6.3 ms
  metered:  18.8 ms
  ratio:    2.98x
```
