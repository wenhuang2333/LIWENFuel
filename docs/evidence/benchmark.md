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
| coverage_control | small(<1KiB) | 259 | 775 | 4.50 / 4.64 | 2.73 / 2.88 | 2.41 / 2.61 |
| coverage_memory | small(<1KiB) | 260 | 562 | 3.92 / 3.99 | 2.70 / 2.89 | 2.41 / 2.59 |
| coverage_numeric | medium(1-8KiB) | 1197 | 1491 | 4.18 / 4.25 | 2.86 / 2.91 | 2.40 / 2.54 |
| coverage_table | small(<1KiB) | 148 | 447 | 3.87 / 3.96 | 2.64 / 2.75 | 2.38 / 2.60 |
| global_counter | small(<1KiB) | 68 | 356 | 3.81 / 3.89 | 2.58 / 2.65 | 2.35 / 2.40 |
| memory_hello | small(<1KiB) | 60 | 351 | 3.82 / 3.91 | 2.63 / 2.76 | 2.41 / 2.49 |
| simple_add | small(<1KiB) | 56 | 347 | 3.79 / 3.90 | 2.59 / 2.73 | 2.35 / 2.45 |
| validate_smith_alpha | small(<1KiB) | 154 | 428 | 3.91 / 4.03 | 2.65 / 2.72 | 2.37 / 2.69 |
| validate_smith_bravo | small(<1KiB) | 169 | 447 | 3.71 / 3.85 | 2.51 / 2.67 | 2.29 / 2.44 |
| validate_smith_charlie | small(<1KiB) | 283 | 605 | 3.93 / 4.05 | 2.61 / 2.69 | 2.37 / 2.51 |
| validate_smith_delta | small(<1KiB) | 323 | 603 | 3.78 / 3.92 | 2.51 / 2.69 | 2.25 / 2.30 |
| validate_smith_echo | small(<1KiB) | 166 | 449 | 3.76 / 3.81 | 2.51 / 2.68 | 2.26 / 2.38 |
| validate_smith_foxtrot | small(<1KiB) | 463 | 743 | 3.84 / 3.90 | 2.52 / 2.62 | 2.29 / 2.43 |
| validate_smith_golf | small(<1KiB) | 516 | 796 | 3.82 / 4.07 | 2.51 / 2.70 | 2.26 / 2.47 |
| validate_smith_hotel | small(<1KiB) | 649 | 933 | 3.80 / 3.95 | 2.53 / 2.62 | 2.26 / 2.31 |
| validate_smith_india | small(<1KiB) | 685 | 965 | 3.83 / 3.95 | 2.56 / 2.69 | 2.28 / 2.30 |
| validate_smith_juliet | small(<1KiB) | 903 | 1186 | 3.83 / 3.91 | 2.53 / 2.60 | 2.27 / 2.33 |
| validate_smith_kilo | small(<1KiB) | 571 | 854 | 3.81 / 3.85 | 2.54 / 2.60 | 2.26 / 2.40 |
| validate_smith_lima | medium(1-8KiB) | 1158 | 1441 | 3.94 / 3.98 | 2.57 / 2.74 | 2.28 / 2.34 |
| add42 | small(<1KiB) | 80 | 365 | 3.82 / 3.91 | 2.60 / 2.69 | 2.39 / 2.45 |
| fib | small(<1KiB) | 141 | 494 | 3.94 / 4.05 | 2.61 / 2.80 | 2.38 / 2.45 |
| fib_slow | small(<1KiB) | 125 | 461 | 4.00 / 4.06 | 2.61 / 2.72 | 2.38 / 2.42 |
| import_side_effect | small(<1KiB) | 86 | 377 | 3.84 / 4.04 | 2.62 / 2.70 | 2.45 / 2.73 |
| print42 | medium(1-8KiB) | 7192 | 13276 | 16.93 / 17.09 | 4.83 / 4.91 | 2.96 / 3.06 |
| print_str | medium(1-8KiB) | 1693 | 3564 | 7.37 / 7.62 | 3.27 / 3.52 | 2.56 / 2.59 |
| large_1mib | large(>8KiB) | 1070954 | 1113032 | 509.49 / 520.07 | 295.66 / 298.37 | 78.20 / 78.92 |

**Overall (p50 of per-module p50):** instrument 3.84 ms, verify 2.61 ms, bound 2.37 ms over 26 modules

| bucket | modules | instrument p50 | verify p50 | bound p50 |
| --- | --- | --- | --- | --- |
| large(>8KiB) | 1 | 509.49 ms | 295.66 ms | 78.20 ms |
| medium(1-8KiB) | 4 | 4.18 ms | 2.86 ms | 2.40 ms |
| small(<1KiB) | 21 | 3.83 ms | 2.59 ms | 2.35 ms |

**Peak RSS** on largest module `large_1mib.wasm` (1070954 B):

- instrument: 78288 KiB
- verify: 124816 KiB
- bound: 57744 KiB

**Long-run stability** on the same module: 40 consecutive instrument runs, first-quarter p50 509.31 ms, last-quarter p50 510.59 ms, drift +0.3%

## 运行时开销（V8，Phase 3）

```
runtime overhead (V8, 1000000 calls, each doing 10 i32.add):
  original: 7.5 ms
  metered:  19.8 ms
  ratio:    2.64x
```
