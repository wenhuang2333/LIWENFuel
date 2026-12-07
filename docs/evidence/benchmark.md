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
| coverage_control | small(<1KiB) | 259 | 775 | 4.74 / 4.91 | 2.91 / 3.03 | 2.58 / 2.74 |
| coverage_memory | small(<1KiB) | 260 | 562 | 4.21 / 4.26 | 2.90 / 3.09 | 2.54 / 2.79 |
| coverage_numeric | medium(1-8KiB) | 1197 | 1491 | 4.52 / 4.61 | 3.08 / 3.20 | 2.66 / 2.81 |
| coverage_table | small(<1KiB) | 148 | 447 | 4.36 / 4.99 | 3.06 / 5.52 | 2.74 / 4.60 |
| global_counter | small(<1KiB) | 68 | 356 | 4.21 / 4.36 | 2.84 / 2.91 | 2.60 / 2.76 |
| memory_hello | small(<1KiB) | 60 | 351 | 4.13 / 4.28 | 2.85 / 3.04 | 2.63 / 2.78 |
| simple_add | small(<1KiB) | 56 | 347 | 4.15 / 4.33 | 2.83 / 2.97 | 2.58 / 2.96 |
| validate_smith_alpha | small(<1KiB) | 154 | 428 | 4.21 / 4.28 | 2.85 / 3.11 | 2.59 / 2.84 |
| validate_smith_bravo | small(<1KiB) | 169 | 447 | 4.04 / 4.10 | 2.75 / 2.82 | 2.46 / 2.50 |
| validate_smith_charlie | small(<1KiB) | 283 | 605 | 4.25 / 4.35 | 2.84 / 2.92 | 2.58 / 2.64 |
| validate_smith_delta | small(<1KiB) | 323 | 603 | 4.10 / 4.31 | 2.80 / 2.90 | 2.50 / 2.61 |
| validate_smith_echo | small(<1KiB) | 166 | 449 | 4.01 / 4.19 | 2.70 / 2.84 | 2.45 / 2.65 |
| validate_smith_foxtrot | small(<1KiB) | 463 | 743 | 4.12 / 4.27 | 2.76 / 2.85 | 2.48 / 2.52 |
| validate_smith_golf | small(<1KiB) | 516 | 796 | 4.10 / 4.13 | 2.75 / 2.83 | 2.49 / 2.57 |
| validate_smith_hotel | small(<1KiB) | 649 | 933 | 4.14 / 4.34 | 2.84 / 3.01 | 2.48 / 2.59 |
| validate_smith_india | small(<1KiB) | 685 | 965 | 4.19 / 4.39 | 2.80 / 3.01 | 2.51 / 2.65 |
| validate_smith_juliet | small(<1KiB) | 903 | 1186 | 4.18 / 4.31 | 2.79 / 2.92 | 2.44 / 2.54 |
| validate_smith_kilo | small(<1KiB) | 571 | 854 | 4.10 / 4.26 | 2.80 / 2.90 | 2.49 / 2.58 |
| validate_smith_lima | medium(1-8KiB) | 1158 | 1441 | 4.20 / 4.34 | 2.82 / 2.99 | 2.44 / 2.66 |
| add42 | small(<1KiB) | 80 | 365 | 4.20 / 4.24 | 2.81 / 2.92 | 2.58 / 2.66 |
| fib | small(<1KiB) | 141 | 494 | 4.30 / 4.53 | 2.99 / 3.11 | 2.64 / 2.96 |
| fib_slow | small(<1KiB) | 125 | 461 | 4.35 / 4.44 | 2.89 / 3.19 | 2.61 / 2.70 |
| import_side_effect | small(<1KiB) | 86 | 377 | 4.26 / 4.50 | 2.85 / 3.09 | 2.59 / 2.89 |
| print42 | medium(1-8KiB) | 7192 | 13276 | 18.32 / 18.48 | 5.30 / 5.41 | 3.20 / 3.29 |
| print_str | medium(1-8KiB) | 1693 | 3564 | 7.94 / 8.41 | 3.43 / 3.76 | 2.75 / 2.99 |
| large_1mib | large(>8KiB) | 1070954 | 1113032 | 538.67 / 628.17 | 309.73 / 363.53 | 83.19 / 91.46 |

**Overall (p50 of per-module p50):** instrument 4.21 ms, verify 2.84 ms, bound 2.58 ms over 26 modules

| bucket | modules | instrument p50 | verify p50 | bound p50 |
| --- | --- | --- | --- | --- |
| large(>8KiB) | 1 | 538.67 ms | 309.73 ms | 83.19 ms |
| medium(1-8KiB) | 4 | 4.52 ms | 3.08 ms | 2.66 ms |
| small(<1KiB) | 21 | 4.19 ms | 2.84 ms | 2.58 ms |

**Peak RSS** on largest module `large_1mib.wasm` (1070954 B):

- instrument: 78272 KiB
- verify: 124752 KiB
- bound: 57712 KiB

**Long-run stability** on the same module: 40 consecutive instrument runs, first-quarter p50 546.13 ms, last-quarter p50 531.35 ms, drift -2.7%

## 运行时开销（V8，Phase 3）

```
runtime overhead (V8, 1000000 calls, each doing 10 i32.add):
  original: 7.7 ms
  metered:  21.0 ms
  ratio:    2.72x
```
