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
| coverage_control | small(<1KiB) | 259 | 775 | 4.82 / 4.91 | 2.92 / 3.24 | 2.66 / 2.88 |
| coverage_memory | small(<1KiB) | 260 | 562 | 4.01 / 4.30 | 2.80 / 2.86 | 2.55 / 2.65 |
| coverage_numeric | medium(1-8KiB) | 1197 | 1491 | 4.56 / 4.70 | 3.02 / 3.11 | 2.64 / 2.80 |
| coverage_table | small(<1KiB) | 148 | 447 | 4.05 / 4.18 | 2.75 / 2.83 | 2.52 / 2.61 |
| global_counter | small(<1KiB) | 68 | 356 | 4.02 / 4.33 | 2.76 / 2.81 | 2.53 / 2.60 |
| memory_hello | small(<1KiB) | 60 | 351 | 4.08 / 4.17 | 2.80 / 2.84 | 2.53 / 2.65 |
| simple_add | small(<1KiB) | 56 | 347 | 4.03 / 4.14 | 2.75 / 2.82 | 2.52 / 2.59 |
| validate_smith_alpha | small(<1KiB) | 154 | 428 | 4.11 / 4.15 | 2.75 / 2.86 | 2.55 / 2.77 |
| validate_smith_bravo | small(<1KiB) | 169 | 447 | 3.93 / 4.09 | 2.69 / 2.82 | 2.38 / 2.48 |
| validate_smith_charlie | small(<1KiB) | 283 | 605 | 4.20 / 4.38 | 2.82 / 2.93 | 2.59 / 3.60 |
| validate_smith_delta | small(<1KiB) | 323 | 603 | 4.07 / 4.20 | 2.70 / 2.93 | 2.45 / 2.76 |
| validate_smith_echo | small(<1KiB) | 166 | 449 | 4.05 / 4.14 | 2.68 / 2.78 | 2.47 / 2.51 |
| validate_smith_foxtrot | small(<1KiB) | 463 | 743 | 4.11 / 4.29 | 2.72 / 2.98 | 2.45 / 2.63 |
| validate_smith_golf | small(<1KiB) | 516 | 796 | 4.11 / 4.27 | 2.74 / 2.84 | 2.46 / 2.64 |
| validate_smith_hotel | small(<1KiB) | 649 | 933 | 4.02 / 4.16 | 2.71 / 2.81 | 2.38 / 2.56 |
| validate_smith_india | small(<1KiB) | 685 | 965 | 4.09 / 4.28 | 2.73 / 2.94 | 2.42 / 2.56 |
| validate_smith_juliet | small(<1KiB) | 903 | 1186 | 4.16 / 4.32 | 2.67 / 2.77 | 2.43 / 2.47 |
| validate_smith_kilo | small(<1KiB) | 571 | 854 | 4.02 / 4.20 | 2.70 / 2.75 | 2.39 / 2.46 |
| validate_smith_lima | medium(1-8KiB) | 1158 | 1441 | 4.04 / 4.25 | 2.77 / 2.84 | 2.41 / 2.43 |
| add42 | small(<1KiB) | 80 | 365 | 4.08 / 4.21 | 2.78 / 2.91 | 2.55 / 2.62 |
| fib | small(<1KiB) | 141 | 494 | 4.18 / 4.39 | 2.78 / 3.01 | 2.57 / 2.73 |
| fib_slow | small(<1KiB) | 125 | 461 | 4.17 / 4.31 | 2.78 / 3.02 | 2.53 / 2.57 |
| import_side_effect | small(<1KiB) | 86 | 377 | 4.13 / 4.27 | 2.78 / 2.93 | 2.58 / 2.66 |
| print42 | medium(1-8KiB) | 7192 | 13276 | 17.99 / 18.13 | 5.14 / 5.26 | 3.13 / 3.25 |
| print_str | medium(1-8KiB) | 1693 | 3564 | 7.80 / 7.95 | 3.36 / 3.51 | 2.69 / 3.00 |
| large_1mib | large(>8KiB) | 1070954 | 1113032 | 537.20 / 581.90 | 310.24 / 380.96 | 82.50 / 104.70 |

**Overall (p50 of per-module p50):** instrument 4.11 ms, verify 2.77 ms, bound 2.53 ms over 26 modules

| bucket | modules | instrument p50 | verify p50 | bound p50 |
| --- | --- | --- | --- | --- |
| large(>8KiB) | 1 | 537.20 ms | 310.24 ms | 82.50 ms |
| medium(1-8KiB) | 4 | 4.56 ms | 3.02 ms | 2.64 ms |
| small(<1KiB) | 21 | 4.08 ms | 2.75 ms | 2.52 ms |

**Peak RSS** on largest module `large_1mib.wasm` (1070954 B):

- instrument: 78240 KiB
- verify: 124736 KiB
- bound: 57696 KiB

**Long-run stability** on the same module: 40 consecutive instrument runs, first-quarter p50 536.81 ms, last-quarter p50 545.46 ms, drift +1.6%

## 运行时开销（V8，Phase 3）

```
runtime overhead (V8, 1000000 calls, each doing 10 i32.add):
  original: 7.7 ms
  metered:  21.9 ms
  ratio:    2.84x
```
