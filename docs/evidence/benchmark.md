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
| coverage_control | small(<1KiB) | 259 | 775 | 6.80 / 7.26 | 4.28 / 4.87 | 3.85 / 4.39 |
| coverage_memory | small(<1KiB) | 260 | 562 | 6.15 / 7.12 | 4.35 / 5.68 | 3.95 / 4.67 |
| coverage_numeric | medium(1-8KiB) | 1197 | 1491 | 6.68 / 7.22 | 4.75 / 4.87 | 4.03 / 4.19 |
| coverage_table | small(<1KiB) | 148 | 447 | 6.42 / 7.11 | 4.61 / 5.51 | 4.06 / 4.53 |
| global_counter | small(<1KiB) | 68 | 356 | 6.35 / 10.93 | 4.64 / 5.21 | 4.15 / 4.40 |
| memory_hello | small(<1KiB) | 60 | 351 | 6.42 / 7.37 | 4.62 / 5.64 | 4.19 / 4.57 |
| simple_add | small(<1KiB) | 56 | 347 | 6.36 / 6.57 | 4.84 / 5.23 | 4.09 / 4.55 |
| validate_smith_alpha | small(<1KiB) | 154 | 428 | 6.50 / 6.95 | 4.58 / 5.10 | 4.19 / 5.09 |
| validate_smith_bravo | small(<1KiB) | 169 | 447 | 6.35 / 6.78 | 4.50 / 4.99 | 4.02 / 4.61 |
| validate_smith_charlie | small(<1KiB) | 283 | 605 | 6.69 / 14.86 | 4.90 / 5.64 | 4.16 / 4.84 |
| validate_smith_delta | small(<1KiB) | 323 | 603 | 6.08 / 12.29 | 4.36 / 5.66 | 3.87 / 4.20 |
| validate_smith_echo | small(<1KiB) | 166 | 449 | 6.16 / 6.36 | 4.28 / 4.78 | 3.92 / 4.14 |
| validate_smith_foxtrot | small(<1KiB) | 463 | 743 | 6.18 / 10.08 | 4.19 / 5.79 | 3.77 / 4.37 |
| validate_smith_golf | small(<1KiB) | 516 | 796 | 6.46 / 9.80 | 4.36 / 4.93 | 3.96 / 4.29 |
| validate_smith_hotel | small(<1KiB) | 649 | 933 | 6.51 / 13.33 | 4.56 / 5.55 | 4.09 / 4.45 |
| validate_smith_india | small(<1KiB) | 685 | 965 | 6.59 / 7.20 | 4.56 / 5.28 | 4.08 / 6.52 |
| validate_smith_juliet | small(<1KiB) | 903 | 1186 | 6.52 / 6.91 | 4.50 / 4.86 | 4.03 / 5.05 |
| validate_smith_kilo | small(<1KiB) | 571 | 854 | 6.02 / 7.76 | 4.20 / 9.99 | 3.64 / 4.61 |
| validate_smith_lima | medium(1-8KiB) | 1158 | 1441 | 6.11 / 6.90 | 4.20 / 4.65 | 3.61 / 4.36 |
| add42 | small(<1KiB) | 80 | 365 | 6.10 / 6.40 | 4.01 / 5.20 | 3.74 / 3.80 |
| fib | small(<1KiB) | 141 | 494 | 6.79 / 7.60 | 4.50 / 5.45 | 4.23 / 7.91 |
| fib_slow | small(<1KiB) | 125 | 461 | 6.85 / 7.21 | 4.68 / 4.96 | 4.25 / 4.89 |
| import_side_effect | small(<1KiB) | 86 | 377 | 6.49 / 6.76 | 4.66 / 11.01 | 4.20 / 4.52 |
| print42 | medium(1-8KiB) | 7192 | 13276 | 24.97 / 26.70 | 8.20 / 9.37 | 5.30 / 7.73 |
| print_str | medium(1-8KiB) | 1693 | 3564 | 12.21 / 18.13 | 5.46 / 5.90 | 4.33 / 5.95 |
| large_1mib | large(>8KiB) | 1070954 | 1113032 | 677.79 / 687.57 | 391.39 / 393.21 | 104.72 / 112.28 |

**Overall (p50 of per-module p50):** instrument 6.49 ms, verify 4.56 ms, bound 4.08 ms over 26 modules

| bucket | modules | instrument p50 | verify p50 | bound p50 |
| --- | --- | --- | --- | --- |
| large(>8KiB) | 1 | 677.79 ms | 391.39 ms | 104.72 ms |
| medium(1-8KiB) | 4 | 6.68 ms | 4.75 ms | 4.03 ms |
| small(<1KiB) | 21 | 6.42 ms | 4.50 ms | 4.06 ms |

**Peak RSS** on largest module `large_1mib.wasm` (1070954 B):

- instrument: 78320 KiB
- verify: 124752 KiB
- bound: 57696 KiB

**Long-run stability** on the same module: 40 consecutive instrument runs, first-quarter p50 659.37 ms, last-quarter p50 660.42 ms, drift +0.2%

## 运行时开销（V8，Phase 3）

```
runtime overhead (V8, 1000000 calls, each doing 10 i32.add):
  original: 13.9 ms
  metered:  32.0 ms
  ratio:    2.30x
```
