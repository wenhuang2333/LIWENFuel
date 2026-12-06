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
| coverage_control | small(<1KiB) | 259 | 775 | 4.20 / 4.42 | 2.57 / 2.68 | 2.31 / 2.50 |
| coverage_memory | small(<1KiB) | 260 | 562 | 3.92 / 4.18 | 2.64 / 2.80 | 2.40 / 2.74 |
| coverage_numeric | medium(1-8KiB) | 1197 | 1491 | 4.55 / 4.68 | 3.15 / 3.71 | 2.64 / 2.85 |
| coverage_table | small(<1KiB) | 148 | 447 | 4.36 / 4.61 | 2.99 / 3.07 | 2.74 / 2.89 |
| global_counter | small(<1KiB) | 68 | 356 | 4.47 / 4.55 | 3.05 / 3.48 | 2.73 / 2.99 |
| memory_hello | small(<1KiB) | 60 | 351 | 4.39 / 4.50 | 2.98 / 3.02 | 2.74 / 2.83 |
| simple_add | small(<1KiB) | 56 | 347 | 4.37 / 4.44 | 2.94 / 3.02 | 2.70 / 2.78 |
| validate_smith_alpha | small(<1KiB) | 154 | 428 | 4.48 / 4.64 | 3.01 / 3.20 | 2.77 / 3.03 |
| validate_smith_bravo | small(<1KiB) | 169 | 447 | 6.02 / 6.84 | 4.01 / 4.50 | 3.64 / 4.18 |
| validate_smith_charlie | small(<1KiB) | 283 | 605 | 6.18 / 17.49 | 4.48 / 4.58 | 3.89 / 4.26 |
| validate_smith_delta | small(<1KiB) | 323 | 603 | 6.41 / 6.70 | 4.29 / 4.55 | 3.91 / 4.01 |
| validate_smith_echo | small(<1KiB) | 166 | 449 | 6.51 / 15.28 | 4.51 / 4.98 | 3.99 / 4.14 |
| validate_smith_foxtrot | small(<1KiB) | 463 | 743 | 6.59 / 14.65 | 4.50 / 4.88 | 4.03 / 4.38 |
| validate_smith_golf | small(<1KiB) | 516 | 796 | 6.60 / 6.95 | 4.51 / 4.73 | 3.97 / 4.06 |
| validate_smith_hotel | small(<1KiB) | 649 | 933 | 6.54 / 6.88 | 4.37 / 9.10 | 3.96 / 4.73 |
| validate_smith_india | small(<1KiB) | 685 | 965 | 5.57 / 6.70 | 3.79 / 4.37 | 3.37 / 4.12 |
| validate_smith_juliet | small(<1KiB) | 903 | 1186 | 5.51 / 5.69 | 3.73 / 3.82 | 3.27 / 3.36 |
| validate_smith_kilo | small(<1KiB) | 571 | 854 | 5.51 / 5.61 | 3.75 / 3.76 | 3.35 / 3.38 |
| validate_smith_lima | medium(1-8KiB) | 1158 | 1441 | 5.61 / 5.97 | 3.70 / 4.17 | 3.26 / 4.19 |
| add42 | small(<1KiB) | 80 | 365 | 5.52 / 5.85 | 3.79 / 3.91 | 3.47 / 3.57 |
| fib | small(<1KiB) | 141 | 494 | 5.63 / 5.72 | 3.75 / 3.90 | 3.42 / 3.53 |
| fib_slow | small(<1KiB) | 125 | 461 | 5.59 / 6.04 | 3.72 / 3.80 | 3.26 / 3.48 |
| import_side_effect | small(<1KiB) | 86 | 377 | 4.99 / 5.71 | 3.39 / 3.79 | 3.06 / 3.35 |
| print42 | medium(1-8KiB) | 7192 | 13276 | 19.59 / 21.43 | 5.59 / 6.02 | 3.62 / 3.84 |
| print_str | medium(1-8KiB) | 1693 | 3564 | 8.43 / 8.78 | 3.71 / 3.87 | 2.94 / 3.04 |
| large_1mib | large(>8KiB) | 1070954 | 1113032 | 610.97 / 1000.45 | 347.97 / 623.41 | 90.45 / 172.91 |

**Overall (p50 of per-module p50):** instrument 5.59 ms, verify 3.75 ms, bound 3.35 ms over 26 modules

| bucket | modules | instrument p50 | verify p50 | bound p50 |
| --- | --- | --- | --- | --- |
| large(>8KiB) | 1 | 610.97 ms | 347.97 ms | 90.45 ms |
| medium(1-8KiB) | 4 | 5.61 ms | 3.70 ms | 2.94 ms |
| small(<1KiB) | 21 | 5.52 ms | 3.75 ms | 3.35 ms |

**Peak RSS** on largest module `large_1mib.wasm` (1070954 B):

- instrument: 78240 KiB
- verify: 124704 KiB
- bound: 57696 KiB

**Long-run stability** on the same module: 40 consecutive instrument runs, first-quarter p50 558.19 ms, last-quarter p50 575.73 ms, drift +3.1%

## 运行时开销（V8，Phase 3）

```
runtime overhead (V8, 1000000 calls, each doing 10 i32.add):
  original: 8.6 ms
  metered:  22.7 ms
  ratio:    2.66x
```
