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
| coverage_control | small(<1KiB) | 259 | 775 | 4.40 / 4.55 | 2.70 / 2.75 | 2.48 / 2.67 |
| coverage_memory | small(<1KiB) | 260 | 562 | 4.01 / 4.28 | 2.70 / 2.81 | 2.46 / 2.59 |
| coverage_numeric | medium(1-8KiB) | 1197 | 1491 | 4.25 / 4.47 | 2.84 / 2.88 | 2.45 / 2.54 |
| coverage_table | small(<1KiB) | 148 | 447 | 3.76 / 3.94 | 2.54 / 2.67 | 2.33 / 2.47 |
| global_counter | small(<1KiB) | 68 | 356 | 3.67 / 3.83 | 2.44 / 2.56 | 2.27 / 2.39 |
| memory_hello | small(<1KiB) | 60 | 351 | 3.83 / 3.93 | 2.61 / 2.93 | 2.38 / 2.44 |
| simple_add | small(<1KiB) | 56 | 347 | 3.66 / 3.77 | 2.50 / 2.64 | 2.27 / 2.33 |
| validate_smith_alpha | small(<1KiB) | 154 | 428 | 3.61 / 3.73 | 2.49 / 2.67 | 2.25 / 2.34 |
| validate_smith_bravo | small(<1KiB) | 169 | 447 | 3.70 / 5.68 | 2.39 / 2.56 | 2.16 / 2.58 |
| validate_smith_charlie | small(<1KiB) | 283 | 605 | 3.70 / 3.84 | 2.52 / 2.59 | 2.29 / 2.38 |
| validate_smith_delta | small(<1KiB) | 323 | 603 | 3.57 / 3.66 | 2.42 / 2.59 | 2.16 / 2.24 |
| validate_smith_echo | small(<1KiB) | 166 | 449 | 3.55 / 3.61 | 2.40 / 2.49 | 2.14 / 2.26 |
| validate_smith_foxtrot | small(<1KiB) | 463 | 743 | 3.65 / 3.84 | 2.38 / 2.52 | 2.19 / 2.24 |
| validate_smith_golf | small(<1KiB) | 516 | 796 | 3.71 / 3.93 | 2.41 / 2.53 | 2.16 / 2.54 |
| validate_smith_hotel | small(<1KiB) | 649 | 933 | 3.69 / 7.53 | 2.42 / 2.49 | 2.18 / 2.24 |
| validate_smith_india | small(<1KiB) | 685 | 965 | 3.62 / 3.92 | 2.46 / 2.54 | 2.18 / 2.24 |
| validate_smith_juliet | small(<1KiB) | 903 | 1186 | 3.65 / 3.74 | 2.42 / 2.47 | 2.17 / 2.26 |
| validate_smith_kilo | small(<1KiB) | 571 | 854 | 3.60 / 3.76 | 2.43 / 2.57 | 2.20 / 2.26 |
| validate_smith_lima | medium(1-8KiB) | 1158 | 1441 | 3.67 / 3.98 | 2.45 / 2.51 | 2.17 / 2.26 |
| add42 | small(<1KiB) | 80 | 365 | 3.76 / 3.84 | 2.56 / 2.63 | 2.34 / 2.51 |
| fib | small(<1KiB) | 141 | 494 | 3.71 / 3.88 | 2.53 / 2.58 | 2.22 / 2.34 |
| fib_slow | small(<1KiB) | 125 | 461 | 3.84 / 3.96 | 2.51 / 2.71 | 2.29 / 2.42 |
| import_side_effect | small(<1KiB) | 86 | 377 | 3.68 / 3.81 | 2.48 / 2.53 | 2.27 / 2.32 |
| print42 | medium(1-8KiB) | 7192 | 13276 | 16.33 / 16.84 | 4.60 / 4.83 | 2.83 / 3.06 |
| print_str | medium(1-8KiB) | 1693 | 3564 | 7.01 / 7.22 | 3.01 / 3.15 | 2.40 / 2.54 |
| large_1mib | large(>8KiB) | 1070954 | 1113032 | 481.41 / 509.13 | 278.31 / 321.63 | 73.38 / 80.44 |

**Overall (p50 of per-module p50):** instrument 3.70 ms, verify 2.50 ms, bound 2.27 ms over 26 modules

| bucket | modules | instrument p50 | verify p50 | bound p50 |
| --- | --- | --- | --- | --- |
| large(>8KiB) | 1 | 481.41 ms | 278.31 ms | 73.38 ms |
| medium(1-8KiB) | 4 | 4.25 ms | 2.84 ms | 2.40 ms |
| small(<1KiB) | 21 | 3.69 ms | 2.48 ms | 2.25 ms |

**Peak RSS** on largest module `large_1mib.wasm` (1070954 B):

- instrument: 78224 KiB
- verify: 124704 KiB
- bound: 57696 KiB

**Long-run stability** on the same module: 40 consecutive instrument runs, first-quarter p50 482.63 ms, last-quarter p50 477.08 ms, drift -1.2%

## 运行时开销（V8，Phase 3）

```
runtime overhead (V8, 1000000 calls, each doing 10 i32.add):
  original: 6.6 ms
  metered:  21.7 ms
  ratio:    3.26x
```
