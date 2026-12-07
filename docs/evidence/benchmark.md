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
| coverage_control | small(<1KiB) | 259 | 775 | 11.00 / 11.87 | 7.97 / 8.39 | 7.18 / 8.21 |
| coverage_memory | small(<1KiB) | 260 | 562 | 9.47 / 13.42 | 7.42 / 9.08 | 6.42 / 7.42 |
| coverage_numeric | medium(1-8KiB) | 1197 | 1491 | 10.88 / 14.18 | 8.23 / 8.98 | 7.18 / 7.76 |
| coverage_table | small(<1KiB) | 148 | 447 | 9.75 / 12.91 | 6.64 / 7.95 | 5.83 / 7.11 |
| global_counter | small(<1KiB) | 68 | 356 | 10.05 / 12.24 | 7.35 / 8.56 | 6.98 / 7.46 |
| memory_hello | small(<1KiB) | 60 | 351 | 9.86 / 13.16 | 7.58 / 8.32 | 7.21 / 9.84 |
| simple_add | small(<1KiB) | 56 | 347 | 9.79 / 13.81 | 7.60 / 8.48 | 7.14 / 11.04 |
| validate_smith_alpha | small(<1KiB) | 154 | 428 | 10.34 / 13.53 | 7.71 / 9.59 | 7.12 / 7.52 |
| validate_smith_bravo | small(<1KiB) | 169 | 447 | 9.69 / 10.09 | 7.30 / 7.55 | 6.86 / 7.31 |
| validate_smith_charlie | small(<1KiB) | 283 | 605 | 10.10 / 10.39 | 7.61 / 9.43 | 6.92 / 7.46 |
| validate_smith_delta | small(<1KiB) | 323 | 603 | 9.94 / 14.73 | 7.39 / 8.10 | 6.92 / 7.25 |
| validate_smith_echo | small(<1KiB) | 166 | 449 | 9.56 / 9.87 | 7.22 / 7.72 | 6.68 / 6.94 |
| validate_smith_foxtrot | small(<1KiB) | 463 | 743 | 9.79 / 10.16 | 7.20 / 7.53 | 6.65 / 7.22 |
| validate_smith_golf | small(<1KiB) | 516 | 796 | 9.80 / 10.34 | 7.28 / 7.69 | 6.81 / 7.04 |
| validate_smith_hotel | small(<1KiB) | 649 | 933 | 9.67 / 10.80 | 7.39 / 7.66 | 6.80 / 10.23 |
| validate_smith_india | small(<1KiB) | 685 | 965 | 9.74 / 10.52 | 6.78 / 8.79 | 6.86 / 7.21 |
| validate_smith_juliet | small(<1KiB) | 903 | 1186 | 9.99 / 11.34 | 7.63 / 12.47 | 6.72 / 7.16 |
| validate_smith_kilo | small(<1KiB) | 571 | 854 | 9.61 / 10.13 | 7.11 / 7.76 | 6.71 / 7.29 |
| validate_smith_lima | medium(1-8KiB) | 1158 | 1441 | 9.96 / 10.99 | 7.48 / 7.81 | 6.67 / 7.18 |
| add42 | small(<1KiB) | 80 | 365 | 10.12 / 10.68 | 7.41 / 8.96 | 7.12 / 7.79 |
| fib | small(<1KiB) | 141 | 494 | 10.47 / 18.78 | 8.49 / 11.80 | 7.36 / 15.75 |
| fib_slow | small(<1KiB) | 125 | 461 | 11.06 / 15.68 | 9.45 / 11.19 | 7.89 / 11.74 |
| import_side_effect | small(<1KiB) | 86 | 377 | 10.96 / 31.88 | 9.07 / 16.47 | 8.11 / 14.76 |
| print42 | medium(1-8KiB) | 7192 | 13276 | 39.79 / 46.75 | 11.43 / 15.20 | 7.97 / 9.04 |
| print_str | medium(1-8KiB) | 1693 | 3564 | 17.36 / 18.97 | 7.93 / 9.15 | 6.51 / 9.23 |
| large_1mib | large(>8KiB) | 1070954 | 1113032 | 535.19 / 864.74 | 313.27 / 417.56 | 83.46 / 110.79 |

**Overall (p50 of per-module p50):** instrument 9.99 ms, verify 7.58 ms, bound 6.92 ms over 26 modules

| bucket | modules | instrument p50 | verify p50 | bound p50 |
| --- | --- | --- | --- | --- |
| large(>8KiB) | 1 | 535.19 ms | 313.27 ms | 83.46 ms |
| medium(1-8KiB) | 4 | 10.88 ms | 7.93 ms | 6.67 ms |
| small(<1KiB) | 21 | 9.86 ms | 7.41 ms | 6.92 ms |

**Peak RSS** on largest module `large_1mib.wasm` (1070954 B):

- instrument: 78224 KiB
- verify: 124720 KiB
- bound: 57728 KiB

**Long-run stability** on the same module: 40 consecutive instrument runs, first-quarter p50 545.23 ms, last-quarter p50 864.54 ms, drift +58.6%

## 运行时开销（V8，Phase 3）

```
runtime overhead (V8, 1000000 calls, each doing 10 i32.add):
  original: 10.0 ms
  metered:  27.8 ms
  ratio:    2.76x
```
