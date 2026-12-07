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
| coverage_control | small(<1KiB) | 259 | 775 | 4.17 / 4.46 | 2.63 / 2.77 | 2.34 / 2.38 |
| coverage_memory | small(<1KiB) | 260 | 562 | 3.73 / 3.92 | 2.55 / 2.81 | 2.30 / 2.42 |
| coverage_numeric | medium(1-8KiB) | 1197 | 1491 | 3.99 / 4.10 | 2.72 / 2.83 | 2.33 / 2.39 |
| coverage_table | small(<1KiB) | 148 | 447 | 3.73 / 3.80 | 2.50 / 2.64 | 2.31 / 2.39 |
| global_counter | small(<1KiB) | 68 | 356 | 3.61 / 3.67 | 2.49 / 2.60 | 2.26 / 2.41 |
| memory_hello | small(<1KiB) | 60 | 351 | 3.61 / 3.70 | 2.51 / 2.60 | 2.25 / 2.49 |
| simple_add | small(<1KiB) | 56 | 347 | 3.62 / 3.73 | 2.40 / 2.47 | 2.25 / 2.33 |
| validate_smith_alpha | small(<1KiB) | 154 | 428 | 3.57 / 3.73 | 2.45 / 2.52 | 2.25 / 2.37 |
| validate_smith_bravo | small(<1KiB) | 169 | 447 | 3.57 / 3.73 | 2.40 / 2.50 | 2.18 / 2.42 |
| validate_smith_charlie | small(<1KiB) | 283 | 605 | 3.65 / 3.75 | 2.52 / 2.64 | 2.29 / 2.33 |
| validate_smith_delta | small(<1KiB) | 323 | 603 | 3.59 / 3.73 | 2.41 / 2.46 | 2.17 / 2.21 |
| validate_smith_echo | small(<1KiB) | 166 | 449 | 3.55 / 3.70 | 2.38 / 2.48 | 2.18 / 2.28 |
| validate_smith_foxtrot | small(<1KiB) | 463 | 743 | 3.54 / 3.62 | 2.34 / 2.50 | 2.19 / 2.23 |
| validate_smith_golf | small(<1KiB) | 516 | 796 | 3.61 / 3.70 | 2.37 / 2.44 | 2.15 / 2.23 |
| validate_smith_hotel | small(<1KiB) | 649 | 933 | 3.57 / 3.75 | 2.36 / 2.53 | 2.12 / 2.19 |
| validate_smith_india | small(<1KiB) | 685 | 965 | 3.64 / 3.92 | 2.43 / 2.47 | 2.23 / 2.48 |
| validate_smith_juliet | small(<1KiB) | 903 | 1186 | 3.61 / 3.89 | 2.43 / 2.62 | 2.12 / 2.23 |
| validate_smith_kilo | small(<1KiB) | 571 | 854 | 3.61 / 3.75 | 2.42 / 2.47 | 2.16 / 2.24 |
| validate_smith_lima | medium(1-8KiB) | 1158 | 1441 | 3.68 / 3.76 | 2.43 / 2.51 | 2.17 / 2.23 |
| add42 | small(<1KiB) | 80 | 365 | 3.62 / 3.70 | 2.43 / 2.54 | 2.25 / 2.33 |
| fib | small(<1KiB) | 141 | 494 | 3.78 / 4.03 | 2.49 / 2.69 | 2.29 / 2.49 |
| fib_slow | small(<1KiB) | 125 | 461 | 3.85 / 3.97 | 2.47 / 2.71 | 2.24 / 2.29 |
| import_side_effect | small(<1KiB) | 86 | 377 | 3.63 / 3.82 | 2.47 / 2.51 | 2.25 / 2.32 |
| print42 | medium(1-8KiB) | 7192 | 13276 | 16.00 / 16.26 | 4.54 / 4.67 | 2.75 / 2.95 |
| print_str | medium(1-8KiB) | 1693 | 3564 | 6.94 / 7.22 | 3.01 / 3.27 | 2.45 / 2.56 |
| large_1mib | large(>8KiB) | 1070954 | 1113032 | 476.08 / 538.48 | 276.32 / 289.85 | 74.29 / 76.59 |

**Overall (p50 of per-module p50):** instrument 3.63 ms, verify 2.47 ms, bound 2.25 ms over 26 modules

| bucket | modules | instrument p50 | verify p50 | bound p50 |
| --- | --- | --- | --- | --- |
| large(>8KiB) | 1 | 476.08 ms | 276.32 ms | 74.29 ms |
| medium(1-8KiB) | 4 | 3.99 ms | 2.72 ms | 2.33 ms |
| small(<1KiB) | 21 | 3.61 ms | 2.43 ms | 2.25 ms |

**Peak RSS** on largest module `large_1mib.wasm` (1070954 B):

- instrument: 78240 KiB
- verify: 124720 KiB
- bound: 57680 KiB

**Long-run stability** on the same module: 40 consecutive instrument runs, first-quarter p50 474.57 ms, last-quarter p50 473.08 ms, drift -0.3%

## 运行时开销（V8，Phase 3）

```
runtime overhead (V8, 1000000 calls, each doing 10 i32.add):
  original: 7.2 ms
  metered:  18.6 ms
  ratio:    2.60x
```
