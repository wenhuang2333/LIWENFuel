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
| coverage_control | small(<1KiB) | 259 | 775 | 6.67 / 7.15 | 4.08 / 4.96 | 3.70 / 5.43 |
| coverage_memory | small(<1KiB) | 260 | 562 | 6.50 / 7.11 | 4.59 / 5.63 | 4.13 / 6.64 |
| coverage_numeric | medium(1-8KiB) | 1197 | 1491 | 6.87 / 7.06 | 4.97 / 5.49 | 4.17 / 6.98 |
| coverage_table | small(<1KiB) | 148 | 447 | 6.49 / 6.78 | 4.72 / 4.84 | 4.22 / 4.39 |
| global_counter | small(<1KiB) | 68 | 356 | 6.35 / 6.50 | 4.52 / 5.06 | 4.13 / 10.79 |
| memory_hello | small(<1KiB) | 60 | 351 | 6.39 / 14.90 | 4.61 / 5.15 | 4.24 / 4.63 |
| simple_add | small(<1KiB) | 56 | 347 | 6.69 / 7.48 | 4.63 / 8.49 | 4.37 / 6.32 |
| validate_smith_alpha | small(<1KiB) | 154 | 428 | 6.49 / 6.79 | 4.51 / 4.84 | 4.12 / 4.41 |
| validate_smith_bravo | small(<1KiB) | 169 | 447 | 6.35 / 7.49 | 4.45 / 4.84 | 4.05 / 4.76 |
| validate_smith_charlie | small(<1KiB) | 283 | 605 | 6.34 / 6.90 | 4.65 / 5.72 | 4.22 / 4.69 |
| validate_smith_delta | small(<1KiB) | 323 | 603 | 6.22 / 6.47 | 4.44 / 4.96 | 3.90 / 4.12 |
| validate_smith_echo | small(<1KiB) | 166 | 449 | 5.99 / 6.29 | 4.23 / 6.30 | 3.91 / 4.19 |
| validate_smith_foxtrot | small(<1KiB) | 463 | 743 | 6.26 / 7.54 | 4.42 / 4.78 | 3.93 / 11.95 |
| validate_smith_golf | small(<1KiB) | 516 | 796 | 6.39 / 8.53 | 4.44 / 5.69 | 4.07 / 12.39 |
| validate_smith_hotel | small(<1KiB) | 649 | 933 | 6.63 / 6.97 | 4.61 / 5.11 | 4.15 / 4.43 |
| validate_smith_india | small(<1KiB) | 685 | 965 | 5.89 / 6.81 | 3.89 / 5.66 | 3.55 / 4.01 |
| validate_smith_juliet | small(<1KiB) | 903 | 1186 | 6.29 / 6.81 | 4.40 / 4.54 | 3.86 / 4.09 |
| validate_smith_kilo | small(<1KiB) | 571 | 854 | 6.77 / 8.11 | 4.92 / 6.22 | 4.24 / 4.91 |
| validate_smith_lima | medium(1-8KiB) | 1158 | 1441 | 5.95 / 6.21 | 4.05 / 5.00 | 3.51 / 3.68 |
| add42 | small(<1KiB) | 80 | 365 | 6.54 / 7.40 | 4.57 / 4.75 | 4.10 / 4.30 |
| fib | small(<1KiB) | 141 | 494 | 6.80 / 12.96 | 4.05 / 4.68 | 3.77 / 12.34 |
| fib_slow | small(<1KiB) | 125 | 461 | 6.49 / 6.85 | 4.41 / 5.96 | 4.03 / 6.09 |
| import_side_effect | small(<1KiB) | 86 | 377 | 6.18 / 8.43 | 4.44 / 4.95 | 4.03 / 4.60 |
| print42 | medium(1-8KiB) | 7192 | 13276 | 25.57 / 28.09 | 8.15 / 8.99 | 5.04 / 5.09 |
| print_str | medium(1-8KiB) | 1693 | 3564 | 12.45 / 13.16 | 5.55 / 7.38 | 4.53 / 9.06 |
| large_1mib | large(>8KiB) | 1070954 | 1113032 | 695.63 / 706.06 | 393.98 / 404.70 | 110.35 / 113.41 |

**Overall (p50 of per-module p50):** instrument 6.49 ms, verify 4.52 ms, bound 4.12 ms over 26 modules

| bucket | modules | instrument p50 | verify p50 | bound p50 |
| --- | --- | --- | --- | --- |
| large(>8KiB) | 1 | 695.63 ms | 393.98 ms | 110.35 ms |
| medium(1-8KiB) | 4 | 6.87 ms | 4.97 ms | 4.17 ms |
| small(<1KiB) | 21 | 6.39 ms | 4.45 ms | 4.07 ms |

**Peak RSS** on largest module `large_1mib.wasm` (1070954 B):

- instrument: 78336 KiB
- verify: 124768 KiB
- bound: 57744 KiB

**Long-run stability** on the same module: 40 consecutive instrument runs, first-quarter p50 696.95 ms, last-quarter p50 674.76 ms, drift -3.2%

## 运行时开销（V8，Phase 3）

```
runtime overhead (V8, 1000000 calls, each doing 10 i32.add):
  original: 13.3 ms
  metered:  29.8 ms
  ratio:    2.24x
```
