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
| coverage_control | small(<1KiB) | 259 | 775 | 4.49 / 4.66 | 2.75 / 2.87 | 2.52 / 2.67 |
| coverage_memory | small(<1KiB) | 260 | 562 | 3.95 / 4.06 | 2.72 / 2.79 | 2.41 / 2.55 |
| coverage_numeric | medium(1-8KiB) | 1197 | 1491 | 4.27 / 4.51 | 2.97 / 3.25 | 2.50 / 2.79 |
| coverage_table | small(<1KiB) | 148 | 447 | 3.88 / 3.97 | 2.65 / 2.79 | 2.41 / 2.51 |
| global_counter | small(<1KiB) | 68 | 356 | 3.81 / 3.91 | 2.60 / 2.72 | 2.44 / 2.54 |
| memory_hello | small(<1KiB) | 60 | 351 | 3.93 / 4.05 | 2.66 / 2.78 | 2.44 / 2.48 |
| simple_add | small(<1KiB) | 56 | 347 | 3.88 / 3.99 | 2.64 / 2.69 | 2.41 / 2.58 |
| validate_smith_alpha | small(<1KiB) | 154 | 428 | 3.88 / 4.07 | 2.68 / 2.81 | 2.44 / 2.46 |
| validate_smith_bravo | small(<1KiB) | 169 | 447 | 3.79 / 3.89 | 2.56 / 2.74 | 2.33 / 2.49 |
| validate_smith_charlie | small(<1KiB) | 283 | 605 | 3.87 / 4.00 | 2.61 / 2.73 | 2.43 / 2.52 |
| validate_smith_delta | small(<1KiB) | 323 | 603 | 3.80 / 3.89 | 2.53 / 2.64 | 2.25 / 2.36 |
| validate_smith_echo | small(<1KiB) | 166 | 449 | 3.78 / 3.99 | 2.58 / 2.61 | 2.33 / 2.41 |
| validate_smith_foxtrot | small(<1KiB) | 463 | 743 | 3.82 / 3.92 | 2.60 / 2.69 | 2.30 / 2.43 |
| validate_smith_golf | small(<1KiB) | 516 | 796 | 3.86 / 3.97 | 2.58 / 2.65 | 2.33 / 2.38 |
| validate_smith_hotel | small(<1KiB) | 649 | 933 | 3.89 / 4.25 | 2.63 / 2.80 | 2.32 / 2.44 |
| validate_smith_india | small(<1KiB) | 685 | 965 | 3.86 / 4.01 | 2.60 / 2.70 | 2.29 / 2.38 |
| validate_smith_juliet | small(<1KiB) | 903 | 1186 | 3.96 / 4.08 | 2.61 / 2.94 | 2.29 / 2.59 |
| validate_smith_kilo | small(<1KiB) | 571 | 854 | 3.90 / 3.97 | 2.63 / 2.70 | 2.28 / 2.36 |
| validate_smith_lima | medium(1-8KiB) | 1158 | 1441 | 3.89 / 4.10 | 2.58 / 2.68 | 2.31 / 2.42 |
| add42 | small(<1KiB) | 80 | 365 | 3.85 / 4.03 | 2.67 / 3.04 | 2.45 / 2.52 |
| fib | small(<1KiB) | 141 | 494 | 4.03 / 4.15 | 2.67 / 2.85 | 2.46 / 2.71 |
| fib_slow | small(<1KiB) | 125 | 461 | 4.00 / 4.38 | 2.72 / 2.97 | 2.44 / 2.73 |
| import_side_effect | small(<1KiB) | 86 | 377 | 3.95 / 4.05 | 2.63 / 2.75 | 2.44 / 2.62 |
| print42 | medium(1-8KiB) | 7192 | 13276 | 16.99 / 17.48 | 4.83 / 4.99 | 2.95 / 3.08 |
| print_str | medium(1-8KiB) | 1693 | 3564 | 7.45 / 7.84 | 3.25 / 3.56 | 2.64 / 2.89 |
| large_1mib | large(>8KiB) | 1070954 | 1113032 | 507.95 / 519.84 | 298.40 / 309.79 | 78.22 / 79.98 |

**Overall (p50 of per-module p50):** instrument 3.89 ms, verify 2.64 ms, bound 2.43 ms over 26 modules

| bucket | modules | instrument p50 | verify p50 | bound p50 |
| --- | --- | --- | --- | --- |
| large(>8KiB) | 1 | 507.95 ms | 298.40 ms | 78.22 ms |
| medium(1-8KiB) | 4 | 4.27 ms | 2.97 ms | 2.50 ms |
| small(<1KiB) | 21 | 3.88 ms | 2.63 ms | 2.41 ms |

**Peak RSS** on largest module `large_1mib.wasm` (1070954 B):

- instrument: 78256 KiB
- verify: 124704 KiB
- bound: 57664 KiB

**Long-run stability** on the same module: 40 consecutive instrument runs, first-quarter p50 508.84 ms, last-quarter p50 510.76 ms, drift +0.4%

## 运行时开销（V8，Phase 3）

```
runtime overhead (V8, 1000000 calls, each doing 10 i32.add):
  original: 7.5 ms
  metered:  20.2 ms
  ratio:    2.69x
```
