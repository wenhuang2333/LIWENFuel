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
| coverage_control | small(<1KiB) | 259 | 775 | 4.94 / 5.09 | 3.10 / 3.40 | 2.71 / 2.96 |
| coverage_memory | small(<1KiB) | 260 | 562 | 4.72 / 4.99 | 3.23 / 3.48 | 2.93 / 3.09 |
| coverage_numeric | medium(1-8KiB) | 1197 | 1491 | 4.49 / 4.67 | 3.08 / 3.19 | 2.66 / 2.81 |
| coverage_table | small(<1KiB) | 148 | 447 | 3.95 / 4.24 | 2.71 / 2.83 | 2.42 / 2.60 |
| global_counter | small(<1KiB) | 68 | 356 | 3.82 / 3.99 | 2.62 / 2.75 | 2.36 / 2.42 |
| memory_hello | small(<1KiB) | 60 | 351 | 3.86 / 3.94 | 2.58 / 2.68 | 2.40 / 2.44 |
| simple_add | small(<1KiB) | 56 | 347 | 3.61 / 3.70 | 2.51 / 2.58 | 2.27 / 2.40 |
| validate_smith_alpha | small(<1KiB) | 154 | 428 | 3.69 / 3.89 | 2.52 / 2.58 | 2.29 / 2.41 |
| validate_smith_bravo | small(<1KiB) | 169 | 447 | 3.63 / 3.69 | 2.40 / 2.52 | 2.21 / 2.32 |
| validate_smith_charlie | small(<1KiB) | 283 | 605 | 3.75 / 3.82 | 2.55 / 2.73 | 2.31 / 2.39 |
| validate_smith_delta | small(<1KiB) | 323 | 603 | 3.63 / 3.86 | 2.45 / 2.60 | 2.19 / 2.32 |
| validate_smith_echo | small(<1KiB) | 166 | 449 | 3.58 / 3.61 | 2.41 / 2.49 | 2.13 / 2.20 |
| validate_smith_foxtrot | small(<1KiB) | 463 | 743 | 3.49 / 3.89 | 2.36 / 2.49 | 2.13 / 2.23 |
| validate_smith_golf | small(<1KiB) | 516 | 796 | 3.55 / 3.68 | 2.34 / 2.47 | 2.12 / 2.34 |
| validate_smith_hotel | small(<1KiB) | 649 | 933 | 3.60 / 3.73 | 2.39 / 2.48 | 2.11 / 2.24 |
| validate_smith_india | small(<1KiB) | 685 | 965 | 3.66 / 3.98 | 2.44 / 2.70 | 2.20 / 2.25 |
| validate_smith_juliet | small(<1KiB) | 903 | 1186 | 3.71 / 8.85 | 2.41 / 2.56 | 2.17 / 2.30 |
| validate_smith_kilo | small(<1KiB) | 571 | 854 | 3.56 / 3.75 | 2.37 / 2.59 | 2.12 / 2.32 |
| validate_smith_lima | medium(1-8KiB) | 1158 | 1441 | 3.60 / 3.81 | 2.41 / 2.50 | 2.12 / 2.18 |
| add42 | small(<1KiB) | 80 | 365 | 3.53 / 3.64 | 2.40 / 2.49 | 2.21 / 2.63 |
| fib | small(<1KiB) | 141 | 494 | 3.67 / 4.01 | 2.47 / 2.51 | 2.22 / 2.26 |
| fib_slow | small(<1KiB) | 125 | 461 | 3.64 / 3.72 | 2.44 / 2.49 | 2.25 / 2.33 |
| import_side_effect | small(<1KiB) | 86 | 377 | 3.57 / 3.76 | 2.46 / 2.54 | 2.23 / 2.34 |
| print42 | medium(1-8KiB) | 7192 | 13276 | 15.56 / 15.91 | 4.43 / 4.82 | 2.68 / 2.76 |
| print_str | medium(1-8KiB) | 1693 | 3564 | 6.71 / 7.03 | 2.97 / 3.09 | 2.40 / 2.58 |
| large_1mib | large(>8KiB) | 1070954 | 1113032 | 466.03 / 473.83 | 273.82 / 276.03 | 72.67 / 74.25 |

**Overall (p50 of per-module p50):** instrument 3.67 ms, verify 2.47 ms, bound 2.25 ms over 26 modules

| bucket | modules | instrument p50 | verify p50 | bound p50 |
| --- | --- | --- | --- | --- |
| large(>8KiB) | 1 | 466.03 ms | 273.82 ms | 72.67 ms |
| medium(1-8KiB) | 4 | 4.49 ms | 2.97 ms | 2.40 ms |
| small(<1KiB) | 21 | 3.64 ms | 2.45 ms | 2.22 ms |

**Peak RSS** on largest module `large_1mib.wasm` (1070954 B):

- instrument: 78288 KiB
- verify: 124752 KiB
- bound: 57696 KiB

**Long-run stability** on the same module: 40 consecutive instrument runs, first-quarter p50 466.85 ms, last-quarter p50 465.87 ms, drift -0.2%

## 运行时开销（V8，Phase 3）

```
runtime overhead (V8, 1000000 calls, each doing 10 i32.add):
  original: 6.5 ms
  metered:  18.1 ms
  ratio:    2.77x
```
