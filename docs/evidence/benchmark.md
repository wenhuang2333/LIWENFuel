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
| coverage_control | small(<1KiB) | 259 | 775 | 4.99 / 5.23 | 3.14 / 3.19 | 2.84 / 2.97 |
| coverage_memory | small(<1KiB) | 260 | 562 | 4.56 / 4.73 | 3.10 / 3.25 | 2.78 / 3.06 |
| coverage_numeric | medium(1-8KiB) | 1197 | 1491 | 4.81 / 4.97 | 3.24 / 3.38 | 2.79 / 2.89 |
| coverage_table | small(<1KiB) | 148 | 447 | 4.18 / 4.51 | 2.86 / 3.05 | 2.56 / 2.75 |
| global_counter | small(<1KiB) | 68 | 356 | 4.07 / 6.68 | 2.80 / 2.91 | 2.58 / 2.68 |
| memory_hello | small(<1KiB) | 60 | 351 | 4.18 / 4.22 | 2.82 / 3.00 | 2.56 / 2.76 |
| simple_add | small(<1KiB) | 56 | 347 | 4.17 / 4.42 | 2.84 / 2.91 | 2.64 / 2.81 |
| validate_smith_alpha | small(<1KiB) | 154 | 428 | 4.08 / 4.15 | 2.80 / 2.85 | 2.52 / 2.67 |
| validate_smith_bravo | small(<1KiB) | 169 | 447 | 4.02 / 4.13 | 2.68 / 2.75 | 2.41 / 2.48 |
| validate_smith_charlie | small(<1KiB) | 283 | 605 | 4.18 / 4.46 | 2.80 / 2.85 | 2.61 / 2.81 |
| validate_smith_delta | small(<1KiB) | 323 | 603 | 4.05 / 4.21 | 2.68 / 2.88 | 2.49 / 2.56 |
| validate_smith_echo | small(<1KiB) | 166 | 449 | 4.07 / 4.16 | 2.74 / 3.08 | 2.51 / 2.64 |
| validate_smith_foxtrot | small(<1KiB) | 463 | 743 | 4.10 / 4.26 | 2.74 / 2.82 | 2.50 / 2.80 |
| validate_smith_golf | small(<1KiB) | 516 | 796 | 4.07 / 4.30 | 2.76 / 2.86 | 2.47 / 2.50 |
| validate_smith_hotel | small(<1KiB) | 649 | 933 | 4.10 / 4.31 | 2.76 / 2.89 | 2.48 / 2.54 |
| validate_smith_india | small(<1KiB) | 685 | 965 | 4.23 / 4.56 | 2.76 / 3.24 | 2.46 / 2.69 |
| validate_smith_juliet | small(<1KiB) | 903 | 1186 | 4.19 / 4.29 | 2.80 / 2.93 | 2.53 / 2.60 |
| validate_smith_kilo | small(<1KiB) | 571 | 854 | 4.02 / 4.10 | 2.62 / 2.78 | 2.40 / 2.47 |
| validate_smith_lima | medium(1-8KiB) | 1158 | 1441 | 4.02 / 4.40 | 2.73 / 3.03 | 2.35 / 2.59 |
| add42 | small(<1KiB) | 80 | 365 | 3.96 / 4.21 | 2.74 / 2.87 | 2.50 / 2.67 |
| fib | small(<1KiB) | 141 | 494 | 4.21 / 4.30 | 2.81 / 2.92 | 2.53 / 2.60 |
| fib_slow | small(<1KiB) | 125 | 461 | 4.14 / 4.33 | 2.71 / 2.86 | 2.55 / 2.62 |
| import_side_effect | small(<1KiB) | 86 | 377 | 3.97 / 4.29 | 2.76 / 2.84 | 2.55 / 2.63 |
| print42 | medium(1-8KiB) | 7192 | 13276 | 17.81 / 18.18 | 5.16 / 5.48 | 3.08 / 3.26 |
| print_str | medium(1-8KiB) | 1693 | 3564 | 7.74 / 7.92 | 3.37 / 3.54 | 2.72 / 2.78 |
| large_1mib | large(>8KiB) | 1070954 | 1113032 | 568.46 / 603.12 | 325.41 / 385.90 | 83.93 / 91.94 |

**Overall (p50 of per-module p50):** instrument 4.17 ms, verify 2.80 ms, bound 2.55 ms over 26 modules

| bucket | modules | instrument p50 | verify p50 | bound p50 |
| --- | --- | --- | --- | --- |
| large(>8KiB) | 1 | 568.46 ms | 325.41 ms | 83.93 ms |
| medium(1-8KiB) | 4 | 4.81 ms | 3.24 ms | 2.72 ms |
| small(<1KiB) | 21 | 4.10 ms | 2.76 ms | 2.53 ms |

**Peak RSS** on largest module `large_1mib.wasm` (1070954 B):

- instrument: 78256 KiB
- verify: 124784 KiB
- bound: 57696 KiB

**Long-run stability** on the same module: 40 consecutive instrument runs, first-quarter p50 536.45 ms, last-quarter p50 538.05 ms, drift +0.3%

## 运行时开销（V8，Phase 3）

```
runtime overhead (V8, 1000000 calls, each doing 10 i32.add):
  original: 8.3 ms
  metered:  21.5 ms
  ratio:    2.61x
```
