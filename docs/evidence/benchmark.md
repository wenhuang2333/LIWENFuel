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
| coverage_control | small(<1KiB) | 259 | 775 | 3.84 / 4.20 | 2.38 / 2.47 | 2.16 / 2.26 |
| coverage_memory | small(<1KiB) | 260 | 562 | 3.43 / 3.51 | 2.35 / 2.49 | 2.15 / 2.27 |
| coverage_numeric | medium(1-8KiB) | 1197 | 1491 | 3.71 / 4.02 | 2.55 / 2.72 | 2.17 / 2.52 |
| coverage_table | small(<1KiB) | 148 | 447 | 3.40 / 3.47 | 2.35 / 2.40 | 2.08 / 2.19 |
| global_counter | small(<1KiB) | 68 | 356 | 3.38 / 3.58 | 2.30 / 2.43 | 2.16 / 2.37 |
| memory_hello | small(<1KiB) | 60 | 351 | 3.28 / 3.57 | 2.25 / 2.36 | 2.06 / 2.14 |
| simple_add | small(<1KiB) | 56 | 347 | 3.31 / 3.41 | 2.31 / 2.37 | 2.07 / 2.15 |
| validate_smith_alpha | small(<1KiB) | 154 | 428 | 3.33 / 3.48 | 2.27 / 2.49 | 2.09 / 2.23 |
| validate_smith_bravo | small(<1KiB) | 169 | 447 | 3.28 / 3.35 | 2.20 / 2.28 | 1.96 / 2.04 |
| validate_smith_charlie | small(<1KiB) | 283 | 605 | 3.43 / 3.78 | 2.35 / 2.42 | 2.11 / 2.39 |
| validate_smith_delta | small(<1KiB) | 323 | 603 | 3.31 / 3.41 | 2.23 / 2.28 | 1.97 / 2.12 |
| validate_smith_echo | small(<1KiB) | 166 | 449 | 3.23 / 3.53 | 2.25 / 2.38 | 1.97 / 2.29 |
| validate_smith_foxtrot | small(<1KiB) | 463 | 743 | 3.39 / 3.62 | 2.21 / 2.30 | 2.05 / 2.12 |
| validate_smith_golf | small(<1KiB) | 516 | 796 | 3.31 / 3.42 | 2.21 / 2.31 | 1.94 / 2.06 |
| validate_smith_hotel | small(<1KiB) | 649 | 933 | 3.35 / 3.45 | 2.23 / 2.29 | 1.97 / 2.08 |
| validate_smith_india | small(<1KiB) | 685 | 965 | 3.35 / 3.47 | 2.30 / 2.34 | 2.04 / 2.15 |
| validate_smith_juliet | small(<1KiB) | 903 | 1186 | 3.40 / 3.45 | 2.31 / 2.48 | 2.00 / 2.09 |
| validate_smith_kilo | small(<1KiB) | 571 | 854 | 3.31 / 3.45 | 2.27 / 2.44 | 1.97 / 2.05 |
| validate_smith_lima | medium(1-8KiB) | 1158 | 1441 | 3.41 / 3.58 | 2.27 / 2.34 | 1.96 / 2.05 |
| add42 | small(<1KiB) | 80 | 365 | 3.42 / 3.50 | 2.30 / 2.37 | 2.09 / 2.33 |
| fib | small(<1KiB) | 141 | 494 | 3.51 / 3.65 | 2.32 / 2.45 | 2.07 / 2.19 |
| fib_slow | small(<1KiB) | 125 | 461 | 3.44 / 3.58 | 2.30 / 2.39 | 2.10 / 2.17 |
| import_side_effect | small(<1KiB) | 86 | 377 | 3.42 / 3.50 | 2.30 / 2.38 | 2.04 / 2.28 |
| print42 | medium(1-8KiB) | 7192 | 13276 | 14.89 / 15.15 | 4.27 / 4.67 | 2.58 / 2.99 |
| print_str | medium(1-8KiB) | 1693 | 3564 | 6.45 / 6.66 | 2.86 / 2.91 | 2.32 / 2.37 |
| large_1mib | large(>8KiB) | 1070954 | 1113032 | 444.50 / 484.65 | 259.14 / 268.55 | 68.46 / 70.00 |

**Overall (p50 of per-module p50):** instrument 3.40 ms, verify 2.30 ms, bound 2.07 ms over 26 modules

| bucket | modules | instrument p50 | verify p50 | bound p50 |
| --- | --- | --- | --- | --- |
| large(>8KiB) | 1 | 444.50 ms | 259.14 ms | 68.46 ms |
| medium(1-8KiB) | 4 | 3.71 ms | 2.55 ms | 2.17 ms |
| small(<1KiB) | 21 | 3.38 ms | 2.30 ms | 2.06 ms |

**Peak RSS** on largest module `large_1mib.wasm` (1070954 B):

- instrument: 78240 KiB
- verify: 124736 KiB
- bound: 57696 KiB

**Long-run stability** on the same module: 40 consecutive instrument runs, first-quarter p50 445.77 ms, last-quarter p50 448.04 ms, drift +0.5%

## 运行时开销（V8，Phase 3）

```
runtime overhead (V8, 1000000 calls, each doing 10 i32.add):
  original: 6.8 ms
  metered:  21.3 ms
  ratio:    3.13x
```
