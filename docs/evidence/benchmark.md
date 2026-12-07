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
| coverage_control | small(<1KiB) | 259 | 775 | 4.85 / 5.20 | 3.05 / 3.22 | 2.76 / 2.97 |
| coverage_memory | small(<1KiB) | 260 | 562 | 4.37 / 4.48 | 3.02 / 3.10 | 2.70 / 2.86 |
| coverage_numeric | medium(1-8KiB) | 1197 | 1491 | 4.62 / 4.83 | 3.06 / 3.30 | 2.57 / 2.86 |
| coverage_table | small(<1KiB) | 148 | 447 | 4.20 / 4.38 | 2.93 / 3.08 | 2.55 / 2.75 |
| global_counter | small(<1KiB) | 68 | 356 | 4.40 / 4.62 | 2.99 / 3.34 | 2.75 / 2.87 |
| memory_hello | small(<1KiB) | 60 | 351 | 4.35 / 4.51 | 2.90 / 3.04 | 2.68 / 2.85 |
| simple_add | small(<1KiB) | 56 | 347 | 4.43 / 4.58 | 3.03 / 3.09 | 2.71 / 2.81 |
| validate_smith_alpha | small(<1KiB) | 154 | 428 | 4.20 / 4.60 | 2.88 / 3.19 | 2.59 / 2.83 |
| validate_smith_bravo | small(<1KiB) | 169 | 447 | 4.10 / 4.26 | 2.74 / 2.90 | 2.52 / 2.85 |
| validate_smith_charlie | small(<1KiB) | 283 | 605 | 4.32 / 4.57 | 2.87 / 3.20 | 2.62 / 2.78 |
| validate_smith_delta | small(<1KiB) | 323 | 603 | 4.39 / 4.63 | 3.02 / 3.32 | 2.66 / 2.89 |
| validate_smith_echo | small(<1KiB) | 166 | 449 | 4.44 / 4.78 | 2.96 / 3.20 | 2.65 / 3.18 |
| validate_smith_foxtrot | small(<1KiB) | 463 | 743 | 4.49 / 4.66 | 2.96 / 3.24 | 2.64 / 2.93 |
| validate_smith_golf | small(<1KiB) | 516 | 796 | 4.35 / 4.38 | 2.80 / 2.88 | 2.49 / 2.63 |
| validate_smith_hotel | small(<1KiB) | 649 | 933 | 4.35 / 8.01 | 2.86 / 4.79 | 2.64 / 3.52 |
| validate_smith_india | small(<1KiB) | 685 | 965 | 4.52 / 5.05 | 2.95 / 3.91 | 2.59 / 2.90 |
| validate_smith_juliet | small(<1KiB) | 903 | 1186 | 4.40 / 4.53 | 2.93 / 3.30 | 2.58 / 2.73 |
| validate_smith_kilo | small(<1KiB) | 571 | 854 | 4.36 / 4.65 | 2.90 / 3.04 | 2.61 / 3.00 |
| validate_smith_lima | medium(1-8KiB) | 1158 | 1441 | 4.46 / 4.58 | 2.94 / 3.00 | 2.66 / 2.69 |
| add42 | small(<1KiB) | 80 | 365 | 4.26 / 4.46 | 2.81 / 3.08 | 2.60 / 2.75 |
| fib | small(<1KiB) | 141 | 494 | 4.49 / 4.73 | 3.09 / 3.23 | 2.69 / 2.82 |
| fib_slow | small(<1KiB) | 125 | 461 | 4.30 / 4.65 | 2.85 / 3.16 | 2.56 / 2.85 |
| import_side_effect | small(<1KiB) | 86 | 377 | 4.37 / 4.73 | 3.01 / 3.31 | 2.82 / 2.98 |
| print42 | medium(1-8KiB) | 7192 | 13276 | 18.49 / 19.82 | 5.53 / 5.85 | 3.35 / 3.58 |
| print_str | medium(1-8KiB) | 1693 | 3564 | 7.94 / 8.69 | 3.49 / 3.70 | 2.78 / 3.02 |
| large_1mib | large(>8KiB) | 1070954 | 1113032 | 610.99 / 870.99 | 334.06 / 682.01 | 87.63 / 142.01 |

**Overall (p50 of per-module p50):** instrument 4.40 ms, verify 2.96 ms, bound 2.65 ms over 26 modules

| bucket | modules | instrument p50 | verify p50 | bound p50 |
| --- | --- | --- | --- | --- |
| large(>8KiB) | 1 | 610.99 ms | 334.06 ms | 87.63 ms |
| medium(1-8KiB) | 4 | 4.62 ms | 3.06 ms | 2.66 ms |
| small(<1KiB) | 21 | 4.37 ms | 2.93 ms | 2.64 ms |

**Peak RSS** on largest module `large_1mib.wasm` (1070954 B):

- instrument: 78288 KiB
- verify: 124752 KiB
- bound: 57712 KiB

**Long-run stability** on the same module: 40 consecutive instrument runs, first-quarter p50 542.31 ms, last-quarter p50 542.20 ms, drift -0.0%

## 运行时开销（V8，Phase 3）

```
runtime overhead (V8, 1000000 calls, each doing 10 i32.add):
  original: 7.9 ms
  metered:  21.2 ms
  ratio:    2.67x
```
