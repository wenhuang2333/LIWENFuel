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
| coverage_control | small(<1KiB) | 259 | 775 | 3.71 / 3.89 | 2.30 / 2.43 | 2.05 / 2.11 |
| coverage_memory | small(<1KiB) | 260 | 562 | 3.32 / 3.64 | 2.29 / 2.39 | 2.02 / 2.20 |
| coverage_numeric | medium(1-8KiB) | 1197 | 1491 | 3.53 / 3.67 | 2.36 / 2.44 | 2.06 / 2.09 |
| coverage_table | small(<1KiB) | 148 | 447 | 3.26 / 3.35 | 2.22 / 2.26 | 2.02 / 2.16 |
| global_counter | small(<1KiB) | 68 | 356 | 3.24 / 3.30 | 2.20 / 2.31 | 2.00 / 2.07 |
| memory_hello | small(<1KiB) | 60 | 351 | 3.18 / 3.25 | 2.19 / 2.25 | 2.01 / 2.07 |
| simple_add | small(<1KiB) | 56 | 347 | 3.20 / 3.27 | 2.19 / 2.38 | 1.98 / 2.05 |
| validate_smith_alpha | small(<1KiB) | 154 | 428 | 3.20 / 3.26 | 2.17 / 2.24 | 2.04 / 2.06 |
| validate_smith_bravo | small(<1KiB) | 169 | 447 | 3.15 / 3.19 | 2.10 / 2.16 | 1.90 / 1.92 |
| validate_smith_charlie | small(<1KiB) | 283 | 605 | 3.26 / 3.34 | 2.21 / 2.32 | 2.00 / 2.12 |
| validate_smith_delta | small(<1KiB) | 323 | 603 | 3.17 / 3.23 | 2.13 / 2.26 | 1.93 / 1.97 |
| validate_smith_echo | small(<1KiB) | 166 | 449 | 3.12 / 3.19 | 2.13 / 2.19 | 1.90 / 2.03 |
| validate_smith_foxtrot | small(<1KiB) | 463 | 743 | 3.20 / 3.32 | 2.15 / 2.32 | 1.89 / 2.03 |
| validate_smith_golf | small(<1KiB) | 516 | 796 | 3.21 / 3.32 | 2.14 / 2.18 | 1.89 / 1.97 |
| validate_smith_hotel | small(<1KiB) | 649 | 933 | 3.18 / 3.28 | 2.15 / 2.24 | 1.90 / 1.94 |
| validate_smith_india | small(<1KiB) | 685 | 965 | 3.26 / 3.40 | 2.18 / 2.21 | 1.91 / 1.93 |
| validate_smith_juliet | small(<1KiB) | 903 | 1186 | 3.24 / 3.36 | 2.14 / 2.23 | 1.90 / 1.94 |
| validate_smith_kilo | small(<1KiB) | 571 | 854 | 3.23 / 3.29 | 2.16 / 2.28 | 1.88 / 2.09 |
| validate_smith_lima | medium(1-8KiB) | 1158 | 1441 | 3.23 / 3.30 | 2.15 / 2.21 | 1.88 / 1.97 |
| add42 | small(<1KiB) | 80 | 365 | 3.20 / 3.29 | 2.19 / 2.29 | 2.00 / 2.09 |
| fib | small(<1KiB) | 141 | 494 | 3.36 / 3.53 | 2.21 / 2.31 | 2.01 / 2.15 |
| fib_slow | small(<1KiB) | 125 | 461 | 3.36 / 3.54 | 2.21 / 2.28 | 1.99 / 2.06 |
| import_side_effect | small(<1KiB) | 86 | 377 | 3.27 / 3.41 | 2.16 / 2.28 | 2.01 / 2.15 |
| print42 | medium(1-8KiB) | 7192 | 13276 | 13.99 / 14.23 | 3.98 / 4.16 | 2.45 / 2.49 |
| print_str | medium(1-8KiB) | 1693 | 3564 | 6.07 / 6.20 | 2.66 / 2.76 | 2.15 / 2.28 |
| large_1mib | large(>8KiB) | 1070954 | 1113032 | 411.47 / 415.16 | 239.51 / 240.46 | 63.82 / 65.78 |

**Overall (p50 of per-module p50):** instrument 3.24 ms, verify 2.19 ms, bound 2.00 ms over 26 modules

| bucket | modules | instrument p50 | verify p50 | bound p50 |
| --- | --- | --- | --- | --- |
| large(>8KiB) | 1 | 411.47 ms | 239.51 ms | 63.82 ms |
| medium(1-8KiB) | 4 | 3.53 ms | 2.36 ms | 2.06 ms |
| small(<1KiB) | 21 | 3.23 ms | 2.18 ms | 1.99 ms |

**Peak RSS** on largest module `large_1mib.wasm` (1070954 B):

- instrument: 78336 KiB
- verify: 124800 KiB
- bound: 57760 KiB

**Long-run stability** on the same module: 40 consecutive instrument runs, first-quarter p50 409.31 ms, last-quarter p50 410.16 ms, drift +0.2%

## 运行时开销（V8，Phase 3）

```
runtime overhead (V8, 1000000 calls, each doing 10 i32.add):
  original: 6.2 ms
  metered:  16.6 ms
  ratio:    2.69x
```
