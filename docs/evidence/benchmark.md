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
| coverage_control | small(<1KiB) | 259 | 775 | 4.55 / 4.87 | 2.84 / 3.23 | 2.56 / 2.61 |
| coverage_memory | small(<1KiB) | 260 | 562 | 4.05 / 4.36 | 2.74 / 3.03 | 2.59 / 2.75 |
| coverage_numeric | medium(1-8KiB) | 1197 | 1491 | 4.29 / 4.53 | 3.01 / 3.11 | 2.65 / 2.80 |
| coverage_table | small(<1KiB) | 148 | 447 | 4.38 / 4.53 | 3.00 / 3.22 | 2.73 / 2.83 |
| global_counter | small(<1KiB) | 68 | 356 | 4.66 / 4.79 | 3.13 / 3.35 | 2.90 / 3.22 |
| memory_hello | small(<1KiB) | 60 | 351 | 4.63 / 5.13 | 3.12 / 3.43 | 2.97 / 3.06 |
| simple_add | small(<1KiB) | 56 | 347 | 4.79 / 5.33 | 3.38 / 3.51 | 3.09 / 3.44 |
| validate_smith_alpha | small(<1KiB) | 154 | 428 | 4.53 / 4.73 | 3.07 / 3.16 | 2.83 / 2.94 |
| validate_smith_bravo | small(<1KiB) | 169 | 447 | 4.45 / 4.79 | 2.98 / 3.11 | 2.65 / 2.76 |
| validate_smith_charlie | small(<1KiB) | 283 | 605 | 4.73 / 5.11 | 3.12 / 3.35 | 2.83 / 2.95 |
| validate_smith_delta | small(<1KiB) | 323 | 603 | 4.54 / 4.80 | 2.99 / 3.31 | 2.72 / 2.90 |
| validate_smith_echo | small(<1KiB) | 166 | 449 | 4.77 / 5.31 | 3.31 / 3.57 | 2.77 / 3.02 |
| validate_smith_foxtrot | small(<1KiB) | 463 | 743 | 4.57 / 5.16 | 3.05 / 3.42 | 2.68 / 2.98 |
| validate_smith_golf | small(<1KiB) | 516 | 796 | 4.53 / 4.67 | 2.97 / 3.12 | 2.67 / 2.87 |
| validate_smith_hotel | small(<1KiB) | 649 | 933 | 4.53 / 4.84 | 2.95 / 3.23 | 2.67 / 2.80 |
| validate_smith_india | small(<1KiB) | 685 | 965 | 4.55 / 4.95 | 3.07 / 4.19 | 2.68 / 2.85 |
| validate_smith_juliet | small(<1KiB) | 903 | 1186 | 8.38 / 22.66 | 5.85 / 19.37 | 6.05 / 6.33 |
| validate_smith_kilo | small(<1KiB) | 571 | 854 | 8.74 / 9.10 | 6.54 / 6.75 | 6.09 / 6.25 |
| validate_smith_lima | medium(1-8KiB) | 1158 | 1441 | 9.35 / 9.82 | 7.25 / 9.47 | 6.61 / 8.34 |
| add42 | small(<1KiB) | 80 | 365 | 9.67 / 9.97 | 7.27 / 7.56 | 6.80 / 7.26 |
| fib | small(<1KiB) | 141 | 494 | 10.00 / 10.23 | 7.34 / 7.63 | 6.90 / 8.05 |
| fib_slow | small(<1KiB) | 125 | 461 | 9.97 / 10.34 | 7.27 / 7.71 | 6.91 / 7.34 |
| import_side_effect | small(<1KiB) | 86 | 377 | 9.53 / 10.15 | 7.40 / 7.91 | 6.75 / 7.14 |
| print42 | medium(1-8KiB) | 7192 | 13276 | 35.78 / 37.37 | 11.72 / 11.91 | 7.89 / 8.01 |
| print_str | medium(1-8KiB) | 1693 | 3564 | 17.17 / 17.53 | 8.42 / 8.86 | 7.09 / 7.30 |
| large_1mib | large(>8KiB) | 1070954 | 1113032 | 1017.49 / 1139.60 | 560.24 / 605.93 | 139.44 / 146.88 |

**Overall (p50 of per-module p50):** instrument 4.73 ms, verify 3.13 ms, bound 2.90 ms over 26 modules

| bucket | modules | instrument p50 | verify p50 | bound p50 |
| --- | --- | --- | --- | --- |
| large(>8KiB) | 1 | 1017.49 ms | 560.24 ms | 139.44 ms |
| medium(1-8KiB) | 4 | 9.35 ms | 7.25 ms | 6.61 ms |
| small(<1KiB) | 21 | 4.63 ms | 3.12 ms | 2.83 ms |

**Peak RSS** on largest module `large_1mib.wasm` (1070954 B):

- instrument: 78272 KiB
- verify: 124752 KiB
- bound: 57696 KiB

**Long-run stability** on the same module: 40 consecutive instrument runs, first-quarter p50 741.95 ms, last-quarter p50 477.52 ms, drift -35.6%

## 运行时开销（V8，Phase 3）

```
runtime overhead (V8, 1000000 calls, each doing 10 i32.add):
  original: 6.9 ms
  metered:  18.5 ms
  ratio:    2.67x
```
