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
| coverage_control | small(<1KiB) | 259 | 775 | 5.91 / 6.98 | 4.18 / 4.38 | 3.61 / 4.14 |
| coverage_memory | small(<1KiB) | 260 | 562 | 5.14 / 5.87 | 3.65 / 4.04 | 3.18 / 3.53 |
| coverage_numeric | medium(1-8KiB) | 1197 | 1491 | 5.05 / 5.63 | 3.48 / 3.76 | 3.00 / 3.15 |
| coverage_table | small(<1KiB) | 148 | 447 | 4.65 / 4.69 | 3.13 / 3.30 | 2.89 / 3.12 |
| global_counter | small(<1KiB) | 68 | 356 | 4.25 / 4.45 | 2.94 / 3.20 | 2.67 / 2.99 |
| memory_hello | small(<1KiB) | 60 | 351 | 4.30 / 4.51 | 3.00 / 3.20 | 2.73 / 2.94 |
| simple_add | small(<1KiB) | 56 | 347 | 4.03 / 4.21 | 2.77 / 2.95 | 2.54 / 2.72 |
| validate_smith_alpha | small(<1KiB) | 154 | 428 | 3.84 / 3.92 | 2.61 / 2.69 | 2.38 / 2.41 |
| validate_smith_bravo | small(<1KiB) | 169 | 447 | 3.52 / 3.67 | 2.38 / 2.45 | 2.16 / 2.22 |
| validate_smith_charlie | small(<1KiB) | 283 | 605 | 3.75 / 3.83 | 2.52 / 2.59 | 2.29 / 2.45 |
| validate_smith_delta | small(<1KiB) | 323 | 603 | 3.52 / 3.72 | 2.39 / 2.50 | 2.12 / 2.17 |
| validate_smith_echo | small(<1KiB) | 166 | 449 | 3.49 / 19.29 | 2.37 / 2.70 | 2.07 / 2.35 |
| validate_smith_foxtrot | small(<1KiB) | 463 | 743 | 3.48 / 3.55 | 2.35 / 2.50 | 2.09 / 2.12 |
| validate_smith_golf | small(<1KiB) | 516 | 796 | 3.47 / 3.59 | 2.36 / 2.41 | 2.11 / 2.28 |
| validate_smith_hotel | small(<1KiB) | 649 | 933 | 3.45 / 3.56 | 2.34 / 2.45 | 2.06 / 2.10 |
| validate_smith_india | small(<1KiB) | 685 | 965 | 3.50 / 3.71 | 2.36 / 2.49 | 2.10 / 2.20 |
| validate_smith_juliet | small(<1KiB) | 903 | 1186 | 3.60 / 3.65 | 2.39 / 2.42 | 2.14 / 2.27 |
| validate_smith_kilo | small(<1KiB) | 571 | 854 | 3.50 / 3.61 | 2.35 / 2.52 | 2.11 / 2.30 |
| validate_smith_lima | medium(1-8KiB) | 1158 | 1441 | 3.53 / 3.63 | 2.37 / 2.50 | 2.09 / 2.12 |
| add42 | small(<1KiB) | 80 | 365 | 3.59 / 3.77 | 2.38 / 2.79 | 2.22 / 2.43 |
| fib | small(<1KiB) | 141 | 494 | 3.50 / 3.59 | 2.36 / 2.40 | 2.13 / 2.30 |
| fib_slow | small(<1KiB) | 125 | 461 | 3.55 / 3.61 | 2.36 / 2.48 | 2.14 / 2.28 |
| import_side_effect | small(<1KiB) | 86 | 377 | 3.44 / 3.50 | 2.34 / 2.49 | 2.13 / 2.24 |
| print42 | medium(1-8KiB) | 7192 | 13276 | 14.85 / 15.00 | 4.24 / 4.38 | 2.57 / 2.65 |
| print_str | medium(1-8KiB) | 1693 | 3564 | 6.44 / 6.65 | 2.80 / 2.83 | 2.28 / 2.35 |
| large_1mib | large(>8KiB) | 1070954 | 1113032 | 462.43 / 642.97 | 266.23 / 368.88 | 70.64 / 94.90 |

**Overall (p50 of per-module p50):** instrument 3.60 ms, verify 2.39 ms, bound 2.22 ms over 26 modules

| bucket | modules | instrument p50 | verify p50 | bound p50 |
| --- | --- | --- | --- | --- |
| large(>8KiB) | 1 | 462.43 ms | 266.23 ms | 70.64 ms |
| medium(1-8KiB) | 4 | 5.05 ms | 2.80 ms | 2.28 ms |
| small(<1KiB) | 21 | 3.55 ms | 2.38 ms | 2.14 ms |

**Peak RSS** on largest module `large_1mib.wasm` (1070954 B):

- instrument: 78256 KiB
- verify: 124800 KiB
- bound: 57728 KiB

**Long-run stability** on the same module: 40 consecutive instrument runs, first-quarter p50 460.36 ms, last-quarter p50 465.25 ms, drift +1.1%

## 运行时开销（V8，Phase 3）

```
runtime overhead (V8, 1000000 calls, each doing 10 i32.add):
  original: 6.5 ms
  metered:  18.6 ms
  ratio:    2.84x
```
