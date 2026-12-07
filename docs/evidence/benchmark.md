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
| coverage_control | small(<1KiB) | 259 | 775 | 4.71 / 5.04 | 2.93 / 3.04 | 2.61 / 2.81 |
| coverage_memory | small(<1KiB) | 260 | 562 | 4.16 / 4.48 | 2.86 / 3.03 | 2.57 / 2.92 |
| coverage_numeric | medium(1-8KiB) | 1197 | 1491 | 4.63 / 5.21 | 3.09 / 3.30 | 2.63 / 2.70 |
| coverage_table | small(<1KiB) | 148 | 447 | 4.24 / 4.32 | 2.86 / 2.91 | 2.58 / 2.75 |
| global_counter | small(<1KiB) | 68 | 356 | 4.20 / 4.40 | 2.81 / 3.20 | 2.59 / 2.64 |
| memory_hello | small(<1KiB) | 60 | 351 | 4.19 / 4.39 | 2.74 / 2.83 | 2.48 / 2.75 |
| simple_add | small(<1KiB) | 56 | 347 | 4.24 / 4.59 | 2.82 / 2.98 | 2.55 / 2.70 |
| validate_smith_alpha | small(<1KiB) | 154 | 428 | 4.20 / 4.40 | 2.78 / 2.91 | 2.51 / 2.65 |
| validate_smith_bravo | small(<1KiB) | 169 | 447 | 4.02 / 4.27 | 2.73 / 2.87 | 2.39 / 2.50 |
| validate_smith_charlie | small(<1KiB) | 283 | 605 | 4.41 / 4.64 | 2.82 / 3.04 | 2.54 / 2.73 |
| validate_smith_delta | small(<1KiB) | 323 | 603 | 4.07 / 4.30 | 2.74 / 2.93 | 2.45 / 2.51 |
| validate_smith_echo | small(<1KiB) | 166 | 449 | 4.01 / 4.25 | 2.72 / 2.81 | 2.44 / 2.58 |
| validate_smith_foxtrot | small(<1KiB) | 463 | 743 | 4.14 / 4.31 | 2.70 / 2.90 | 2.48 / 2.61 |
| validate_smith_golf | small(<1KiB) | 516 | 796 | 4.18 / 4.63 | 2.73 / 3.27 | 2.46 / 2.66 |
| validate_smith_hotel | small(<1KiB) | 649 | 933 | 4.20 / 4.41 | 2.73 / 2.90 | 2.34 / 2.57 |
| validate_smith_india | small(<1KiB) | 685 | 965 | 4.17 / 4.38 | 2.76 / 2.80 | 2.39 / 2.48 |
| validate_smith_juliet | small(<1KiB) | 903 | 1186 | 4.19 / 4.45 | 2.75 / 2.85 | 2.44 / 2.53 |
| validate_smith_kilo | small(<1KiB) | 571 | 854 | 4.15 / 4.33 | 2.71 / 2.80 | 2.40 / 2.48 |
| validate_smith_lima | medium(1-8KiB) | 1158 | 1441 | 4.17 / 4.72 | 2.69 / 2.98 | 2.44 / 2.73 |
| add42 | small(<1KiB) | 80 | 365 | 4.25 / 4.43 | 2.76 / 2.89 | 2.59 / 2.78 |
| fib | small(<1KiB) | 141 | 494 | 4.34 / 5.07 | 2.87 / 3.09 | 2.62 / 2.71 |
| fib_slow | small(<1KiB) | 125 | 461 | 4.37 / 4.60 | 2.82 / 3.08 | 2.58 / 2.66 |
| import_side_effect | small(<1KiB) | 86 | 377 | 4.13 / 4.20 | 2.76 / 2.87 | 2.52 / 2.67 |
| print42 | medium(1-8KiB) | 7192 | 13276 | 18.40 / 18.69 | 5.19 / 5.68 | 3.13 / 3.36 |
| print_str | medium(1-8KiB) | 1693 | 3564 | 8.06 / 8.16 | 3.43 / 3.48 | 2.75 / 2.83 |
| large_1mib | large(>8KiB) | 1070954 | 1113032 | 554.08 / 619.20 | 317.32 / 352.48 | 84.92 / 108.59 |

**Overall (p50 of per-module p50):** instrument 4.20 ms, verify 2.78 ms, bound 2.54 ms over 26 modules

| bucket | modules | instrument p50 | verify p50 | bound p50 |
| --- | --- | --- | --- | --- |
| large(>8KiB) | 1 | 554.08 ms | 317.32 ms | 84.92 ms |
| medium(1-8KiB) | 4 | 4.63 ms | 3.09 ms | 2.63 ms |
| small(<1KiB) | 21 | 4.19 ms | 2.76 ms | 2.51 ms |

**Peak RSS** on largest module `large_1mib.wasm` (1070954 B):

- instrument: 78304 KiB
- verify: 124752 KiB
- bound: 57728 KiB

**Long-run stability** on the same module: 40 consecutive instrument runs, first-quarter p50 547.02 ms, last-quarter p50 541.99 ms, drift -0.9%

## 运行时开销（V8，Phase 3）

```
runtime overhead (V8, 1000000 calls, each doing 10 i32.add):
  original: 9.3 ms
  metered:  27.7 ms
  ratio:    2.98x
```
