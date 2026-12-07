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
| coverage_control | small(<1KiB) | 259 | 775 | 4.14 / 4.24 | 2.53 / 2.67 | 2.30 / 2.45 |
| coverage_memory | small(<1KiB) | 260 | 562 | 3.71 / 3.78 | 2.47 / 2.55 | 2.22 / 2.36 |
| coverage_numeric | medium(1-8KiB) | 1197 | 1491 | 3.96 / 4.07 | 2.66 / 2.81 | 2.27 / 2.31 |
| coverage_table | small(<1KiB) | 148 | 447 | 3.60 / 3.71 | 2.41 / 2.52 | 2.17 / 2.34 |
| global_counter | small(<1KiB) | 68 | 356 | 3.54 / 3.63 | 2.43 / 2.54 | 2.23 / 2.34 |
| memory_hello | small(<1KiB) | 60 | 351 | 3.56 / 3.71 | 2.46 / 2.56 | 2.27 / 2.32 |
| simple_add | small(<1KiB) | 56 | 347 | 3.46 / 3.65 | 2.37 / 2.49 | 2.21 / 2.29 |
| validate_smith_alpha | small(<1KiB) | 154 | 428 | 3.58 / 3.67 | 2.45 / 2.62 | 2.22 / 2.29 |
| validate_smith_bravo | small(<1KiB) | 169 | 447 | 3.51 / 3.64 | 2.33 / 2.45 | 2.14 / 2.41 |
| validate_smith_charlie | small(<1KiB) | 283 | 605 | 3.59 / 3.80 | 2.41 / 2.55 | 2.21 / 2.32 |
| validate_smith_delta | small(<1KiB) | 323 | 603 | 3.51 / 3.76 | 2.33 / 2.56 | 2.18 / 2.28 |
| validate_smith_echo | small(<1KiB) | 166 | 449 | 3.45 / 3.71 | 2.31 / 2.42 | 2.11 / 2.27 |
| validate_smith_foxtrot | small(<1KiB) | 463 | 743 | 3.56 / 3.73 | 2.36 / 2.47 | 2.13 / 2.25 |
| validate_smith_golf | small(<1KiB) | 516 | 796 | 3.46 / 3.63 | 2.35 / 2.44 | 2.04 / 2.15 |
| validate_smith_hotel | small(<1KiB) | 649 | 933 | 3.51 / 3.87 | 2.35 / 2.53 | 2.13 / 2.33 |
| validate_smith_india | small(<1KiB) | 685 | 965 | 3.66 / 3.80 | 2.43 / 2.74 | 2.19 / 2.30 |
| validate_smith_juliet | small(<1KiB) | 903 | 1186 | 3.67 / 3.71 | 2.42 / 2.52 | 2.19 / 2.25 |
| validate_smith_kilo | small(<1KiB) | 571 | 854 | 3.53 / 3.76 | 2.37 / 2.47 | 2.14 / 2.19 |
| validate_smith_lima | medium(1-8KiB) | 1158 | 1441 | 3.66 / 3.73 | 2.38 / 2.50 | 2.17 / 2.27 |
| add42 | small(<1KiB) | 80 | 365 | 3.66 / 3.73 | 2.42 / 2.51 | 2.22 / 2.34 |
| fib | small(<1KiB) | 141 | 494 | 3.66 / 3.81 | 2.42 / 2.46 | 2.23 / 2.31 |
| fib_slow | small(<1KiB) | 125 | 461 | 3.63 / 3.81 | 2.46 / 2.67 | 2.19 / 2.34 |
| import_side_effect | small(<1KiB) | 86 | 377 | 3.61 / 3.87 | 2.45 / 2.55 | 2.29 / 2.33 |
| print42 | medium(1-8KiB) | 7192 | 13276 | 15.67 / 15.95 | 4.55 / 4.62 | 2.75 / 2.94 |
| print_str | medium(1-8KiB) | 1693 | 3564 | 6.67 / 7.06 | 2.91 / 3.13 | 2.40 / 2.52 |
| large_1mib | large(>8KiB) | 1070954 | 1113032 | 470.98 / 492.75 | 272.88 / 278.13 | 72.78 / 79.02 |

**Overall (p50 of per-module p50):** instrument 3.61 ms, verify 2.42 ms, bound 2.21 ms over 26 modules

| bucket | modules | instrument p50 | verify p50 | bound p50 |
| --- | --- | --- | --- | --- |
| large(>8KiB) | 1 | 470.98 ms | 272.88 ms | 72.78 ms |
| medium(1-8KiB) | 4 | 3.96 ms | 2.66 ms | 2.27 ms |
| small(<1KiB) | 21 | 3.58 ms | 2.42 ms | 2.19 ms |

**Peak RSS** on largest module `large_1mib.wasm` (1070954 B):

- instrument: 78336 KiB
- verify: 124768 KiB
- bound: 57728 KiB

**Long-run stability** on the same module: 40 consecutive instrument runs, first-quarter p50 469.97 ms, last-quarter p50 470.15 ms, drift +0.0%

## 运行时开销（V8，Phase 3）

```
runtime overhead (V8, 1000000 calls, each doing 10 i32.add):
  original: 6.7 ms
  metered:  18.2 ms
  ratio:    2.72x
```
