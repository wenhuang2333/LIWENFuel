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
| coverage_control | small(<1KiB) | 259 | 775 | 4.07 / 4.42 | 2.56 / 2.73 | 2.32 / 2.37 |
| coverage_memory | small(<1KiB) | 260 | 562 | 3.74 / 3.91 | 2.57 / 2.72 | 2.33 / 2.44 |
| coverage_numeric | medium(1-8KiB) | 1197 | 1491 | 3.98 / 4.06 | 2.73 / 2.85 | 2.31 / 2.39 |
| coverage_table | small(<1KiB) | 148 | 447 | 3.67 / 3.75 | 2.51 / 2.63 | 2.32 / 2.58 |
| global_counter | small(<1KiB) | 68 | 356 | 3.70 / 3.87 | 2.57 / 2.68 | 2.29 / 2.37 |
| memory_hello | small(<1KiB) | 60 | 351 | 3.63 / 3.71 | 2.49 / 2.56 | 2.28 / 2.35 |
| simple_add | small(<1KiB) | 56 | 347 | 3.75 / 3.88 | 2.58 / 2.74 | 2.36 / 2.46 |
| validate_smith_alpha | small(<1KiB) | 154 | 428 | 3.75 / 3.97 | 2.54 / 2.67 | 2.29 / 2.41 |
| validate_smith_bravo | small(<1KiB) | 169 | 447 | 3.58 / 3.86 | 2.43 / 2.48 | 2.23 / 2.32 |
| validate_smith_charlie | small(<1KiB) | 283 | 605 | 3.75 / 3.94 | 2.55 / 2.62 | 2.31 / 2.40 |
| validate_smith_delta | small(<1KiB) | 323 | 603 | 3.64 / 3.73 | 2.47 / 2.55 | 2.18 / 2.25 |
| validate_smith_echo | small(<1KiB) | 166 | 449 | 3.60 / 3.82 | 2.42 / 2.49 | 2.18 / 2.32 |
| validate_smith_foxtrot | small(<1KiB) | 463 | 743 | 3.65 / 3.86 | 2.40 / 2.52 | 2.21 / 2.27 |
| validate_smith_golf | small(<1KiB) | 516 | 796 | 3.64 / 3.70 | 2.44 / 2.58 | 2.18 / 2.32 |
| validate_smith_hotel | small(<1KiB) | 649 | 933 | 3.63 / 3.83 | 2.45 / 2.53 | 2.20 / 2.30 |
| validate_smith_india | small(<1KiB) | 685 | 965 | 3.69 / 3.99 | 2.54 / 2.77 | 2.21 / 2.55 |
| validate_smith_juliet | small(<1KiB) | 903 | 1186 | 3.75 / 3.95 | 2.49 / 2.67 | 2.18 / 2.34 |
| validate_smith_kilo | small(<1KiB) | 571 | 854 | 3.67 / 3.77 | 2.46 / 2.55 | 2.19 / 2.30 |
| validate_smith_lima | medium(1-8KiB) | 1158 | 1441 | 3.75 / 3.87 | 2.52 / 2.59 | 2.23 / 2.29 |
| add42 | small(<1KiB) | 80 | 365 | 3.69 / 3.78 | 2.52 / 2.79 | 2.31 / 2.59 |
| fib | small(<1KiB) | 141 | 494 | 3.81 / 3.89 | 2.57 / 2.70 | 2.30 / 2.50 |
| fib_slow | small(<1KiB) | 125 | 461 | 3.89 / 3.99 | 2.53 / 2.66 | 2.32 / 2.45 |
| import_side_effect | small(<1KiB) | 86 | 377 | 3.66 / 3.70 | 2.50 / 2.64 | 2.26 / 2.31 |
| print42 | medium(1-8KiB) | 7192 | 13276 | 16.02 / 16.38 | 4.65 / 4.75 | 2.82 / 2.92 |
| print_str | medium(1-8KiB) | 1693 | 3564 | 7.01 / 7.26 | 3.06 / 3.17 | 2.45 / 2.63 |
| large_1mib | large(>8KiB) | 1070954 | 1113032 | 483.17 / 499.69 | 280.11 / 287.48 | 73.24 / 77.52 |

**Overall (p50 of per-module p50):** instrument 3.74 ms, verify 2.53 ms, bound 2.29 ms over 26 modules

| bucket | modules | instrument p50 | verify p50 | bound p50 |
| --- | --- | --- | --- | --- |
| large(>8KiB) | 1 | 483.17 ms | 280.11 ms | 73.24 ms |
| medium(1-8KiB) | 4 | 3.98 ms | 2.73 ms | 2.31 ms |
| small(<1KiB) | 21 | 3.69 ms | 2.51 ms | 2.28 ms |

**Peak RSS** on largest module `large_1mib.wasm` (1070954 B):

- instrument: 78288 KiB
- verify: 124784 KiB
- bound: 57712 KiB

**Long-run stability** on the same module: 40 consecutive instrument runs, first-quarter p50 492.38 ms, last-quarter p50 480.59 ms, drift -2.4%

## 运行时开销（V8，Phase 3）

```
runtime overhead (V8, 1000000 calls, each doing 10 i32.add):
  original: 7.1 ms
  metered:  21.7 ms
  ratio:    3.07x
```
