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
| coverage_control | small(<1KiB) | 259 | 775 | 4.48 / 4.91 | 2.87 / 3.03 | 2.60 / 2.68 |
| coverage_memory | small(<1KiB) | 260 | 562 | 4.15 / 4.26 | 2.79 / 2.98 | 2.53 / 2.72 |
| coverage_numeric | medium(1-8KiB) | 1197 | 1491 | 4.31 / 4.47 | 3.05 / 3.10 | 2.59 / 2.73 |
| coverage_table | small(<1KiB) | 148 | 447 | 4.05 / 4.25 | 2.69 / 2.85 | 2.49 / 2.70 |
| global_counter | small(<1KiB) | 68 | 356 | 3.97 / 4.12 | 2.68 / 2.82 | 2.44 / 2.58 |
| memory_hello | small(<1KiB) | 60 | 351 | 4.00 / 4.17 | 2.63 / 2.97 | 2.48 / 2.59 |
| simple_add | small(<1KiB) | 56 | 347 | 3.99 / 4.14 | 2.64 / 2.88 | 2.44 / 2.64 |
| validate_smith_alpha | small(<1KiB) | 154 | 428 | 4.05 / 4.18 | 2.72 / 2.89 | 2.49 / 2.59 |
| validate_smith_bravo | small(<1KiB) | 169 | 447 | 3.95 / 4.11 | 2.59 / 2.74 | 2.42 / 2.50 |
| validate_smith_charlie | small(<1KiB) | 283 | 605 | 4.06 / 4.35 | 2.77 / 2.86 | 2.52 / 2.60 |
| validate_smith_delta | small(<1KiB) | 323 | 603 | 4.05 / 4.13 | 2.60 / 2.67 | 2.40 / 2.46 |
| validate_smith_echo | small(<1KiB) | 166 | 449 | 4.01 / 4.31 | 2.68 / 3.23 | 2.48 / 2.74 |
| validate_smith_foxtrot | small(<1KiB) | 463 | 743 | 4.06 / 4.24 | 2.77 / 2.87 | 2.45 / 2.64 |
| validate_smith_golf | small(<1KiB) | 516 | 796 | 4.05 / 4.14 | 2.68 / 2.80 | 2.36 / 2.53 |
| validate_smith_hotel | small(<1KiB) | 649 | 933 | 4.07 / 4.18 | 2.71 / 2.76 | 2.42 / 2.55 |
| validate_smith_india | small(<1KiB) | 685 | 965 | 4.15 / 4.29 | 2.69 / 2.92 | 2.38 / 2.51 |
| validate_smith_juliet | small(<1KiB) | 903 | 1186 | 4.08 / 4.26 | 2.67 / 2.87 | 2.44 / 2.52 |
| validate_smith_kilo | small(<1KiB) | 571 | 854 | 4.05 / 4.24 | 2.72 / 2.83 | 2.40 / 2.50 |
| validate_smith_lima | medium(1-8KiB) | 1158 | 1441 | 4.17 / 4.32 | 2.72 / 2.93 | 2.41 / 2.64 |
| add42 | small(<1KiB) | 80 | 365 | 4.10 / 4.21 | 2.70 / 2.88 | 2.54 / 2.58 |
| fib | small(<1KiB) | 141 | 494 | 4.25 / 4.49 | 2.82 / 2.96 | 2.61 / 2.78 |
| fib_slow | small(<1KiB) | 125 | 461 | 4.31 / 4.61 | 2.86 / 2.96 | 2.61 / 2.69 |
| import_side_effect | small(<1KiB) | 86 | 377 | 4.14 / 4.23 | 2.80 / 2.92 | 2.60 / 2.62 |
| print42 | medium(1-8KiB) | 7192 | 13276 | 17.96 / 18.37 | 5.13 / 5.39 | 3.14 / 3.26 |
| print_str | medium(1-8KiB) | 1693 | 3564 | 7.82 / 8.04 | 3.42 / 3.49 | 2.75 / 2.78 |
| large_1mib | large(>8KiB) | 1070954 | 1113032 | 530.97 / 536.96 | 309.64 / 320.47 | 82.43 / 85.09 |

**Overall (p50 of per-module p50):** instrument 4.08 ms, verify 2.72 ms, bound 2.49 ms over 26 modules

| bucket | modules | instrument p50 | verify p50 | bound p50 |
| --- | --- | --- | --- | --- |
| large(>8KiB) | 1 | 530.97 ms | 309.64 ms | 82.43 ms |
| medium(1-8KiB) | 4 | 4.31 ms | 3.05 ms | 2.59 ms |
| small(<1KiB) | 21 | 4.06 ms | 2.70 ms | 2.48 ms |

**Peak RSS** on largest module `large_1mib.wasm` (1070954 B):

- instrument: 78256 KiB
- verify: 124752 KiB
- bound: 57696 KiB

**Long-run stability** on the same module: 40 consecutive instrument runs, first-quarter p50 535.60 ms, last-quarter p50 533.19 ms, drift -0.4%

## 运行时开销（V8，Phase 3）

```
runtime overhead (V8, 1000000 calls, each doing 10 i32.add):
  original: 8.0 ms
  metered:  21.2 ms
  ratio:    2.65x
```
