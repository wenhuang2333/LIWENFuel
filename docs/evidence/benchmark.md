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
| coverage_control | small(<1KiB) | 259 | 775 | 4.12 / 4.36 | 2.51 / 2.73 | 2.23 / 2.35 |
| coverage_memory | small(<1KiB) | 260 | 562 | 3.81 / 4.04 | 2.54 / 2.76 | 2.25 / 2.35 |
| coverage_numeric | medium(1-8KiB) | 1197 | 1491 | 3.95 / 4.05 | 2.66 / 2.83 | 2.26 / 2.38 |
| coverage_table | small(<1KiB) | 148 | 447 | 3.73 / 3.78 | 2.53 / 2.59 | 2.32 / 2.41 |
| global_counter | small(<1KiB) | 68 | 356 | 3.66 / 3.87 | 2.46 / 2.68 | 2.31 / 2.41 |
| memory_hello | small(<1KiB) | 60 | 351 | 3.61 / 3.80 | 2.49 / 2.64 | 2.19 / 2.32 |
| simple_add | small(<1KiB) | 56 | 347 | 3.66 / 4.22 | 2.52 / 2.84 | 2.39 / 2.89 |
| validate_smith_alpha | small(<1KiB) | 154 | 428 | 3.77 / 3.84 | 2.52 / 2.67 | 2.28 / 2.34 |
| validate_smith_bravo | small(<1KiB) | 169 | 447 | 3.62 / 3.94 | 2.41 / 2.70 | 2.18 / 2.22 |
| validate_smith_charlie | small(<1KiB) | 283 | 605 | 3.78 / 3.85 | 2.54 / 2.85 | 2.28 / 2.46 |
| validate_smith_delta | small(<1KiB) | 323 | 603 | 3.60 / 3.87 | 2.42 / 2.50 | 2.24 / 2.48 |
| validate_smith_echo | small(<1KiB) | 166 | 449 | 3.94 / 7.38 | 2.59 / 5.56 | 2.31 / 4.36 |
| validate_smith_foxtrot | small(<1KiB) | 463 | 743 | 3.73 / 3.97 | 2.42 / 2.58 | 2.17 / 2.27 |
| validate_smith_golf | small(<1KiB) | 516 | 796 | 3.75 / 3.90 | 2.52 / 2.60 | 2.18 / 2.33 |
| validate_smith_hotel | small(<1KiB) | 649 | 933 | 3.73 / 3.74 | 2.45 / 2.58 | 2.13 / 2.26 |
| validate_smith_india | small(<1KiB) | 685 | 965 | 3.69 / 3.78 | 2.45 / 2.53 | 2.18 / 2.27 |
| validate_smith_juliet | small(<1KiB) | 903 | 1186 | 3.78 / 3.80 | 2.44 / 2.56 | 2.22 / 2.34 |
| validate_smith_kilo | small(<1KiB) | 571 | 854 | 3.71 / 3.86 | 2.46 / 2.56 | 2.18 / 2.27 |
| validate_smith_lima | medium(1-8KiB) | 1158 | 1441 | 3.78 / 3.86 | 2.50 / 2.61 | 2.17 / 3.05 |
| add42 | small(<1KiB) | 80 | 365 | 3.71 / 3.88 | 2.48 / 2.58 | 2.26 / 2.42 |
| fib | small(<1KiB) | 141 | 494 | 3.89 / 3.97 | 2.55 / 2.78 | 2.28 / 2.45 |
| fib_slow | small(<1KiB) | 125 | 461 | 4.50 / 7.37 | 2.82 / 5.69 | 2.56 / 6.02 |
| import_side_effect | small(<1KiB) | 86 | 377 | 3.95 / 4.33 | 2.67 / 2.92 | 2.46 / 2.53 |
| print42 | medium(1-8KiB) | 7192 | 13276 | 17.41 / 17.85 | 4.94 / 5.19 | 2.94 / 3.02 |
| print_str | medium(1-8KiB) | 1693 | 3564 | 7.51 / 7.62 | 3.20 / 3.26 | 2.57 / 2.70 |
| large_1mib | large(>8KiB) | 1070954 | 1113032 | 506.62 / 573.97 | 288.60 / 324.18 | 78.60 / 85.59 |

**Overall (p50 of per-module p50):** instrument 3.78 ms, verify 2.52 ms, bound 2.26 ms over 26 modules

| bucket | modules | instrument p50 | verify p50 | bound p50 |
| --- | --- | --- | --- | --- |
| large(>8KiB) | 1 | 506.62 ms | 288.60 ms | 78.60 ms |
| medium(1-8KiB) | 4 | 3.95 ms | 2.66 ms | 2.26 ms |
| small(<1KiB) | 21 | 3.73 ms | 2.51 ms | 2.25 ms |

**Peak RSS** on largest module `large_1mib.wasm` (1070954 B):

- instrument: 78288 KiB
- verify: 124736 KiB
- bound: 57696 KiB

**Long-run stability** on the same module: 40 consecutive instrument runs, first-quarter p50 502.29 ms, last-quarter p50 478.71 ms, drift -4.7%

## 运行时开销（V8，Phase 3）

```
runtime overhead (V8, 1000000 calls, each doing 10 i32.add):
  original: 6.9 ms
  metered:  19.0 ms
  ratio:    2.77x
```
