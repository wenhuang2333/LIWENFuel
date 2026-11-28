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
| coverage_control | small(<1KiB) | 259 | 775 | 3.55 / 3.67 | 2.31 / 2.54 | 2.03 / 2.23 |
| coverage_memory | small(<1KiB) | 260 | 562 | 3.46 / 3.78 | 2.20 / 2.45 | 1.96 / 2.05 |
| coverage_numeric | medium(1-8KiB) | 1197 | 1491 | 3.50 / 3.77 | 2.41 / 2.48 | 2.02 / 2.13 |
| coverage_reference | small(<1KiB) | 128 | 456 | 3.17 / 3.30 | 2.22 / 2.34 | 1.94 / 2.14 |
| coverage_table | small(<1KiB) | 148 | 447 | 3.34 / 3.54 | 2.15 / 2.31 | 1.92 / 1.99 |
| global_counter | small(<1KiB) | 68 | 356 | 3.14 / 3.22 | 2.15 / 2.25 | 1.96 / 2.19 |
| memory_hello | small(<1KiB) | 60 | 351 | 3.23 / 3.30 | 2.17 / 2.35 | 1.94 / 2.11 |
| simple_add | small(<1KiB) | 56 | 347 | 3.13 / 3.24 | 2.15 / 2.40 | 1.95 / 2.10 |
| validate_smith_alpha | small(<1KiB) | 154 | 428 | 3.11 / 3.44 | 2.10 / 2.37 | 1.94 / 2.06 |
| validate_smith_bravo | small(<1KiB) | 169 | 447 | 3.03 / 3.20 | 2.04 / 2.13 | 1.83 / 1.99 |
| validate_smith_charlie | small(<1KiB) | 283 | 605 | 3.18 / 3.34 | 2.17 / 2.23 | 1.95 / 2.04 |
| validate_smith_delta | small(<1KiB) | 323 | 603 | 3.03 / 3.13 | 2.10 / 2.23 | 1.87 / 1.90 |
| validate_smith_echo | small(<1KiB) | 166 | 449 | 3.01 / 3.17 | 2.06 / 2.25 | 1.86 / 1.96 |
| validate_smith_foxtrot | small(<1KiB) | 463 | 743 | 3.11 / 3.31 | 2.07 / 2.16 | 1.91 / 1.99 |
| validate_smith_golf | small(<1KiB) | 516 | 796 | 3.10 / 3.18 | 2.07 / 2.25 | 1.83 / 1.93 |
| validate_smith_hotel | small(<1KiB) | 649 | 933 | 3.11 / 3.30 | 2.07 / 2.18 | 1.87 / 2.00 |
| validate_smith_india | small(<1KiB) | 685 | 965 | 3.14 / 3.28 | 2.10 / 2.40 | 1.86 / 1.97 |
| validate_smith_juliet | small(<1KiB) | 903 | 1186 | 3.14 / 3.32 | 2.11 / 2.28 | 1.82 / 1.96 |
| validate_smith_kilo | small(<1KiB) | 571 | 854 | 3.04 / 3.19 | 2.06 / 2.22 | 1.81 / 1.95 |
| validate_smith_lima | medium(1-8KiB) | 1158 | 1441 | 3.13 / 3.23 | 2.08 / 2.21 | 1.87 / 2.03 |
| add42 | small(<1KiB) | 80 | 365 | 3.06 / 3.24 | 2.13 / 2.34 | 1.97 / 2.03 |
| fib | small(<1KiB) | 141 | 494 | 3.28 / 3.47 | 2.21 / 2.27 | 1.99 / 2.09 |
| fib_slow | small(<1KiB) | 125 | 461 | 3.27 / 3.36 | 2.17 / 2.24 | 1.97 / 2.07 |
| import_side_effect | small(<1KiB) | 86 | 377 | 3.08 / 3.34 | 2.08 / 2.29 | 1.96 / 2.38 |
| print42 | medium(1-8KiB) | 7192 | 13276 | 14.16 / 14.50 | 3.91 / 4.14 | 2.34 / 2.58 |
| print_str | medium(1-8KiB) | 1693 | 3564 | 6.02 / 6.16 | 2.62 / 2.72 | 2.07 / 2.20 |

**Overall (p50 of per-module p50):** instrument 3.14 ms, verify 2.15 ms, bound 1.94 ms over 26 modules

| bucket | modules | instrument p50 | verify p50 | bound p50 |
| --- | --- | --- | --- | --- |
| medium(1-8KiB) | 4 | 3.50 ms | 2.41 ms | 2.02 ms |
| small(<1KiB) | 22 | 3.14 ms | 2.13 ms | 1.94 ms |

**Peak RSS** on largest module `print42.wasm` (7192 B):

- instrument: 4864 KiB
- verify: 5424 KiB
- bound: 3760 KiB

## 运行时开销（V8，Phase 3）

```
runtime overhead (V8, 1000000 calls, each doing 10 i32.add):
  original: 6.1 ms
  metered:  18.5 ms
  ratio:    3.01x
```
