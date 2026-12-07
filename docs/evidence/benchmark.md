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
| coverage_control | small(<1KiB) | 259 | 775 | 6.40 / 6.89 | 3.77 / 4.14 | 3.22 / 4.03 |
| coverage_memory | small(<1KiB) | 260 | 562 | 5.91 / 6.43 | 3.89 / 4.99 | 3.65 / 4.06 |
| coverage_numeric | medium(1-8KiB) | 1197 | 1491 | 6.15 / 6.95 | 4.00 / 4.65 | 3.83 / 4.11 |
| coverage_table | small(<1KiB) | 148 | 447 | 5.73 / 6.30 | 4.12 / 4.41 | 3.87 / 4.20 |
| global_counter | small(<1KiB) | 68 | 356 | 5.63 / 6.14 | 3.93 / 4.56 | 3.47 / 4.04 |
| memory_hello | small(<1KiB) | 60 | 351 | 5.30 / 6.29 | 3.45 / 3.68 | 3.32 / 3.75 |
| simple_add | small(<1KiB) | 56 | 347 | 6.07 / 6.90 | 4.29 / 4.77 | 3.43 / 6.88 |
| validate_smith_alpha | small(<1KiB) | 154 | 428 | 5.65 / 6.54 | 4.04 / 4.55 | 3.39 / 4.66 |
| validate_smith_bravo | small(<1KiB) | 169 | 447 | 5.67 / 6.61 | 3.56 / 4.25 | 3.25 / 3.97 |
| validate_smith_charlie | small(<1KiB) | 283 | 605 | 5.76 / 8.32 | 3.74 / 4.77 | 3.83 / 4.43 |
| validate_smith_delta | small(<1KiB) | 323 | 603 | 5.76 / 6.34 | 3.56 / 4.38 | 3.53 / 3.86 |
| validate_smith_echo | small(<1KiB) | 166 | 449 | 5.44 / 6.24 | 3.50 / 4.17 | 3.41 / 4.05 |
| validate_smith_foxtrot | small(<1KiB) | 463 | 743 | 5.52 / 6.00 | 3.27 / 4.34 | 2.98 / 3.84 |
| validate_smith_golf | small(<1KiB) | 516 | 796 | 5.64 / 6.43 | 3.81 / 4.40 | 3.34 / 4.09 |
| validate_smith_hotel | small(<1KiB) | 649 | 933 | 6.58 / 11.53 | 4.42 / 4.91 | 3.92 / 4.78 |
| validate_smith_india | small(<1KiB) | 685 | 965 | 6.79 / 11.09 | 4.68 / 4.98 | 4.23 / 9.66 |
| validate_smith_juliet | small(<1KiB) | 903 | 1186 | 7.39 / 9.76 | 5.25 / 7.07 | 4.82 / 5.22 |
| validate_smith_kilo | small(<1KiB) | 571 | 854 | 7.48 / 14.11 | 5.22 / 8.10 | 4.71 / 9.33 |
| validate_smith_lima | medium(1-8KiB) | 1158 | 1441 | 7.81 / 8.96 | 5.49 / 7.99 | 4.76 / 5.47 |
| add42 | small(<1KiB) | 80 | 365 | 8.06 / 9.92 | 5.32 / 8.65 | 5.35 / 6.25 |
| fib | small(<1KiB) | 141 | 494 | 8.16 / 9.03 | 5.51 / 6.23 | 4.87 / 5.86 |
| fib_slow | small(<1KiB) | 125 | 461 | 8.18 / 9.18 | 5.39 / 6.00 | 4.91 / 5.47 |
| import_side_effect | small(<1KiB) | 86 | 377 | 7.79 / 8.47 | 5.33 / 6.69 | 4.91 / 5.59 |
| print42 | medium(1-8KiB) | 7192 | 13276 | 31.19 / 38.93 | 9.06 / 10.41 | 5.47 / 6.08 |
| print_str | medium(1-8KiB) | 1693 | 3564 | 13.87 / 16.09 | 6.22 / 7.55 | 5.41 / 6.55 |
| large_1mib | large(>8KiB) | 1070954 | 1113032 | 791.62 / 896.69 | 463.96 / 502.81 | 123.80 / 136.54 |

**Overall (p50 of per-module p50):** instrument 6.40 ms, verify 4.29 ms, bound 3.87 ms over 26 modules

| bucket | modules | instrument p50 | verify p50 | bound p50 |
| --- | --- | --- | --- | --- |
| large(>8KiB) | 1 | 791.62 ms | 463.96 ms | 123.80 ms |
| medium(1-8KiB) | 4 | 7.81 ms | 5.49 ms | 4.76 ms |
| small(<1KiB) | 21 | 5.91 ms | 4.04 ms | 3.65 ms |

**Peak RSS** on largest module `large_1mib.wasm` (1070954 B):

- instrument: 78288 KiB
- verify: 124736 KiB
- bound: 57696 KiB

**Long-run stability** on the same module: 40 consecutive instrument runs, first-quarter p50 747.21 ms, last-quarter p50 759.14 ms, drift +1.6%

## 运行时开销（V8，Phase 3）

```
runtime overhead (V8, 1000000 calls, each doing 10 i32.add):
  original: 9.3 ms
  metered:  28.7 ms
  ratio:    3.08x
```
