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
| coverage_control | small(<1KiB) | 259 | 775 | 3.59 / 3.68 | 2.33 / 2.38 | 2.06 / 2.11 |
| coverage_memory | small(<1KiB) | 260 | 562 | 3.50 / 3.67 | 2.22 / 2.29 | 1.98 / 2.09 |
| coverage_numeric | medium(1-8KiB) | 1197 | 1491 | 3.45 / 3.48 | 2.33 / 2.36 | 2.03 / 2.16 |
| coverage_reference | small(<1KiB) | 128 | 456 | 3.20 / 3.30 | 2.19 / 2.24 | 1.97 / 2.06 |
| coverage_table | small(<1KiB) | 148 | 447 | 3.39 / 3.49 | 2.20 / 2.32 | 1.97 / 2.10 |
| global_counter | small(<1KiB) | 68 | 356 | 3.09 / 3.19 | 2.17 / 2.26 | 1.94 / 2.00 |
| memory_hello | small(<1KiB) | 60 | 351 | 3.16 / 3.31 | 2.17 / 2.28 | 1.95 / 2.04 |
| simple_add | small(<1KiB) | 56 | 347 | 3.12 / 3.18 | 2.14 / 2.25 | 1.94 / 2.03 |
| validate_smith_alpha | small(<1KiB) | 154 | 428 | 3.09 / 3.14 | 2.13 / 2.16 | 1.95 / 2.06 |
| validate_smith_bravo | small(<1KiB) | 169 | 447 | 3.03 / 3.07 | 2.08 / 2.20 | 1.86 / 1.98 |
| validate_smith_charlie | small(<1KiB) | 283 | 605 | 3.17 / 3.27 | 2.18 / 2.26 | 1.96 / 2.02 |
| validate_smith_delta | small(<1KiB) | 323 | 603 | 2.98 / 3.12 | 2.08 / 2.16 | 1.87 / 2.00 |
| validate_smith_echo | small(<1KiB) | 166 | 449 | 3.03 / 3.12 | 2.06 / 2.17 | 1.86 / 1.93 |
| validate_smith_foxtrot | small(<1KiB) | 463 | 743 | 3.08 / 3.21 | 2.08 / 2.17 | 1.87 / 1.93 |
| validate_smith_golf | small(<1KiB) | 516 | 796 | 3.03 / 3.16 | 2.08 / 2.17 | 1.90 / 1.94 |
| validate_smith_hotel | small(<1KiB) | 649 | 933 | 3.06 / 3.15 | 2.09 / 2.19 | 1.88 / 1.92 |
| validate_smith_india | small(<1KiB) | 685 | 965 | 3.09 / 3.13 | 2.08 / 2.12 | 1.87 / 1.93 |
| validate_smith_juliet | small(<1KiB) | 903 | 1186 | 3.08 / 3.22 | 2.09 / 2.16 | 1.86 / 1.92 |
| validate_smith_kilo | small(<1KiB) | 571 | 854 | 3.08 / 3.17 | 2.07 / 2.15 | 1.88 / 1.95 |
| validate_smith_lima | medium(1-8KiB) | 1158 | 1441 | 3.18 / 3.23 | 2.13 / 2.17 | 1.93 / 1.98 |
| add42 | small(<1KiB) | 80 | 365 | 3.10 / 3.14 | 2.20 / 2.37 | 1.97 / 2.00 |
| fib | small(<1KiB) | 141 | 494 | 3.27 / 3.42 | 2.20 / 2.32 | 2.00 / 2.14 |
| fib_slow | small(<1KiB) | 125 | 461 | 3.20 / 3.36 | 2.16 / 2.40 | 1.98 / 2.05 |
| import_side_effect | small(<1KiB) | 86 | 377 | 3.10 / 3.16 | 2.16 / 2.21 | 1.96 / 2.02 |
| print42 | medium(1-8KiB) | 7192 | 13276 | 14.30 / 14.46 | 3.90 / 3.96 | 2.39 / 2.52 |
| print_str | medium(1-8KiB) | 1693 | 3564 | 6.02 / 6.18 | 2.60 / 2.68 | 2.05 / 2.27 |
| large_1mib | large(>8KiB) | 1070954 | 1113032 | 409.18 / 416.31 | 236.79 / 239.24 | 61.87 / 62.89 |

**Overall (p50 of per-module p50):** instrument 3.12 ms, verify 2.16 ms, bound 1.95 ms over 27 modules

| bucket | modules | instrument p50 | verify p50 | bound p50 |
| --- | --- | --- | --- | --- |
| large(>8KiB) | 1 | 409.18 ms | 236.79 ms | 61.87 ms |
| medium(1-8KiB) | 4 | 3.45 ms | 2.33 ms | 2.03 ms |
| small(<1KiB) | 22 | 3.10 ms | 2.16 ms | 1.95 ms |

**Peak RSS** on largest module `large_1mib.wasm` (1070954 B):

- instrument: 76528 KiB
- verify: 123952 KiB
- bound: 56944 KiB

**Long-run stability** on the same module: 40 consecutive instrument runs, first-quarter p50 411.77 ms, last-quarter p50 409.04 ms, drift -0.7%

## 运行时开销（V8，Phase 3）

```
runtime overhead (V8, 1000000 calls, each doing 10 i32.add):
  original: 6.1 ms
  metered:  16.1 ms
  ratio:    2.62x
```
