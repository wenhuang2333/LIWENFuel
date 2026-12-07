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
| coverage_control | small(<1KiB) | 259 | 775 | 4.01 / 4.17 | 2.45 / 2.62 | 2.18 / 2.31 |
| coverage_memory | small(<1KiB) | 260 | 562 | 3.61 / 3.89 | 2.43 / 2.55 | 2.19 / 2.59 |
| coverage_numeric | medium(1-8KiB) | 1197 | 1491 | 3.76 / 3.89 | 2.53 / 2.66 | 2.16 / 2.27 |
| coverage_table | small(<1KiB) | 148 | 447 | 3.47 / 3.54 | 2.42 / 2.45 | 2.16 / 2.34 |
| global_counter | small(<1KiB) | 68 | 356 | 3.45 / 3.56 | 2.36 / 2.43 | 2.15 / 2.23 |
| memory_hello | small(<1KiB) | 60 | 351 | 3.36 / 3.49 | 2.37 / 2.43 | 2.16 / 2.21 |
| simple_add | small(<1KiB) | 56 | 347 | 3.46 / 3.55 | 2.32 / 2.48 | 2.18 / 2.45 |
| validate_smith_alpha | small(<1KiB) | 154 | 428 | 3.50 / 3.58 | 2.34 / 2.57 | 2.19 / 2.41 |
| validate_smith_bravo | small(<1KiB) | 169 | 447 | 3.42 / 3.57 | 2.27 / 2.47 | 2.02 / 2.16 |
| validate_smith_charlie | small(<1KiB) | 283 | 605 | 3.56 / 3.74 | 2.40 / 2.69 | 2.15 / 2.37 |
| validate_smith_delta | small(<1KiB) | 323 | 603 | 3.43 / 3.55 | 2.28 / 2.32 | 2.06 / 2.13 |
| validate_smith_echo | small(<1KiB) | 166 | 449 | 3.41 / 3.52 | 2.29 / 2.38 | 2.08 / 2.15 |
| validate_smith_foxtrot | small(<1KiB) | 463 | 743 | 3.56 / 3.69 | 2.29 / 2.56 | 2.10 / 2.21 |
| validate_smith_golf | small(<1KiB) | 516 | 796 | 3.46 / 3.62 | 2.29 / 2.40 | 2.05 / 2.13 |
| validate_smith_hotel | small(<1KiB) | 649 | 933 | 3.48 / 3.57 | 2.29 / 2.49 | 2.09 / 2.21 |
| validate_smith_india | small(<1KiB) | 685 | 965 | 3.51 / 3.56 | 2.29 / 2.37 | 2.07 / 2.16 |
| validate_smith_juliet | small(<1KiB) | 903 | 1186 | 3.63 / 3.79 | 2.45 / 2.57 | 2.12 / 2.34 |
| validate_smith_kilo | small(<1KiB) | 571 | 854 | 3.53 / 3.76 | 2.38 / 2.40 | 2.10 / 2.15 |
| validate_smith_lima | medium(1-8KiB) | 1158 | 1441 | 3.65 / 3.66 | 2.40 / 2.57 | 2.08 / 2.17 |
| add42 | small(<1KiB) | 80 | 365 | 3.58 / 3.73 | 2.36 / 2.48 | 2.21 / 2.33 |
| fib | small(<1KiB) | 141 | 494 | 3.63 / 3.77 | 2.44 / 2.54 | 2.23 / 2.40 |
| fib_slow | small(<1KiB) | 125 | 461 | 3.69 / 3.93 | 2.38 / 2.59 | 2.21 / 2.42 |
| import_side_effect | small(<1KiB) | 86 | 377 | 3.55 / 3.73 | 2.40 / 2.60 | 2.20 / 2.34 |
| print42 | medium(1-8KiB) | 7192 | 13276 | 15.53 / 15.73 | 4.39 / 4.50 | 2.73 / 2.80 |
| print_str | medium(1-8KiB) | 1693 | 3564 | 6.74 / 6.80 | 2.89 / 2.97 | 2.29 / 2.37 |
| large_1mib | large(>8KiB) | 1070954 | 1113032 | 458.25 / 487.25 | 265.38 / 267.95 | 69.99 / 71.68 |

**Overall (p50 of per-module p50):** instrument 3.56 ms, verify 2.38 ms, bound 2.16 ms over 26 modules

| bucket | modules | instrument p50 | verify p50 | bound p50 |
| --- | --- | --- | --- | --- |
| large(>8KiB) | 1 | 458.25 ms | 265.38 ms | 69.99 ms |
| medium(1-8KiB) | 4 | 3.76 ms | 2.53 ms | 2.16 ms |
| small(<1KiB) | 21 | 3.51 ms | 2.36 ms | 2.15 ms |

**Peak RSS** on largest module `large_1mib.wasm` (1070954 B):

- instrument: 78272 KiB
- verify: 124736 KiB
- bound: 57712 KiB

**Long-run stability** on the same module: 40 consecutive instrument runs, first-quarter p50 458.57 ms, last-quarter p50 463.44 ms, drift +1.1%

## 运行时开销（V8，Phase 3）

```
runtime overhead (V8, 1000000 calls, each doing 10 i32.add):
  original: 6.8 ms
  metered:  18.0 ms
  ratio:    2.66x
```
