## 环境

```
os:   Darwin 25.5.0 arm64
cpu:  Apple M5
moon: moon 0.1.20261207 (454d7df 2026-12-07)
bin:  _build/native/debug/build/cmd/liwenfuel/liwenfuel.exe (debug target, native)
samples: 9 per stage, p50/p95
```

| module | bucket | in(B) | out(B) | instrument p50/p95 | verify p50/p95 | bound p50/p95 |
| --- | --- | --- | --- | --- | --- | --- |
| coverage_control | small(<1KiB) | 259 | 775 | 4.94 / 8.71 | 3.22 / 4.73 | 2.86 / 4.52 |
| coverage_memory | small(<1KiB) | 260 | 562 | 4.30 / 4.71 | 3.03 / 3.54 | 2.79 / 3.12 |
| coverage_numeric | medium(1-8KiB) | 1197 | 1491 | 4.66 / 5.11 | 3.35 / 3.74 | 2.83 / 3.05 |
| coverage_table | small(<1KiB) | 148 | 447 | 4.23 / 4.32 | 2.93 / 3.16 | 2.63 / 2.91 |
| global_counter | small(<1KiB) | 68 | 356 | 4.29 / 4.49 | 2.93 / 3.32 | 2.67 / 2.93 |
| memory_hello | small(<1KiB) | 60 | 351 | 4.25 / 4.68 | 3.02 / 3.50 | 2.71 / 3.23 |
| simple_add | small(<1KiB) | 56 | 347 | 4.22 / 4.54 | 3.12 / 3.69 | 2.78 / 3.04 |
| validate_smith_alpha | small(<1KiB) | 154 | 428 | 3.95 / 4.26 | 2.74 / 2.97 | 2.44 / 2.60 |
| validate_smith_bravo | small(<1KiB) | 169 | 447 | 3.64 / 3.79 | 2.51 / 2.65 | 2.27 / 2.41 |
| validate_smith_charlie | small(<1KiB) | 283 | 605 | 3.74 / 3.93 | 2.55 / 2.78 | 2.33 / 2.54 |
| validate_smith_delta | small(<1KiB) | 323 | 603 | 3.81 / 4.39 | 2.56 / 3.19 | 2.27 / 2.87 |
| validate_smith_echo | small(<1KiB) | 166 | 449 | 3.56 / 3.94 | 2.53 / 3.02 | 2.23 / 2.49 |
| validate_smith_foxtrot | small(<1KiB) | 463 | 743 | 3.80 / 3.87 | 2.52 / 2.80 | 2.27 / 2.47 |
| validate_smith_golf | small(<1KiB) | 516 | 796 | 3.47 / 3.58 | 2.33 / 2.54 | 2.07 / 2.18 |
| validate_smith_hotel | small(<1KiB) | 649 | 933 | 3.35 / 3.43 | 2.25 / 2.42 | 2.04 / 2.22 |
| validate_smith_india | small(<1KiB) | 685 | 965 | 3.37 / 3.42 | 2.25 / 2.30 | 2.00 / 2.07 |
| validate_smith_juliet | small(<1KiB) | 903 | 1186 | 3.34 / 3.58 | 2.26 / 2.35 | 2.03 / 2.08 |
| validate_smith_kilo | small(<1KiB) | 571 | 854 | 3.35 / 3.44 | 2.29 / 2.36 | 2.02 / 2.20 |
| validate_smith_lima | medium(1-8KiB) | 1158 | 1441 | 3.42 / 3.53 | 2.28 / 2.42 | 2.03 / 2.14 |
| add42 | small(<1KiB) | 80 | 365 | 3.34 / 3.48 | 2.33 / 2.37 | 2.13 / 2.26 |
| fib | small(<1KiB) | 141 | 494 | 3.45 / 3.52 | 2.30 / 2.62 | 2.14 / 2.18 |
| fib_slow | small(<1KiB) | 125 | 461 | 3.45 / 3.59 | 2.32 / 2.44 | 2.12 / 2.25 |
| import_side_effect | small(<1KiB) | 86 | 377 | 3.40 / 3.50 | 2.33 / 2.50 | 2.14 / 2.25 |
| print42 | medium(1-8KiB) | 7192 | 13276 | 14.32 / 15.28 | 4.10 / 4.66 | 2.58 / 2.76 |
| print_str | medium(1-8KiB) | 1693 | 3564 | 6.25 / 6.37 | 2.78 / 2.90 | 2.25 / 2.36 |
| large_1mib | large(>8KiB) | 1070954 | 1113032 | 422.02 / 453.65 | 251.04 / 271.35 | 66.10 / 70.78 |

**Overall (p50 of per-module p50):** instrument 3.80 ms, verify 2.55 ms, bound 2.27 ms over 26 modules

| bucket | modules | instrument p50 | verify p50 | bound p50 |
| --- | --- | --- | --- | --- |
| large(>8KiB) | 1 | 422.02 ms | 251.04 ms | 66.10 ms |
| medium(1-8KiB) | 4 | 4.66 ms | 2.78 ms | 2.25 ms |
| small(<1KiB) | 21 | 3.64 ms | 2.52 ms | 2.27 ms |

**Peak RSS** on largest module `large_1mib.wasm` (1070954 B):

- instrument: 78384 KiB
- verify: 124864 KiB
- bound: 57776 KiB

**Long-run stability** on the same module: 40 consecutive instrument runs, first-quarter p50 454.17 ms, last-quarter p50 447.21 ms, drift -1.5%

## 运行时开销（V8，Phase 3）

```
runtime overhead (V8, 1000000 calls, each doing 10 i32.add):
  original: 6.6 ms
  metered:  19.6 ms
  ratio:    2.97x
```
