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
| coverage_control | small(<1KiB) | 259 | 775 | 4.49 / 5.09 | 2.81 / 3.11 | 2.49 / 2.68 |
| coverage_memory | small(<1KiB) | 260 | 562 | 4.12 / 4.47 | 2.77 / 3.19 | 2.54 / 2.68 |
| coverage_numeric | medium(1-8KiB) | 1197 | 1491 | 4.26 / 4.53 | 2.92 / 3.12 | 2.53 / 2.72 |
| coverage_table | small(<1KiB) | 148 | 447 | 3.95 / 4.21 | 2.70 / 2.93 | 2.44 / 2.57 |
| global_counter | small(<1KiB) | 68 | 356 | 3.89 / 4.21 | 2.73 / 2.84 | 2.45 / 2.62 |
| memory_hello | small(<1KiB) | 60 | 351 | 3.92 / 4.16 | 2.75 / 2.80 | 2.47 / 2.67 |
| simple_add | small(<1KiB) | 56 | 347 | 3.89 / 4.17 | 2.61 / 2.80 | 2.45 / 2.75 |
| validate_smith_alpha | small(<1KiB) | 154 | 428 | 3.94 / 4.16 | 2.75 / 2.85 | 2.52 / 2.62 |
| validate_smith_bravo | small(<1KiB) | 169 | 447 | 3.99 / 4.10 | 2.67 / 3.34 | 2.43 / 2.69 |
| validate_smith_charlie | small(<1KiB) | 283 | 605 | 4.25 / 4.42 | 2.83 / 3.07 | 2.59 / 2.89 |
| validate_smith_delta | small(<1KiB) | 323 | 603 | 3.86 / 4.11 | 2.60 / 2.71 | 2.33 / 2.52 |
| validate_smith_echo | small(<1KiB) | 166 | 449 | 3.84 / 4.27 | 2.63 / 2.97 | 2.37 / 2.58 |
| validate_smith_foxtrot | small(<1KiB) | 463 | 743 | 3.89 / 4.14 | 2.64 / 2.74 | 2.31 / 2.41 |
| validate_smith_golf | small(<1KiB) | 516 | 796 | 3.86 / 4.05 | 2.64 / 2.72 | 2.34 / 2.78 |
| validate_smith_hotel | small(<1KiB) | 649 | 933 | 3.83 / 4.03 | 2.60 / 2.72 | 2.31 / 2.43 |
| validate_smith_india | small(<1KiB) | 685 | 965 | 3.91 / 4.12 | 2.61 / 2.75 | 2.32 / 2.46 |
| validate_smith_juliet | small(<1KiB) | 903 | 1186 | 3.98 / 4.19 | 2.71 / 2.85 | 2.39 / 2.51 |
| validate_smith_kilo | small(<1KiB) | 571 | 854 | 4.01 / 4.18 | 2.66 / 2.95 | 2.42 / 2.53 |
| validate_smith_lima | medium(1-8KiB) | 1158 | 1441 | 4.07 / 4.28 | 2.69 / 2.87 | 2.32 / 2.49 |
| add42 | small(<1KiB) | 80 | 365 | 4.03 / 4.28 | 2.78 / 2.86 | 2.54 / 2.88 |
| fib | small(<1KiB) | 141 | 494 | 4.25 / 4.34 | 2.76 / 3.09 | 2.50 / 2.83 |
| fib_slow | small(<1KiB) | 125 | 461 | 4.14 / 4.33 | 2.72 / 2.89 | 2.44 / 2.84 |
| import_side_effect | small(<1KiB) | 86 | 377 | 4.08 / 4.26 | 2.76 / 2.83 | 2.57 / 2.72 |
| print42 | medium(1-8KiB) | 7192 | 13276 | 17.87 / 18.23 | 5.04 / 5.29 | 3.13 / 3.29 |
| print_str | medium(1-8KiB) | 1693 | 3564 | 7.73 / 8.00 | 3.32 / 3.67 | 2.68 / 2.80 |
| large_1mib | large(>8KiB) | 1070954 | 1113032 | 527.27 / 534.79 | 306.72 / 312.83 | 82.29 / 83.54 |

**Overall (p50 of per-module p50):** instrument 4.01 ms, verify 2.73 ms, bound 2.45 ms over 26 modules

| bucket | modules | instrument p50 | verify p50 | bound p50 |
| --- | --- | --- | --- | --- |
| large(>8KiB) | 1 | 527.27 ms | 306.72 ms | 82.29 ms |
| medium(1-8KiB) | 4 | 4.26 ms | 2.92 ms | 2.53 ms |
| small(<1KiB) | 21 | 3.95 ms | 2.71 ms | 2.44 ms |

**Peak RSS** on largest module `large_1mib.wasm` (1070954 B):

- instrument: 78256 KiB
- verify: 124752 KiB
- bound: 57728 KiB

**Long-run stability** on the same module: 40 consecutive instrument runs, first-quarter p50 530.39 ms, last-quarter p50 520.22 ms, drift -1.9%

## 运行时开销（V8，Phase 3）

```
runtime overhead (V8, 1000000 calls, each doing 10 i32.add):
  original: 7.1 ms
  metered:  20.3 ms
  ratio:    2.85x
```
