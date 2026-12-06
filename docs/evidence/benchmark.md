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
| coverage_control | small(<1KiB) | 259 | 775 | 5.09 / 7.32 | 3.12 / 5.59 | 3.13 / 4.41 |
| coverage_memory | small(<1KiB) | 260 | 562 | 4.57 / 5.42 | 3.02 / 3.75 | 2.64 / 3.71 |
| coverage_numeric | medium(1-8KiB) | 1197 | 1491 | 4.43 / 5.21 | 3.06 / 3.84 | 2.59 / 3.55 |
| coverage_table | small(<1KiB) | 148 | 447 | 4.89 / 5.83 | 3.51 / 3.95 | 3.12 / 3.61 |
| global_counter | small(<1KiB) | 68 | 356 | 3.94 / 23.95 | 2.71 / 3.42 | 2.40 / 2.55 |
| memory_hello | small(<1KiB) | 60 | 351 | 3.78 / 4.15 | 2.71 / 3.17 | 2.44 / 3.49 |
| simple_add | small(<1KiB) | 56 | 347 | 3.88 / 7.91 | 2.91 / 5.04 | 2.42 / 4.53 |
| validate_smith_alpha | small(<1KiB) | 154 | 428 | 3.93 / 17.21 | 2.79 / 4.07 | 2.43 / 2.94 |
| validate_smith_bravo | small(<1KiB) | 169 | 447 | 3.69 / 10.30 | 2.59 / 3.74 | 2.35 / 3.43 |
| validate_smith_charlie | small(<1KiB) | 283 | 605 | 4.32 / 6.50 | 2.97 / 4.02 | 2.76 / 5.21 |
| validate_smith_delta | small(<1KiB) | 323 | 603 | 4.31 / 5.06 | 3.14 / 3.77 | 2.74 / 3.30 |
| validate_smith_echo | small(<1KiB) | 166 | 449 | 4.32 / 5.16 | 3.39 / 4.20 | 2.97 / 4.93 |
| validate_smith_foxtrot | small(<1KiB) | 463 | 743 | 4.45 / 4.86 | 3.12 / 4.18 | 2.79 / 3.25 |
| validate_smith_golf | small(<1KiB) | 516 | 796 | 4.49 / 4.78 | 3.17 / 3.39 | 2.75 / 3.17 |
| validate_smith_hotel | small(<1KiB) | 649 | 933 | 5.35 / 7.88 | 3.09 / 5.19 | 2.63 / 9.70 |
| validate_smith_india | small(<1KiB) | 685 | 965 | 4.50 / 5.86 | 3.15 / 10.88 | 2.68 / 3.91 |
| validate_smith_juliet | small(<1KiB) | 903 | 1186 | 4.04 / 7.42 | 2.76 / 5.72 | 2.49 / 4.89 |
| validate_smith_kilo | small(<1KiB) | 571 | 854 | 4.34 / 5.03 | 3.05 / 4.81 | 2.65 / 3.36 |
| validate_smith_lima | medium(1-8KiB) | 1158 | 1441 | 4.56 / 14.21 | 3.06 / 5.57 | 2.62 / 3.54 |
| add42 | small(<1KiB) | 80 | 365 | 4.48 / 7.55 | 3.17 / 4.79 | 2.86 / 4.25 |
| fib | small(<1KiB) | 141 | 494 | 4.68 / 5.10 | 3.29 / 3.94 | 2.89 / 3.88 |
| fib_slow | small(<1KiB) | 125 | 461 | 4.59 / 5.59 | 3.32 / 6.89 | 2.88 / 3.23 |
| import_side_effect | small(<1KiB) | 86 | 377 | 4.46 / 4.63 | 3.17 / 3.49 | 2.78 / 3.07 |
| print42 | medium(1-8KiB) | 7192 | 13276 | 18.66 / 20.92 | 5.96 / 6.52 | 3.60 / 3.95 |
| print_str | medium(1-8KiB) | 1693 | 3564 | 8.58 / 10.02 | 4.04 / 4.77 | 3.17 / 4.19 |
| large_1mib | large(>8KiB) | 1070954 | 1113032 | 727.23 / 839.94 | 408.39 / 469.23 | 111.34 / 135.32 |

**Overall (p50 of per-module p50):** instrument 4.48 ms, verify 3.12 ms, bound 2.75 ms over 26 modules

| bucket | modules | instrument p50 | verify p50 | bound p50 |
| --- | --- | --- | --- | --- |
| large(>8KiB) | 1 | 727.23 ms | 408.39 ms | 111.34 ms |
| medium(1-8KiB) | 4 | 4.56 ms | 3.06 ms | 2.62 ms |
| small(<1KiB) | 21 | 4.45 ms | 3.12 ms | 2.74 ms |

**Peak RSS** on largest module `large_1mib.wasm` (1070954 B):

- instrument: 78208 KiB
- verify: 124688 KiB
- bound: 57664 KiB

**Long-run stability** on the same module: 40 consecutive instrument runs, first-quarter p50 681.87 ms, last-quarter p50 534.54 ms, drift -21.6%

## 运行时开销（V8，Phase 3）

```
runtime overhead (V8, 1000000 calls, each doing 10 i32.add):
  original: 7.9 ms
  metered:  20.5 ms
  ratio:    2.60x
```
