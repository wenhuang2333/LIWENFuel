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
| coverage_control | small(<1KiB) | 259 | 775 | 4.50 / 4.67 | 2.82 / 2.99 | 2.53 / 2.62 |
| coverage_memory | small(<1KiB) | 260 | 562 | 4.05 / 4.35 | 2.80 / 2.98 | 2.46 / 2.79 |
| coverage_numeric | medium(1-8KiB) | 1197 | 1491 | 4.28 / 4.40 | 2.90 / 3.09 | 2.48 / 2.58 |
| coverage_table | small(<1KiB) | 148 | 447 | 3.95 / 4.22 | 2.68 / 2.89 | 2.47 / 2.63 |
| global_counter | small(<1KiB) | 68 | 356 | 4.12 / 4.51 | 2.82 / 3.07 | 2.58 / 2.73 |
| memory_hello | small(<1KiB) | 60 | 351 | 3.93 / 4.21 | 2.66 / 2.95 | 2.42 / 2.64 |
| simple_add | small(<1KiB) | 56 | 347 | 3.97 / 4.29 | 2.70 / 2.82 | 2.50 / 2.80 |
| validate_smith_alpha | small(<1KiB) | 154 | 428 | 3.94 / 4.20 | 2.67 / 2.78 | 2.52 / 2.61 |
| validate_smith_bravo | small(<1KiB) | 169 | 447 | 3.84 / 4.15 | 2.57 / 2.82 | 2.42 / 2.45 |
| validate_smith_charlie | small(<1KiB) | 283 | 605 | 4.23 / 4.42 | 2.84 / 3.49 | 2.54 / 2.87 |
| validate_smith_delta | small(<1KiB) | 323 | 603 | 4.11 / 4.26 | 2.71 / 2.83 | 2.46 / 2.54 |
| validate_smith_echo | small(<1KiB) | 166 | 449 | 3.82 / 4.12 | 2.53 / 2.75 | 2.40 / 2.57 |
| validate_smith_foxtrot | small(<1KiB) | 463 | 743 | 3.96 / 4.21 | 2.58 / 2.75 | 2.33 / 2.61 |
| validate_smith_golf | small(<1KiB) | 516 | 796 | 3.94 / 4.12 | 2.62 / 2.74 | 2.30 / 2.46 |
| validate_smith_hotel | small(<1KiB) | 649 | 933 | 4.02 / 4.16 | 2.67 / 2.85 | 2.37 / 2.48 |
| validate_smith_india | small(<1KiB) | 685 | 965 | 3.94 / 4.27 | 2.68 / 2.80 | 2.41 / 2.52 |
| validate_smith_juliet | small(<1KiB) | 903 | 1186 | 4.20 / 4.71 | 2.90 / 3.06 | 2.44 / 2.88 |
| validate_smith_kilo | small(<1KiB) | 571 | 854 | 4.70 / 5.64 | 3.21 / 4.00 | 2.76 / 3.90 |
| validate_smith_lima | medium(1-8KiB) | 1158 | 1441 | 4.73 / 5.41 | 3.21 / 3.48 | 2.81 / 3.13 |
| add42 | small(<1KiB) | 80 | 365 | 4.62 / 4.86 | 3.05 / 3.16 | 2.85 / 3.05 |
| fib | small(<1KiB) | 141 | 494 | 4.40 / 4.81 | 2.96 / 3.15 | 2.65 / 2.91 |
| fib_slow | small(<1KiB) | 125 | 461 | 4.31 / 4.46 | 2.84 / 2.95 | 2.55 / 2.76 |
| import_side_effect | small(<1KiB) | 86 | 377 | 4.20 / 4.46 | 2.86 / 2.92 | 2.62 / 2.66 |
| print42 | medium(1-8KiB) | 7192 | 13276 | 18.19 / 18.42 | 5.18 / 5.39 | 3.14 / 3.24 |
| print_str | medium(1-8KiB) | 1693 | 3564 | 7.95 / 8.02 | 3.44 / 3.54 | 2.75 / 2.79 |
| large_1mib | large(>8KiB) | 1070954 | 1113032 | 524.66 / 544.19 | 305.25 / 325.50 | 82.83 / 83.77 |

**Overall (p50 of per-module p50):** instrument 4.20 ms, verify 2.82 ms, bound 2.52 ms over 26 modules

| bucket | modules | instrument p50 | verify p50 | bound p50 |
| --- | --- | --- | --- | --- |
| large(>8KiB) | 1 | 524.66 ms | 305.25 ms | 82.83 ms |
| medium(1-8KiB) | 4 | 4.73 ms | 3.21 ms | 2.75 ms |
| small(<1KiB) | 21 | 4.05 ms | 2.71 ms | 2.47 ms |

**Peak RSS** on largest module `large_1mib.wasm` (1070954 B):

- instrument: 78288 KiB
- verify: 124720 KiB
- bound: 57680 KiB

**Long-run stability** on the same module: 40 consecutive instrument runs, first-quarter p50 522.93 ms, last-quarter p50 521.07 ms, drift -0.4%

## 运行时开销（V8，Phase 3）

```
runtime overhead (V8, 1000000 calls, each doing 10 i32.add):
  original: 6.8 ms
  metered:  20.6 ms
  ratio:    3.03x
```
