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
| coverage_control | small(<1KiB) | 259 | 775 | 3.88 / 3.93 | 2.31 / 2.42 | 2.17 / 2.20 |
| coverage_memory | small(<1KiB) | 260 | 562 | 3.39 / 3.72 | 2.30 / 2.61 | 2.09 / 2.20 |
| coverage_numeric | medium(1-8KiB) | 1197 | 1491 | 3.62 / 3.82 | 2.53 / 2.65 | 2.17 / 2.29 |
| coverage_table | small(<1KiB) | 148 | 447 | 3.38 / 3.46 | 2.31 / 2.43 | 2.10 / 2.20 |
| global_counter | small(<1KiB) | 68 | 356 | 3.29 / 3.50 | 2.31 / 2.50 | 2.09 / 2.37 |
| memory_hello | small(<1KiB) | 60 | 351 | 3.25 / 3.39 | 2.24 / 2.29 | 2.05 / 2.19 |
| simple_add | small(<1KiB) | 56 | 347 | 3.28 / 3.36 | 2.26 / 2.41 | 2.02 / 2.13 |
| validate_smith_alpha | small(<1KiB) | 154 | 428 | 3.36 / 3.45 | 2.33 / 2.35 | 2.06 / 2.16 |
| validate_smith_bravo | small(<1KiB) | 169 | 447 | 3.23 / 3.40 | 2.18 / 2.30 | 2.00 / 2.04 |
| validate_smith_charlie | small(<1KiB) | 283 | 605 | 3.37 / 3.55 | 2.28 / 2.40 | 2.05 / 2.15 |
| validate_smith_delta | small(<1KiB) | 323 | 603 | 3.26 / 3.36 | 2.17 / 2.27 | 1.95 / 2.01 |
| validate_smith_echo | small(<1KiB) | 166 | 449 | 3.31 / 3.51 | 2.21 / 2.51 | 1.98 / 2.10 |
| validate_smith_foxtrot | small(<1KiB) | 463 | 743 | 3.29 / 3.37 | 2.24 / 2.32 | 2.00 / 2.20 |
| validate_smith_golf | small(<1KiB) | 516 | 796 | 3.34 / 3.54 | 2.21 / 2.38 | 2.03 / 2.16 |
| validate_smith_hotel | small(<1KiB) | 649 | 933 | 3.32 / 3.39 | 2.24 / 2.39 | 2.00 / 2.06 |
| validate_smith_india | small(<1KiB) | 685 | 965 | 3.36 / 3.47 | 2.25 / 2.33 | 1.99 / 2.15 |
| validate_smith_juliet | small(<1KiB) | 903 | 1186 | 3.29 / 3.62 | 2.25 / 2.31 | 1.99 / 2.03 |
| validate_smith_kilo | small(<1KiB) | 571 | 854 | 3.31 / 3.39 | 2.19 / 2.30 | 1.93 / 2.05 |
| validate_smith_lima | medium(1-8KiB) | 1158 | 1441 | 3.39 / 3.57 | 2.22 / 2.54 | 1.98 / 2.31 |
| add42 | small(<1KiB) | 80 | 365 | 3.33 / 3.43 | 2.24 / 2.38 | 2.06 / 2.10 |
| fib | small(<1KiB) | 141 | 494 | 3.46 / 3.50 | 2.27 / 2.31 | 2.08 / 2.19 |
| fib_slow | small(<1KiB) | 125 | 461 | 3.45 / 3.63 | 2.29 / 2.49 | 2.08 / 2.17 |
| import_side_effect | small(<1KiB) | 86 | 377 | 3.37 / 3.44 | 2.28 / 2.35 | 2.08 / 2.14 |
| print42 | medium(1-8KiB) | 7192 | 13276 | 14.73 / 14.92 | 4.17 / 4.44 | 2.50 / 2.60 |
| print_str | medium(1-8KiB) | 1693 | 3564 | 6.31 / 6.50 | 2.75 / 2.98 | 2.20 / 2.32 |
| large_1mib | large(>8KiB) | 1070954 | 1113032 | 440.77 / 467.52 | 256.18 / 264.83 | 68.17 / 69.65 |

**Overall (p50 of per-module p50):** instrument 3.36 ms, verify 2.27 ms, bound 2.06 ms over 26 modules

| bucket | modules | instrument p50 | verify p50 | bound p50 |
| --- | --- | --- | --- | --- |
| large(>8KiB) | 1 | 440.77 ms | 256.18 ms | 68.17 ms |
| medium(1-8KiB) | 4 | 3.62 ms | 2.53 ms | 2.17 ms |
| small(<1KiB) | 21 | 3.33 ms | 2.25 ms | 2.05 ms |

**Peak RSS** on largest module `large_1mib.wasm` (1070954 B):

- instrument: 78272 KiB
- verify: 124752 KiB
- bound: 57696 KiB

**Long-run stability** on the same module: 40 consecutive instrument runs, first-quarter p50 441.72 ms, last-quarter p50 441.56 ms, drift -0.0%

## 运行时开销（V8，Phase 3）

```
runtime overhead (V8, 1000000 calls, each doing 10 i32.add):
  original: 6.6 ms
  metered:  17.5 ms
  ratio:    2.66x
```
