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
| coverage_control | small(<1KiB) | 259 | 775 | 3.81 / 3.91 | 2.38 / 2.45 | 2.11 / 2.37 |
| coverage_memory | small(<1KiB) | 260 | 562 | 3.44 / 3.70 | 2.33 / 2.46 | 2.10 / 2.29 |
| coverage_numeric | medium(1-8KiB) | 1197 | 1491 | 3.70 / 3.78 | 2.50 / 2.58 | 2.13 / 2.22 |
| coverage_table | small(<1KiB) | 148 | 447 | 3.35 / 3.45 | 2.32 / 2.52 | 2.08 / 2.30 |
| global_counter | small(<1KiB) | 68 | 356 | 3.31 / 3.46 | 2.30 / 2.39 | 2.08 / 2.21 |
| memory_hello | small(<1KiB) | 60 | 351 | 3.32 / 3.44 | 2.27 / 2.35 | 2.09 / 2.13 |
| simple_add | small(<1KiB) | 56 | 347 | 3.35 / 3.41 | 2.27 / 2.39 | 2.08 / 2.16 |
| validate_smith_alpha | small(<1KiB) | 154 | 428 | 3.37 / 3.53 | 2.28 / 2.48 | 2.07 / 2.23 |
| validate_smith_bravo | small(<1KiB) | 169 | 447 | 3.28 / 3.32 | 2.20 / 2.25 | 2.01 / 2.05 |
| validate_smith_charlie | small(<1KiB) | 283 | 605 | 3.40 / 3.45 | 2.29 / 2.45 | 2.06 / 2.21 |
| validate_smith_delta | small(<1KiB) | 323 | 603 | 3.30 / 3.44 | 2.22 / 2.24 | 1.99 / 2.14 |
| validate_smith_echo | small(<1KiB) | 166 | 449 | 3.25 / 3.39 | 2.21 / 2.65 | 1.99 / 2.22 |
| validate_smith_foxtrot | small(<1KiB) | 463 | 743 | 3.37 / 3.45 | 2.23 / 2.34 | 1.96 / 2.09 |
| validate_smith_golf | small(<1KiB) | 516 | 796 | 3.27 / 3.55 | 2.17 / 2.41 | 1.97 / 2.11 |
| validate_smith_hotel | small(<1KiB) | 649 | 933 | 3.34 / 3.59 | 2.21 / 2.39 | 1.97 / 2.13 |
| validate_smith_india | small(<1KiB) | 685 | 965 | 3.33 / 3.49 | 2.24 / 2.34 | 2.00 / 2.06 |
| validate_smith_juliet | small(<1KiB) | 903 | 1186 | 3.35 / 3.49 | 2.26 / 2.30 | 1.97 / 2.15 |
| validate_smith_kilo | small(<1KiB) | 571 | 854 | 3.41 / 3.55 | 2.29 / 2.40 | 2.04 / 2.20 |
| validate_smith_lima | medium(1-8KiB) | 1158 | 1441 | 3.42 / 3.55 | 2.31 / 2.62 | 2.00 / 2.22 |
| add42 | small(<1KiB) | 80 | 365 | 3.31 / 3.49 | 2.30 / 2.36 | 2.08 / 2.21 |
| fib | small(<1KiB) | 141 | 494 | 3.50 / 3.58 | 2.38 / 2.50 | 2.12 / 2.22 |
| fib_slow | small(<1KiB) | 125 | 461 | 3.52 / 3.63 | 2.32 / 2.44 | 2.12 / 2.18 |
| import_side_effect | small(<1KiB) | 86 | 377 | 3.43 / 3.53 | 2.30 / 2.41 | 2.10 / 2.26 |
| print42 | medium(1-8KiB) | 7192 | 13276 | 14.97 / 15.32 | 4.17 / 4.41 | 2.54 / 2.60 |
| print_str | medium(1-8KiB) | 1693 | 3564 | 6.43 / 6.63 | 2.82 / 2.90 | 2.26 / 2.43 |
| large_1mib | large(>8KiB) | 1070954 | 1113032 | 447.81 / 452.37 | 258.08 / 263.38 | 68.35 / 69.15 |

**Overall (p50 of per-module p50):** instrument 3.37 ms, verify 2.30 ms, bound 2.08 ms over 26 modules

| bucket | modules | instrument p50 | verify p50 | bound p50 |
| --- | --- | --- | --- | --- |
| large(>8KiB) | 1 | 447.81 ms | 258.08 ms | 68.35 ms |
| medium(1-8KiB) | 4 | 3.70 ms | 2.50 ms | 2.13 ms |
| small(<1KiB) | 21 | 3.35 ms | 2.28 ms | 2.07 ms |

**Peak RSS** on largest module `large_1mib.wasm` (1070954 B):

- instrument: 78240 KiB
- verify: 124720 KiB
- bound: 57728 KiB

**Long-run stability** on the same module: 40 consecutive instrument runs, first-quarter p50 449.80 ms, last-quarter p50 447.47 ms, drift -0.5%

## 运行时开销（V8，Phase 3）

```
runtime overhead (V8, 1000000 calls, each doing 10 i32.add):
  original: 6.8 ms
  metered:  17.6 ms
  ratio:    2.60x
```
