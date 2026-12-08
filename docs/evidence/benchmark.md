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
| coverage_control | small(<1KiB) | 259 | 775 | 9.22 / 11.81 | 5.88 / 8.26 | 5.25 / 5.74 |
| coverage_memory | small(<1KiB) | 260 | 562 | 8.23 / 8.81 | 6.08 / 11.74 | 5.13 / 6.13 |
| coverage_numeric | medium(1-8KiB) | 1197 | 1491 | 8.97 / 9.80 | 6.34 / 6.71 | 5.16 / 5.63 |
| coverage_table | small(<1KiB) | 148 | 447 | 8.09 / 11.14 | 5.72 / 9.06 | 5.42 / 5.95 |
| global_counter | small(<1KiB) | 68 | 356 | 8.50 / 10.42 | 5.70 / 7.46 | 5.22 / 6.97 |
| memory_hello | small(<1KiB) | 60 | 351 | 8.12 / 9.75 | 5.80 / 10.77 | 5.19 / 9.35 |
| simple_add | small(<1KiB) | 56 | 347 | 7.79 / 12.59 | 5.47 / 8.33 | 5.03 / 8.79 |
| validate_smith_alpha | small(<1KiB) | 154 | 428 | 7.46 / 9.59 | 5.45 / 11.86 | 4.58 / 4.85 |
| validate_smith_bravo | small(<1KiB) | 169 | 447 | 8.06 / 10.32 | 5.86 / 8.91 | 5.11 / 7.37 |
| validate_smith_charlie | small(<1KiB) | 283 | 605 | 7.70 / 9.96 | 5.65 / 6.31 | 4.98 / 6.32 |
| validate_smith_delta | small(<1KiB) | 323 | 603 | 8.69 / 20.51 | 6.47 / 10.34 | 5.18 / 9.95 |
| validate_smith_echo | small(<1KiB) | 166 | 449 | 10.99 / 27.35 | 7.51 / 16.14 | 8.49 / 34.52 |
| validate_smith_foxtrot | small(<1KiB) | 463 | 743 | 9.27 / 15.88 | 7.48 / 10.16 | 5.85 / 7.62 |
| validate_smith_golf | small(<1KiB) | 516 | 796 | 9.25 / 16.98 | 6.43 / 15.25 | 5.96 / 9.41 |
| validate_smith_hotel | small(<1KiB) | 649 | 933 | 8.39 / 15.89 | 5.90 / 9.03 | 5.51 / 6.53 |
| validate_smith_india | small(<1KiB) | 685 | 965 | 8.72 / 11.38 | 5.70 / 9.18 | 5.47 / 6.85 |
| validate_smith_juliet | small(<1KiB) | 903 | 1186 | 9.42 / 13.69 | 6.19 / 6.91 | 5.72 / 7.19 |
| validate_smith_kilo | small(<1KiB) | 571 | 854 | 9.15 / 12.86 | 6.46 / 9.93 | 5.25 / 10.18 |
| validate_smith_lima | medium(1-8KiB) | 1158 | 1441 | 9.72 / 23.91 | 5.93 / 10.35 | 5.84 / 9.88 |
| add42 | small(<1KiB) | 80 | 365 | 9.62 / 11.19 | 5.88 / 8.16 | 6.10 / 10.96 |
| fib | small(<1KiB) | 141 | 494 | 8.83 / 12.13 | 6.25 / 10.35 | 6.07 / 7.96 |
| fib_slow | small(<1KiB) | 125 | 461 | 9.06 / 10.59 | 5.88 / 10.18 | 5.45 / 9.47 |
| import_side_effect | small(<1KiB) | 86 | 377 | 9.62 / 17.80 | 6.31 / 12.91 | 5.30 / 11.52 |
| print42 | medium(1-8KiB) | 7192 | 13276 | 40.54 / 74.23 | 11.29 / 15.09 | 7.90 / 11.80 |
| print_str | medium(1-8KiB) | 1693 | 3564 | 16.51 / 22.89 | 7.96 / 14.15 | 6.21 / 10.95 |
| large_1mib | large(>8KiB) | 1070954 | 1113032 | 963.48 / 1083.20 | 544.58 / 654.66 | 147.47 / 192.12 |

**Overall (p50 of per-module p50):** instrument 9.06 ms, verify 6.08 ms, bound 5.45 ms over 26 modules

| bucket | modules | instrument p50 | verify p50 | bound p50 |
| --- | --- | --- | --- | --- |
| large(>8KiB) | 1 | 963.48 ms | 544.58 ms | 147.47 ms |
| medium(1-8KiB) | 4 | 9.72 ms | 6.34 ms | 5.84 ms |
| small(<1KiB) | 21 | 8.72 ms | 5.88 ms | 5.30 ms |

**Peak RSS** on largest module `large_1mib.wasm` (1070954 B):

- instrument: 78304 KiB
- verify: 124784 KiB
- bound: 57728 KiB

**Long-run stability** on the same module: 40 consecutive instrument runs, first-quarter p50 1689.03 ms, last-quarter p50 1022.45 ms, drift -39.5%

## 运行时开销（V8，Phase 3）

```
runtime overhead (V8, 1000000 calls, each doing 10 i32.add):
  original: 14.3 ms
  metered:  44.8 ms
  ratio:    3.14x
```
