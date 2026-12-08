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
| coverage_control | small(<1KiB) | 259 | 775 | 6.85 / 7.33 | 4.09 / 4.50 | 3.71 / 4.17 |
| coverage_memory | small(<1KiB) | 260 | 562 | 6.52 / 7.43 | 4.58 / 5.49 | 4.28 / 5.73 |
| coverage_numeric | medium(1-8KiB) | 1197 | 1491 | 6.34 / 7.62 | 4.60 / 5.31 | 3.78 / 4.41 |
| coverage_table | small(<1KiB) | 148 | 447 | 5.80 / 5.91 | 4.10 / 4.39 | 3.62 / 3.74 |
| global_counter | small(<1KiB) | 68 | 356 | 6.00 / 6.96 | 4.60 / 4.90 | 3.85 / 4.31 |
| memory_hello | small(<1KiB) | 60 | 351 | 6.38 / 6.94 | 4.63 / 5.39 | 4.09 / 6.86 |
| simple_add | small(<1KiB) | 56 | 347 | 6.33 / 6.77 | 4.66 / 5.25 | 4.24 / 4.51 |
| validate_smith_alpha | small(<1KiB) | 154 | 428 | 6.45 / 7.13 | 4.54 / 5.21 | 4.01 / 7.03 |
| validate_smith_bravo | small(<1KiB) | 169 | 447 | 6.43 / 15.41 | 4.30 / 4.59 | 3.97 / 4.67 |
| validate_smith_charlie | small(<1KiB) | 283 | 605 | 6.61 / 7.15 | 4.76 / 5.09 | 4.25 / 4.89 |
| validate_smith_delta | small(<1KiB) | 323 | 603 | 6.13 / 6.45 | 4.20 / 4.44 | 3.52 / 4.02 |
| validate_smith_echo | small(<1KiB) | 166 | 449 | 6.37 / 8.77 | 4.18 / 4.66 | 3.91 / 5.14 |
| validate_smith_foxtrot | small(<1KiB) | 463 | 743 | 6.64 / 6.76 | 4.59 / 5.15 | 4.09 / 5.09 |
| validate_smith_golf | small(<1KiB) | 516 | 796 | 6.48 / 8.44 | 4.54 / 4.89 | 3.99 / 4.28 |
| validate_smith_hotel | small(<1KiB) | 649 | 933 | 6.40 / 7.58 | 4.58 / 5.28 | 3.96 / 4.95 |
| validate_smith_india | small(<1KiB) | 685 | 965 | 6.55 / 9.44 | 4.73 / 6.56 | 4.21 / 5.49 |
| validate_smith_juliet | small(<1KiB) | 903 | 1186 | 5.79 / 7.55 | 3.97 / 5.91 | 3.54 / 4.39 |
| validate_smith_kilo | small(<1KiB) | 571 | 854 | 6.14 / 6.64 | 4.32 / 4.50 | 3.68 / 4.57 |
| validate_smith_lima | medium(1-8KiB) | 1158 | 1441 | 6.52 / 7.01 | 4.50 / 5.14 | 4.07 / 4.45 |
| add42 | small(<1KiB) | 80 | 365 | 6.56 / 7.79 | 4.79 / 5.40 | 4.29 / 10.22 |
| fib | small(<1KiB) | 141 | 494 | 6.66 / 6.97 | 4.88 / 5.68 | 4.23 / 4.48 |
| fib_slow | small(<1KiB) | 125 | 461 | 6.12 / 7.25 | 4.43 / 5.71 | 3.76 / 4.28 |
| import_side_effect | small(<1KiB) | 86 | 377 | 6.02 / 6.45 | 4.06 / 4.37 | 3.66 / 4.00 |
| print42 | medium(1-8KiB) | 7192 | 13276 | 24.60 / 26.24 | 7.88 / 8.70 | 5.06 / 5.29 |
| print_str | medium(1-8KiB) | 1693 | 3564 | 12.32 / 18.57 | 5.34 / 6.05 | 4.46 / 4.96 |
| large_1mib | large(>8KiB) | 1070954 | 1113032 | 692.03 / 716.61 | 392.95 / 425.46 | 106.72 / 115.08 |

**Overall (p50 of per-module p50):** instrument 6.45 ms, verify 4.58 ms, bound 4.01 ms over 26 modules

| bucket | modules | instrument p50 | verify p50 | bound p50 |
| --- | --- | --- | --- | --- |
| large(>8KiB) | 1 | 692.03 ms | 392.95 ms | 106.72 ms |
| medium(1-8KiB) | 4 | 6.52 ms | 4.60 ms | 4.07 ms |
| small(<1KiB) | 21 | 6.40 ms | 4.54 ms | 3.97 ms |

**Peak RSS** on largest module `large_1mib.wasm` (1070954 B):

- instrument: 78288 KiB
- verify: 124768 KiB
- bound: 57728 KiB

**Long-run stability** on the same module: 40 consecutive instrument runs, first-quarter p50 678.99 ms, last-quarter p50 690.76 ms, drift +1.7%

## 运行时开销（V8，Phase 3）

```
runtime overhead (V8, 1000000 calls, each doing 10 i32.add):
  original: 9.3 ms
  metered:  29.9 ms
  ratio:    3.22x
```
