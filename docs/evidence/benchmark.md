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
| coverage_control | small(<1KiB) | 259 | 775 | 4.93 / 4.96 | 3.04 / 3.30 | 2.72 / 2.95 |
| coverage_memory | small(<1KiB) | 260 | 562 | 4.32 / 4.49 | 3.00 / 3.12 | 2.74 / 2.85 |
| coverage_numeric | medium(1-8KiB) | 1197 | 1491 | 4.63 / 4.86 | 3.19 / 3.43 | 2.75 / 2.97 |
| coverage_table | small(<1KiB) | 148 | 447 | 4.25 / 4.49 | 2.92 / 3.14 | 2.75 / 2.86 |
| global_counter | small(<1KiB) | 68 | 356 | 4.29 / 4.44 | 2.98 / 3.17 | 2.67 / 2.82 |
| memory_hello | small(<1KiB) | 60 | 351 | 4.24 / 4.40 | 2.90 / 2.97 | 2.68 / 2.79 |
| simple_add | small(<1KiB) | 56 | 347 | 4.20 / 4.40 | 2.90 / 3.13 | 2.75 / 2.86 |
| validate_smith_alpha | small(<1KiB) | 154 | 428 | 4.33 / 4.65 | 2.85 / 3.18 | 2.69 / 2.76 |
| validate_smith_bravo | small(<1KiB) | 169 | 447 | 4.11 / 4.30 | 2.75 / 3.05 | 2.46 / 2.76 |
| validate_smith_charlie | small(<1KiB) | 283 | 605 | 4.40 / 4.64 | 2.93 / 3.09 | 2.70 / 2.90 |
| validate_smith_delta | small(<1KiB) | 323 | 603 | 4.18 / 4.46 | 2.89 / 2.97 | 2.52 / 2.64 |
| validate_smith_echo | small(<1KiB) | 166 | 449 | 4.20 / 4.29 | 2.90 / 3.02 | 2.58 / 2.68 |
| validate_smith_foxtrot | small(<1KiB) | 463 | 743 | 4.28 / 4.50 | 2.95 / 3.03 | 2.59 / 2.81 |
| validate_smith_golf | small(<1KiB) | 516 | 796 | 4.21 / 4.54 | 2.81 / 2.98 | 2.49 / 2.62 |
| validate_smith_hotel | small(<1KiB) | 649 | 933 | 4.19 / 4.32 | 2.82 / 3.00 | 2.50 / 2.69 |
| validate_smith_india | small(<1KiB) | 685 | 965 | 4.29 / 4.42 | 2.97 / 3.24 | 2.58 / 2.81 |
| validate_smith_juliet | small(<1KiB) | 903 | 1186 | 4.29 / 4.50 | 2.91 / 3.07 | 2.62 / 2.81 |
| validate_smith_kilo | small(<1KiB) | 571 | 854 | 4.30 / 4.43 | 2.84 / 3.11 | 2.56 / 2.71 |
| validate_smith_lima | medium(1-8KiB) | 1158 | 1441 | 4.32 / 4.59 | 2.89 / 3.05 | 2.56 / 2.82 |
| add42 | small(<1KiB) | 80 | 365 | 4.36 / 4.51 | 2.90 / 3.15 | 2.63 / 2.75 |
| fib | small(<1KiB) | 141 | 494 | 4.50 / 4.67 | 2.95 / 3.11 | 2.70 / 2.83 |
| fib_slow | small(<1KiB) | 125 | 461 | 4.34 / 4.57 | 2.95 / 3.16 | 2.65 / 2.81 |
| import_side_effect | small(<1KiB) | 86 | 377 | 4.30 / 4.55 | 2.86 / 3.05 | 2.66 / 2.81 |
| print42 | medium(1-8KiB) | 7192 | 13276 | 18.47 / 18.78 | 5.56 / 5.76 | 3.41 / 3.55 |
| print_str | medium(1-8KiB) | 1693 | 3564 | 8.10 / 8.36 | 3.68 / 3.85 | 2.91 / 3.11 |
| large_1mib | large(>8KiB) | 1070954 | 1113032 | 542.27 / 577.59 | 314.46 / 340.32 | 83.38 / 87.50 |

**Overall (p50 of per-module p50):** instrument 4.30 ms, verify 2.92 ms, bound 2.67 ms over 26 modules

| bucket | modules | instrument p50 | verify p50 | bound p50 |
| --- | --- | --- | --- | --- |
| large(>8KiB) | 1 | 542.27 ms | 314.46 ms | 83.38 ms |
| medium(1-8KiB) | 4 | 4.63 ms | 3.19 ms | 2.75 ms |
| small(<1KiB) | 21 | 4.29 ms | 2.90 ms | 2.65 ms |

**Peak RSS** on largest module `large_1mib.wasm` (1070954 B):

- instrument: 78320 KiB
- verify: 124768 KiB
- bound: 57696 KiB

**Long-run stability** on the same module: 40 consecutive instrument runs, first-quarter p50 545.58 ms, last-quarter p50 541.69 ms, drift -0.7%

## 运行时开销（V8，Phase 3）

```
runtime overhead (V8, 1000000 calls, each doing 10 i32.add):
  original: 7.8 ms
  metered:  21.4 ms
  ratio:    2.73x
```
