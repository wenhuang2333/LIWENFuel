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
| coverage_control | small(<1KiB) | 259 | 775 | 4.33 / 8.07 | 2.63 / 2.91 | 2.31 / 3.04 |
| coverage_memory | small(<1KiB) | 260 | 562 | 3.80 / 4.30 | 2.51 / 3.04 | 2.18 / 2.65 |
| coverage_numeric | medium(1-8KiB) | 1197 | 1491 | 3.69 / 6.33 | 2.95 / 4.05 | 2.37 / 3.72 |
| coverage_table | small(<1KiB) | 148 | 447 | 4.13 / 5.02 | 2.79 / 3.91 | 2.45 / 3.30 |
| global_counter | small(<1KiB) | 68 | 356 | 3.45 / 3.69 | 2.35 / 2.72 | 2.14 / 2.22 |
| memory_hello | small(<1KiB) | 60 | 351 | 3.42 / 3.72 | 2.40 / 3.28 | 2.12 / 2.33 |
| simple_add | small(<1KiB) | 56 | 347 | 3.31 / 3.67 | 2.31 / 2.37 | 2.08 / 2.23 |
| validate_smith_alpha | small(<1KiB) | 154 | 428 | 3.27 / 3.37 | 2.19 / 2.33 | 2.04 / 2.05 |
| validate_smith_bravo | small(<1KiB) | 169 | 447 | 3.24 / 3.60 | 2.26 / 2.97 | 1.98 / 2.57 |
| validate_smith_charlie | small(<1KiB) | 283 | 605 | 3.37 / 3.76 | 2.34 / 2.47 | 2.12 / 2.51 |
| validate_smith_delta | small(<1KiB) | 323 | 603 | 3.27 / 3.66 | 2.23 / 2.38 | 2.02 / 2.48 |
| validate_smith_echo | small(<1KiB) | 166 | 449 | 3.18 / 3.24 | 2.15 / 2.17 | 1.87 / 1.99 |
| validate_smith_foxtrot | small(<1KiB) | 463 | 743 | 3.20 / 3.29 | 2.14 / 2.19 | 1.93 / 2.01 |
| validate_smith_golf | small(<1KiB) | 516 | 796 | 3.23 / 3.96 | 2.14 / 2.28 | 1.92 / 1.99 |
| validate_smith_hotel | small(<1KiB) | 649 | 933 | 3.22 / 3.31 | 2.11 / 2.16 | 1.91 / 1.99 |
| validate_smith_india | small(<1KiB) | 685 | 965 | 3.24 / 3.31 | 2.17 / 2.27 | 1.93 / 2.00 |
| validate_smith_juliet | small(<1KiB) | 903 | 1186 | 3.26 / 3.30 | 2.14 / 2.23 | 1.92 / 2.03 |
| validate_smith_kilo | small(<1KiB) | 571 | 854 | 3.22 / 3.36 | 2.20 / 2.23 | 1.95 / 2.03 |
| validate_smith_lima | medium(1-8KiB) | 1158 | 1441 | 3.26 / 3.36 | 2.17 / 2.22 | 1.93 / 1.98 |
| add42 | small(<1KiB) | 80 | 365 | 3.38 / 3.44 | 2.23 / 2.28 | 2.02 / 2.06 |
| fib | small(<1KiB) | 141 | 494 | 3.35 / 3.47 | 2.21 / 2.28 | 1.99 / 2.10 |
| fib_slow | small(<1KiB) | 125 | 461 | 3.37 / 3.40 | 2.23 / 2.27 | 2.01 / 2.08 |
| import_side_effect | small(<1KiB) | 86 | 377 | 3.28 / 3.32 | 2.20 / 2.34 | 2.03 / 2.09 |
| print42 | medium(1-8KiB) | 7192 | 13276 | 13.97 / 14.14 | 4.06 / 4.12 | 2.44 / 2.59 |
| print_str | medium(1-8KiB) | 1693 | 3564 | 6.09 / 6.21 | 2.67 / 2.72 | 2.12 / 2.18 |
| large_1mib | large(>8KiB) | 1070954 | 1113032 | 412.45 / 428.13 | 242.45 / 243.04 | 63.75 / 64.97 |

**Overall (p50 of per-module p50):** instrument 3.35 ms, verify 2.23 ms, bound 2.03 ms over 26 modules

| bucket | modules | instrument p50 | verify p50 | bound p50 |
| --- | --- | --- | --- | --- |
| large(>8KiB) | 1 | 412.45 ms | 242.45 ms | 63.75 ms |
| medium(1-8KiB) | 4 | 3.69 ms | 2.67 ms | 2.12 ms |
| small(<1KiB) | 21 | 3.28 ms | 2.23 ms | 2.02 ms |

**Peak RSS** on largest module `large_1mib.wasm` (1070954 B):

- instrument: 78320 KiB
- verify: 124784 KiB
- bound: 57776 KiB

**Long-run stability** on the same module: 40 consecutive instrument runs, first-quarter p50 415.06 ms, last-quarter p50 411.17 ms, drift -0.9%

## 运行时开销（V8，Phase 3）

```
runtime overhead (V8, 1000000 calls, each doing 10 i32.add):
  original: 6.1 ms
  metered:  16.2 ms
  ratio:    2.66x
```
