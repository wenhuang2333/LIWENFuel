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
| coverage_control | small(<1KiB) | 259 | 775 | 5.52 / 5.64 | 3.35 / 3.48 | 3.09 / 3.30 |
| coverage_memory | small(<1KiB) | 260 | 562 | 4.90 / 4.98 | 3.31 / 3.38 | 3.01 / 3.17 |
| coverage_numeric | medium(1-8KiB) | 1197 | 1491 | 5.20 / 5.25 | 3.47 / 3.60 | 3.01 / 3.11 |
| coverage_table | small(<1KiB) | 148 | 447 | 4.75 / 4.88 | 3.20 / 3.30 | 2.91 / 2.98 |
| global_counter | small(<1KiB) | 68 | 356 | 4.89 / 7.99 | 3.27 / 3.92 | 3.09 / 3.38 |
| memory_hello | small(<1KiB) | 60 | 351 | 5.53 / 5.67 | 3.77 / 4.01 | 3.41 / 3.74 |
| simple_add | small(<1KiB) | 56 | 347 | 5.50 / 5.59 | 3.77 / 3.85 | 3.44 / 3.74 |
| validate_smith_alpha | small(<1KiB) | 154 | 428 | 5.49 / 5.54 | 3.75 / 3.84 | 3.40 / 3.46 |
| validate_smith_bravo | small(<1KiB) | 169 | 447 | 5.91 / 6.35 | 4.03 / 4.22 | 3.57 / 3.85 |
| validate_smith_charlie | small(<1KiB) | 283 | 605 | 6.34 / 6.47 | 4.21 / 4.41 | 3.83 / 3.90 |
| validate_smith_delta | small(<1KiB) | 323 | 603 | 6.13 / 6.23 | 4.08 / 4.20 | 3.67 / 3.91 |
| validate_smith_echo | small(<1KiB) | 166 | 449 | 6.00 / 6.10 | 4.05 / 4.18 | 3.64 / 3.68 |
| validate_smith_foxtrot | small(<1KiB) | 463 | 743 | 6.14 / 6.28 | 4.11 / 4.85 | 3.65 / 3.86 |
| validate_smith_golf | small(<1KiB) | 516 | 796 | 6.36 / 7.03 | 4.26 / 4.77 | 3.83 / 4.24 |
| validate_smith_hotel | small(<1KiB) | 649 | 933 | 6.27 / 7.15 | 4.19 / 4.70 | 3.74 / 4.22 |
| validate_smith_india | small(<1KiB) | 685 | 965 | 6.14 / 6.98 | 4.16 / 4.74 | 3.69 / 4.23 |
| validate_smith_juliet | small(<1KiB) | 903 | 1186 | 6.36 / 7.10 | 4.23 / 4.69 | 3.70 / 4.16 |
| validate_smith_kilo | small(<1KiB) | 571 | 854 | 6.20 / 7.17 | 4.15 / 4.80 | 3.64 / 4.23 |
| validate_smith_lima | medium(1-8KiB) | 1158 | 1441 | 6.29 / 7.18 | 4.20 / 4.78 | 3.71 / 4.19 |
| add42 | small(<1KiB) | 80 | 365 | 6.32 / 8.43 | 4.28 / 4.41 | 3.81 / 4.23 |
| fib | small(<1KiB) | 141 | 494 | 6.47 / 6.87 | 4.30 / 4.42 | 3.87 / 4.39 |
| fib_slow | small(<1KiB) | 125 | 461 | 5.66 / 5.98 | 3.72 / 3.82 | 3.42 / 3.51 |
| import_side_effect | small(<1KiB) | 86 | 377 | 5.39 / 5.57 | 3.60 / 3.68 | 3.32 / 3.45 |
| print42 | medium(1-8KiB) | 7192 | 13276 | 23.79 / 24.03 | 6.69 / 6.89 | 4.10 / 4.23 |
| print_str | medium(1-8KiB) | 1693 | 3564 | 9.07 / 9.41 | 3.95 / 4.13 | 3.20 / 3.27 |
| large_1mib | large(>8KiB) | 1070954 | 1113032 | 1273.33 / 1373.58 | 729.26 / 782.78 | 188.22 / 207.09 |

**Overall (p50 of per-module p50):** instrument 6.14 ms, verify 4.08 ms, bound 3.64 ms over 26 modules

| bucket | modules | instrument p50 | verify p50 | bound p50 |
| --- | --- | --- | --- | --- |
| large(>8KiB) | 1 | 1273.33 ms | 729.26 ms | 188.22 ms |
| medium(1-8KiB) | 4 | 6.29 ms | 3.95 ms | 3.20 ms |
| small(<1KiB) | 21 | 6.00 ms | 4.05 ms | 3.64 ms |

**Peak RSS** on largest module `large_1mib.wasm` (1070954 B):

- instrument: 78288 KiB
- verify: 124752 KiB
- bound: 57696 KiB

**Long-run stability** on the same module: 40 consecutive instrument runs, first-quarter p50 706.64 ms, last-quarter p50 1309.81 ms, drift +85.4%

## 运行时开销（V8，Phase 3）

```
runtime overhead (V8, 1000000 calls, each doing 10 i32.add):
  original: 15.5 ms
  metered:  28.6 ms
  ratio:    1.85x
```
