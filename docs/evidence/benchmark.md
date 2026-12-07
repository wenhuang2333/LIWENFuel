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
| coverage_control | small(<1KiB) | 259 | 775 | 5.25 / 5.66 | 3.28 / 3.47 | 2.90 / 3.14 |
| coverage_memory | small(<1KiB) | 260 | 562 | 4.76 / 4.96 | 3.14 / 3.31 | 2.90 / 3.07 |
| coverage_numeric | medium(1-8KiB) | 1197 | 1491 | 4.91 / 5.41 | 3.31 / 3.63 | 2.88 / 3.08 |
| coverage_table | small(<1KiB) | 148 | 447 | 4.40 / 4.54 | 2.90 / 3.06 | 2.70 / 2.84 |
| global_counter | small(<1KiB) | 68 | 356 | 4.05 / 4.12 | 2.74 / 2.83 | 2.50 / 2.60 |
| memory_hello | small(<1KiB) | 60 | 351 | 3.85 / 3.89 | 2.62 / 2.82 | 2.34 / 2.48 |
| simple_add | small(<1KiB) | 56 | 347 | 3.82 / 3.90 | 2.61 / 2.65 | 2.37 / 2.46 |
| validate_smith_alpha | small(<1KiB) | 154 | 428 | 3.65 / 3.97 | 2.47 / 2.68 | 2.28 / 2.40 |
| validate_smith_bravo | small(<1KiB) | 169 | 447 | 3.56 / 3.93 | 2.38 / 2.42 | 2.18 / 2.32 |
| validate_smith_charlie | small(<1KiB) | 283 | 605 | 3.73 / 3.93 | 2.50 / 2.80 | 2.27 / 2.61 |
| validate_smith_delta | small(<1KiB) | 323 | 603 | 3.60 / 3.70 | 2.42 / 2.46 | 2.19 / 2.25 |
| validate_smith_echo | small(<1KiB) | 166 | 449 | 3.60 / 3.61 | 2.37 / 2.54 | 2.12 / 2.22 |
| validate_smith_foxtrot | small(<1KiB) | 463 | 743 | 3.49 / 3.71 | 2.37 / 2.45 | 2.09 / 2.14 |
| validate_smith_golf | small(<1KiB) | 516 | 796 | 3.49 / 3.69 | 2.32 / 2.40 | 2.09 / 2.19 |
| validate_smith_hotel | small(<1KiB) | 649 | 933 | 3.49 / 3.61 | 2.31 / 2.45 | 2.09 / 2.16 |
| validate_smith_india | small(<1KiB) | 685 | 965 | 3.55 / 3.66 | 2.35 / 2.45 | 2.10 / 2.15 |
| validate_smith_juliet | small(<1KiB) | 903 | 1186 | 3.58 / 3.77 | 2.33 / 2.47 | 2.11 / 2.23 |
| validate_smith_kilo | small(<1KiB) | 571 | 854 | 3.60 / 3.79 | 2.37 / 2.45 | 2.09 / 2.29 |
| validate_smith_lima | medium(1-8KiB) | 1158 | 1441 | 3.53 / 3.74 | 2.33 / 2.42 | 2.07 / 2.17 |
| add42 | small(<1KiB) | 80 | 365 | 3.55 / 3.77 | 2.42 / 2.55 | 2.18 / 2.38 |
| fib | small(<1KiB) | 141 | 494 | 3.65 / 3.98 | 2.44 / 2.77 | 2.21 / 2.49 |
| fib_slow | small(<1KiB) | 125 | 461 | 3.69 / 3.87 | 2.41 / 2.60 | 2.20 / 2.32 |
| import_side_effect | small(<1KiB) | 86 | 377 | 3.58 / 3.69 | 2.46 / 2.69 | 2.22 / 2.38 |
| print42 | medium(1-8KiB) | 7192 | 13276 | 15.67 / 16.58 | 4.47 / 4.58 | 2.70 / 2.81 |
| print_str | medium(1-8KiB) | 1693 | 3564 | 6.93 / 7.19 | 2.97 / 3.19 | 2.36 / 2.55 |
| large_1mib | large(>8KiB) | 1070954 | 1113032 | 483.04 / 530.11 | 278.81 / 295.51 | 74.31 / 78.36 |

**Overall (p50 of per-module p50):** instrument 3.65 ms, verify 2.46 ms, bound 2.22 ms over 26 modules

| bucket | modules | instrument p50 | verify p50 | bound p50 |
| --- | --- | --- | --- | --- |
| large(>8KiB) | 1 | 483.04 ms | 278.81 ms | 74.31 ms |
| medium(1-8KiB) | 4 | 4.91 ms | 2.97 ms | 2.36 ms |
| small(<1KiB) | 21 | 3.60 ms | 2.42 ms | 2.20 ms |

**Peak RSS** on largest module `large_1mib.wasm` (1070954 B):

- instrument: 78224 KiB
- verify: 124704 KiB
- bound: 57728 KiB

**Long-run stability** on the same module: 40 consecutive instrument runs, first-quarter p50 488.54 ms, last-quarter p50 473.77 ms, drift -3.0%

## 运行时开销（V8，Phase 3）

```
runtime overhead (V8, 1000000 calls, each doing 10 i32.add):
  original: 6.8 ms
  metered:  18.7 ms
  ratio:    2.75x
```
