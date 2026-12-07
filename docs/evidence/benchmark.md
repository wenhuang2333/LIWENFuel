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
| coverage_control | small(<1KiB) | 259 | 775 | 4.16 / 4.27 | 2.55 / 2.76 | 2.33 / 2.49 |
| coverage_memory | small(<1KiB) | 260 | 562 | 3.68 / 3.88 | 2.51 / 2.57 | 2.24 / 2.36 |
| coverage_numeric | medium(1-8KiB) | 1197 | 1491 | 3.92 / 4.03 | 2.68 / 2.78 | 2.33 / 2.42 |
| coverage_table | small(<1KiB) | 148 | 447 | 3.66 / 3.76 | 2.47 / 2.60 | 2.22 / 2.39 |
| global_counter | small(<1KiB) | 68 | 356 | 3.64 / 3.95 | 2.44 / 2.51 | 2.27 / 2.58 |
| memory_hello | small(<1KiB) | 60 | 351 | 3.62 / 3.77 | 2.53 / 2.84 | 2.29 / 2.38 |
| simple_add | small(<1KiB) | 56 | 347 | 3.69 / 3.90 | 2.56 / 2.65 | 2.30 / 2.37 |
| validate_smith_alpha | small(<1KiB) | 154 | 428 | 3.70 / 3.81 | 2.52 / 2.61 | 2.25 / 2.30 |
| validate_smith_bravo | small(<1KiB) | 169 | 447 | 3.53 / 3.70 | 2.39 / 2.50 | 2.13 / 2.26 |
| validate_smith_charlie | small(<1KiB) | 283 | 605 | 3.76 / 3.88 | 2.51 / 2.58 | 2.28 / 2.47 |
| validate_smith_delta | small(<1KiB) | 323 | 603 | 3.64 / 3.78 | 2.45 / 2.55 | 2.26 / 2.33 |
| validate_smith_echo | small(<1KiB) | 166 | 449 | 3.60 / 4.03 | 2.44 / 2.69 | 2.22 / 2.39 |
| validate_smith_foxtrot | small(<1KiB) | 463 | 743 | 3.63 / 4.00 | 2.46 / 2.53 | 2.16 / 2.37 |
| validate_smith_golf | small(<1KiB) | 516 | 796 | 3.66 / 3.79 | 2.39 / 2.47 | 2.18 / 2.28 |
| validate_smith_hotel | small(<1KiB) | 649 | 933 | 3.64 / 3.84 | 2.44 / 2.81 | 2.20 / 2.32 |
| validate_smith_india | small(<1KiB) | 685 | 965 | 3.90 / 4.16 | 2.71 / 2.91 | 2.36 / 2.69 |
| validate_smith_juliet | small(<1KiB) | 903 | 1186 | 3.72 / 3.78 | 2.49 / 2.58 | 2.22 / 2.32 |
| validate_smith_kilo | small(<1KiB) | 571 | 854 | 3.67 / 4.04 | 2.45 / 2.83 | 2.21 / 2.54 |
| validate_smith_lima | medium(1-8KiB) | 1158 | 1441 | 3.77 / 3.93 | 2.50 / 2.58 | 2.18 / 2.26 |
| add42 | small(<1KiB) | 80 | 365 | 3.74 / 3.84 | 2.50 / 2.66 | 2.29 / 2.36 |
| fib | small(<1KiB) | 141 | 494 | 3.83 / 3.89 | 2.58 / 2.77 | 2.29 / 2.35 |
| fib_slow | small(<1KiB) | 125 | 461 | 3.88 / 4.03 | 2.58 / 2.71 | 2.35 / 2.40 |
| import_side_effect | small(<1KiB) | 86 | 377 | 3.70 / 3.79 | 2.53 / 2.82 | 2.33 / 2.82 |
| print42 | medium(1-8KiB) | 7192 | 13276 | 16.68 / 17.36 | 4.73 / 5.42 | 2.89 / 3.56 |
| print_str | medium(1-8KiB) | 1693 | 3564 | 7.00 / 7.76 | 3.12 / 3.54 | 2.48 / 2.89 |
| large_1mib | large(>8KiB) | 1070954 | 1113032 | 478.65 / 534.14 | 277.66 / 339.58 | 73.97 / 82.38 |

**Overall (p50 of per-module p50):** instrument 3.70 ms, verify 2.51 ms, bound 2.28 ms over 26 modules

| bucket | modules | instrument p50 | verify p50 | bound p50 |
| --- | --- | --- | --- | --- |
| large(>8KiB) | 1 | 478.65 ms | 277.66 ms | 73.97 ms |
| medium(1-8KiB) | 4 | 3.92 ms | 2.68 ms | 2.33 ms |
| small(<1KiB) | 21 | 3.68 ms | 2.50 ms | 2.26 ms |

**Peak RSS** on largest module `large_1mib.wasm` (1070954 B):

- instrument: 78288 KiB
- verify: 124784 KiB
- bound: 57712 KiB

**Long-run stability** on the same module: 40 consecutive instrument runs, first-quarter p50 470.94 ms, last-quarter p50 472.79 ms, drift +0.4%

## 运行时开销（V8，Phase 3）

```
runtime overhead (V8, 1000000 calls, each doing 10 i32.add):
  original: 6.8 ms
  metered:  18.9 ms
  ratio:    2.79x
```
