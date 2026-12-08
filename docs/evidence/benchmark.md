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
| coverage_control | small(<1KiB) | 259 | 775 | 4.56 / 5.10 | 3.05 / 3.18 | 2.61 / 2.71 |
| coverage_memory | small(<1KiB) | 260 | 562 | 4.31 / 4.61 | 3.10 / 3.38 | 2.61 / 3.25 |
| coverage_numeric | medium(1-8KiB) | 1197 | 1491 | 4.45 / 4.78 | 3.06 / 3.36 | 2.71 / 2.79 |
| coverage_table | small(<1KiB) | 148 | 447 | 3.95 / 4.10 | 2.72 / 2.84 | 2.52 / 2.61 |
| global_counter | small(<1KiB) | 68 | 356 | 3.98 / 4.16 | 2.75 / 2.93 | 2.47 / 2.55 |
| memory_hello | small(<1KiB) | 60 | 351 | 3.89 / 4.13 | 2.70 / 3.02 | 2.40 / 3.40 |
| simple_add | small(<1KiB) | 56 | 347 | 3.89 / 4.02 | 2.62 / 2.87 | 2.40 / 2.46 |
| validate_smith_alpha | small(<1KiB) | 154 | 428 | 3.84 / 4.05 | 2.69 / 3.01 | 2.36 / 2.90 |
| validate_smith_bravo | small(<1KiB) | 169 | 447 | 3.91 / 4.40 | 2.57 / 3.19 | 2.32 / 2.56 |
| validate_smith_charlie | small(<1KiB) | 283 | 605 | 3.99 / 4.14 | 2.64 / 2.77 | 2.41 / 2.58 |
| validate_smith_delta | small(<1KiB) | 323 | 603 | 3.78 / 3.89 | 2.54 / 2.69 | 2.33 / 2.39 |
| validate_smith_echo | small(<1KiB) | 166 | 449 | 3.72 / 3.90 | 2.48 / 2.67 | 2.26 / 2.35 |
| validate_smith_foxtrot | small(<1KiB) | 463 | 743 | 3.78 / 3.98 | 2.52 / 2.63 | 2.25 / 2.45 |
| validate_smith_golf | small(<1KiB) | 516 | 796 | 3.73 / 3.89 | 2.52 / 2.69 | 2.30 / 2.43 |
| validate_smith_hotel | small(<1KiB) | 649 | 933 | 3.83 / 3.91 | 2.60 / 2.80 | 2.23 / 2.46 |
| validate_smith_india | small(<1KiB) | 685 | 965 | 4.29 / 4.93 | 2.98 / 3.42 | 2.53 / 2.78 |
| validate_smith_juliet | small(<1KiB) | 903 | 1186 | 3.74 / 3.90 | 2.58 / 2.70 | 2.27 / 2.41 |
| validate_smith_kilo | small(<1KiB) | 571 | 854 | 3.86 / 4.07 | 2.57 / 2.64 | 2.27 / 2.39 |
| validate_smith_lima | medium(1-8KiB) | 1158 | 1441 | 3.81 / 3.97 | 2.57 / 2.69 | 2.27 / 2.41 |
| add42 | small(<1KiB) | 80 | 365 | 3.83 / 3.99 | 2.60 / 2.82 | 2.34 / 2.51 |
| fib | small(<1KiB) | 141 | 494 | 3.98 / 4.19 | 2.67 / 2.80 | 2.41 / 2.51 |
| fib_slow | small(<1KiB) | 125 | 461 | 4.00 / 4.64 | 2.67 / 3.05 | 2.47 / 2.57 |
| import_side_effect | small(<1KiB) | 86 | 377 | 3.86 / 4.01 | 2.64 / 2.86 | 2.40 / 2.55 |
| print42 | medium(1-8KiB) | 7192 | 13276 | 16.54 / 17.00 | 4.91 / 5.85 | 3.00 / 3.31 |
| print_str | medium(1-8KiB) | 1693 | 3564 | 7.16 / 7.39 | 3.18 / 3.36 | 2.55 / 2.75 |
| large_1mib | large(>8KiB) | 1070954 | 1113032 | 476.92 / 485.22 | 278.76 / 299.93 | 73.00 / 76.46 |

**Overall (p50 of per-module p50):** instrument 3.91 ms, verify 2.67 ms, bound 2.40 ms over 26 modules

| bucket | modules | instrument p50 | verify p50 | bound p50 |
| --- | --- | --- | --- | --- |
| large(>8KiB) | 1 | 476.92 ms | 278.76 ms | 73.00 ms |
| medium(1-8KiB) | 4 | 4.45 ms | 3.06 ms | 2.55 ms |
| small(<1KiB) | 21 | 3.89 ms | 2.64 ms | 2.40 ms |

**Peak RSS** on largest module `large_1mib.wasm` (1070954 B):

- instrument: 78256 KiB
- verify: 124752 KiB
- bound: 57712 KiB

**Long-run stability** on the same module: 40 consecutive instrument runs, first-quarter p50 501.09 ms, last-quarter p50 492.49 ms, drift -1.7%

## 运行时开销（V8，Phase 3）

```
runtime overhead (V8, 1000000 calls, each doing 10 i32.add):
  original: 7.0 ms
  metered:  18.9 ms
  ratio:    2.69x
```
