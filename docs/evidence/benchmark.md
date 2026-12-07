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
| coverage_control | small(<1KiB) | 259 | 775 | 4.58 / 5.14 | 2.86 / 3.37 | 2.61 / 2.98 |
| coverage_memory | small(<1KiB) | 260 | 562 | 4.36 / 4.73 | 3.02 / 3.25 | 2.63 / 2.88 |
| coverage_numeric | medium(1-8KiB) | 1197 | 1491 | 4.45 / 4.70 | 3.00 / 3.16 | 2.65 / 2.90 |
| coverage_table | small(<1KiB) | 148 | 447 | 3.91 / 4.14 | 2.67 / 2.89 | 2.42 / 2.62 |
| global_counter | small(<1KiB) | 68 | 356 | 3.85 / 4.18 | 2.67 / 2.87 | 2.40 / 2.68 |
| memory_hello | small(<1KiB) | 60 | 351 | 3.91 / 4.12 | 2.66 / 2.88 | 2.51 / 2.79 |
| simple_add | small(<1KiB) | 56 | 347 | 4.04 / 4.30 | 2.71 / 2.99 | 2.49 / 2.69 |
| validate_smith_alpha | small(<1KiB) | 154 | 428 | 3.92 / 4.24 | 2.76 / 2.96 | 2.46 / 2.59 |
| validate_smith_bravo | small(<1KiB) | 169 | 447 | 3.86 / 4.22 | 2.59 / 2.81 | 2.33 / 2.63 |
| validate_smith_charlie | small(<1KiB) | 283 | 605 | 4.05 / 4.49 | 2.71 / 3.00 | 2.47 / 2.91 |
| validate_smith_delta | small(<1KiB) | 323 | 603 | 3.96 / 4.08 | 2.61 / 2.83 | 2.37 / 2.53 |
| validate_smith_echo | small(<1KiB) | 166 | 449 | 4.01 / 4.52 | 2.59 / 2.98 | 2.30 / 2.48 |
| validate_smith_foxtrot | small(<1KiB) | 463 | 743 | 3.97 / 4.33 | 2.63 / 2.89 | 2.41 / 2.53 |
| validate_smith_golf | small(<1KiB) | 516 | 796 | 3.96 / 4.48 | 2.62 / 3.06 | 2.38 / 2.52 |
| validate_smith_hotel | small(<1KiB) | 649 | 933 | 4.07 / 4.30 | 2.65 / 2.88 | 2.37 / 2.50 |
| validate_smith_india | small(<1KiB) | 685 | 965 | 3.96 / 4.17 | 2.68 / 2.77 | 2.34 / 2.76 |
| validate_smith_juliet | small(<1KiB) | 903 | 1186 | 4.04 / 4.39 | 2.62 / 2.90 | 2.36 / 2.56 |
| validate_smith_kilo | small(<1KiB) | 571 | 854 | 4.09 / 4.26 | 2.73 / 2.86 | 2.40 / 2.65 |
| validate_smith_lima | medium(1-8KiB) | 1158 | 1441 | 3.97 / 4.26 | 2.66 / 2.93 | 2.33 / 2.52 |
| add42 | small(<1KiB) | 80 | 365 | 3.99 / 4.22 | 2.79 / 2.91 | 2.54 / 2.89 |
| fib | small(<1KiB) | 141 | 494 | 4.40 / 4.57 | 2.88 / 3.18 | 2.67 / 3.53 |
| fib_slow | small(<1KiB) | 125 | 461 | 4.05 / 4.42 | 2.76 / 3.11 | 2.47 / 2.65 |
| import_side_effect | small(<1KiB) | 86 | 377 | 4.02 / 4.34 | 2.76 / 2.89 | 2.48 / 2.63 |
| print42 | medium(1-8KiB) | 7192 | 13276 | 17.53 / 18.38 | 4.94 / 5.45 | 3.11 / 3.25 |
| print_str | medium(1-8KiB) | 1693 | 3564 | 8.18 / 8.71 | 3.69 / 4.73 | 2.89 / 3.31 |
| large_1mib | large(>8KiB) | 1070954 | 1113032 | 542.63 / 557.30 | 311.07 / 330.81 | 79.96 / 87.98 |

**Overall (p50 of per-module p50):** instrument 4.04 ms, verify 2.71 ms, bound 2.47 ms over 26 modules

| bucket | modules | instrument p50 | verify p50 | bound p50 |
| --- | --- | --- | --- | --- |
| large(>8KiB) | 1 | 542.63 ms | 311.07 ms | 79.96 ms |
| medium(1-8KiB) | 4 | 4.45 ms | 3.00 ms | 2.65 ms |
| small(<1KiB) | 21 | 4.01 ms | 2.68 ms | 2.42 ms |

**Peak RSS** on largest module `large_1mib.wasm` (1070954 B):

- instrument: 78208 KiB
- verify: 124720 KiB
- bound: 57680 KiB

**Long-run stability** on the same module: 40 consecutive instrument runs, first-quarter p50 528.02 ms, last-quarter p50 511.99 ms, drift -3.0%

## 运行时开销（V8，Phase 3）

```
runtime overhead (V8, 1000000 calls, each doing 10 i32.add):
  original: 7.2 ms
  metered:  23.2 ms
  ratio:    3.23x
```
