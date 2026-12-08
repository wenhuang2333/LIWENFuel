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
| coverage_control | small(<1KiB) | 259 | 775 | 3.71 / 3.85 | 2.33 / 2.43 | 2.10 / 2.22 |
| coverage_memory | small(<1KiB) | 260 | 562 | 3.30 / 3.48 | 2.23 / 2.27 | 2.00 / 2.05 |
| coverage_numeric | medium(1-8KiB) | 1197 | 1491 | 3.51 / 3.71 | 2.38 / 2.46 | 2.04 / 2.15 |
| coverage_table | small(<1KiB) | 148 | 447 | 3.27 / 3.33 | 2.20 / 2.36 | 2.00 / 2.13 |
| global_counter | small(<1KiB) | 68 | 356 | 3.25 / 3.29 | 2.23 / 2.28 | 2.01 / 2.10 |
| memory_hello | small(<1KiB) | 60 | 351 | 3.21 / 3.24 | 2.22 / 2.30 | 2.00 / 2.05 |
| simple_add | small(<1KiB) | 56 | 347 | 3.20 / 3.26 | 2.17 / 2.22 | 1.99 / 2.13 |
| validate_smith_alpha | small(<1KiB) | 154 | 428 | 3.31 / 3.48 | 2.18 / 2.25 | 2.01 / 2.05 |
| validate_smith_bravo | small(<1KiB) | 169 | 447 | 3.15 / 3.22 | 2.08 / 2.16 | 1.92 / 2.02 |
| validate_smith_charlie | small(<1KiB) | 283 | 605 | 3.27 / 3.33 | 2.17 / 2.32 | 1.99 / 2.12 |
| validate_smith_delta | small(<1KiB) | 323 | 603 | 3.17 / 3.22 | 2.11 / 2.15 | 1.94 / 1.96 |
| validate_smith_echo | small(<1KiB) | 166 | 449 | 3.16 / 3.21 | 2.12 / 2.18 | 1.92 / 1.97 |
| validate_smith_foxtrot | small(<1KiB) | 463 | 743 | 3.21 / 3.31 | 2.13 / 2.27 | 1.92 / 2.04 |
| validate_smith_golf | small(<1KiB) | 516 | 796 | 3.29 / 3.46 | 2.16 / 2.23 | 1.97 / 2.34 |
| validate_smith_hotel | small(<1KiB) | 649 | 933 | 3.22 / 3.29 | 2.14 / 2.24 | 1.92 / 1.99 |
| validate_smith_india | small(<1KiB) | 685 | 965 | 3.30 / 3.35 | 2.19 / 2.24 | 1.96 / 2.01 |
| validate_smith_juliet | small(<1KiB) | 903 | 1186 | 3.32 / 3.43 | 2.17 / 2.26 | 1.94 / 2.06 |
| validate_smith_kilo | small(<1KiB) | 571 | 854 | 3.27 / 3.31 | 2.16 / 2.22 | 1.90 / 2.02 |
| validate_smith_lima | medium(1-8KiB) | 1158 | 1441 | 3.38 / 3.49 | 2.20 / 2.28 | 1.98 / 2.06 |
| add42 | small(<1KiB) | 80 | 365 | 3.30 / 3.48 | 2.21 / 2.28 | 2.01 / 2.09 |
| fib | small(<1KiB) | 141 | 494 | 3.36 / 3.47 | 2.20 / 2.32 | 2.06 / 2.10 |
| fib_slow | small(<1KiB) | 125 | 461 | 3.38 / 3.43 | 2.20 / 2.24 | 1.99 / 2.05 |
| import_side_effect | small(<1KiB) | 86 | 377 | 3.25 / 3.38 | 2.18 / 2.26 | 1.99 / 2.03 |
| print42 | medium(1-8KiB) | 7192 | 13276 | 14.02 / 14.35 | 4.01 / 4.32 | 2.49 / 2.70 |
| print_str | medium(1-8KiB) | 1693 | 3564 | 6.04 / 6.22 | 2.66 / 2.75 | 2.13 / 2.21 |
| large_1mib | large(>8KiB) | 1070954 | 1113032 | 410.19 / 411.49 | 238.79 / 240.21 | 64.07 / 65.12 |

**Overall (p50 of per-module p50):** instrument 3.30 ms, verify 2.20 ms, bound 1.99 ms over 26 modules

| bucket | modules | instrument p50 | verify p50 | bound p50 |
| --- | --- | --- | --- | --- |
| large(>8KiB) | 1 | 410.19 ms | 238.79 ms | 64.07 ms |
| medium(1-8KiB) | 4 | 3.51 ms | 2.38 ms | 2.04 ms |
| small(<1KiB) | 21 | 3.27 ms | 2.18 ms | 1.99 ms |

**Peak RSS** on largest module `large_1mib.wasm` (1070954 B):

- instrument: 78272 KiB
- verify: 124720 KiB
- bound: 57696 KiB

**Long-run stability** on the same module: 40 consecutive instrument runs, first-quarter p50 412.28 ms, last-quarter p50 410.08 ms, drift -0.5%

## 运行时开销（V8，Phase 3）

```
runtime overhead (V8, 1000000 calls, each doing 10 i32.add):
  original: 5.9 ms
  metered:  16.3 ms
  ratio:    2.79x
```
