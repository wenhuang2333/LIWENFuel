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
| coverage_control | small(<1KiB) | 259 | 775 | 3.50 / 3.62 | 2.22 / 2.34 | 2.00 / 2.08 |
| coverage_memory | small(<1KiB) | 260 | 562 | 3.49 / 4.10 | 2.16 / 2.69 | 1.96 / 2.61 |
| coverage_numeric | medium(1-8KiB) | 1197 | 1491 | 3.49 / 3.58 | 2.35 / 2.45 | 2.10 / 2.26 |
| coverage_reference | small(<1KiB) | 128 | 456 | 3.20 / 3.30 | 2.19 / 2.69 | 1.98 / 2.05 |
| coverage_table | small(<1KiB) | 148 | 447 | 3.34 / 3.44 | 2.22 / 2.36 | 1.97 / 2.07 |
| global_counter | small(<1KiB) | 68 | 356 | 3.08 / 3.95 | 2.08 / 2.32 | 1.93 / 2.09 |
| memory_hello | small(<1KiB) | 60 | 351 | 3.13 / 3.36 | 2.16 / 2.45 | 1.94 / 2.05 |
| simple_add | small(<1KiB) | 56 | 347 | 3.11 / 3.29 | 2.12 / 2.43 | 1.95 / 2.04 |
| validate_smith_alpha | small(<1KiB) | 154 | 428 | 3.04 / 3.19 | 2.12 / 2.25 | 1.95 / 2.02 |
| validate_smith_bravo | small(<1KiB) | 169 | 447 | 2.98 / 3.04 | 2.03 / 3.25 | 1.86 / 1.91 |
| validate_smith_charlie | small(<1KiB) | 283 | 605 | 3.12 / 3.30 | 2.16 / 2.26 | 1.96 / 2.21 |
| validate_smith_delta | small(<1KiB) | 323 | 603 | 3.01 / 3.17 | 2.07 / 2.17 | 1.89 / 1.99 |
| validate_smith_echo | small(<1KiB) | 166 | 449 | 3.02 / 3.22 | 2.05 / 2.51 | 1.89 / 2.23 |
| validate_smith_foxtrot | small(<1KiB) | 463 | 743 | 3.27 / 3.59 | 2.29 / 2.91 | 2.01 / 2.25 |
| validate_smith_golf | small(<1KiB) | 516 | 796 | 3.05 / 3.17 | 2.05 / 2.21 | 1.81 / 1.88 |
| validate_smith_hotel | small(<1KiB) | 649 | 933 | 3.11 / 3.25 | 2.10 / 2.17 | 1.89 / 1.93 |
| validate_smith_india | small(<1KiB) | 685 | 965 | 3.11 / 3.21 | 2.13 / 2.23 | 1.87 / 2.12 |
| validate_smith_juliet | small(<1KiB) | 903 | 1186 | 3.07 / 3.17 | 2.08 / 2.17 | 1.84 / 1.92 |
| validate_smith_kilo | small(<1KiB) | 571 | 854 | 3.08 / 3.50 | 2.09 / 2.59 | 1.91 / 2.25 |
| validate_smith_lima | medium(1-8KiB) | 1158 | 1441 | 3.35 / 3.69 | 2.24 / 2.64 | 1.96 / 2.51 |
| add42 | small(<1KiB) | 80 | 365 | 3.10 / 3.27 | 2.17 / 2.35 | 1.99 / 2.14 |
| fib | small(<1KiB) | 141 | 494 | 3.18 / 3.35 | 2.16 / 2.25 | 1.97 / 2.02 |
| fib_slow | small(<1KiB) | 125 | 461 | 3.20 / 3.29 | 2.15 / 2.32 | 1.95 / 2.03 |
| import_side_effect | small(<1KiB) | 86 | 377 | 3.10 / 3.18 | 2.13 / 2.26 | 1.93 / 2.12 |
| print42 | medium(1-8KiB) | 7192 | 13276 | 14.27 / 15.46 | 3.87 / 4.69 | 2.37 / 3.28 |
| print_str | medium(1-8KiB) | 1693 | 3564 | 6.07 / 6.94 | 2.64 / 3.45 | 2.17 / 2.22 |

**Overall (p50 of per-module p50):** instrument 3.12 ms, verify 2.16 ms, bound 1.95 ms over 26 modules

| bucket | modules | instrument p50 | verify p50 | bound p50 |
| --- | --- | --- | --- | --- |
| medium(1-8KiB) | 4 | 3.49 ms | 2.35 ms | 2.10 ms |
| small(<1KiB) | 22 | 3.11 ms | 2.13 ms | 1.95 ms |

**Peak RSS** on largest module `print42.wasm` (7192 B):

- instrument: 4896 KiB
- verify: 5488 KiB
- bound: 3792 KiB

## 运行时开销（V8，Phase 3）

```
runtime overhead (V8, 1000000 calls, each doing 10 i32.add):
  original: 6.3 ms
  metered:  19.1 ms
  ratio:    3.04x
```
