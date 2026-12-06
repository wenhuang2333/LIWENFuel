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
| coverage_control | small(<1KiB) | 259 | 775 | 4.09 / 4.22 | 2.51 / 2.58 | 2.26 / 2.48 |
| coverage_memory | small(<1KiB) | 260 | 562 | 3.57 / 3.88 | 2.45 / 2.68 | 2.25 / 2.50 |
| coverage_numeric | medium(1-8KiB) | 1197 | 1491 | 3.82 / 4.00 | 2.57 / 2.77 | 2.25 / 2.49 |
| coverage_table | small(<1KiB) | 148 | 447 | 3.54 / 3.64 | 2.35 / 2.57 | 2.22 / 2.30 |
| global_counter | small(<1KiB) | 68 | 356 | 3.54 / 3.77 | 2.41 / 2.53 | 2.25 / 2.41 |
| memory_hello | small(<1KiB) | 60 | 351 | 3.55 / 3.80 | 2.45 / 2.74 | 2.21 / 2.43 |
| simple_add | small(<1KiB) | 56 | 347 | 3.49 / 3.62 | 2.39 / 2.69 | 2.16 / 2.24 |
| validate_smith_alpha | small(<1KiB) | 154 | 428 | 3.52 / 3.64 | 2.40 / 2.47 | 2.17 / 2.39 |
| validate_smith_bravo | small(<1KiB) | 169 | 447 | 3.40 / 3.57 | 2.27 / 2.50 | 2.06 / 2.15 |
| validate_smith_charlie | small(<1KiB) | 283 | 605 | 3.57 / 3.74 | 2.41 / 2.50 | 2.22 / 2.29 |
| validate_smith_delta | small(<1KiB) | 323 | 603 | 3.49 / 3.88 | 2.33 / 2.51 | 2.04 / 2.28 |
| validate_smith_echo | small(<1KiB) | 166 | 449 | 3.42 / 3.51 | 2.32 / 2.35 | 2.05 / 2.22 |
| validate_smith_foxtrot | small(<1KiB) | 463 | 743 | 3.49 / 3.83 | 2.34 / 2.48 | 2.13 / 2.45 |
| validate_smith_golf | small(<1KiB) | 516 | 796 | 3.49 / 3.55 | 2.32 / 2.47 | 2.08 / 2.11 |
| validate_smith_hotel | small(<1KiB) | 649 | 933 | 3.46 / 3.61 | 2.35 / 2.43 | 2.06 / 2.30 |
| validate_smith_india | small(<1KiB) | 685 | 965 | 3.51 / 3.72 | 2.39 / 2.66 | 2.11 / 2.28 |
| validate_smith_juliet | small(<1KiB) | 903 | 1186 | 3.53 / 3.68 | 2.34 / 2.53 | 2.10 / 2.21 |
| validate_smith_kilo | small(<1KiB) | 571 | 854 | 3.54 / 3.58 | 2.36 / 2.53 | 2.13 / 2.21 |
| validate_smith_lima | medium(1-8KiB) | 1158 | 1441 | 3.56 / 3.63 | 2.36 / 2.59 | 2.07 / 2.16 |
| add42 | small(<1KiB) | 80 | 365 | 3.56 / 3.68 | 2.40 / 2.50 | 2.19 / 2.28 |
| fib | small(<1KiB) | 141 | 494 | 3.58 / 3.66 | 2.37 / 2.45 | 2.19 / 2.26 |
| fib_slow | small(<1KiB) | 125 | 461 | 3.70 / 4.61 | 2.45 / 2.56 | 2.23 / 2.35 |
| import_side_effect | small(<1KiB) | 86 | 377 | 3.74 / 3.80 | 2.51 / 2.64 | 2.31 / 2.49 |
| print42 | medium(1-8KiB) | 7192 | 13276 | 15.75 / 16.24 | 4.52 / 4.77 | 2.81 / 2.87 |
| print_str | medium(1-8KiB) | 1693 | 3564 | 6.66 / 6.92 | 2.92 / 3.04 | 2.31 / 2.43 |
| large_1mib | large(>8KiB) | 1070954 | 1113032 | 468.10 / 495.62 | 271.69 / 289.33 | 71.49 / 74.09 |

**Overall (p50 of per-module p50):** instrument 3.55 ms, verify 2.40 ms, bound 2.19 ms over 26 modules

| bucket | modules | instrument p50 | verify p50 | bound p50 |
| --- | --- | --- | --- | --- |
| large(>8KiB) | 1 | 468.10 ms | 271.69 ms | 71.49 ms |
| medium(1-8KiB) | 4 | 3.82 ms | 2.57 ms | 2.25 ms |
| small(<1KiB) | 21 | 3.54 ms | 2.39 ms | 2.17 ms |

**Peak RSS** on largest module `large_1mib.wasm` (1070954 B):

- instrument: 78272 KiB
- verify: 124752 KiB
- bound: 57696 KiB

**Long-run stability** on the same module: 40 consecutive instrument runs, first-quarter p50 463.62 ms, last-quarter p50 471.46 ms, drift +1.7%

## 运行时开销（V8，Phase 3）

```
runtime overhead (V8, 1000000 calls, each doing 10 i32.add):
  original: 7.0 ms
  metered:  19.5 ms
  ratio:    2.80x
```
