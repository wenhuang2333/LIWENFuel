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
| coverage_control | small(<1KiB) | 259 | 775 | 11.10 / 16.95 | 7.80 / 8.50 | 7.05 / 14.57 |
| coverage_memory | small(<1KiB) | 260 | 562 | 9.81 / 12.41 | 7.60 / 11.37 | 7.02 / 8.21 |
| coverage_numeric | medium(1-8KiB) | 1197 | 1491 | 11.25 / 15.64 | 8.66 / 9.79 | 7.67 / 8.70 |
| coverage_table | small(<1KiB) | 148 | 447 | 10.53 / 13.39 | 7.92 / 10.20 | 7.19 / 9.58 |
| global_counter | small(<1KiB) | 68 | 356 | 10.25 / 10.53 | 7.74 / 7.99 | 7.46 / 7.71 |
| memory_hello | small(<1KiB) | 60 | 351 | 10.63 / 14.70 | 7.16 / 8.44 | 7.35 / 11.72 |
| simple_add | small(<1KiB) | 56 | 347 | 10.51 / 11.16 | 7.83 / 10.62 | 7.38 / 10.90 |
| validate_smith_alpha | small(<1KiB) | 154 | 428 | 10.37 / 16.79 | 7.95 / 11.41 | 7.92 / 12.25 |
| validate_smith_bravo | small(<1KiB) | 169 | 447 | 10.74 / 12.20 | 7.94 / 9.81 | 7.11 / 8.89 |
| validate_smith_charlie | small(<1KiB) | 283 | 605 | 10.36 / 18.58 | 8.00 / 9.44 | 7.53 / 9.04 |
| validate_smith_delta | small(<1KiB) | 323 | 603 | 11.20 / 13.94 | 8.03 / 11.58 | 7.39 / 9.32 |
| validate_smith_echo | small(<1KiB) | 166 | 449 | 9.89 / 11.99 | 7.59 / 9.26 | 6.92 / 7.98 |
| validate_smith_foxtrot | small(<1KiB) | 463 | 743 | 9.92 / 15.17 | 7.22 / 7.91 | 6.77 / 7.29 |
| validate_smith_golf | small(<1KiB) | 516 | 796 | 9.94 / 12.87 | 7.68 / 8.22 | 6.58 / 7.24 |
| validate_smith_hotel | small(<1KiB) | 649 | 933 | 9.81 / 11.73 | 7.59 / 9.85 | 6.71 / 9.63 |
| validate_smith_india | small(<1KiB) | 685 | 965 | 9.62 / 10.72 | 7.20 / 7.86 | 6.84 / 7.50 |
| validate_smith_juliet | small(<1KiB) | 903 | 1186 | 9.33 / 12.94 | 6.45 / 7.98 | 5.80 / 7.75 |
| validate_smith_kilo | small(<1KiB) | 571 | 854 | 8.15 / 9.19 | 5.57 / 6.07 | 5.48 / 5.71 |
| validate_smith_lima | medium(1-8KiB) | 1158 | 1441 | 9.46 / 11.15 | 7.06 / 9.32 | 5.91 / 8.06 |
| add42 | small(<1KiB) | 80 | 365 | 9.61 / 12.91 | 7.01 / 9.24 | 6.46 / 10.66 |
| fib | small(<1KiB) | 141 | 494 | 9.44 / 11.13 | 6.70 / 8.91 | 6.08 / 7.47 |
| fib_slow | small(<1KiB) | 125 | 461 | 10.04 / 13.18 | 6.82 / 12.95 | 6.42 / 13.14 |
| import_side_effect | small(<1KiB) | 86 | 377 | 12.08 / 18.73 | 7.09 / 10.30 | 7.25 / 10.70 |
| print42 | medium(1-8KiB) | 7192 | 13276 | 42.80 / 113.23 | 12.62 / 23.13 | 7.91 / 47.71 |
| print_str | medium(1-8KiB) | 1693 | 3564 | 18.88 / 26.91 | 9.08 / 13.37 | 7.33 / 7.73 |
| large_1mib | large(>8KiB) | 1070954 | 1113032 | 1090.45 / 1468.24 | 684.71 / 815.67 | 170.02 / 206.61 |

**Overall (p50 of per-module p50):** instrument 10.36 ms, verify 7.68 ms, bound 7.11 ms over 26 modules

| bucket | modules | instrument p50 | verify p50 | bound p50 |
| --- | --- | --- | --- | --- |
| large(>8KiB) | 1 | 1090.45 ms | 684.71 ms | 170.02 ms |
| medium(1-8KiB) | 4 | 11.25 ms | 8.66 ms | 7.33 ms |
| small(<1KiB) | 21 | 10.04 ms | 7.59 ms | 7.02 ms |

**Peak RSS** on largest module `large_1mib.wasm` (1070954 B):

- instrument: 78304 KiB
- verify: 124752 KiB
- bound: 57712 KiB

**Long-run stability** on the same module: 40 consecutive instrument runs, first-quarter p50 1272.68 ms, last-quarter p50 1096.39 ms, drift -13.9%

## 运行时开销（V8，Phase 3）

```
runtime overhead (V8, 1000000 calls, each doing 10 i32.add):
  original: 24.9 ms
  metered:  47.6 ms
  ratio:    1.91x
```
