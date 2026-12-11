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
| coverage_control | small(<1KiB) | 259 | 775 | 3.89 / 4.30 | 2.42 / 2.54 | 2.17 / 2.30 |
| coverage_memory | small(<1KiB) | 260 | 562 | 3.69 / 3.87 | 2.66 / 3.03 | 2.36 / 2.56 |
| coverage_numeric | medium(1-8KiB) | 1197 | 1491 | 3.99 / 4.12 | 2.78 / 3.46 | 2.40 / 2.71 |
| coverage_table | small(<1KiB) | 148 | 447 | 3.68 / 4.09 | 2.72 / 2.89 | 2.39 / 2.77 |
| global_counter | small(<1KiB) | 68 | 356 | 3.76 / 4.24 | 2.72 / 3.16 | 2.40 / 2.80 |
| memory_hello | small(<1KiB) | 60 | 351 | 3.74 / 4.09 | 2.66 / 3.06 | 2.38 / 2.48 |
| simple_add | small(<1KiB) | 56 | 347 | 3.53 / 3.76 | 2.53 / 2.75 | 2.18 / 2.34 |
| validate_smith_alpha | small(<1KiB) | 154 | 428 | 3.55 / 3.80 | 2.44 / 2.76 | 2.28 / 2.47 |
| validate_smith_bravo | small(<1KiB) | 169 | 447 | 3.51 / 3.57 | 2.35 / 2.72 | 2.09 / 2.37 |
| validate_smith_charlie | small(<1KiB) | 283 | 605 | 3.49 / 3.59 | 2.35 / 2.44 | 2.11 / 2.18 |
| validate_smith_delta | small(<1KiB) | 323 | 603 | 3.36 / 3.50 | 2.27 / 2.32 | 2.02 / 2.13 |
| validate_smith_echo | small(<1KiB) | 166 | 449 | 3.40 / 3.54 | 2.23 / 2.34 | 2.05 / 2.48 |
| validate_smith_foxtrot | small(<1KiB) | 463 | 743 | 3.44 / 3.66 | 2.31 / 2.36 | 2.03 / 2.12 |
| validate_smith_golf | small(<1KiB) | 516 | 796 | 3.44 / 3.99 | 2.22 / 2.82 | 2.04 / 2.26 |
| validate_smith_hotel | small(<1KiB) | 649 | 933 | 3.96 / 4.58 | 2.92 / 3.18 | 2.46 / 2.97 |
| validate_smith_india | small(<1KiB) | 685 | 965 | 4.22 / 4.70 | 3.00 / 3.79 | 2.66 / 3.64 |
| validate_smith_juliet | small(<1KiB) | 903 | 1186 | 4.41 / 5.75 | 2.88 / 3.80 | 2.34 / 6.40 |
| validate_smith_kilo | small(<1KiB) | 571 | 854 | 3.65 / 5.41 | 2.50 / 2.85 | 2.22 / 2.38 |
| validate_smith_lima | medium(1-8KiB) | 1158 | 1441 | 3.64 / 6.49 | 2.74 / 4.31 | 2.50 / 5.11 |
| add42 | small(<1KiB) | 80 | 365 | 3.81 / 5.59 | 3.42 / 3.72 | 3.31 / 3.56 |
| fib | small(<1KiB) | 141 | 494 | 3.67 / 4.46 | 2.62 / 3.93 | 2.27 / 3.43 |
| fib_slow | small(<1KiB) | 125 | 461 | 4.90 / 10.96 | 3.91 / 6.19 | 2.73 / 15.14 |
| import_side_effect | small(<1KiB) | 86 | 377 | 4.52 / 22.04 | 3.05 / 8.36 | 2.58 / 7.90 |
| print42 | medium(1-8KiB) | 7192 | 13276 | 16.62 / 17.75 | 5.27 / 13.86 | 3.33 / 6.14 |
| print_str | medium(1-8KiB) | 1693 | 3564 | 7.24 / 8.62 | 3.77 / 5.03 | 2.74 / 4.51 |
| large_1mib | large(>8KiB) | 1070954 | 1113032 | 463.80 / 486.84 | 277.64 / 287.56 | 72.96 / 77.48 |

**Overall (p50 of per-module p50):** instrument 3.74 ms, verify 2.72 ms, bound 2.38 ms over 26 modules

| bucket | modules | instrument p50 | verify p50 | bound p50 |
| --- | --- | --- | --- | --- |
| large(>8KiB) | 1 | 463.80 ms | 277.64 ms | 72.96 ms |
| medium(1-8KiB) | 4 | 3.99 ms | 2.78 ms | 2.50 ms |
| small(<1KiB) | 21 | 3.68 ms | 2.62 ms | 2.28 ms |

**Peak RSS** on largest module `large_1mib.wasm` (1070954 B):

- instrument: 78384 KiB
- verify: 124880 KiB
- bound: 57776 KiB

**Long-run stability** on the same module: 40 consecutive instrument runs, first-quarter p50 464.15 ms, last-quarter p50 538.98 ms, drift +16.1%

## 运行时开销（V8，Phase 3）

```
runtime overhead (V8, 1000000 calls, each doing 10 i32.add):
  original: 6.9 ms
  metered:  22.2 ms
  ratio:    3.20x
```
