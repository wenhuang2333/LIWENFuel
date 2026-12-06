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
| coverage_control | small(<1KiB) | 259 | 775 | 3.76 / 3.98 | 2.32 / 2.47 | 2.04 / 2.26 |
| coverage_memory | small(<1KiB) | 260 | 562 | 3.37 / 3.70 | 2.29 / 2.57 | 2.07 / 2.16 |
| coverage_numeric | medium(1-8KiB) | 1197 | 1491 | 3.52 / 3.62 | 2.38 / 2.47 | 2.11 / 2.18 |
| coverage_table | small(<1KiB) | 148 | 447 | 3.25 / 3.38 | 2.24 / 2.51 | 2.02 / 2.16 |
| global_counter | small(<1KiB) | 68 | 356 | 3.26 / 3.42 | 2.24 / 2.25 | 2.04 / 2.14 |
| memory_hello | small(<1KiB) | 60 | 351 | 3.53 / 3.72 | 2.40 / 2.55 | 2.21 / 2.26 |
| simple_add | small(<1KiB) | 56 | 347 | 3.76 / 3.93 | 2.70 / 3.93 | 2.41 / 2.91 |
| validate_smith_alpha | small(<1KiB) | 154 | 428 | 3.44 / 4.16 | 2.35 / 3.05 | 2.20 / 2.75 |
| validate_smith_bravo | small(<1KiB) | 169 | 447 | 3.21 / 3.32 | 2.24 / 2.41 | 1.97 / 2.05 |
| validate_smith_charlie | small(<1KiB) | 283 | 605 | 3.33 / 3.39 | 2.29 / 2.35 | 2.07 / 2.33 |
| validate_smith_delta | small(<1KiB) | 323 | 603 | 3.16 / 3.30 | 2.16 / 2.27 | 1.96 / 2.03 |
| validate_smith_echo | small(<1KiB) | 166 | 449 | 3.34 / 3.54 | 2.27 / 2.42 | 2.05 / 2.26 |
| validate_smith_foxtrot | small(<1KiB) | 463 | 743 | 3.52 / 3.96 | 2.42 / 2.48 | 2.19 / 2.28 |
| validate_smith_golf | small(<1KiB) | 516 | 796 | 3.50 / 3.58 | 2.41 / 2.50 | 2.14 / 2.29 |
| validate_smith_hotel | small(<1KiB) | 649 | 933 | 3.28 / 3.44 | 2.20 / 2.26 | 1.97 / 2.02 |
| validate_smith_india | small(<1KiB) | 685 | 965 | 3.23 / 3.28 | 2.19 / 2.24 | 1.95 / 2.07 |
| validate_smith_juliet | small(<1KiB) | 903 | 1186 | 3.31 / 3.42 | 2.20 / 2.36 | 1.94 / 2.02 |
| validate_smith_kilo | small(<1KiB) | 571 | 854 | 3.22 / 3.49 | 2.18 / 2.51 | 1.98 / 2.24 |
| validate_smith_lima | medium(1-8KiB) | 1158 | 1441 | 3.33 / 3.38 | 2.18 / 2.27 | 1.96 / 2.02 |
| add42 | small(<1KiB) | 80 | 365 | 3.26 / 3.38 | 2.20 / 2.30 | 2.02 / 2.06 |
| fib | small(<1KiB) | 141 | 494 | 3.37 / 3.50 | 2.28 / 2.32 | 2.05 / 2.11 |
| fib_slow | small(<1KiB) | 125 | 461 | 3.36 / 3.54 | 2.27 / 2.57 | 2.00 / 2.16 |
| import_side_effect | small(<1KiB) | 86 | 377 | 3.24 / 3.36 | 2.25 / 2.33 | 2.02 / 2.14 |
| print42 | medium(1-8KiB) | 7192 | 13276 | 13.90 / 14.10 | 4.00 / 4.16 | 2.49 / 2.63 |
| print_str | medium(1-8KiB) | 1693 | 3564 | 6.16 / 6.21 | 2.69 / 2.76 | 2.19 / 2.27 |
| large_1mib | large(>8KiB) | 1070954 | 1113032 | 411.55 / 416.68 | 239.63 / 249.40 | 63.55 / 64.58 |

**Overall (p50 of per-module p50):** instrument 3.36 ms, verify 2.28 ms, bound 2.05 ms over 26 modules

| bucket | modules | instrument p50 | verify p50 | bound p50 |
| --- | --- | --- | --- | --- |
| large(>8KiB) | 1 | 411.55 ms | 239.63 ms | 63.55 ms |
| medium(1-8KiB) | 4 | 3.52 ms | 2.38 ms | 2.11 ms |
| small(<1KiB) | 21 | 3.33 ms | 2.27 ms | 2.04 ms |

**Peak RSS** on largest module `large_1mib.wasm` (1070954 B):

- instrument: 78272 KiB
- verify: 124736 KiB
- bound: 57712 KiB

**Long-run stability** on the same module: 40 consecutive instrument runs, first-quarter p50 412.81 ms, last-quarter p50 412.02 ms, drift -0.2%

## 运行时开销（V8，Phase 3）

```
runtime overhead (V8, 1000000 calls, each doing 10 i32.add):
  original: 6.1 ms
  metered:  16.5 ms
  ratio:    2.69x
```
