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
| coverage_control | small(<1KiB) | 259 | 775 | 8.36 / 8.83 | 5.75 / 11.14 | 4.81 / 5.23 |
| coverage_memory | small(<1KiB) | 260 | 562 | 8.06 / 16.47 | 5.77 / 7.99 | 5.31 / 5.99 |
| coverage_numeric | medium(1-8KiB) | 1197 | 1491 | 7.91 / 9.29 | 5.48 / 11.08 | 4.67 / 6.13 |
| coverage_table | small(<1KiB) | 148 | 447 | 7.41 / 8.80 | 5.48 / 6.23 | 4.60 / 6.34 |
| global_counter | small(<1KiB) | 68 | 356 | 7.43 / 10.97 | 5.20 / 5.78 | 4.75 / 5.91 |
| memory_hello | small(<1KiB) | 60 | 351 | 7.37 / 9.28 | 5.13 / 7.45 | 4.75 / 9.04 |
| simple_add | small(<1KiB) | 56 | 347 | 7.14 / 11.84 | 5.14 / 8.91 | 4.74 / 7.17 |
| validate_smith_alpha | small(<1KiB) | 154 | 428 | 7.31 / 9.40 | 5.05 / 6.16 | 4.99 / 7.17 |
| validate_smith_bravo | small(<1KiB) | 169 | 447 | 7.60 / 14.40 | 4.72 / 7.86 | 4.34 / 11.31 |
| validate_smith_charlie | small(<1KiB) | 283 | 605 | 7.98 / 9.37 | 5.19 / 11.46 | 4.90 / 6.25 |
| validate_smith_delta | small(<1KiB) | 323 | 603 | 6.85 / 11.12 | 4.91 / 5.48 | 4.33 / 6.63 |
| validate_smith_echo | small(<1KiB) | 166 | 449 | 6.89 / 7.27 | 4.87 / 8.50 | 4.25 / 4.89 |
| validate_smith_foxtrot | small(<1KiB) | 463 | 743 | 7.30 / 7.79 | 4.75 / 5.10 | 4.37 / 12.64 |
| validate_smith_golf | small(<1KiB) | 516 | 796 | 7.23 / 8.57 | 5.10 / 9.69 | 4.46 / 7.11 |
| validate_smith_hotel | small(<1KiB) | 649 | 933 | 7.28 / 10.67 | 4.95 / 10.06 | 4.38 / 5.63 |
| validate_smith_india | small(<1KiB) | 685 | 965 | 7.50 / 12.23 | 5.08 / 9.54 | 4.55 / 9.24 |
| validate_smith_juliet | small(<1KiB) | 903 | 1186 | 7.22 / 9.74 | 4.82 / 10.25 | 4.59 / 13.27 |
| validate_smith_kilo | small(<1KiB) | 571 | 854 | 6.72 / 7.45 | 4.64 / 4.93 | 4.12 / 4.45 |
| validate_smith_lima | medium(1-8KiB) | 1158 | 1441 | 7.38 / 9.55 | 4.98 / 12.97 | 4.46 / 10.75 |
| add42 | small(<1KiB) | 80 | 365 | 7.21 / 8.16 | 5.12 / 5.41 | 4.49 / 9.06 |
| fib | small(<1KiB) | 141 | 494 | 7.37 / 7.84 | 5.06 / 5.39 | 4.46 / 7.00 |
| fib_slow | small(<1KiB) | 125 | 461 | 7.83 / 9.79 | 5.73 / 11.19 | 5.18 / 8.50 |
| import_side_effect | small(<1KiB) | 86 | 377 | 7.31 / 7.59 | 5.04 / 6.77 | 4.57 / 9.04 |
| print42 | medium(1-8KiB) | 7192 | 13276 | 31.26 / 33.22 | 9.29 / 17.48 | 5.82 / 6.23 |
| print_str | medium(1-8KiB) | 1693 | 3564 | 13.99 / 15.21 | 6.06 / 7.33 | 4.94 / 9.18 |
| large_1mib | large(>8KiB) | 1070954 | 1113032 | 890.48 / 1058.20 | 520.94 / 1047.56 | 144.66 / 150.25 |

**Overall (p50 of per-module p50):** instrument 7.38 ms, verify 5.12 ms, bound 4.60 ms over 26 modules

| bucket | modules | instrument p50 | verify p50 | bound p50 |
| --- | --- | --- | --- | --- |
| large(>8KiB) | 1 | 890.48 ms | 520.94 ms | 144.66 ms |
| medium(1-8KiB) | 4 | 7.91 ms | 5.48 ms | 4.67 ms |
| small(<1KiB) | 21 | 7.31 ms | 5.08 ms | 4.57 ms |

**Peak RSS** on largest module `large_1mib.wasm` (1070954 B):

- instrument: 78256 KiB
- verify: 124736 KiB
- bound: 57712 KiB

**Long-run stability** on the same module: 40 consecutive instrument runs, first-quarter p50 896.80 ms, last-quarter p50 1078.14 ms, drift +20.2%

## 运行时开销（V8，Phase 3）

```
runtime overhead (V8, 1000000 calls, each doing 10 i32.add):
  original: 18.8 ms
  metered:  42.4 ms
  ratio:    2.25x
```
