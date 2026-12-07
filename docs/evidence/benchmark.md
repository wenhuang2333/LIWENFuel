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
| coverage_control | small(<1KiB) | 259 | 775 | 5.06 / 5.26 | 3.11 / 3.24 | 2.75 / 3.02 |
| coverage_memory | small(<1KiB) | 260 | 562 | 4.20 / 4.32 | 2.85 / 2.91 | 2.58 / 2.65 |
| coverage_numeric | medium(1-8KiB) | 1197 | 1491 | 4.48 / 4.60 | 3.04 / 3.22 | 2.61 / 2.66 |
| coverage_table | small(<1KiB) | 148 | 447 | 4.13 / 4.18 | 2.78 / 2.86 | 2.61 / 2.66 |
| global_counter | small(<1KiB) | 68 | 356 | 4.06 / 4.38 | 2.89 / 3.58 | 2.57 / 2.97 |
| memory_hello | small(<1KiB) | 60 | 351 | 4.11 / 4.74 | 2.83 / 3.24 | 2.66 / 3.23 |
| simple_add | small(<1KiB) | 56 | 347 | 4.20 / 4.30 | 2.80 / 3.10 | 2.60 / 2.66 |
| validate_smith_alpha | small(<1KiB) | 154 | 428 | 3.96 / 4.11 | 2.65 / 2.78 | 2.41 / 2.52 |
| validate_smith_bravo | small(<1KiB) | 169 | 447 | 3.85 / 4.08 | 2.58 / 2.87 | 2.42 / 2.62 |
| validate_smith_charlie | small(<1KiB) | 283 | 605 | 3.98 / 5.07 | 2.67 / 2.81 | 2.46 / 2.63 |
| validate_smith_delta | small(<1KiB) | 323 | 603 | 3.78 / 4.03 | 2.55 / 2.59 | 2.29 / 2.32 |
| validate_smith_echo | small(<1KiB) | 166 | 449 | 3.76 / 4.08 | 2.52 / 2.74 | 2.32 / 2.42 |
| validate_smith_foxtrot | small(<1KiB) | 463 | 743 | 3.85 / 3.94 | 2.57 / 2.70 | 2.32 / 2.58 |
| validate_smith_golf | small(<1KiB) | 516 | 796 | 3.88 / 3.94 | 2.55 / 2.64 | 2.28 / 2.45 |
| validate_smith_hotel | small(<1KiB) | 649 | 933 | 3.87 / 3.95 | 2.54 / 2.73 | 2.30 / 2.58 |
| validate_smith_india | small(<1KiB) | 685 | 965 | 3.89 / 3.97 | 2.63 / 2.66 | 2.30 / 2.43 |
| validate_smith_juliet | small(<1KiB) | 903 | 1186 | 3.91 / 4.19 | 2.57 / 2.78 | 2.33 / 2.43 |
| validate_smith_kilo | small(<1KiB) | 571 | 854 | 3.87 / 3.93 | 2.56 / 2.71 | 2.31 / 2.35 |
| validate_smith_lima | medium(1-8KiB) | 1158 | 1441 | 3.95 / 4.25 | 2.58 / 2.90 | 2.34 / 2.53 |
| add42 | small(<1KiB) | 80 | 365 | 3.89 / 4.07 | 2.68 / 2.83 | 2.43 / 2.62 |
| fib | small(<1KiB) | 141 | 494 | 4.00 / 4.12 | 2.64 / 2.78 | 2.43 / 2.67 |
| fib_slow | small(<1KiB) | 125 | 461 | 4.06 / 4.19 | 2.66 / 2.76 | 2.42 / 2.52 |
| import_side_effect | small(<1KiB) | 86 | 377 | 3.90 / 4.15 | 2.67 / 3.17 | 2.41 / 2.48 |
| print42 | medium(1-8KiB) | 7192 | 13276 | 17.35 / 18.22 | 5.15 / 5.52 | 3.14 / 3.27 |
| print_str | medium(1-8KiB) | 1693 | 3564 | 7.43 / 7.60 | 3.20 / 3.38 | 2.56 / 2.62 |
| large_1mib | large(>8KiB) | 1070954 | 1113032 | 521.92 / 591.38 | 302.39 / 327.79 | 80.83 / 97.00 |

**Overall (p50 of per-module p50):** instrument 3.98 ms, verify 2.67 ms, bound 2.43 ms over 26 modules

| bucket | modules | instrument p50 | verify p50 | bound p50 |
| --- | --- | --- | --- | --- |
| large(>8KiB) | 1 | 521.92 ms | 302.39 ms | 80.83 ms |
| medium(1-8KiB) | 4 | 4.48 ms | 3.04 ms | 2.56 ms |
| small(<1KiB) | 21 | 3.91 ms | 2.65 ms | 2.42 ms |

**Peak RSS** on largest module `large_1mib.wasm` (1070954 B):

- instrument: 78288 KiB
- verify: 124752 KiB
- bound: 57712 KiB

**Long-run stability** on the same module: 40 consecutive instrument runs, first-quarter p50 514.18 ms, last-quarter p50 518.96 ms, drift +0.9%

## 运行时开销（V8，Phase 3）

```
runtime overhead (V8, 1000000 calls, each doing 10 i32.add):
  original: 8.0 ms
  metered:  21.2 ms
  ratio:    2.64x
```
