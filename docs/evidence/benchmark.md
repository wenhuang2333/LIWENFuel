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
| coverage_control | small(<1KiB) | 259 | 775 | 3.68 / 3.86 | 2.27 / 2.39 | 2.06 / 2.16 |
| coverage_memory | small(<1KiB) | 260 | 562 | 3.26 / 3.34 | 2.28 / 2.42 | 2.00 / 2.05 |
| coverage_numeric | medium(1-8KiB) | 1197 | 1491 | 3.47 / 3.54 | 2.38 / 2.39 | 2.04 / 2.11 |
| coverage_table | small(<1KiB) | 148 | 447 | 3.23 / 3.37 | 2.22 / 2.29 | 2.01 / 2.09 |
| global_counter | small(<1KiB) | 68 | 356 | 3.21 / 3.32 | 2.18 / 2.23 | 2.02 / 2.06 |
| memory_hello | small(<1KiB) | 60 | 351 | 3.20 / 3.29 | 2.19 / 2.25 | 1.99 / 2.04 |
| simple_add | small(<1KiB) | 56 | 347 | 3.20 / 3.26 | 2.20 / 2.32 | 1.99 / 2.04 |
| validate_smith_alpha | small(<1KiB) | 154 | 428 | 3.20 / 3.26 | 2.16 / 2.26 | 2.01 / 2.08 |
| validate_smith_bravo | small(<1KiB) | 169 | 447 | 3.12 / 3.25 | 2.07 / 2.23 | 1.87 / 1.96 |
| validate_smith_charlie | small(<1KiB) | 283 | 605 | 3.30 / 3.33 | 2.21 / 2.25 | 2.03 / 2.10 |
| validate_smith_delta | small(<1KiB) | 323 | 603 | 3.18 / 3.21 | 2.10 / 2.12 | 1.88 / 1.96 |
| validate_smith_echo | small(<1KiB) | 166 | 449 | 3.13 / 3.30 | 2.14 / 2.33 | 1.94 / 2.03 |
| validate_smith_foxtrot | small(<1KiB) | 463 | 743 | 3.15 / 3.19 | 2.11 / 2.17 | 1.93 / 1.95 |
| validate_smith_golf | small(<1KiB) | 516 | 796 | 3.20 / 3.27 | 2.12 / 2.24 | 1.91 / 1.92 |
| validate_smith_hotel | small(<1KiB) | 649 | 933 | 3.23 / 3.28 | 2.14 / 2.23 | 1.89 / 1.99 |
| validate_smith_india | small(<1KiB) | 685 | 965 | 3.20 / 3.27 | 2.14 / 2.22 | 1.87 / 1.98 |
| validate_smith_juliet | small(<1KiB) | 903 | 1186 | 3.23 / 3.33 | 2.15 / 2.18 | 1.89 / 1.98 |
| validate_smith_kilo | small(<1KiB) | 571 | 854 | 3.18 / 3.28 | 2.15 / 2.26 | 1.89 / 1.92 |
| validate_smith_lima | medium(1-8KiB) | 1158 | 1441 | 3.23 / 3.28 | 2.18 / 2.24 | 1.89 / 1.95 |
| add42 | small(<1KiB) | 80 | 365 | 3.24 / 3.29 | 2.18 / 2.22 | 2.01 / 2.09 |
| fib | small(<1KiB) | 141 | 494 | 3.32 / 3.37 | 2.21 / 2.26 | 2.00 / 2.04 |
| fib_slow | small(<1KiB) | 125 | 461 | 3.35 / 3.45 | 2.19 / 2.24 | 2.01 / 2.06 |
| import_side_effect | small(<1KiB) | 86 | 377 | 3.25 / 3.35 | 2.17 / 2.26 | 1.98 / 2.09 |
| print42 | medium(1-8KiB) | 7192 | 13276 | 14.20 / 14.33 | 4.01 / 4.16 | 2.45 / 2.57 |
| print_str | medium(1-8KiB) | 1693 | 3564 | 6.10 / 6.19 | 2.63 / 2.71 | 2.16 / 2.21 |
| large_1mib | large(>8KiB) | 1070954 | 1113032 | 412.51 / 415.09 | 240.73 / 243.18 | 63.52 / 64.15 |

**Overall (p50 of per-module p50):** instrument 3.23 ms, verify 2.18 ms, bound 2.00 ms over 26 modules

| bucket | modules | instrument p50 | verify p50 | bound p50 |
| --- | --- | --- | --- | --- |
| large(>8KiB) | 1 | 412.51 ms | 240.73 ms | 63.52 ms |
| medium(1-8KiB) | 4 | 3.47 ms | 2.38 ms | 2.04 ms |
| small(<1KiB) | 21 | 3.21 ms | 2.17 ms | 1.99 ms |

**Peak RSS** on largest module `large_1mib.wasm` (1070954 B):

- instrument: 78336 KiB
- verify: 124880 KiB
- bound: 57808 KiB

**Long-run stability** on the same module: 40 consecutive instrument runs, first-quarter p50 414.69 ms, last-quarter p50 416.87 ms, drift +0.5%

## 运行时开销（V8，Phase 3）

```
runtime overhead (V8, 1000000 calls, each doing 10 i32.add):
  original: 5.8 ms
  metered:  16.5 ms
  ratio:    2.86x
```
