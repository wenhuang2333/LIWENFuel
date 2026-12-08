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
| coverage_control | small(<1KiB) | 259 | 775 | 11.12 / 15.35 | 7.90 / 14.05 | 6.75 / 13.90 |
| coverage_memory | small(<1KiB) | 260 | 562 | 10.26 / 14.90 | 7.22 / 9.70 | 6.56 / 7.75 |
| coverage_numeric | medium(1-8KiB) | 1197 | 1491 | 10.85 / 11.71 | 8.68 / 10.55 | 6.94 / 8.82 |
| coverage_table | small(<1KiB) | 148 | 447 | 10.07 / 12.23 | 7.36 / 9.29 | 6.64 / 9.21 |
| global_counter | small(<1KiB) | 68 | 356 | 10.13 / 14.74 | 7.29 / 15.43 | 7.10 / 15.33 |
| memory_hello | small(<1KiB) | 60 | 351 | 10.72 / 13.74 | 7.43 / 12.11 | 7.10 / 9.14 |
| simple_add | small(<1KiB) | 56 | 347 | 11.79 / 16.96 | 7.53 / 15.47 | 6.97 / 8.73 |
| validate_smith_alpha | small(<1KiB) | 154 | 428 | 11.14 / 20.48 | 11.22 / 16.63 | 8.98 / 28.36 |
| validate_smith_bravo | small(<1KiB) | 169 | 447 | 8.93 / 13.21 | 7.37 / 15.83 | 6.18 / 11.93 |
| validate_smith_charlie | small(<1KiB) | 283 | 605 | 8.98 / 11.18 | 6.88 / 10.16 | 5.71 / 11.79 |
| validate_smith_delta | small(<1KiB) | 323 | 603 | 8.18 / 11.02 | 5.76 / 18.15 | 5.01 / 6.19 |
| validate_smith_echo | small(<1KiB) | 166 | 449 | 9.01 / 18.27 | 6.40 / 8.36 | 5.94 / 10.43 |
| validate_smith_foxtrot | small(<1KiB) | 463 | 743 | 8.49 / 12.26 | 6.14 / 8.75 | 5.15 / 10.22 |
| validate_smith_golf | small(<1KiB) | 516 | 796 | 8.95 / 12.28 | 7.68 / 10.44 | 5.44 / 9.83 |
| validate_smith_hotel | small(<1KiB) | 649 | 933 | 8.41 / 15.68 | 5.53 / 9.31 | 4.78 / 6.82 |
| validate_smith_india | small(<1KiB) | 685 | 965 | 9.35 / 11.88 | 5.94 / 8.87 | 5.75 / 9.41 |
| validate_smith_juliet | small(<1KiB) | 903 | 1186 | 8.56 / 12.49 | 5.94 / 17.76 | 4.79 / 5.34 |
| validate_smith_kilo | small(<1KiB) | 571 | 854 | 8.57 / 64.22 | 6.24 / 9.64 | 5.42 / 6.40 |
| validate_smith_lima | medium(1-8KiB) | 1158 | 1441 | 8.39 / 8.75 | 5.80 / 7.89 | 5.23 / 6.92 |
| add42 | small(<1KiB) | 80 | 365 | 8.78 / 16.03 | 6.15 / 14.11 | 5.45 / 10.99 |
| fib | small(<1KiB) | 141 | 494 | 8.54 / 10.43 | 5.96 / 9.96 | 5.60 / 9.79 |
| fib_slow | small(<1KiB) | 125 | 461 | 8.83 / 11.06 | 6.07 / 9.33 | 5.43 / 5.70 |
| import_side_effect | small(<1KiB) | 86 | 377 | 8.72 / 15.16 | 5.85 / 8.92 | 5.57 / 6.09 |
| print42 | medium(1-8KiB) | 7192 | 13276 | 33.68 / 37.93 | 10.13 / 13.57 | 6.67 / 8.66 |
| print_str | medium(1-8KiB) | 1693 | 3564 | 14.74 / 20.71 | 6.44 / 11.02 | 5.53 / 14.80 |
| large_1mib | large(>8KiB) | 1070954 | 1113032 | 1120.53 / 1420.31 | 648.87 / 825.81 | 172.92 / 222.00 |

**Overall (p50 of per-module p50):** instrument 9.01 ms, verify 6.88 ms, bound 5.75 ms over 26 modules

| bucket | modules | instrument p50 | verify p50 | bound p50 |
| --- | --- | --- | --- | --- |
| large(>8KiB) | 1 | 1120.53 ms | 648.87 ms | 172.92 ms |
| medium(1-8KiB) | 4 | 10.85 ms | 6.44 ms | 5.53 ms |
| small(<1KiB) | 21 | 8.95 ms | 6.40 ms | 5.71 ms |

**Peak RSS** on largest module `large_1mib.wasm` (1070954 B):

- instrument: 77968 KiB
- verify: 124720 KiB
- bound: 57696 KiB

**Long-run stability** on the same module: 40 consecutive instrument runs, first-quarter p50 1176.24 ms, last-quarter p50 1028.16 ms, drift -12.6%

## 运行时开销（V8，Phase 3）

```
runtime overhead (V8, 1000000 calls, each doing 10 i32.add):
  original: 13.3 ms
  metered:  44.9 ms
  ratio:    3.38x
```
