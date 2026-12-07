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
| coverage_control | small(<1KiB) | 259 | 775 | 4.16 / 4.42 | 2.59 / 2.74 | 2.36 / 2.43 |
| coverage_memory | small(<1KiB) | 260 | 562 | 3.70 / 3.87 | 2.59 / 2.73 | 2.25 / 2.34 |
| coverage_numeric | medium(1-8KiB) | 1197 | 1491 | 3.98 / 4.14 | 2.71 / 2.85 | 2.30 / 2.39 |
| coverage_table | small(<1KiB) | 148 | 447 | 3.70 / 3.78 | 2.52 / 2.59 | 2.31 / 2.45 |
| global_counter | small(<1KiB) | 68 | 356 | 3.52 / 3.67 | 2.40 / 2.51 | 2.18 / 2.29 |
| memory_hello | small(<1KiB) | 60 | 351 | 3.52 / 3.78 | 2.38 / 2.48 | 2.24 / 2.29 |
| simple_add | small(<1KiB) | 56 | 347 | 3.61 / 3.77 | 2.44 / 2.60 | 2.24 / 2.48 |
| validate_smith_alpha | small(<1KiB) | 154 | 428 | 3.57 / 3.67 | 2.38 / 2.50 | 2.19 / 2.37 |
| validate_smith_bravo | small(<1KiB) | 169 | 447 | 3.48 / 3.59 | 2.36 / 2.65 | 2.08 / 2.36 |
| validate_smith_charlie | small(<1KiB) | 283 | 605 | 3.64 / 3.78 | 2.50 / 2.56 | 2.25 / 2.32 |
| validate_smith_delta | small(<1KiB) | 323 | 603 | 3.48 / 3.71 | 2.28 / 2.50 | 2.11 / 2.15 |
| validate_smith_echo | small(<1KiB) | 166 | 449 | 3.49 / 3.67 | 2.31 / 2.39 | 2.11 / 2.25 |
| validate_smith_foxtrot | small(<1KiB) | 463 | 743 | 3.62 / 3.70 | 2.41 / 2.49 | 2.17 / 2.23 |
| validate_smith_golf | small(<1KiB) | 516 | 796 | 3.52 / 3.61 | 2.37 / 2.47 | 2.14 / 2.21 |
| validate_smith_hotel | small(<1KiB) | 649 | 933 | 3.62 / 3.72 | 2.39 / 2.66 | 2.13 / 2.53 |
| validate_smith_india | small(<1KiB) | 685 | 965 | 3.58 / 3.67 | 2.35 / 2.49 | 2.15 / 2.25 |
| validate_smith_juliet | small(<1KiB) | 903 | 1186 | 3.62 / 3.76 | 2.33 / 2.45 | 2.12 / 2.16 |
| validate_smith_kilo | small(<1KiB) | 571 | 854 | 3.57 / 3.72 | 2.38 / 2.48 | 2.08 / 2.26 |
| validate_smith_lima | medium(1-8KiB) | 1158 | 1441 | 3.65 / 3.80 | 2.44 / 2.56 | 2.17 / 2.30 |
| add42 | small(<1KiB) | 80 | 365 | 3.65 / 3.73 | 2.45 / 2.55 | 2.25 / 2.35 |
| fib | small(<1KiB) | 141 | 494 | 3.69 / 3.89 | 2.45 / 2.63 | 2.23 / 2.49 |
| fib_slow | small(<1KiB) | 125 | 461 | 3.72 / 4.06 | 2.44 / 2.61 | 2.25 / 2.30 |
| import_side_effect | small(<1KiB) | 86 | 377 | 3.59 / 3.78 | 2.41 / 2.63 | 2.20 / 2.30 |
| print42 | medium(1-8KiB) | 7192 | 13276 | 15.88 / 16.19 | 4.53 / 4.69 | 2.78 / 2.86 |
| print_str | medium(1-8KiB) | 1693 | 3564 | 6.90 / 7.00 | 2.98 / 3.07 | 2.43 / 2.48 |
| large_1mib | large(>8KiB) | 1070954 | 1113032 | 471.45 / 500.25 | 272.76 / 406.93 | 72.61 / 145.35 |

**Overall (p50 of per-module p50):** instrument 3.62 ms, verify 2.44 ms, bound 2.23 ms over 26 modules

| bucket | modules | instrument p50 | verify p50 | bound p50 |
| --- | --- | --- | --- | --- |
| large(>8KiB) | 1 | 471.45 ms | 272.76 ms | 72.61 ms |
| medium(1-8KiB) | 4 | 3.98 ms | 2.71 ms | 2.30 ms |
| small(<1KiB) | 21 | 3.61 ms | 2.40 ms | 2.19 ms |

**Peak RSS** on largest module `large_1mib.wasm` (1070954 B):

- instrument: 78192 KiB
- verify: 124688 KiB
- bound: 57680 KiB

**Long-run stability** on the same module: 40 consecutive instrument runs, first-quarter p50 688.30 ms, last-quarter p50 598.75 ms, drift -13.0%

## 运行时开销（V8，Phase 3）

```
runtime overhead (V8, 1000000 calls, each doing 10 i32.add):
  original: 6.7 ms
  metered:  18.4 ms
  ratio:    2.74x
```
