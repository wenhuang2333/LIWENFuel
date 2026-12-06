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
| coverage_control | small(<1KiB) | 259 | 775 | 4.15 / 4.48 | 2.58 / 2.69 | 2.32 / 2.73 |
| coverage_memory | small(<1KiB) | 260 | 562 | 3.70 / 3.82 | 2.56 / 2.68 | 2.25 / 2.34 |
| coverage_numeric | medium(1-8KiB) | 1197 | 1491 | 3.92 / 4.11 | 2.71 / 2.86 | 2.28 / 2.53 |
| coverage_table | small(<1KiB) | 148 | 447 | 3.69 / 3.84 | 2.52 / 2.61 | 2.26 / 2.45 |
| global_counter | small(<1KiB) | 68 | 356 | 3.56 / 3.78 | 2.45 / 2.56 | 2.24 / 2.39 |
| memory_hello | small(<1KiB) | 60 | 351 | 3.60 / 3.75 | 2.51 / 2.57 | 2.25 / 2.31 |
| simple_add | small(<1KiB) | 56 | 347 | 3.57 / 3.79 | 2.42 / 2.53 | 2.23 / 2.42 |
| validate_smith_alpha | small(<1KiB) | 154 | 428 | 3.56 / 3.84 | 2.46 / 2.51 | 2.19 / 2.26 |
| validate_smith_bravo | small(<1KiB) | 169 | 447 | 3.45 / 3.62 | 2.33 / 2.36 | 2.11 / 2.20 |
| validate_smith_charlie | small(<1KiB) | 283 | 605 | 3.64 / 3.75 | 2.46 / 2.54 | 2.23 / 2.32 |
| validate_smith_delta | small(<1KiB) | 323 | 603 | 3.55 / 3.68 | 2.40 / 2.47 | 2.10 / 2.40 |
| validate_smith_echo | small(<1KiB) | 166 | 449 | 3.51 / 3.64 | 2.38 / 2.45 | 2.13 / 2.27 |
| validate_smith_foxtrot | small(<1KiB) | 463 | 743 | 3.45 / 3.69 | 2.35 / 2.44 | 2.13 / 2.17 |
| validate_smith_golf | small(<1KiB) | 516 | 796 | 3.59 / 3.99 | 2.36 / 2.58 | 2.18 / 2.29 |
| validate_smith_hotel | small(<1KiB) | 649 | 933 | 3.60 / 3.67 | 2.38 / 2.44 | 2.13 / 2.18 |
| validate_smith_india | small(<1KiB) | 685 | 965 | 3.59 / 3.74 | 2.40 / 2.48 | 2.14 / 2.21 |
| validate_smith_juliet | small(<1KiB) | 903 | 1186 | 3.63 / 3.73 | 2.43 / 2.56 | 2.15 / 2.30 |
| validate_smith_kilo | small(<1KiB) | 571 | 854 | 3.57 / 3.74 | 2.38 / 2.43 | 2.11 / 2.22 |
| validate_smith_lima | medium(1-8KiB) | 1158 | 1441 | 3.70 / 3.76 | 2.41 / 2.61 | 2.15 / 2.21 |
| add42 | small(<1KiB) | 80 | 365 | 3.56 / 3.71 | 2.44 / 2.59 | 2.23 / 2.33 |
| fib | small(<1KiB) | 141 | 494 | 3.72 / 3.94 | 2.45 / 2.60 | 2.24 / 2.38 |
| fib_slow | small(<1KiB) | 125 | 461 | 3.71 / 3.86 | 2.48 / 2.59 | 2.22 / 2.35 |
| import_side_effect | small(<1KiB) | 86 | 377 | 3.63 / 3.72 | 2.42 / 2.49 | 2.23 / 2.42 |
| print42 | medium(1-8KiB) | 7192 | 13276 | 15.79 / 16.60 | 4.53 / 4.86 | 2.73 / 2.94 |
| print_str | medium(1-8KiB) | 1693 | 3564 | 6.90 / 7.16 | 2.97 / 3.12 | 2.42 / 2.67 |
| large_1mib | large(>8KiB) | 1070954 | 1113032 | 723.92 / 866.31 | 370.18 / 504.73 | 101.35 / 137.41 |

**Overall (p50 of per-module p50):** instrument 3.63 ms, verify 2.45 ms, bound 2.23 ms over 26 modules

| bucket | modules | instrument p50 | verify p50 | bound p50 |
| --- | --- | --- | --- | --- |
| large(>8KiB) | 1 | 723.92 ms | 370.18 ms | 101.35 ms |
| medium(1-8KiB) | 4 | 3.92 ms | 2.71 ms | 2.28 ms |
| small(<1KiB) | 21 | 3.59 ms | 2.43 ms | 2.22 ms |

**Peak RSS** on largest module `large_1mib.wasm` (1070954 B):

- instrument: 78256 KiB
- verify: 124736 KiB
- bound: 57696 KiB

**Long-run stability** on the same module: 40 consecutive instrument runs, first-quarter p50 477.72 ms, last-quarter p50 698.41 ms, drift +46.2%

## 运行时开销（V8，Phase 3）

```
runtime overhead (V8, 1000000 calls, each doing 10 i32.add):
  original: 13.9 ms
  metered:  39.1 ms
  ratio:    2.82x
```
