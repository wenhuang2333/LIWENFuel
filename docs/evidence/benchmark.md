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
| coverage_control | small(<1KiB) | 259 | 775 | 3.71 / 3.86 | 2.30 / 2.39 | 2.07 / 2.20 |
| coverage_memory | small(<1KiB) | 260 | 562 | 3.31 / 3.40 | 2.21 / 2.48 | 1.99 / 2.15 |
| coverage_numeric | medium(1-8KiB) | 1197 | 1491 | 3.46 / 3.57 | 2.35 / 2.56 | 2.05 / 2.19 |
| coverage_table | small(<1KiB) | 148 | 447 | 3.29 / 3.40 | 2.28 / 2.38 | 2.00 / 2.13 |
| global_counter | small(<1KiB) | 68 | 356 | 3.18 / 3.31 | 2.12 / 2.22 | 1.96 / 2.04 |
| memory_hello | small(<1KiB) | 60 | 351 | 3.26 / 7.36 | 2.19 / 2.77 | 2.03 / 2.21 |
| simple_add | small(<1KiB) | 56 | 347 | 3.68 / 18.50 | 3.09 / 5.27 | 2.52 / 6.59 |
| validate_smith_alpha | small(<1KiB) | 154 | 428 | 3.62 / 4.22 | 2.54 / 3.09 | 2.26 / 2.79 |
| validate_smith_bravo | small(<1KiB) | 169 | 447 | 3.60 / 3.91 | 2.41 / 2.62 | 2.10 / 2.20 |
| validate_smith_charlie | small(<1KiB) | 283 | 605 | 3.41 / 4.05 | 2.39 / 2.43 | 2.04 / 2.23 |
| validate_smith_delta | small(<1KiB) | 323 | 603 | 3.20 / 3.35 | 2.16 / 2.23 | 1.90 / 2.03 |
| validate_smith_echo | small(<1KiB) | 166 | 449 | 3.15 / 3.31 | 2.12 / 2.25 | 1.94 / 2.01 |
| validate_smith_foxtrot | small(<1KiB) | 463 | 743 | 3.15 / 3.21 | 2.11 / 2.25 | 1.87 / 2.01 |
| validate_smith_golf | small(<1KiB) | 516 | 796 | 3.18 / 3.22 | 2.12 / 2.24 | 1.87 / 1.99 |
| validate_smith_hotel | small(<1KiB) | 649 | 933 | 3.18 / 3.27 | 2.13 / 2.27 | 1.89 / 2.02 |
| validate_smith_india | small(<1KiB) | 685 | 965 | 3.53 / 4.25 | 2.32 / 3.02 | 2.16 / 2.70 |
| validate_smith_juliet | small(<1KiB) | 903 | 1186 | 3.33 / 3.49 | 2.24 / 2.51 | 1.95 / 2.31 |
| validate_smith_kilo | small(<1KiB) | 571 | 854 | 3.21 / 3.25 | 2.14 / 2.25 | 1.94 / 2.01 |
| validate_smith_lima | medium(1-8KiB) | 1158 | 1441 | 3.28 / 3.43 | 2.18 / 2.22 | 1.90 / 1.98 |
| add42 | small(<1KiB) | 80 | 365 | 3.31 / 3.36 | 2.21 / 2.29 | 2.03 / 2.11 |
| fib | small(<1KiB) | 141 | 494 | 3.40 / 3.56 | 2.19 / 2.30 | 1.99 / 2.08 |
| fib_slow | small(<1KiB) | 125 | 461 | 3.35 / 3.44 | 2.20 / 2.39 | 2.05 / 2.12 |
| import_side_effect | small(<1KiB) | 86 | 377 | 3.29 / 3.35 | 2.16 / 2.33 | 1.99 / 2.10 |
| print42 | medium(1-8KiB) | 7192 | 13276 | 14.03 / 14.19 | 4.04 / 4.25 | 2.40 / 2.57 |
| print_str | medium(1-8KiB) | 1693 | 3564 | 6.04 / 6.22 | 2.69 / 2.77 | 2.05 / 2.22 |
| large_1mib | large(>8KiB) | 1070954 | 1113032 | 472.62 / 517.13 | 277.00 / 308.98 | 71.87 / 80.27 |

**Overall (p50 of per-module p50):** instrument 3.33 ms, verify 2.21 ms, bound 2.03 ms over 26 modules

| bucket | modules | instrument p50 | verify p50 | bound p50 |
| --- | --- | --- | --- | --- |
| large(>8KiB) | 1 | 472.62 ms | 277.00 ms | 71.87 ms |
| medium(1-8KiB) | 4 | 3.46 ms | 2.35 ms | 2.05 ms |
| small(<1KiB) | 21 | 3.31 ms | 2.20 ms | 1.99 ms |

**Peak RSS** on largest module `large_1mib.wasm` (1070954 B):

- instrument: 78304 KiB
- verify: 124800 KiB
- bound: 57728 KiB

**Long-run stability** on the same module: 40 consecutive instrument runs, first-quarter p50 503.91 ms, last-quarter p50 522.10 ms, drift +3.6%

## 运行时开销（V8，Phase 3）

```
runtime overhead (V8, 1000000 calls, each doing 10 i32.add):
  original: 5.8 ms
  metered:  16.4 ms
  ratio:    2.82x
```
