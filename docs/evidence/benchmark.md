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
| coverage_control | small(<1KiB) | 259 | 775 | 6.48 / 6.93 | 4.15 / 4.63 | 3.57 / 4.16 |
| coverage_memory | small(<1KiB) | 260 | 562 | 5.77 / 6.21 | 4.00 / 4.32 | 3.55 / 3.69 |
| coverage_numeric | medium(1-8KiB) | 1197 | 1491 | 6.16 / 6.51 | 4.30 / 4.64 | 3.58 / 3.97 |
| coverage_table | small(<1KiB) | 148 | 447 | 5.69 / 5.99 | 3.94 / 4.17 | 3.54 / 3.81 |
| global_counter | small(<1KiB) | 68 | 356 | 5.84 / 6.82 | 4.51 / 5.50 | 3.87 / 4.50 |
| memory_hello | small(<1KiB) | 60 | 351 | 6.07 / 6.49 | 4.22 / 4.43 | 3.81 / 4.28 |
| simple_add | small(<1KiB) | 56 | 347 | 6.04 / 6.37 | 4.38 / 5.17 | 3.87 / 4.10 |
| validate_smith_alpha | small(<1KiB) | 154 | 428 | 5.79 / 6.70 | 4.13 / 4.39 | 3.59 / 4.45 |
| validate_smith_bravo | small(<1KiB) | 169 | 447 | 5.47 / 5.69 | 3.77 / 4.35 | 3.36 / 3.81 |
| validate_smith_charlie | small(<1KiB) | 283 | 605 | 5.84 / 6.19 | 3.93 / 4.25 | 3.52 / 3.76 |
| validate_smith_delta | small(<1KiB) | 323 | 603 | 5.58 / 5.75 | 3.74 / 4.35 | 3.34 / 3.51 |
| validate_smith_echo | small(<1KiB) | 166 | 449 | 5.55 / 5.68 | 3.80 / 4.18 | 3.40 / 3.52 |
| validate_smith_foxtrot | small(<1KiB) | 463 | 743 | 5.51 / 5.97 | 3.65 / 4.09 | 3.24 / 3.58 |
| validate_smith_golf | small(<1KiB) | 516 | 796 | 5.55 / 5.77 | 3.68 / 4.24 | 3.38 / 3.54 |
| validate_smith_hotel | small(<1KiB) | 649 | 933 | 5.56 / 5.75 | 3.90 / 4.11 | 3.31 / 3.52 |
| validate_smith_india | small(<1KiB) | 685 | 965 | 5.83 / 6.08 | 3.85 / 4.32 | 3.46 / 3.83 |
| validate_smith_juliet | small(<1KiB) | 903 | 1186 | 5.71 / 5.94 | 3.89 / 4.50 | 3.30 / 3.53 |
| validate_smith_kilo | small(<1KiB) | 571 | 854 | 5.55 / 5.81 | 3.84 / 4.18 | 3.32 / 3.57 |
| validate_smith_lima | medium(1-8KiB) | 1158 | 1441 | 5.78 / 5.96 | 3.89 / 4.09 | 3.39 / 3.52 |
| add42 | small(<1KiB) | 80 | 365 | 5.66 / 5.80 | 3.90 / 4.08 | 3.53 / 3.72 |
| fib | small(<1KiB) | 141 | 494 | 5.94 / 6.40 | 4.06 / 4.23 | 3.60 / 3.77 |
| fib_slow | small(<1KiB) | 125 | 461 | 6.06 / 6.34 | 3.90 / 4.59 | 3.54 / 3.73 |
| import_side_effect | small(<1KiB) | 86 | 377 | 5.61 / 5.99 | 4.00 / 4.28 | 3.53 / 3.73 |
| print42 | medium(1-8KiB) | 7192 | 13276 | 23.65 / 25.03 | 6.91 / 7.60 | 4.00 / 4.62 |
| print_str | medium(1-8KiB) | 1693 | 3564 | 9.53 / 10.66 | 4.34 / 4.75 | 3.41 / 3.92 |
| large_1mib | large(>8KiB) | 1070954 | 1113032 | 680.29 / 754.74 | 392.45 / 450.48 | 108.27 / 114.51 |

**Overall (p50 of per-module p50):** instrument 5.79 ms, verify 3.94 ms, bound 3.53 ms over 26 modules

| bucket | modules | instrument p50 | verify p50 | bound p50 |
| --- | --- | --- | --- | --- |
| large(>8KiB) | 1 | 680.29 ms | 392.45 ms | 108.27 ms |
| medium(1-8KiB) | 4 | 6.16 ms | 4.30 ms | 3.41 ms |
| small(<1KiB) | 21 | 5.71 ms | 3.90 ms | 3.53 ms |

**Peak RSS** on largest module `large_1mib.wasm` (1070954 B):

- instrument: 78272 KiB
- verify: 124784 KiB
- bound: 57744 KiB

**Long-run stability** on the same module: 40 consecutive instrument runs, first-quarter p50 679.47 ms, last-quarter p50 682.64 ms, drift +0.5%

## 运行时开销（V8，Phase 3）

```
runtime overhead (V8, 1000000 calls, each doing 10 i32.add):
  original: 10.3 ms
  metered:  32.5 ms
  ratio:    3.14x
```
