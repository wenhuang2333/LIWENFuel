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
| coverage_control | small(<1KiB) | 259 | 775 | 3.76 / 3.83 | 2.28 / 2.59 | 2.05 / 2.35 |
| coverage_memory | small(<1KiB) | 260 | 562 | 3.26 / 3.36 | 2.24 / 2.30 | 2.03 / 2.06 |
| coverage_numeric | medium(1-8KiB) | 1197 | 1491 | 3.49 / 3.65 | 2.38 / 2.76 | 2.08 / 2.22 |
| coverage_table | small(<1KiB) | 148 | 447 | 3.25 / 3.33 | 2.22 / 2.31 | 2.03 / 2.17 |
| global_counter | small(<1KiB) | 68 | 356 | 3.24 / 3.45 | 2.22 / 2.32 | 2.02 / 2.08 |
| memory_hello | small(<1KiB) | 60 | 351 | 3.27 / 3.35 | 2.25 / 2.33 | 2.05 / 2.15 |
| simple_add | small(<1KiB) | 56 | 347 | 3.19 / 3.31 | 2.18 / 2.29 | 1.98 / 2.08 |
| validate_smith_alpha | small(<1KiB) | 154 | 428 | 3.24 / 3.33 | 2.19 / 2.58 | 1.99 / 2.23 |
| validate_smith_bravo | small(<1KiB) | 169 | 447 | 3.15 / 3.19 | 2.12 / 2.20 | 1.90 / 1.96 |
| validate_smith_charlie | small(<1KiB) | 283 | 605 | 3.33 / 8.21 | 2.28 / 2.71 | 2.06 / 2.34 |
| validate_smith_delta | small(<1KiB) | 323 | 603 | 3.18 / 3.28 | 2.12 / 2.21 | 1.91 / 1.99 |
| validate_smith_echo | small(<1KiB) | 166 | 449 | 3.18 / 3.38 | 2.13 / 2.20 | 1.90 / 2.03 |
| validate_smith_foxtrot | small(<1KiB) | 463 | 743 | 3.17 / 3.21 | 2.14 / 2.18 | 1.93 / 1.98 |
| validate_smith_golf | small(<1KiB) | 516 | 796 | 3.25 / 3.45 | 2.16 / 2.28 | 1.92 / 1.98 |
| validate_smith_hotel | small(<1KiB) | 649 | 933 | 3.25 / 3.34 | 2.14 / 2.46 | 1.92 / 2.02 |
| validate_smith_india | small(<1KiB) | 685 | 965 | 3.24 / 3.33 | 2.17 / 2.29 | 1.93 / 2.02 |
| validate_smith_juliet | small(<1KiB) | 903 | 1186 | 3.28 / 3.41 | 2.20 / 2.48 | 1.90 / 2.28 |
| validate_smith_kilo | small(<1KiB) | 571 | 854 | 3.22 / 3.30 | 2.16 / 2.18 | 1.91 / 1.99 |
| validate_smith_lima | medium(1-8KiB) | 1158 | 1441 | 3.28 / 3.36 | 2.17 / 2.26 | 1.90 / 1.99 |
| add42 | small(<1KiB) | 80 | 365 | 3.20 / 3.32 | 2.21 / 2.29 | 1.98 / 2.08 |
| fib | small(<1KiB) | 141 | 494 | 3.34 / 3.42 | 2.22 / 2.28 | 2.01 / 2.13 |
| fib_slow | small(<1KiB) | 125 | 461 | 3.33 / 3.58 | 2.23 / 2.32 | 2.05 / 2.26 |
| import_side_effect | small(<1KiB) | 86 | 377 | 3.25 / 3.32 | 2.21 / 2.31 | 2.00 / 2.07 |
| print42 | medium(1-8KiB) | 7192 | 13276 | 14.03 / 14.13 | 3.98 / 4.08 | 2.48 / 2.65 |
| print_str | medium(1-8KiB) | 1693 | 3564 | 6.12 / 6.20 | 2.70 / 2.82 | 2.19 / 2.30 |
| large_1mib | large(>8KiB) | 1070954 | 1113032 | 408.17 / 431.07 | 238.54 / 239.62 | 63.31 / 64.34 |

**Overall (p50 of per-module p50):** instrument 3.25 ms, verify 2.21 ms, bound 2.00 ms over 26 modules

| bucket | modules | instrument p50 | verify p50 | bound p50 |
| --- | --- | --- | --- | --- |
| large(>8KiB) | 1 | 408.17 ms | 238.54 ms | 63.31 ms |
| medium(1-8KiB) | 4 | 3.49 ms | 2.38 ms | 2.08 ms |
| small(<1KiB) | 21 | 3.25 ms | 2.20 ms | 1.98 ms |

**Peak RSS** on largest module `large_1mib.wasm` (1070954 B):

- instrument: 78256 KiB
- verify: 124736 KiB
- bound: 57664 KiB

**Long-run stability** on the same module: 40 consecutive instrument runs, first-quarter p50 410.79 ms, last-quarter p50 420.88 ms, drift +2.5%

## 运行时开销（V8，Phase 3）

```
runtime overhead (V8, 1000000 calls, each doing 10 i32.add):
  original: 6.4 ms
  metered:  18.6 ms
  ratio:    2.91x
```
