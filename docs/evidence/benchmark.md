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
| coverage_control | small(<1KiB) | 259 | 775 | 4.72 / 4.99 | 2.90 / 3.06 | 2.63 / 2.69 |
| coverage_memory | small(<1KiB) | 260 | 562 | 4.23 / 4.33 | 2.86 / 2.92 | 2.56 / 2.62 |
| coverage_numeric | medium(1-8KiB) | 1197 | 1491 | 4.31 / 4.55 | 2.94 / 3.02 | 2.55 / 2.84 |
| coverage_table | small(<1KiB) | 148 | 447 | 3.94 / 4.18 | 2.68 / 2.82 | 2.41 / 2.54 |
| global_counter | small(<1KiB) | 68 | 356 | 3.91 / 4.45 | 2.70 / 3.30 | 2.54 / 2.99 |
| memory_hello | small(<1KiB) | 60 | 351 | 3.93 / 4.19 | 2.65 / 2.79 | 2.42 / 2.62 |
| simple_add | small(<1KiB) | 56 | 347 | 3.88 / 4.10 | 2.72 / 2.80 | 2.50 / 2.60 |
| validate_smith_alpha | small(<1KiB) | 154 | 428 | 4.07 / 4.35 | 2.74 / 3.01 | 2.49 / 2.68 |
| validate_smith_bravo | small(<1KiB) | 169 | 447 | 3.87 / 4.33 | 2.61 / 2.78 | 2.31 / 2.53 |
| validate_smith_charlie | small(<1KiB) | 283 | 605 | 3.98 / 4.20 | 2.64 / 2.75 | 2.52 / 2.64 |
| validate_smith_delta | small(<1KiB) | 323 | 603 | 4.02 / 4.42 | 2.68 / 2.73 | 2.46 / 2.52 |
| validate_smith_echo | small(<1KiB) | 166 | 449 | 3.95 / 4.15 | 2.59 / 2.80 | 2.35 / 2.47 |
| validate_smith_foxtrot | small(<1KiB) | 463 | 743 | 3.90 / 4.25 | 2.61 / 2.74 | 2.36 / 2.46 |
| validate_smith_golf | small(<1KiB) | 516 | 796 | 3.92 / 4.09 | 2.58 / 2.78 | 2.40 / 2.49 |
| validate_smith_hotel | small(<1KiB) | 649 | 933 | 3.95 / 4.25 | 2.58 / 2.73 | 2.30 / 2.45 |
| validate_smith_india | small(<1KiB) | 685 | 965 | 3.95 / 4.10 | 2.59 / 2.73 | 2.29 / 2.43 |
| validate_smith_juliet | small(<1KiB) | 903 | 1186 | 3.92 / 4.11 | 2.65 / 2.82 | 2.43 / 2.64 |
| validate_smith_kilo | small(<1KiB) | 571 | 854 | 3.89 / 4.07 | 2.62 / 2.88 | 2.31 / 2.50 |
| validate_smith_lima | medium(1-8KiB) | 1158 | 1441 | 3.97 / 4.13 | 2.58 / 2.79 | 2.29 / 2.51 |
| add42 | small(<1KiB) | 80 | 365 | 3.95 / 4.20 | 2.69 / 2.78 | 2.46 / 2.64 |
| fib | small(<1KiB) | 141 | 494 | 4.07 / 4.39 | 2.76 / 3.01 | 2.46 / 2.70 |
| fib_slow | small(<1KiB) | 125 | 461 | 4.17 / 4.35 | 2.81 / 2.92 | 2.53 / 2.76 |
| import_side_effect | small(<1KiB) | 86 | 377 | 3.89 / 4.14 | 2.66 / 2.86 | 2.41 / 2.61 |
| print42 | medium(1-8KiB) | 7192 | 13276 | 17.49 / 17.60 | 4.95 / 5.17 | 2.94 / 3.15 |
| print_str | medium(1-8KiB) | 1693 | 3564 | 7.64 / 7.99 | 3.30 / 3.53 | 2.65 / 2.76 |
| large_1mib | large(>8KiB) | 1070954 | 1113032 | 524.39 / 533.22 | 302.57 / 311.49 | 80.92 / 81.46 |

**Overall (p50 of per-module p50):** instrument 3.95 ms, verify 2.68 ms, bound 2.46 ms over 26 modules

| bucket | modules | instrument p50 | verify p50 | bound p50 |
| --- | --- | --- | --- | --- |
| large(>8KiB) | 1 | 524.39 ms | 302.57 ms | 80.92 ms |
| medium(1-8KiB) | 4 | 4.31 ms | 2.94 ms | 2.55 ms |
| small(<1KiB) | 21 | 3.95 ms | 2.66 ms | 2.43 ms |

**Peak RSS** on largest module `large_1mib.wasm` (1070954 B):

- instrument: 78272 KiB
- verify: 124752 KiB
- bound: 57696 KiB

**Long-run stability** on the same module: 40 consecutive instrument runs, first-quarter p50 526.13 ms, last-quarter p50 521.37 ms, drift -0.9%

## 运行时开销（V8，Phase 3）

```
runtime overhead (V8, 1000000 calls, each doing 10 i32.add):
  original: 7.9 ms
  metered:  20.8 ms
  ratio:    2.64x
```
