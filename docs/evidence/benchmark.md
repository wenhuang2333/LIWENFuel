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
| coverage_control | small(<1KiB) | 259 | 775 | 6.67 / 7.01 | 4.13 / 4.68 | 3.86 / 4.01 |
| coverage_memory | small(<1KiB) | 260 | 562 | 6.32 / 6.99 | 4.89 / 6.27 | 4.17 / 5.19 |
| coverage_numeric | medium(1-8KiB) | 1197 | 1491 | 6.38 / 6.57 | 4.72 / 5.32 | 3.90 / 4.31 |
| coverage_table | small(<1KiB) | 148 | 447 | 6.37 / 6.70 | 4.61 / 4.83 | 4.12 / 9.85 |
| global_counter | small(<1KiB) | 68 | 356 | 6.35 / 7.00 | 4.30 / 5.79 | 3.77 / 4.96 |
| memory_hello | small(<1KiB) | 60 | 351 | 5.89 / 6.25 | 4.12 / 4.26 | 3.78 / 3.91 |
| simple_add | small(<1KiB) | 56 | 347 | 5.67 / 6.22 | 4.05 / 5.81 | 3.71 / 9.95 |
| validate_smith_alpha | small(<1KiB) | 154 | 428 | 6.00 / 9.24 | 4.13 / 4.34 | 3.69 / 3.97 |
| validate_smith_bravo | small(<1KiB) | 169 | 447 | 6.31 / 7.34 | 4.33 / 4.70 | 3.77 / 6.63 |
| validate_smith_charlie | small(<1KiB) | 283 | 605 | 6.52 / 7.75 | 4.49 / 5.63 | 4.05 / 4.54 |
| validate_smith_delta | small(<1KiB) | 323 | 603 | 5.86 / 6.05 | 3.99 / 4.55 | 3.46 / 3.77 |
| validate_smith_echo | small(<1KiB) | 166 | 449 | 6.36 / 9.39 | 4.61 / 5.04 | 4.11 / 6.28 |
| validate_smith_foxtrot | small(<1KiB) | 463 | 743 | 6.24 / 6.60 | 4.36 / 4.53 | 3.75 / 3.98 |
| validate_smith_golf | small(<1KiB) | 516 | 796 | 6.21 / 6.62 | 4.45 / 5.81 | 3.84 / 5.77 |
| validate_smith_hotel | small(<1KiB) | 649 | 933 | 6.41 / 6.59 | 4.43 / 4.69 | 4.04 / 4.21 |
| validate_smith_india | small(<1KiB) | 685 | 965 | 6.50 / 12.50 | 4.74 / 5.80 | 4.02 / 5.43 |
| validate_smith_juliet | small(<1KiB) | 903 | 1186 | 5.59 / 6.12 | 3.87 / 4.62 | 3.42 / 3.46 |
| validate_smith_kilo | small(<1KiB) | 571 | 854 | 6.06 / 6.58 | 4.04 / 4.37 | 3.86 / 4.26 |
| validate_smith_lima | medium(1-8KiB) | 1158 | 1441 | 6.33 / 10.74 | 4.53 / 4.96 | 3.74 / 4.47 |
| add42 | small(<1KiB) | 80 | 365 | 6.32 / 7.37 | 4.44 / 4.68 | 4.02 / 4.34 |
| fib | small(<1KiB) | 141 | 494 | 6.32 / 7.33 | 4.00 / 4.81 | 3.84 / 5.20 |
| fib_slow | small(<1KiB) | 125 | 461 | 6.71 / 7.40 | 4.71 / 5.57 | 4.13 / 4.79 |
| import_side_effect | small(<1KiB) | 86 | 377 | 6.58 / 6.95 | 4.64 / 5.43 | 4.26 / 4.44 |
| print42 | medium(1-8KiB) | 7192 | 13276 | 25.29 / 26.85 | 8.09 / 8.84 | 5.27 / 10.71 |
| print_str | medium(1-8KiB) | 1693 | 3564 | 11.74 / 12.57 | 5.12 / 5.43 | 3.93 / 4.44 |
| large_1mib | large(>8KiB) | 1070954 | 1113032 | 679.82 / 723.93 | 395.02 / 419.50 | 105.53 / 112.37 |

**Overall (p50 of per-module p50):** instrument 6.35 ms, verify 4.45 ms, bound 3.90 ms over 26 modules

| bucket | modules | instrument p50 | verify p50 | bound p50 |
| --- | --- | --- | --- | --- |
| large(>8KiB) | 1 | 679.82 ms | 395.02 ms | 105.53 ms |
| medium(1-8KiB) | 4 | 6.38 ms | 4.72 ms | 3.90 ms |
| small(<1KiB) | 21 | 6.32 ms | 4.36 ms | 3.86 ms |

**Peak RSS** on largest module `large_1mib.wasm` (1070954 B):

- instrument: 78288 KiB
- verify: 124784 KiB
- bound: 57712 KiB

**Long-run stability** on the same module: 40 consecutive instrument runs, first-quarter p50 687.84 ms, last-quarter p50 692.09 ms, drift +0.6%

## 运行时开销（V8，Phase 3）

```
runtime overhead (V8, 1000000 calls, each doing 10 i32.add):
  original: 13.6 ms
  metered:  29.0 ms
  ratio:    2.13x
```
