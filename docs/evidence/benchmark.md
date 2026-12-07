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
| coverage_control | small(<1KiB) | 259 | 775 | 4.70 / 4.79 | 2.88 / 2.98 | 2.61 / 2.75 |
| coverage_memory | small(<1KiB) | 260 | 562 | 4.14 / 4.37 | 2.76 / 2.95 | 2.54 / 2.61 |
| coverage_numeric | medium(1-8KiB) | 1197 | 1491 | 4.40 / 4.66 | 3.02 / 3.24 | 2.61 / 2.69 |
| coverage_table | small(<1KiB) | 148 | 447 | 4.11 / 4.30 | 2.85 / 2.97 | 2.58 / 2.78 |
| global_counter | small(<1KiB) | 68 | 356 | 4.01 / 4.14 | 2.72 / 2.89 | 2.50 / 2.65 |
| memory_hello | small(<1KiB) | 60 | 351 | 4.03 / 4.20 | 2.72 / 2.80 | 2.50 / 2.70 |
| simple_add | small(<1KiB) | 56 | 347 | 4.05 / 4.16 | 2.74 / 3.04 | 2.50 / 2.63 |
| validate_smith_alpha | small(<1KiB) | 154 | 428 | 4.08 / 4.27 | 2.68 / 2.83 | 2.50 / 2.65 |
| validate_smith_bravo | small(<1KiB) | 169 | 447 | 4.01 / 4.12 | 2.65 / 2.87 | 2.38 / 2.63 |
| validate_smith_charlie | small(<1KiB) | 283 | 605 | 4.16 / 4.65 | 2.83 / 3.25 | 2.56 / 2.80 |
| validate_smith_delta | small(<1KiB) | 323 | 603 | 3.97 / 4.10 | 2.67 / 2.75 | 2.34 / 2.60 |
| validate_smith_echo | small(<1KiB) | 166 | 449 | 3.95 / 4.03 | 2.65 / 2.77 | 2.36 / 2.46 |
| validate_smith_foxtrot | small(<1KiB) | 463 | 743 | 4.04 / 4.13 | 2.63 / 2.75 | 2.35 / 2.50 |
| validate_smith_golf | small(<1KiB) | 516 | 796 | 4.02 / 4.09 | 2.64 / 2.71 | 2.40 / 2.47 |
| validate_smith_hotel | small(<1KiB) | 649 | 933 | 4.05 / 4.13 | 2.67 / 2.84 | 2.37 / 2.46 |
| validate_smith_india | small(<1KiB) | 685 | 965 | 4.11 / 4.21 | 2.70 / 2.75 | 2.41 / 2.55 |
| validate_smith_juliet | small(<1KiB) | 903 | 1186 | 4.07 / 4.31 | 2.69 / 2.81 | 2.38 / 2.52 |
| validate_smith_kilo | small(<1KiB) | 571 | 854 | 4.05 / 4.24 | 2.65 / 2.75 | 2.38 / 2.46 |
| validate_smith_lima | medium(1-8KiB) | 1158 | 1441 | 4.11 / 4.24 | 2.70 / 2.83 | 2.39 / 2.53 |
| add42 | small(<1KiB) | 80 | 365 | 3.99 / 4.19 | 2.75 / 2.85 | 2.50 / 2.74 |
| fib | small(<1KiB) | 141 | 494 | 4.24 / 4.49 | 2.71 / 2.91 | 2.55 / 2.80 |
| fib_slow | small(<1KiB) | 125 | 461 | 4.23 / 4.48 | 2.79 / 3.02 | 2.52 / 2.61 |
| import_side_effect | small(<1KiB) | 86 | 377 | 4.18 / 4.26 | 2.73 / 2.86 | 2.49 / 2.65 |
| print42 | medium(1-8KiB) | 7192 | 13276 | 18.21 / 18.61 | 5.22 / 5.37 | 3.13 / 3.46 |
| print_str | medium(1-8KiB) | 1693 | 3564 | 7.91 / 8.01 | 3.38 / 3.45 | 2.73 / 2.81 |
| large_1mib | large(>8KiB) | 1070954 | 1113032 | 535.81 / 578.46 | 311.86 / 378.38 | 82.93 / 94.67 |

**Overall (p50 of per-module p50):** instrument 4.11 ms, verify 2.72 ms, bound 2.50 ms over 26 modules

| bucket | modules | instrument p50 | verify p50 | bound p50 |
| --- | --- | --- | --- | --- |
| large(>8KiB) | 1 | 535.81 ms | 311.86 ms | 82.93 ms |
| medium(1-8KiB) | 4 | 4.40 ms | 3.02 ms | 2.61 ms |
| small(<1KiB) | 21 | 4.05 ms | 2.71 ms | 2.50 ms |

**Peak RSS** on largest module `large_1mib.wasm` (1070954 B):

- instrument: 78288 KiB
- verify: 124800 KiB
- bound: 57712 KiB

**Long-run stability** on the same module: 40 consecutive instrument runs, first-quarter p50 540.67 ms, last-quarter p50 528.25 ms, drift -2.3%

## 运行时开销（V8，Phase 3）

```
runtime overhead (V8, 1000000 calls, each doing 10 i32.add):
  original: 8.5 ms
  metered:  20.7 ms
  ratio:    2.42x
```
