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
| coverage_control | small(<1KiB) | 259 | 775 | 3.69 / 3.86 | 2.28 / 2.37 | 2.02 / 2.09 |
| coverage_memory | small(<1KiB) | 260 | 562 | 3.32 / 3.37 | 2.24 / 2.28 | 2.00 / 2.04 |
| coverage_numeric | medium(1-8KiB) | 1197 | 1491 | 3.55 / 3.60 | 2.40 / 2.50 | 2.10 / 2.21 |
| coverage_table | small(<1KiB) | 148 | 447 | 3.30 / 3.58 | 2.25 / 2.45 | 2.07 / 2.25 |
| global_counter | small(<1KiB) | 68 | 356 | 3.25 / 3.34 | 2.21 / 2.28 | 2.03 / 2.15 |
| memory_hello | small(<1KiB) | 60 | 351 | 3.20 / 3.30 | 2.17 / 2.22 | 1.98 / 2.05 |
| simple_add | small(<1KiB) | 56 | 347 | 3.23 / 3.28 | 2.18 / 2.32 | 2.01 / 2.10 |
| validate_smith_alpha | small(<1KiB) | 154 | 428 | 3.26 / 3.35 | 2.21 / 2.35 | 2.01 / 2.06 |
| validate_smith_bravo | small(<1KiB) | 169 | 447 | 3.16 / 3.22 | 2.13 / 2.21 | 1.89 / 1.98 |
| validate_smith_charlie | small(<1KiB) | 283 | 605 | 3.28 / 3.35 | 2.18 / 2.23 | 1.98 / 2.11 |
| validate_smith_delta | small(<1KiB) | 323 | 603 | 3.20 / 3.32 | 2.12 / 2.15 | 1.90 / 1.94 |
| validate_smith_echo | small(<1KiB) | 166 | 449 | 3.19 / 3.36 | 2.12 / 2.32 | 1.90 / 1.95 |
| validate_smith_foxtrot | small(<1KiB) | 463 | 743 | 3.26 / 3.36 | 2.11 / 2.24 | 1.91 / 2.56 |
| validate_smith_golf | small(<1KiB) | 516 | 796 | 3.21 / 3.46 | 2.21 / 2.34 | 1.93 / 2.15 |
| validate_smith_hotel | small(<1KiB) | 649 | 933 | 3.27 / 3.37 | 2.14 / 2.20 | 1.93 / 1.95 |
| validate_smith_india | small(<1KiB) | 685 | 965 | 3.31 / 3.38 | 2.18 / 2.28 | 1.94 / 2.02 |
| validate_smith_juliet | small(<1KiB) | 903 | 1186 | 3.30 / 3.37 | 2.13 / 2.18 | 1.92 / 2.03 |
| validate_smith_kilo | small(<1KiB) | 571 | 854 | 3.25 / 3.42 | 2.17 / 2.29 | 1.95 / 2.01 |
| validate_smith_lima | medium(1-8KiB) | 1158 | 1441 | 3.31 / 3.39 | 2.16 / 2.25 | 1.90 / 1.97 |
| add42 | small(<1KiB) | 80 | 365 | 3.24 / 3.36 | 2.20 / 2.23 | 1.99 / 2.07 |
| fib | small(<1KiB) | 141 | 494 | 3.33 / 3.46 | 2.24 / 2.31 | 2.01 / 2.10 |
| fib_slow | small(<1KiB) | 125 | 461 | 3.41 / 3.57 | 2.26 / 2.35 | 2.02 / 2.14 |
| import_side_effect | small(<1KiB) | 86 | 377 | 3.23 / 3.31 | 2.23 / 2.32 | 2.01 / 2.06 |
| print42 | medium(1-8KiB) | 7192 | 13276 | 13.98 / 14.17 | 3.98 / 4.02 | 2.42 / 2.55 |
| print_str | medium(1-8KiB) | 1693 | 3564 | 6.15 / 6.41 | 2.67 / 2.80 | 2.19 / 2.29 |
| large_1mib | large(>8KiB) | 1070954 | 1113032 | 409.50 / 411.47 | 238.83 / 240.29 | 63.28 / 64.82 |

**Overall (p50 of per-module p50):** instrument 3.28 ms, verify 2.21 ms, bound 2.00 ms over 26 modules

| bucket | modules | instrument p50 | verify p50 | bound p50 |
| --- | --- | --- | --- | --- |
| large(>8KiB) | 1 | 409.50 ms | 238.83 ms | 63.28 ms |
| medium(1-8KiB) | 4 | 3.55 ms | 2.40 ms | 2.10 ms |
| small(<1KiB) | 21 | 3.26 ms | 2.18 ms | 1.98 ms |

**Peak RSS** on largest module `large_1mib.wasm` (1070954 B):

- instrument: 78288 KiB
- verify: 124736 KiB
- bound: 57712 KiB

**Long-run stability** on the same module: 40 consecutive instrument runs, first-quarter p50 412.42 ms, last-quarter p50 411.90 ms, drift -0.1%

## 运行时开销（V8，Phase 3）

```
runtime overhead (V8, 1000000 calls, each doing 10 i32.add):
  original: 6.9 ms
  metered:  23.0 ms
  ratio:    3.33x
```
