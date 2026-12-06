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
| coverage_control | small(<1KiB) | 259 | 775 | 3.77 / 3.85 | 2.38 / 2.50 | 2.08 / 2.40 |
| coverage_memory | small(<1KiB) | 260 | 562 | 3.35 / 3.56 | 2.31 / 2.65 | 2.07 / 2.28 |
| coverage_numeric | medium(1-8KiB) | 1197 | 1491 | 3.58 / 3.83 | 2.42 / 2.83 | 2.05 / 2.35 |
| coverage_table | small(<1KiB) | 148 | 447 | 3.34 / 3.80 | 2.35 / 2.48 | 2.09 / 2.31 |
| global_counter | small(<1KiB) | 68 | 356 | 3.31 / 3.42 | 2.26 / 2.31 | 2.05 / 2.10 |
| memory_hello | small(<1KiB) | 60 | 351 | 3.27 / 3.45 | 2.24 / 2.52 | 2.06 / 2.19 |
| simple_add | small(<1KiB) | 56 | 347 | 3.24 / 3.28 | 2.22 / 2.31 | 2.03 / 2.06 |
| validate_smith_alpha | small(<1KiB) | 154 | 428 | 3.30 / 3.51 | 2.25 / 2.33 | 2.02 / 2.11 |
| validate_smith_bravo | small(<1KiB) | 169 | 447 | 3.20 / 3.24 | 2.21 / 2.45 | 1.96 / 2.20 |
| validate_smith_charlie | small(<1KiB) | 283 | 605 | 3.36 / 3.50 | 2.23 / 2.30 | 2.02 / 2.10 |
| validate_smith_delta | small(<1KiB) | 323 | 603 | 3.17 / 3.26 | 2.18 / 2.26 | 1.94 / 2.07 |
| validate_smith_echo | small(<1KiB) | 166 | 449 | 3.23 / 3.32 | 2.17 / 2.23 | 1.96 / 1.99 |
| validate_smith_foxtrot | small(<1KiB) | 463 | 743 | 3.21 / 3.33 | 2.15 / 2.25 | 1.98 / 2.12 |
| validate_smith_golf | small(<1KiB) | 516 | 796 | 3.22 / 3.30 | 2.15 / 2.20 | 1.92 / 2.03 |
| validate_smith_hotel | small(<1KiB) | 649 | 933 | 3.24 / 3.36 | 2.14 / 2.28 | 1.96 / 2.01 |
| validate_smith_india | small(<1KiB) | 685 | 965 | 3.28 / 3.39 | 2.19 / 2.32 | 1.98 / 2.07 |
| validate_smith_juliet | small(<1KiB) | 903 | 1186 | 3.26 / 3.59 | 2.16 / 2.34 | 1.94 / 2.19 |
| validate_smith_kilo | small(<1KiB) | 571 | 854 | 3.24 / 3.31 | 2.16 / 2.24 | 1.95 / 2.00 |
| validate_smith_lima | medium(1-8KiB) | 1158 | 1441 | 3.27 / 3.40 | 2.19 / 2.23 | 2.00 / 2.04 |
| add42 | small(<1KiB) | 80 | 365 | 3.31 / 3.63 | 2.23 / 2.31 | 2.08 / 2.41 |
| fib | small(<1KiB) | 141 | 494 | 3.37 / 3.53 | 2.24 / 2.33 | 2.06 / 2.18 |
| fib_slow | small(<1KiB) | 125 | 461 | 3.41 / 3.53 | 2.27 / 2.41 | 2.09 / 2.32 |
| import_side_effect | small(<1KiB) | 86 | 377 | 3.35 / 3.57 | 2.27 / 2.52 | 2.02 / 2.28 |
| print42 | medium(1-8KiB) | 7192 | 13276 | 13.97 / 14.22 | 4.02 / 4.10 | 2.50 / 2.72 |
| print_str | medium(1-8KiB) | 1693 | 3564 | 6.30 / 6.74 | 2.77 / 3.18 | 2.21 / 2.52 |
| large_1mib | large(>8KiB) | 1070954 | 1113032 | 417.35 / 420.04 | 240.41 / 241.23 | 63.45 / 64.17 |

**Overall (p50 of per-module p50):** instrument 3.31 ms, verify 2.24 ms, bound 2.03 ms over 26 modules

| bucket | modules | instrument p50 | verify p50 | bound p50 |
| --- | --- | --- | --- | --- |
| large(>8KiB) | 1 | 417.35 ms | 240.41 ms | 63.45 ms |
| medium(1-8KiB) | 4 | 3.58 ms | 2.42 ms | 2.05 ms |
| small(<1KiB) | 21 | 3.28 ms | 2.23 ms | 2.02 ms |

**Peak RSS** on largest module `large_1mib.wasm` (1070954 B):

- instrument: 78256 KiB
- verify: 124720 KiB
- bound: 57696 KiB

**Long-run stability** on the same module: 40 consecutive instrument runs, first-quarter p50 417.21 ms, last-quarter p50 414.32 ms, drift -0.7%

## 运行时开销（V8，Phase 3）

```
runtime overhead (V8, 1000000 calls, each doing 10 i32.add):
  original: 6.4 ms
  metered:  16.6 ms
  ratio:    2.58x
```
