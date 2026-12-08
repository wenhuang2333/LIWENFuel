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
| coverage_control | small(<1KiB) | 259 | 775 | 6.75 / 6.90 | 4.17 / 4.67 | 3.66 / 3.85 |
| coverage_memory | small(<1KiB) | 260 | 562 | 5.96 / 6.21 | 4.14 / 4.92 | 3.73 / 4.08 |
| coverage_numeric | medium(1-8KiB) | 1197 | 1491 | 6.85 / 6.91 | 4.81 / 4.95 | 4.25 / 4.46 |
| coverage_table | small(<1KiB) | 148 | 447 | 6.37 / 7.20 | 4.49 / 5.31 | 4.09 / 5.00 |
| global_counter | small(<1KiB) | 68 | 356 | 6.74 / 8.87 | 4.83 / 6.59 | 4.34 / 5.95 |
| memory_hello | small(<1KiB) | 60 | 351 | 5.88 / 7.14 | 4.16 / 5.41 | 3.57 / 4.41 |
| simple_add | small(<1KiB) | 56 | 347 | 5.91 / 6.69 | 4.01 / 4.89 | 3.60 / 4.22 |
| validate_smith_alpha | small(<1KiB) | 154 | 428 | 6.34 / 9.12 | 4.38 / 5.05 | 4.15 / 4.69 |
| validate_smith_bravo | small(<1KiB) | 169 | 447 | 6.16 / 7.38 | 4.47 / 5.55 | 3.62 / 4.37 |
| validate_smith_charlie | small(<1KiB) | 283 | 605 | 6.12 / 12.77 | 3.86 / 4.17 | 3.40 / 4.62 |
| validate_smith_delta | small(<1KiB) | 323 | 603 | 5.77 / 6.10 | 3.79 / 4.27 | 3.32 / 4.38 |
| validate_smith_echo | small(<1KiB) | 166 | 449 | 5.79 / 8.29 | 3.87 / 4.47 | 3.74 / 4.20 |
| validate_smith_foxtrot | small(<1KiB) | 463 | 743 | 5.55 / 10.56 | 3.62 / 4.30 | 3.50 / 3.83 |
| validate_smith_golf | small(<1KiB) | 516 | 796 | 5.89 / 6.79 | 3.85 / 4.52 | 3.49 / 3.99 |
| validate_smith_hotel | small(<1KiB) | 649 | 933 | 5.95 / 6.10 | 4.03 / 4.35 | 3.59 / 3.90 |
| validate_smith_india | small(<1KiB) | 685 | 965 | 5.99 / 6.85 | 4.16 / 4.74 | 3.64 / 13.39 |
| validate_smith_juliet | small(<1KiB) | 903 | 1186 | 6.23 / 7.59 | 4.11 / 11.46 | 3.66 / 3.82 |
| validate_smith_kilo | small(<1KiB) | 571 | 854 | 5.93 / 6.30 | 3.88 / 4.27 | 3.46 / 3.85 |
| validate_smith_lima | medium(1-8KiB) | 1158 | 1441 | 6.57 / 8.20 | 4.52 / 4.75 | 3.96 / 4.55 |
| add42 | small(<1KiB) | 80 | 365 | 6.58 / 6.99 | 4.60 / 4.93 | 4.21 / 12.37 |
| fib | small(<1KiB) | 141 | 494 | 6.95 / 11.53 | 4.70 / 5.20 | 4.43 / 5.04 |
| fib_slow | small(<1KiB) | 125 | 461 | 6.80 / 7.71 | 4.70 / 5.55 | 4.22 / 4.91 |
| import_side_effect | small(<1KiB) | 86 | 377 | 6.68 / 9.68 | 4.43 / 6.22 | 4.22 / 5.62 |
| print42 | medium(1-8KiB) | 7192 | 13276 | 24.81 / 25.55 | 8.09 / 8.24 | 5.03 / 12.13 |
| print_str | medium(1-8KiB) | 1693 | 3564 | 11.81 / 12.84 | 5.37 / 5.62 | 4.13 / 5.39 |
| large_1mib | large(>8KiB) | 1070954 | 1113032 | 690.96 / 725.04 | 400.63 / 421.48 | 106.86 / 111.70 |

**Overall (p50 of per-module p50):** instrument 6.34 ms, verify 4.38 ms, bound 3.74 ms over 26 modules

| bucket | modules | instrument p50 | verify p50 | bound p50 |
| --- | --- | --- | --- | --- |
| large(>8KiB) | 1 | 690.96 ms | 400.63 ms | 106.86 ms |
| medium(1-8KiB) | 4 | 6.85 ms | 4.81 ms | 4.13 ms |
| small(<1KiB) | 21 | 6.12 ms | 4.16 ms | 3.66 ms |

**Peak RSS** on largest module `large_1mib.wasm` (1070954 B):

- instrument: 78288 KiB
- verify: 124736 KiB
- bound: 57696 KiB

**Long-run stability** on the same module: 40 consecutive instrument runs, first-quarter p50 681.42 ms, last-quarter p50 676.94 ms, drift -0.7%

## 运行时开销（V8，Phase 3）

```
runtime overhead (V8, 1000000 calls, each doing 10 i32.add):
  original: 9.0 ms
  metered:  28.9 ms
  ratio:    3.22x
```
