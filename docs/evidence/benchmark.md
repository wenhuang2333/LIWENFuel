## 环境

```
os:   Darwin 25.5.0 arm64
cpu:  Apple M5
moon: moon 0.1.20261016 (1af328f 2026-10-16)
bin:  _build/native/debug/build/cmd/liwenfuel/liwenfuel.exe (debug target, native)
samples: 9 per stage, p50/p95
```

| module | bucket | in(B) | out(B) | instrument p50/p95 | verify p50/p95 | bound p50/p95 |
| --- | --- | --- | --- | --- | --- | --- |
| coverage_control | small(<1KiB) | 259 | 775 | 3.48 / 3.80 | 2.79 / 2.88 | 2.05 / 2.13 |
| coverage_memory | small(<1KiB) | 260 | 562 | 3.45 / 3.77 | 2.82 / 3.10 | 2.02 / 2.26 |
| coverage_numeric | medium(1-8KiB) | 1197 | 1491 | 3.27 / 3.37 | 2.89 / 2.97 | 2.01 / 2.10 |
| coverage_reference | small(<1KiB) | 128 | 456 | 3.08 / 3.15 | 2.73 / 2.84 | 1.96 / 2.07 |
| coverage_table | small(<1KiB) | 148 | 444 | 3.29 / 3.71 | 2.73 / 2.85 | 1.96 / 2.11 |
| global_counter | small(<1KiB) | 68 | 356 | 3.08 / 3.30 | 2.71 / 2.79 | 1.99 / 2.18 |
| memory_hello | small(<1KiB) | 60 | 351 | 3.05 / 3.10 | 2.77 / 3.42 | 1.97 / 2.12 |
| simple_add | small(<1KiB) | 56 | 347 | 3.02 / 3.12 | 2.73 / 3.04 | 1.94 / 2.17 |
| validate_smith_alpha | small(<1KiB) | 154 | 428 | 2.99 / 3.08 | 2.70 / 2.85 | 1.95 / 1.99 |
| validate_smith_bravo | small(<1KiB) | 169 | 447 | 2.92 / 3.28 | 2.62 / 2.72 | 1.87 / 1.89 |
| validate_smith_charlie | small(<1KiB) | 283 | 605 | 3.07 / 3.67 | 2.76 / 2.92 | 1.96 / 2.00 |
| validate_smith_delta | small(<1KiB) | 323 | 603 | 2.92 / 2.99 | 2.66 / 2.74 | 1.85 / 2.04 |
| validate_smith_echo | small(<1KiB) | 166 | 449 | 2.94 / 3.04 | 2.66 / 2.71 | 1.84 / 1.87 |
| validate_smith_foxtrot | small(<1KiB) | 463 | 743 | 2.94 / 3.12 | 2.68 / 2.71 | 1.89 / 2.51 |
| validate_smith_golf | small(<1KiB) | 516 | 796 | 2.99 / 3.28 | 2.71 / 2.80 | 1.90 / 2.03 |
| validate_smith_hotel | small(<1KiB) | 649 | 933 | 2.98 / 3.10 | 2.71 / 2.80 | 1.85 / 1.94 |
| validate_smith_india | small(<1KiB) | 685 | 965 | 3.00 / 3.07 | 2.67 / 2.73 | 1.88 / 1.92 |
| validate_smith_juliet | small(<1KiB) | 903 | 1186 | 3.02 / 3.24 | 2.73 / 2.87 | 1.89 / 2.02 |
| validate_smith_kilo | small(<1KiB) | 571 | 854 | 3.02 / 3.10 | 2.65 / 2.75 | 1.89 / 1.98 |
| validate_smith_lima | medium(1-8KiB) | 1158 | 1441 | 3.06 / 3.18 | 2.69 / 3.15 | 1.85 / 2.00 |
| add42 | small(<1KiB) | 80 | 365 | 3.05 / 3.24 | 2.74 / 2.85 | 1.99 / 2.08 |
| fib | small(<1KiB) | 141 | 494 | 3.12 / 3.21 | 2.72 / 2.85 | 1.98 / 2.03 |
| fib_slow | small(<1KiB) | 125 | 461 | 3.22 / 3.52 | 2.90 / 3.10 | 2.06 / 2.37 |
| import_side_effect | small(<1KiB) | 86 | 377 | 3.08 / 3.17 | 2.75 / 2.87 | 2.01 / 2.19 |
| print42 | medium(1-8KiB) | 7192 | 13276 | 13.82 / 13.91 | 4.41 / 4.49 | 2.36 / 2.45 |
| print_str | medium(1-8KiB) | 1693 | 3564 | 5.82 / 5.90 | 3.17 / 3.32 | 2.12 / 2.26 |

**Overall (p50 of per-module p50):** instrument 3.06 ms, verify 2.73 ms, bound 1.96 ms over 26 modules

| bucket | modules | instrument p50 | verify p50 | bound p50 |
| --- | --- | --- | --- | --- |
| medium(1-8KiB) | 4 | 3.27 ms | 2.89 ms | 2.01 ms |
| small(<1KiB) | 22 | 3.05 ms | 2.73 ms | 1.96 ms |

**Peak RSS** on largest module `print42.wasm` (7192 B):

- instrument: 4608 KiB
- verify: 5264 KiB
- bound: 3648 KiB

## 运行时开销（V8，Phase 3）

```
runtime overhead (V8, 1000000 calls, each doing 10 i32.add):
  original: 6.8 ms
  metered:  16.5 ms
  ratio:    2.42x
```
