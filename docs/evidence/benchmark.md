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
| coverage_control | small(<1KiB) | 259 | 775 | 4.38 / 4.58 | 2.68 / 2.76 | 2.44 / 2.49 |
| coverage_memory | small(<1KiB) | 260 | 562 | 3.96 / 4.16 | 2.75 / 2.77 | 2.47 / 2.70 |
| coverage_numeric | medium(1-8KiB) | 1197 | 1491 | 4.21 / 4.27 | 2.87 / 2.98 | 2.47 / 2.52 |
| coverage_table | small(<1KiB) | 148 | 447 | 3.90 / 3.96 | 2.69 / 2.83 | 2.43 / 2.65 |
| global_counter | small(<1KiB) | 68 | 356 | 3.87 / 3.98 | 2.64 / 2.70 | 2.47 / 2.66 |
| memory_hello | small(<1KiB) | 60 | 351 | 3.87 / 3.90 | 2.66 / 2.70 | 2.47 / 2.49 |
| simple_add | small(<1KiB) | 56 | 347 | 3.88 / 3.91 | 2.61 / 2.87 | 2.40 / 2.56 |
| validate_smith_alpha | small(<1KiB) | 154 | 428 | 3.92 / 4.03 | 2.62 / 2.76 | 2.42 / 2.74 |
| validate_smith_bravo | small(<1KiB) | 169 | 447 | 3.79 / 3.82 | 2.56 / 2.63 | 2.34 / 2.40 |
| validate_smith_charlie | small(<1KiB) | 283 | 605 | 3.88 / 4.00 | 2.66 / 2.71 | 2.38 / 2.53 |
| validate_smith_delta | small(<1KiB) | 323 | 603 | 3.82 / 4.23 | 2.58 / 3.15 | 2.34 / 2.84 |
| validate_smith_echo | small(<1KiB) | 166 | 449 | 3.89 / 4.10 | 2.65 / 2.82 | 2.43 / 2.65 |
| validate_smith_foxtrot | small(<1KiB) | 463 | 743 | 3.82 / 3.91 | 2.58 / 2.67 | 2.33 / 2.38 |
| validate_smith_golf | small(<1KiB) | 516 | 796 | 3.84 / 4.08 | 2.54 / 2.59 | 2.32 / 2.44 |
| validate_smith_hotel | small(<1KiB) | 649 | 933 | 3.84 / 3.92 | 2.63 / 2.65 | 2.31 / 2.39 |
| validate_smith_india | small(<1KiB) | 685 | 965 | 4.05 / 4.29 | 2.66 / 3.13 | 2.38 / 2.71 |
| validate_smith_juliet | small(<1KiB) | 903 | 1186 | 3.89 / 4.14 | 2.59 / 2.90 | 2.35 / 2.52 |
| validate_smith_kilo | small(<1KiB) | 571 | 854 | 5.67 / 18.54 | 3.80 / 10.44 | 3.53 / 5.81 |
| validate_smith_lima | medium(1-8KiB) | 1158 | 1441 | 5.04 / 5.36 | 3.42 / 4.21 | 2.95 / 3.32 |
| add42 | small(<1KiB) | 80 | 365 | 4.78 / 7.38 | 3.31 / 6.87 | 3.12 / 13.25 |
| fib | small(<1KiB) | 141 | 494 | 4.75 / 4.95 | 3.10 / 3.33 | 2.83 / 3.07 |
| fib_slow | small(<1KiB) | 125 | 461 | 4.64 / 4.85 | 3.08 / 3.18 | 2.82 / 2.96 |
| import_side_effect | small(<1KiB) | 86 | 377 | 4.29 / 4.55 | 2.99 / 3.08 | 2.64 / 2.77 |
| print42 | medium(1-8KiB) | 7192 | 13276 | 18.10 / 18.43 | 5.23 / 5.48 | 3.18 / 3.29 |
| print_str | medium(1-8KiB) | 1693 | 3564 | 7.91 / 8.09 | 3.46 / 4.00 | 2.74 / 2.90 |
| large_1mib | large(>8KiB) | 1070954 | 1113032 | 516.30 / 628.11 | 305.48 / 334.09 | 78.92 / 100.27 |

**Overall (p50 of per-module p50):** instrument 3.96 ms, verify 2.68 ms, bound 2.47 ms over 26 modules

| bucket | modules | instrument p50 | verify p50 | bound p50 |
| --- | --- | --- | --- | --- |
| large(>8KiB) | 1 | 516.30 ms | 305.48 ms | 78.92 ms |
| medium(1-8KiB) | 4 | 5.04 ms | 3.42 ms | 2.74 ms |
| small(<1KiB) | 21 | 3.89 ms | 2.66 ms | 2.43 ms |

**Peak RSS** on largest module `large_1mib.wasm` (1070954 B):

- instrument: 78192 KiB
- verify: 124688 KiB
- bound: 57648 KiB

**Long-run stability** on the same module: 40 consecutive instrument runs, first-quarter p50 568.93 ms, last-quarter p50 514.22 ms, drift -9.6%

## 运行时开销（V8，Phase 3）

```
runtime overhead (V8, 1000000 calls, each doing 10 i32.add):
  original: 8.8 ms
  metered:  21.2 ms
  ratio:    2.42x
```
