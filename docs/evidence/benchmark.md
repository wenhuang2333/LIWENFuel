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
| coverage_control | small(<1KiB) | 259 | 775 | 3.81 / 3.99 | 2.39 / 2.53 | 2.12 / 2.28 |
| coverage_memory | small(<1KiB) | 260 | 562 | 3.39 / 3.53 | 2.32 / 2.40 | 2.11 / 2.13 |
| coverage_numeric | medium(1-8KiB) | 1197 | 1491 | 3.65 / 3.73 | 2.50 / 2.58 | 2.17 / 2.22 |
| coverage_table | small(<1KiB) | 148 | 447 | 3.34 / 3.57 | 2.35 / 2.41 | 2.08 / 2.32 |
| global_counter | small(<1KiB) | 68 | 356 | 3.37 / 3.52 | 2.26 / 2.35 | 2.12 / 2.28 |
| memory_hello | small(<1KiB) | 60 | 351 | 3.28 / 3.34 | 2.24 / 2.36 | 2.05 / 2.18 |
| simple_add | small(<1KiB) | 56 | 347 | 3.31 / 3.43 | 2.27 / 2.36 | 2.10 / 2.22 |
| validate_smith_alpha | small(<1KiB) | 154 | 428 | 3.33 / 3.39 | 2.26 / 2.35 | 2.12 / 2.18 |
| validate_smith_bravo | small(<1KiB) | 169 | 447 | 3.30 / 3.49 | 2.18 / 2.26 | 2.00 / 2.07 |
| validate_smith_charlie | small(<1KiB) | 283 | 605 | 3.37 / 3.60 | 2.30 / 2.34 | 2.05 / 2.14 |
| validate_smith_delta | small(<1KiB) | 323 | 603 | 3.27 / 3.42 | 2.23 / 2.32 | 1.98 / 2.07 |
| validate_smith_echo | small(<1KiB) | 166 | 449 | 3.25 / 3.40 | 2.21 / 2.45 | 1.99 / 2.16 |
| validate_smith_foxtrot | small(<1KiB) | 463 | 743 | 3.29 / 3.40 | 2.20 / 2.27 | 1.96 / 2.06 |
| validate_smith_golf | small(<1KiB) | 516 | 796 | 3.29 / 3.49 | 2.23 / 2.42 | 2.01 / 2.09 |
| validate_smith_hotel | small(<1KiB) | 649 | 933 | 3.30 / 3.43 | 2.22 / 2.32 | 1.98 / 2.08 |
| validate_smith_india | small(<1KiB) | 685 | 965 | 3.34 / 3.76 | 2.28 / 2.41 | 2.07 / 2.15 |
| validate_smith_juliet | small(<1KiB) | 903 | 1186 | 3.37 / 3.63 | 2.25 / 2.44 | 1.97 / 2.04 |
| validate_smith_kilo | small(<1KiB) | 571 | 854 | 3.32 / 3.41 | 2.23 / 2.27 | 1.97 / 2.08 |
| validate_smith_lima | medium(1-8KiB) | 1158 | 1441 | 3.31 / 3.66 | 2.19 / 2.70 | 1.96 / 2.23 |
| add42 | small(<1KiB) | 80 | 365 | 3.63 / 3.77 | 2.44 / 2.58 | 2.24 / 2.37 |
| fib | small(<1KiB) | 141 | 494 | 3.76 / 3.97 | 2.57 / 2.69 | 2.33 / 2.48 |
| fib_slow | small(<1KiB) | 125 | 461 | 3.73 / 3.93 | 2.55 / 2.79 | 2.31 / 2.43 |
| import_side_effect | small(<1KiB) | 86 | 377 | 3.57 / 3.70 | 2.44 / 2.56 | 2.26 / 2.35 |
| print42 | medium(1-8KiB) | 7192 | 13276 | 15.24 / 15.99 | 4.38 / 4.51 | 2.76 / 2.87 |
| print_str | medium(1-8KiB) | 1693 | 3564 | 6.60 / 7.00 | 2.84 / 3.06 | 2.31 / 2.36 |
| large_1mib | large(>8KiB) | 1070954 | 1113032 | 530.50 / 671.92 | 307.99 / 384.07 | 82.07 / 100.48 |

**Overall (p50 of per-module p50):** instrument 3.37 ms, verify 2.28 ms, bound 2.10 ms over 26 modules

| bucket | modules | instrument p50 | verify p50 | bound p50 |
| --- | --- | --- | --- | --- |
| large(>8KiB) | 1 | 530.50 ms | 307.99 ms | 82.07 ms |
| medium(1-8KiB) | 4 | 3.65 ms | 2.50 ms | 2.17 ms |
| small(<1KiB) | 21 | 3.34 ms | 2.26 ms | 2.07 ms |

**Peak RSS** on largest module `large_1mib.wasm` (1070954 B):

- instrument: 78272 KiB
- verify: 124752 KiB
- bound: 57712 KiB

**Long-run stability** on the same module: 40 consecutive instrument runs, first-quarter p50 518.23 ms, last-quarter p50 446.68 ms, drift -13.8%

## 运行时开销（V8，Phase 3）

```
runtime overhead (V8, 1000000 calls, each doing 10 i32.add):
  original: 6.3 ms
  metered:  17.5 ms
  ratio:    2.79x
```
