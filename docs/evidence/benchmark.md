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
| coverage_control | small(<1KiB) | 259 | 775 | 3.85 / 4.10 | 2.30 / 2.54 | 2.12 / 2.22 |
| coverage_memory | small(<1KiB) | 260 | 562 | 3.43 / 3.52 | 2.31 / 2.40 | 2.10 / 2.19 |
| coverage_numeric | medium(1-8KiB) | 1197 | 1491 | 3.58 / 3.88 | 2.45 / 2.66 | 2.13 / 2.22 |
| coverage_table | small(<1KiB) | 148 | 447 | 3.41 / 3.55 | 2.28 / 2.41 | 2.08 / 2.20 |
| global_counter | small(<1KiB) | 68 | 356 | 3.30 / 3.45 | 2.24 / 2.30 | 2.08 / 2.19 |
| memory_hello | small(<1KiB) | 60 | 351 | 3.32 / 3.48 | 2.26 / 2.40 | 2.04 / 2.15 |
| simple_add | small(<1KiB) | 56 | 347 | 3.35 / 3.66 | 2.29 / 2.37 | 2.08 / 2.15 |
| validate_smith_alpha | small(<1KiB) | 154 | 428 | 3.34 / 3.50 | 2.32 / 2.38 | 2.06 / 2.24 |
| validate_smith_bravo | small(<1KiB) | 169 | 447 | 3.30 / 3.37 | 2.26 / 2.49 | 1.96 / 2.08 |
| validate_smith_charlie | small(<1KiB) | 283 | 605 | 3.46 / 3.56 | 2.33 / 2.56 | 2.11 / 2.18 |
| validate_smith_delta | small(<1KiB) | 323 | 603 | 3.27 / 3.43 | 2.20 / 2.27 | 2.01 / 2.04 |
| validate_smith_echo | small(<1KiB) | 166 | 449 | 3.31 / 3.45 | 2.19 / 2.31 | 1.95 / 2.06 |
| validate_smith_foxtrot | small(<1KiB) | 463 | 743 | 3.37 / 3.53 | 2.25 / 2.29 | 2.02 / 2.28 |
| validate_smith_golf | small(<1KiB) | 516 | 796 | 3.36 / 3.43 | 2.23 / 2.29 | 1.98 / 2.02 |
| validate_smith_hotel | small(<1KiB) | 649 | 933 | 3.33 / 3.40 | 2.24 / 2.29 | 1.97 / 2.03 |
| validate_smith_india | small(<1KiB) | 685 | 965 | 3.33 / 3.51 | 2.21 / 2.28 | 1.97 / 2.03 |
| validate_smith_juliet | small(<1KiB) | 903 | 1186 | 3.40 / 3.49 | 2.21 / 2.33 | 1.96 / 2.14 |
| validate_smith_kilo | small(<1KiB) | 571 | 854 | 3.30 / 3.52 | 2.25 / 2.41 | 1.98 / 2.32 |
| validate_smith_lima | medium(1-8KiB) | 1158 | 1441 | 3.44 / 3.69 | 2.29 / 2.38 | 2.03 / 2.26 |
| add42 | small(<1KiB) | 80 | 365 | 3.43 / 3.64 | 2.32 / 2.48 | 2.14 / 2.23 |
| fib | small(<1KiB) | 141 | 494 | 3.46 / 3.62 | 2.33 / 2.52 | 2.09 / 2.14 |
| fib_slow | small(<1KiB) | 125 | 461 | 3.49 / 3.73 | 2.26 / 2.39 | 2.07 / 2.16 |
| import_side_effect | small(<1KiB) | 86 | 377 | 3.42 / 3.65 | 2.30 / 2.38 | 2.10 / 2.13 |
| print42 | medium(1-8KiB) | 7192 | 13276 | 14.94 / 15.31 | 4.21 / 4.31 | 2.52 / 2.59 |
| print_str | medium(1-8KiB) | 1693 | 3564 | 6.48 / 6.70 | 2.83 / 2.87 | 2.24 / 2.62 |
| large_1mib | large(>8KiB) | 1070954 | 1113032 | 450.58 / 456.32 | 261.66 / 267.19 | 67.75 / 70.43 |

**Overall (p50 of per-module p50):** instrument 3.41 ms, verify 2.29 ms, bound 2.08 ms over 26 modules

| bucket | modules | instrument p50 | verify p50 | bound p50 |
| --- | --- | --- | --- | --- |
| large(>8KiB) | 1 | 450.58 ms | 261.66 ms | 67.75 ms |
| medium(1-8KiB) | 4 | 3.58 ms | 2.45 ms | 2.13 ms |
| small(<1KiB) | 21 | 3.36 ms | 2.26 ms | 2.06 ms |

**Peak RSS** on largest module `large_1mib.wasm` (1070954 B):

- instrument: 78272 KiB
- verify: 124720 KiB
- bound: 57696 KiB

**Long-run stability** on the same module: 40 consecutive instrument runs, first-quarter p50 452.11 ms, last-quarter p50 449.30 ms, drift -0.6%

## 运行时开销（V8，Phase 3）

```
runtime overhead (V8, 1000000 calls, each doing 10 i32.add):
  original: 6.4 ms
  metered:  17.6 ms
  ratio:    2.77x
```
