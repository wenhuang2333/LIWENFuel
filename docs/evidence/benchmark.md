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
| coverage_control | small(<1KiB) | 259 | 775 | 5.08 / 5.24 | 3.07 / 3.33 | 2.85 / 2.94 |
| coverage_memory | small(<1KiB) | 260 | 562 | 4.51 / 4.60 | 3.07 / 3.21 | 2.72 / 2.87 |
| coverage_numeric | medium(1-8KiB) | 1197 | 1491 | 4.84 / 4.96 | 3.24 / 3.52 | 2.80 / 2.83 |
| coverage_table | small(<1KiB) | 148 | 447 | 4.39 / 4.55 | 3.03 / 3.15 | 2.76 / 2.82 |
| global_counter | small(<1KiB) | 68 | 356 | 4.44 / 4.53 | 2.99 / 3.12 | 2.83 / 2.96 |
| memory_hello | small(<1KiB) | 60 | 351 | 4.47 / 4.68 | 3.01 / 3.09 | 2.80 / 2.95 |
| simple_add | small(<1KiB) | 56 | 347 | 4.45 / 4.77 | 2.99 / 3.19 | 2.75 / 2.90 |
| validate_smith_alpha | small(<1KiB) | 154 | 428 | 4.45 / 4.56 | 2.99 / 3.09 | 2.80 / 3.03 |
| validate_smith_bravo | small(<1KiB) | 169 | 447 | 4.43 / 4.57 | 2.99 / 3.32 | 2.65 / 2.92 |
| validate_smith_charlie | small(<1KiB) | 283 | 605 | 4.61 / 4.70 | 3.05 / 3.12 | 2.82 / 2.86 |
| validate_smith_delta | small(<1KiB) | 323 | 603 | 4.48 / 4.76 | 2.96 / 3.14 | 2.71 / 2.78 |
| validate_smith_echo | small(<1KiB) | 166 | 449 | 4.39 / 4.46 | 2.94 / 3.13 | 2.65 / 2.71 |
| validate_smith_foxtrot | small(<1KiB) | 463 | 743 | 4.42 / 4.71 | 2.95 / 2.96 | 2.64 / 2.78 |
| validate_smith_golf | small(<1KiB) | 516 | 796 | 4.44 / 4.90 | 2.97 / 3.21 | 2.63 / 3.18 |
| validate_smith_hotel | small(<1KiB) | 649 | 933 | 4.47 / 4.55 | 2.94 / 3.03 | 2.70 / 2.80 |
| validate_smith_india | small(<1KiB) | 685 | 965 | 4.52 / 4.80 | 3.01 / 3.17 | 2.68 / 2.78 |
| validate_smith_juliet | small(<1KiB) | 903 | 1186 | 4.58 / 4.68 | 2.99 / 3.42 | 2.69 / 2.79 |
| validate_smith_kilo | small(<1KiB) | 571 | 854 | 4.53 / 4.70 | 2.99 / 3.13 | 2.65 / 2.80 |
| validate_smith_lima | medium(1-8KiB) | 1158 | 1441 | 4.59 / 4.68 | 2.98 / 3.06 | 2.67 / 2.81 |
| add42 | small(<1KiB) | 80 | 365 | 4.34 / 4.54 | 2.97 / 3.14 | 2.76 / 2.90 |
| fib | small(<1KiB) | 141 | 494 | 4.49 / 4.79 | 3.01 / 3.27 | 2.70 / 2.92 |
| fib_slow | small(<1KiB) | 125 | 461 | 4.58 / 4.70 | 2.97 / 3.14 | 2.80 / 2.87 |
| import_side_effect | small(<1KiB) | 86 | 377 | 4.49 / 4.57 | 3.01 / 3.08 | 2.79 / 2.85 |
| print42 | medium(1-8KiB) | 7192 | 13276 | 19.56 / 19.70 | 5.59 / 5.90 | 3.43 / 3.49 |
| print_str | medium(1-8KiB) | 1693 | 3564 | 8.34 / 8.64 | 3.66 / 3.81 | 2.99 / 3.22 |
| large_1mib | large(>8KiB) | 1070954 | 1113032 | 542.96 / 565.92 | 314.64 / 333.87 | 83.53 / 88.21 |

**Overall (p50 of per-module p50):** instrument 4.49 ms, verify 2.99 ms, bound 2.76 ms over 26 modules

| bucket | modules | instrument p50 | verify p50 | bound p50 |
| --- | --- | --- | --- | --- |
| large(>8KiB) | 1 | 542.96 ms | 314.64 ms | 83.53 ms |
| medium(1-8KiB) | 4 | 4.84 ms | 3.24 ms | 2.80 ms |
| small(<1KiB) | 21 | 4.47 ms | 2.99 ms | 2.72 ms |

**Peak RSS** on largest module `large_1mib.wasm` (1070954 B):

- instrument: 78288 KiB
- verify: 124816 KiB
- bound: 57728 KiB

**Long-run stability** on the same module: 40 consecutive instrument runs, first-quarter p50 544.56 ms, last-quarter p50 529.17 ms, drift -2.8%

## 运行时开销（V8，Phase 3）

```
runtime overhead (V8, 1000000 calls, each doing 10 i32.add):
  original: 8.1 ms
  metered:  20.6 ms
  ratio:    2.56x
```
