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
| coverage_control | small(<1KiB) | 259 | 775 | 4.85 / 4.90 | 3.07 / 3.15 | 2.75 / 2.92 |
| coverage_memory | small(<1KiB) | 260 | 562 | 4.32 / 4.43 | 2.86 / 3.12 | 2.61 / 2.81 |
| coverage_numeric | medium(1-8KiB) | 1197 | 1491 | 4.61 / 4.67 | 3.14 / 3.21 | 2.66 / 2.76 |
| coverage_table | small(<1KiB) | 148 | 447 | 4.25 / 4.40 | 2.90 / 3.06 | 2.59 / 2.98 |
| global_counter | small(<1KiB) | 68 | 356 | 4.17 / 4.21 | 2.81 / 2.97 | 2.57 / 2.68 |
| memory_hello | small(<1KiB) | 60 | 351 | 4.24 / 4.58 | 2.94 / 3.65 | 2.71 / 2.98 |
| simple_add | small(<1KiB) | 56 | 347 | 4.18 / 4.37 | 2.88 / 2.93 | 2.64 / 2.86 |
| validate_smith_alpha | small(<1KiB) | 154 | 428 | 4.23 / 4.26 | 2.85 / 3.18 | 2.60 / 2.87 |
| validate_smith_bravo | small(<1KiB) | 169 | 447 | 4.10 / 4.42 | 2.79 / 3.17 | 2.54 / 2.72 |
| validate_smith_charlie | small(<1KiB) | 283 | 605 | 4.26 / 4.39 | 2.87 / 3.10 | 2.62 / 2.74 |
| validate_smith_delta | small(<1KiB) | 323 | 603 | 4.13 / 4.20 | 2.75 / 2.93 | 2.48 / 2.58 |
| validate_smith_echo | small(<1KiB) | 166 | 449 | 4.08 / 4.55 | 2.73 / 2.89 | 2.47 / 2.65 |
| validate_smith_foxtrot | small(<1KiB) | 463 | 743 | 4.15 / 4.33 | 2.81 / 2.95 | 2.55 / 2.88 |
| validate_smith_golf | small(<1KiB) | 516 | 796 | 4.16 / 4.32 | 2.78 / 2.87 | 2.51 / 2.59 |
| validate_smith_hotel | small(<1KiB) | 649 | 933 | 4.42 / 4.91 | 2.98 / 3.30 | 2.58 / 2.70 |
| validate_smith_india | small(<1KiB) | 685 | 965 | 4.55 / 5.10 | 3.03 / 3.20 | 2.75 / 3.02 |
| validate_smith_juliet | small(<1KiB) | 903 | 1186 | 4.52 / 4.62 | 2.99 / 3.15 | 2.66 / 2.72 |
| validate_smith_kilo | small(<1KiB) | 571 | 854 | 4.47 / 4.64 | 3.00 / 3.19 | 2.68 / 2.84 |
| validate_smith_lima | medium(1-8KiB) | 1158 | 1441 | 4.35 / 4.66 | 2.84 / 3.15 | 2.50 / 2.71 |
| add42 | small(<1KiB) | 80 | 365 | 4.38 / 4.60 | 2.94 / 3.19 | 2.68 / 2.87 |
| fib | small(<1KiB) | 141 | 494 | 4.43 / 4.67 | 2.93 / 3.04 | 2.62 / 2.85 |
| fib_slow | small(<1KiB) | 125 | 461 | 4.52 / 4.70 | 3.05 / 3.24 | 2.72 / 2.86 |
| import_side_effect | small(<1KiB) | 86 | 377 | 4.42 / 4.55 | 2.97 / 3.16 | 2.73 / 2.85 |
| print42 | medium(1-8KiB) | 7192 | 13276 | 18.38 / 19.54 | 5.63 / 5.75 | 3.34 / 3.48 |
| print_str | medium(1-8KiB) | 1693 | 3564 | 8.00 / 8.39 | 3.50 / 3.74 | 2.78 / 2.95 |
| large_1mib | large(>8KiB) | 1070954 | 1113032 | 582.82 / 696.35 | 341.99 / 426.78 | 91.63 / 110.02 |

**Overall (p50 of per-module p50):** instrument 4.38 ms, verify 2.94 ms, bound 2.64 ms over 26 modules

| bucket | modules | instrument p50 | verify p50 | bound p50 |
| --- | --- | --- | --- | --- |
| large(>8KiB) | 1 | 582.82 ms | 341.99 ms | 91.63 ms |
| medium(1-8KiB) | 4 | 4.61 ms | 3.14 ms | 2.66 ms |
| small(<1KiB) | 21 | 4.26 ms | 2.90 ms | 2.62 ms |

**Peak RSS** on largest module `large_1mib.wasm` (1070954 B):

- instrument: 78240 KiB
- verify: 124720 KiB
- bound: 57680 KiB

**Long-run stability** on the same module: 40 consecutive instrument runs, first-quarter p50 580.08 ms, last-quarter p50 569.81 ms, drift -1.8%

## 运行时开销（V8，Phase 3）

```
runtime overhead (V8, 1000000 calls, each doing 10 i32.add):
  original: 8.6 ms
  metered:  23.1 ms
  ratio:    2.68x
```
