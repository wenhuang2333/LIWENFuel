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
| coverage_control | small(<1KiB) | 259 | 775 | 5.10 / 6.51 | 3.11 / 3.91 | 2.85 / 3.89 |
| coverage_memory | small(<1KiB) | 260 | 562 | 4.91 / 5.07 | 3.41 / 3.68 | 3.03 / 3.27 |
| coverage_numeric | medium(1-8KiB) | 1197 | 1491 | 5.27 / 7.56 | 3.55 / 3.94 | 3.09 / 3.23 |
| coverage_table | small(<1KiB) | 148 | 447 | 4.85 / 5.36 | 3.30 / 3.52 | 3.05 / 3.21 |
| global_counter | small(<1KiB) | 68 | 356 | 4.97 / 6.30 | 3.29 / 3.74 | 3.05 / 4.91 |
| memory_hello | small(<1KiB) | 60 | 351 | 4.85 / 5.12 | 3.33 / 3.57 | 3.07 / 3.31 |
| simple_add | small(<1KiB) | 56 | 347 | 4.78 / 5.00 | 3.26 / 3.39 | 3.09 / 3.66 |
| validate_smith_alpha | small(<1KiB) | 154 | 428 | 4.81 / 5.10 | 3.28 / 3.38 | 2.98 / 3.08 |
| validate_smith_bravo | small(<1KiB) | 169 | 447 | 4.74 / 5.14 | 3.26 / 7.84 | 2.90 / 3.57 |
| validate_smith_charlie | small(<1KiB) | 283 | 605 | 5.63 / 5.83 | 3.79 / 4.00 | 3.43 / 3.55 |
| validate_smith_delta | small(<1KiB) | 323 | 603 | 5.27 / 5.90 | 3.82 / 4.87 | 3.32 / 7.31 |
| validate_smith_echo | small(<1KiB) | 166 | 449 | 5.64 / 6.25 | 3.78 / 5.89 | 3.29 / 4.34 |
| validate_smith_foxtrot | small(<1KiB) | 463 | 743 | 5.62 / 7.10 | 3.80 / 5.33 | 3.23 / 6.83 |
| validate_smith_golf | small(<1KiB) | 516 | 796 | 4.97 / 5.83 | 3.43 / 4.43 | 3.04 / 3.81 |
| validate_smith_hotel | small(<1KiB) | 649 | 933 | 4.82 / 4.97 | 3.23 / 3.46 | 2.87 / 3.06 |
| validate_smith_india | small(<1KiB) | 685 | 965 | 4.89 / 5.60 | 3.36 / 4.50 | 3.05 / 3.58 |
| validate_smith_juliet | small(<1KiB) | 903 | 1186 | 5.37 / 5.84 | 3.63 / 3.98 | 3.06 / 3.50 |
| validate_smith_kilo | small(<1KiB) | 571 | 854 | 5.56 / 8.96 | 3.73 / 6.16 | 3.30 / 5.53 |
| validate_smith_lima | medium(1-8KiB) | 1158 | 1441 | 5.80 / 6.85 | 3.90 / 5.57 | 3.43 / 3.77 |
| add42 | small(<1KiB) | 80 | 365 | 4.97 / 5.00 | 3.30 / 3.54 | 3.07 / 3.15 |
| fib | small(<1KiB) | 141 | 494 | 5.10 / 5.20 | 3.39 / 3.52 | 3.10 / 3.33 |
| fib_slow | small(<1KiB) | 125 | 461 | 5.05 / 5.11 | 3.36 / 3.44 | 3.04 / 3.12 |
| import_side_effect | small(<1KiB) | 86 | 377 | 4.79 / 5.04 | 3.32 / 3.47 | 3.03 / 3.19 |
| print42 | medium(1-8KiB) | 7192 | 13276 | 21.12 / 29.48 | 6.28 / 7.11 | 3.86 / 4.26 |
| print_str | medium(1-8KiB) | 1693 | 3564 | 9.59 / 10.69 | 4.35 / 5.18 | 3.48 / 4.67 |
| large_1mib | large(>8KiB) | 1070954 | 1113032 | 527.60 / 683.88 | 304.52 / 377.35 | 80.28 / 110.00 |

**Overall (p50 of per-module p50):** instrument 5.10 ms, verify 3.41 ms, bound 3.07 ms over 26 modules

| bucket | modules | instrument p50 | verify p50 | bound p50 |
| --- | --- | --- | --- | --- |
| large(>8KiB) | 1 | 527.60 ms | 304.52 ms | 80.28 ms |
| medium(1-8KiB) | 4 | 5.80 ms | 3.90 ms | 3.43 ms |
| small(<1KiB) | 21 | 4.97 ms | 3.36 ms | 3.05 ms |

**Peak RSS** on largest module `large_1mib.wasm` (1070954 B):

- instrument: 78256 KiB
- verify: 124736 KiB
- bound: 57728 KiB

**Long-run stability** on the same module: 40 consecutive instrument runs, first-quarter p50 525.76 ms, last-quarter p50 525.43 ms, drift -0.1%

## 运行时开销（V8，Phase 3）

```
runtime overhead (V8, 1000000 calls, each doing 10 i32.add):
  original: 7.1 ms
  metered:  20.2 ms
  ratio:    2.85x
```
