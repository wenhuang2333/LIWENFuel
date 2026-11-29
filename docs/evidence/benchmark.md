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
| coverage_control | small(<1KiB) | 259 | 775 | 3.58 / 3.71 | 2.20 / 2.35 | 2.01 / 2.15 |
| coverage_memory | small(<1KiB) | 260 | 562 | 3.51 / 3.65 | 2.18 / 2.39 | 1.95 / 2.10 |
| coverage_numeric | medium(1-8KiB) | 1197 | 1491 | 3.45 / 3.55 | 2.33 / 2.49 | 2.03 / 2.15 |
| coverage_reference | small(<1KiB) | 128 | 456 | 3.21 / 3.27 | 2.23 / 2.37 | 1.97 / 2.05 |
| coverage_table | small(<1KiB) | 148 | 447 | 3.40 / 3.43 | 2.20 / 2.33 | 1.93 / 2.11 |
| global_counter | small(<1KiB) | 68 | 356 | 3.12 / 3.28 | 2.14 / 2.18 | 1.95 / 2.11 |
| memory_hello | small(<1KiB) | 60 | 351 | 3.09 / 3.18 | 2.12 / 2.21 | 1.91 / 1.96 |
| simple_add | small(<1KiB) | 56 | 347 | 3.10 / 3.28 | 2.11 / 2.18 | 1.94 / 2.05 |
| validate_smith_alpha | small(<1KiB) | 154 | 428 | 3.14 / 3.28 | 2.21 / 2.49 | 1.98 / 2.08 |
| validate_smith_bravo | small(<1KiB) | 169 | 447 | 2.99 / 3.04 | 2.03 / 2.08 | 1.82 / 1.96 |
| validate_smith_charlie | small(<1KiB) | 283 | 605 | 3.18 / 3.40 | 2.12 / 2.34 | 1.92 / 2.02 |
| validate_smith_delta | small(<1KiB) | 323 | 603 | 3.03 / 3.10 | 2.04 / 2.13 | 1.85 / 1.87 |
| validate_smith_echo | small(<1KiB) | 166 | 449 | 2.97 / 3.10 | 2.03 / 2.11 | 1.80 / 1.95 |
| validate_smith_foxtrot | small(<1KiB) | 463 | 743 | 3.04 / 3.11 | 2.10 / 2.18 | 1.87 / 2.01 |
| validate_smith_golf | small(<1KiB) | 516 | 796 | 3.06 / 3.29 | 2.10 / 2.13 | 1.88 / 1.99 |
| validate_smith_hotel | small(<1KiB) | 649 | 933 | 3.10 / 3.56 | 2.13 / 2.41 | 1.87 / 2.20 |
| validate_smith_india | small(<1KiB) | 685 | 965 | 3.10 / 3.27 | 2.12 / 2.28 | 1.88 / 2.05 |
| validate_smith_juliet | small(<1KiB) | 903 | 1186 | 3.17 / 3.28 | 2.14 / 2.32 | 1.88 / 1.99 |
| validate_smith_kilo | small(<1KiB) | 571 | 854 | 3.14 / 3.20 | 2.11 / 2.22 | 1.94 / 2.09 |
| validate_smith_lima | medium(1-8KiB) | 1158 | 1441 | 3.31 / 3.49 | 2.16 / 2.91 | 1.94 / 2.04 |
| add42 | small(<1KiB) | 80 | 365 | 3.08 / 3.33 | 2.17 / 2.33 | 1.95 / 2.26 |
| fib | small(<1KiB) | 141 | 494 | 3.31 / 3.41 | 2.21 / 2.26 | 2.00 / 2.05 |
| fib_slow | small(<1KiB) | 125 | 461 | 3.26 / 3.42 | 2.14 / 2.38 | 1.97 / 2.04 |
| import_side_effect | small(<1KiB) | 86 | 377 | 3.10 / 3.17 | 2.18 / 2.20 | 1.96 / 2.07 |
| print42 | medium(1-8KiB) | 7192 | 13276 | 14.33 / 14.74 | 4.01 / 4.11 | 2.39 / 2.44 |
| print_str | medium(1-8KiB) | 1693 | 3564 | 6.06 / 6.27 | 2.61 / 2.69 | 2.06 / 2.14 |
| large_1mib | large(>8KiB) | 1070954 | 1113032 | 409.70 / 411.71 | 236.93 / 238.35 | 61.91 / 63.26 |

**Overall (p50 of per-module p50):** instrument 3.14 ms, verify 2.14 ms, bound 1.94 ms over 27 modules

| bucket | modules | instrument p50 | verify p50 | bound p50 |
| --- | --- | --- | --- | --- |
| large(>8KiB) | 1 | 409.70 ms | 236.93 ms | 61.91 ms |
| medium(1-8KiB) | 4 | 3.45 ms | 2.33 ms | 2.03 ms |
| small(<1KiB) | 22 | 3.12 ms | 2.14 ms | 1.94 ms |

**Peak RSS** on largest module `large_1mib.wasm` (1070954 B):

- instrument: 76544 KiB
- verify: 123936 KiB
- bound: 56944 KiB

**Long-run stability** on the same module: 40 consecutive instrument runs, first-quarter p50 411.93 ms, last-quarter p50 409.83 ms, drift -0.5%

## 运行时开销（V8，Phase 3）

```
runtime overhead (V8, 1000000 calls, each doing 10 i32.add):
  original: 6.1 ms
  metered:  16.7 ms
  ratio:    2.73x
```
