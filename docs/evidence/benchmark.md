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
| coverage_control | small(<1KiB) | 259 | 775 | 6.79 / 12.42 | 4.09 / 4.47 | 3.76 / 3.93 |
| coverage_memory | small(<1KiB) | 260 | 562 | 6.47 / 6.96 | 4.56 / 4.72 | 4.00 / 4.25 |
| coverage_numeric | medium(1-8KiB) | 1197 | 1491 | 6.48 / 6.66 | 4.56 / 6.12 | 3.76 / 4.38 |
| coverage_table | small(<1KiB) | 148 | 447 | 5.81 / 6.22 | 4.01 / 4.36 | 3.62 / 3.92 |
| global_counter | small(<1KiB) | 68 | 356 | 6.26 / 6.62 | 4.36 / 4.68 | 4.07 / 4.38 |
| memory_hello | small(<1KiB) | 60 | 351 | 6.49 / 6.95 | 4.57 / 4.91 | 4.17 / 9.32 |
| simple_add | small(<1KiB) | 56 | 347 | 6.42 / 8.33 | 4.66 / 5.29 | 4.26 / 4.83 |
| validate_smith_alpha | small(<1KiB) | 154 | 428 | 6.67 / 9.79 | 4.51 / 5.39 | 4.05 / 4.37 |
| validate_smith_bravo | small(<1KiB) | 169 | 447 | 6.27 / 7.74 | 4.56 / 5.75 | 3.98 / 4.87 |
| validate_smith_charlie | small(<1KiB) | 283 | 605 | 6.07 / 8.54 | 4.33 / 4.88 | 3.69 / 6.05 |
| validate_smith_delta | small(<1KiB) | 323 | 603 | 5.75 / 5.97 | 3.93 / 4.54 | 3.54 / 3.82 |
| validate_smith_echo | small(<1KiB) | 166 | 449 | 6.26 / 9.96 | 4.41 / 4.76 | 3.86 / 4.02 |
| validate_smith_foxtrot | small(<1KiB) | 463 | 743 | 6.32 / 9.14 | 4.42 / 4.96 | 3.94 / 4.12 |
| validate_smith_golf | small(<1KiB) | 516 | 796 | 6.39 / 6.80 | 4.41 / 4.69 | 3.99 / 4.75 |
| validate_smith_hotel | small(<1KiB) | 649 | 933 | 5.66 / 6.23 | 4.00 / 4.93 | 3.58 / 4.76 |
| validate_smith_india | small(<1KiB) | 685 | 965 | 6.47 / 7.42 | 4.37 / 5.23 | 4.08 / 4.84 |
| validate_smith_juliet | small(<1KiB) | 903 | 1186 | 6.05 / 6.36 | 4.07 / 4.78 | 3.44 / 4.34 |
| validate_smith_kilo | small(<1KiB) | 571 | 854 | 6.22 / 6.58 | 4.13 / 4.84 | 3.80 / 4.54 |
| validate_smith_lima | medium(1-8KiB) | 1158 | 1441 | 6.44 / 12.85 | 4.57 / 5.10 | 3.97 / 4.22 |
| add42 | small(<1KiB) | 80 | 365 | 6.43 / 6.63 | 4.42 / 4.78 | 4.14 / 4.70 |
| fib | small(<1KiB) | 141 | 494 | 6.64 / 6.85 | 4.70 / 5.23 | 4.20 / 5.14 |
| fib_slow | small(<1KiB) | 125 | 461 | 6.80 / 9.89 | 4.67 / 5.13 | 4.17 / 4.57 |
| import_side_effect | small(<1KiB) | 86 | 377 | 6.47 / 6.82 | 4.75 / 5.65 | 4.16 / 4.96 |
| print42 | medium(1-8KiB) | 7192 | 13276 | 24.14 / 26.29 | 7.89 / 8.13 | 4.75 / 5.88 |
| print_str | medium(1-8KiB) | 1693 | 3564 | 12.45 / 12.74 | 5.42 / 5.93 | 4.42 / 4.68 |
| large_1mib | large(>8KiB) | 1070954 | 1113032 | 695.44 / 710.40 | 397.56 / 460.22 | 105.84 / 112.58 |

**Overall (p50 of per-module p50):** instrument 6.44 ms, verify 4.51 ms, bound 4.00 ms over 26 modules

| bucket | modules | instrument p50 | verify p50 | bound p50 |
| --- | --- | --- | --- | --- |
| large(>8KiB) | 1 | 695.44 ms | 397.56 ms | 105.84 ms |
| medium(1-8KiB) | 4 | 6.48 ms | 4.57 ms | 3.97 ms |
| small(<1KiB) | 21 | 6.39 ms | 4.41 ms | 3.99 ms |

**Peak RSS** on largest module `large_1mib.wasm` (1070954 B):

- instrument: 78288 KiB
- verify: 124800 KiB
- bound: 57728 KiB

**Long-run stability** on the same module: 40 consecutive instrument runs, first-quarter p50 684.00 ms, last-quarter p50 673.51 ms, drift -1.5%

## 运行时开销（V8，Phase 3）

```
runtime overhead (V8, 1000000 calls, each doing 10 i32.add):
  original: 13.4 ms
  metered:  35.6 ms
  ratio:    2.66x
```
