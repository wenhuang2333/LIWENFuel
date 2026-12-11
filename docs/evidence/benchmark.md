## 环境

```
os:   Darwin 25.5.0 arm64
cpu:  Apple M5
moon: moon 0.1.20261207 (454d7df 2026-12-07)
bin:  _build/native/debug/build/cmd/liwenfuel/liwenfuel.exe (debug target, native)
samples: 9 per stage, p50/p95
```

| module | bucket | in(B) | out(B) | instrument p50/p95 | verify p50/p95 | bound p50/p95 |
| --- | --- | --- | --- | --- | --- | --- |
| coverage_control | small(<1KiB) | 259 | 775 | 3.99 / 4.31 | 2.62 / 2.77 | 2.30 / 2.51 |
| coverage_memory | small(<1KiB) | 260 | 562 | 3.64 / 6.62 | 2.57 / 3.81 | 2.31 / 3.15 |
| coverage_numeric | medium(1-8KiB) | 1197 | 1491 | 3.79 / 4.46 | 2.66 / 2.96 | 2.32 / 2.63 |
| coverage_table | small(<1KiB) | 148 | 447 | 3.48 / 3.59 | 2.38 / 2.44 | 2.17 / 2.27 |
| global_counter | small(<1KiB) | 68 | 356 | 3.41 / 3.61 | 2.40 / 2.50 | 2.20 / 2.29 |
| memory_hello | small(<1KiB) | 60 | 351 | 3.51 / 4.18 | 2.50 / 2.63 | 2.24 / 2.48 |
| simple_add | small(<1KiB) | 56 | 347 | 3.92 / 5.20 | 2.97 / 6.63 | 2.71 / 4.34 |
| validate_smith_alpha | small(<1KiB) | 154 | 428 | 3.71 / 4.29 | 2.84 / 3.55 | 2.32 / 3.80 |
| validate_smith_bravo | small(<1KiB) | 169 | 447 | 3.33 / 4.68 | 2.37 / 4.43 | 2.05 / 2.76 |
| validate_smith_charlie | small(<1KiB) | 283 | 605 | 3.42 / 3.53 | 2.33 / 2.74 | 2.19 / 2.70 |
| validate_smith_delta | small(<1KiB) | 323 | 603 | 3.33 / 3.48 | 2.26 / 3.26 | 2.02 / 2.76 |
| validate_smith_echo | small(<1KiB) | 166 | 449 | 3.30 / 3.66 | 2.32 / 3.27 | 2.09 / 2.98 |
| validate_smith_foxtrot | small(<1KiB) | 463 | 743 | 3.29 / 3.43 | 2.22 / 2.49 | 2.00 / 2.12 |
| validate_smith_golf | small(<1KiB) | 516 | 796 | 3.31 / 3.55 | 2.22 / 2.33 | 2.03 / 2.08 |
| validate_smith_hotel | small(<1KiB) | 649 | 933 | 3.82 / 21.58 | 2.54 / 50.93 | 2.48 / 51.51 |
| validate_smith_india | small(<1KiB) | 685 | 965 | 3.46 / 3.60 | 2.34 / 2.46 | 2.06 / 2.26 |
| validate_smith_juliet | small(<1KiB) | 903 | 1186 | 3.38 / 3.52 | 2.28 / 2.42 | 2.03 / 2.24 |
| validate_smith_kilo | small(<1KiB) | 571 | 854 | 3.30 / 3.54 | 2.22 / 2.33 | 1.97 / 2.15 |
| validate_smith_lima | medium(1-8KiB) | 1158 | 1441 | 3.41 / 3.46 | 2.26 / 2.40 | 1.99 / 2.06 |
| add42 | small(<1KiB) | 80 | 365 | 3.35 / 3.58 | 2.31 / 2.41 | 2.15 / 2.19 |
| fib | small(<1KiB) | 141 | 494 | 3.39 / 3.44 | 2.33 / 2.40 | 2.07 / 2.22 |
| fib_slow | small(<1KiB) | 125 | 461 | 3.39 / 3.44 | 2.32 / 2.40 | 2.05 / 2.11 |
| import_side_effect | small(<1KiB) | 86 | 377 | 3.40 / 3.48 | 2.31 / 2.41 | 2.06 / 2.24 |
| print42 | medium(1-8KiB) | 7192 | 13276 | 14.16 / 14.52 | 4.05 / 4.31 | 2.53 / 2.62 |
| print_str | medium(1-8KiB) | 1693 | 3564 | 6.23 / 6.44 | 2.72 / 2.82 | 2.24 / 2.59 |
| large_1mib | large(>8KiB) | 1070954 | 1113032 | 415.03 / 421.81 | 243.20 / 265.06 | 64.57 / 65.52 |

**Overall (p50 of per-module p50):** instrument 3.42 ms, verify 2.37 ms, bound 2.17 ms over 26 modules

| bucket | modules | instrument p50 | verify p50 | bound p50 |
| --- | --- | --- | --- | --- |
| large(>8KiB) | 1 | 415.03 ms | 243.20 ms | 64.57 ms |
| medium(1-8KiB) | 4 | 3.79 ms | 2.66 ms | 2.24 ms |
| small(<1KiB) | 21 | 3.40 ms | 2.33 ms | 2.09 ms |

**Peak RSS** on largest module `large_1mib.wasm` (1070954 B):

- instrument: 78384 KiB
- verify: 124848 KiB
- bound: 57808 KiB

**Long-run stability** on the same module: 40 consecutive instrument runs, first-quarter p50 415.33 ms, last-quarter p50 417.90 ms, drift +0.6%

## 运行时开销（V8，Phase 3）

```
runtime overhead (V8, 1000000 calls, each doing 10 i32.add):
  original: 6.6 ms
  metered:  17.4 ms
  ratio:    2.64x
```
