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
| coverage_control | small(<1KiB) | 259 | 775 | 5.19 / 5.69 | 3.46 / 3.63 | 3.07 / 3.41 |
| coverage_memory | small(<1KiB) | 260 | 562 | 5.03 / 12.72 | 3.34 / 3.72 | 3.07 / 3.53 |
| coverage_numeric | medium(1-8KiB) | 1197 | 1491 | 6.00 / 6.73 | 4.02 / 4.23 | 3.40 / 3.53 |
| coverage_table | small(<1KiB) | 148 | 447 | 4.93 / 5.02 | 3.31 / 3.53 | 2.95 / 3.06 |
| global_counter | small(<1KiB) | 68 | 356 | 4.47 / 4.62 | 2.98 / 3.23 | 2.70 / 2.87 |
| memory_hello | small(<1KiB) | 60 | 351 | 4.37 / 4.45 | 2.98 / 3.09 | 2.73 / 2.83 |
| simple_add | small(<1KiB) | 56 | 347 | 4.36 / 4.47 | 2.98 / 3.23 | 2.71 / 2.85 |
| validate_smith_alpha | small(<1KiB) | 154 | 428 | 4.05 / 4.30 | 2.82 / 2.98 | 2.55 / 2.73 |
| validate_smith_bravo | small(<1KiB) | 169 | 447 | 4.02 / 4.21 | 2.70 / 2.76 | 2.44 / 2.53 |
| validate_smith_charlie | small(<1KiB) | 283 | 605 | 4.22 / 4.35 | 2.86 / 2.95 | 2.57 / 2.67 |
| validate_smith_delta | small(<1KiB) | 323 | 603 | 4.04 / 4.23 | 2.74 / 2.97 | 2.48 / 2.75 |
| validate_smith_echo | small(<1KiB) | 166 | 449 | 4.03 / 4.19 | 2.71 / 2.74 | 2.41 / 2.51 |
| validate_smith_foxtrot | small(<1KiB) | 463 | 743 | 4.14 / 4.32 | 2.74 / 2.88 | 2.48 / 2.69 |
| validate_smith_golf | small(<1KiB) | 516 | 796 | 4.20 / 4.40 | 2.82 / 2.93 | 2.50 / 2.68 |
| validate_smith_hotel | small(<1KiB) | 649 | 933 | 4.12 / 4.22 | 2.76 / 2.81 | 2.43 / 2.50 |
| validate_smith_india | small(<1KiB) | 685 | 965 | 3.91 / 4.14 | 2.73 / 2.84 | 2.33 / 2.48 |
| validate_smith_juliet | small(<1KiB) | 903 | 1186 | 3.97 / 4.28 | 2.65 / 2.76 | 2.44 / 2.57 |
| validate_smith_kilo | small(<1KiB) | 571 | 854 | 4.09 / 4.31 | 2.76 / 2.90 | 2.41 / 2.56 |
| validate_smith_lima | medium(1-8KiB) | 1158 | 1441 | 4.61 / 5.08 | 3.13 / 3.76 | 2.79 / 3.40 |
| add42 | small(<1KiB) | 80 | 365 | 4.16 / 4.34 | 2.84 / 2.92 | 2.61 / 2.75 |
| fib | small(<1KiB) | 141 | 494 | 4.30 / 4.47 | 2.87 / 3.08 | 2.61 / 2.82 |
| fib_slow | small(<1KiB) | 125 | 461 | 4.37 / 4.46 | 2.82 / 2.96 | 2.58 / 2.75 |
| import_side_effect | small(<1KiB) | 86 | 377 | 4.15 / 4.36 | 2.84 / 2.88 | 2.53 / 2.66 |
| print42 | medium(1-8KiB) | 7192 | 13276 | 17.12 / 17.99 | 4.88 / 5.10 | 2.95 / 3.18 |
| print_str | medium(1-8KiB) | 1693 | 3564 | 7.47 / 7.73 | 3.22 / 3.42 | 2.57 / 2.77 |
| large_1mib | large(>8KiB) | 1070954 | 1113032 | 525.70 / 545.93 | 305.15 / 323.46 | 79.09 / 82.51 |

**Overall (p50 of per-module p50):** instrument 4.30 ms, verify 2.86 ms, bound 2.58 ms over 26 modules

| bucket | modules | instrument p50 | verify p50 | bound p50 |
| --- | --- | --- | --- | --- |
| large(>8KiB) | 1 | 525.70 ms | 305.15 ms | 79.09 ms |
| medium(1-8KiB) | 4 | 6.00 ms | 3.22 ms | 2.79 ms |
| small(<1KiB) | 21 | 4.16 ms | 2.82 ms | 2.55 ms |

**Peak RSS** on largest module `large_1mib.wasm` (1070954 B):

- instrument: 78272 KiB
- verify: 124800 KiB
- bound: 57680 KiB

**Long-run stability** on the same module: 40 consecutive instrument runs, first-quarter p50 528.04 ms, last-quarter p50 525.35 ms, drift -0.5%

## 运行时开销（V8，Phase 3）

```
runtime overhead (V8, 1000000 calls, each doing 10 i32.add):
  original: 7.6 ms
  metered:  23.1 ms
  ratio:    3.05x
```
