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
| coverage_control | small(<1KiB) | 259 | 775 | 4.49 / 4.62 | 2.76 / 2.84 | 2.54 / 2.68 |
| coverage_memory | small(<1KiB) | 260 | 562 | 3.91 / 4.44 | 2.69 / 2.89 | 2.49 / 2.61 |
| coverage_numeric | medium(1-8KiB) | 1197 | 1491 | 4.17 / 4.24 | 2.77 / 2.89 | 2.43 / 2.47 |
| coverage_table | small(<1KiB) | 148 | 447 | 3.83 / 3.98 | 2.67 / 2.82 | 2.39 / 2.58 |
| global_counter | small(<1KiB) | 68 | 356 | 3.88 / 3.94 | 2.62 / 2.85 | 2.44 / 2.48 |
| memory_hello | small(<1KiB) | 60 | 351 | 3.87 / 3.92 | 2.65 / 2.73 | 2.41 / 2.48 |
| simple_add | small(<1KiB) | 56 | 347 | 3.79 / 3.94 | 2.58 / 2.86 | 2.37 / 2.44 |
| validate_smith_alpha | small(<1KiB) | 154 | 428 | 3.84 / 3.96 | 2.61 / 2.70 | 2.40 / 2.45 |
| validate_smith_bravo | small(<1KiB) | 169 | 447 | 3.73 / 3.82 | 2.48 / 2.58 | 2.23 / 2.37 |
| validate_smith_charlie | small(<1KiB) | 283 | 605 | 3.87 / 4.17 | 2.62 / 2.74 | 2.41 / 2.58 |
| validate_smith_delta | small(<1KiB) | 323 | 603 | 3.80 / 4.01 | 2.57 / 2.65 | 2.29 / 2.40 |
| validate_smith_echo | small(<1KiB) | 166 | 449 | 3.79 / 3.95 | 2.48 / 2.68 | 2.26 / 2.41 |
| validate_smith_foxtrot | small(<1KiB) | 463 | 743 | 3.88 / 4.02 | 2.50 / 2.93 | 2.28 / 2.50 |
| validate_smith_golf | small(<1KiB) | 516 | 796 | 3.84 / 3.96 | 2.56 / 2.61 | 2.23 / 2.36 |
| validate_smith_hotel | small(<1KiB) | 649 | 933 | 3.76 / 4.15 | 2.53 / 2.83 | 2.25 / 2.47 |
| validate_smith_india | small(<1KiB) | 685 | 965 | 3.95 / 4.33 | 2.64 / 2.99 | 2.35 / 2.66 |
| validate_smith_juliet | small(<1KiB) | 903 | 1186 | 3.94 / 4.11 | 2.66 / 2.78 | 2.37 / 2.49 |
| validate_smith_kilo | small(<1KiB) | 571 | 854 | 3.89 / 4.02 | 2.58 / 2.69 | 2.33 / 2.47 |
| validate_smith_lima | medium(1-8KiB) | 1158 | 1441 | 3.91 / 3.97 | 2.53 / 2.68 | 2.27 / 2.34 |
| add42 | small(<1KiB) | 80 | 365 | 3.90 / 4.13 | 2.67 / 2.70 | 2.39 / 2.54 |
| fib | small(<1KiB) | 141 | 494 | 4.05 / 4.14 | 2.71 / 2.78 | 2.45 / 2.60 |
| fib_slow | small(<1KiB) | 125 | 461 | 4.00 / 4.12 | 2.65 / 2.78 | 2.39 / 2.55 |
| import_side_effect | small(<1KiB) | 86 | 377 | 3.92 / 4.09 | 2.69 / 2.78 | 2.46 / 2.53 |
| print42 | medium(1-8KiB) | 7192 | 13276 | 17.24 / 17.41 | 4.86 / 5.11 | 2.99 / 3.08 |
| print_str | medium(1-8KiB) | 1693 | 3564 | 7.50 / 7.96 | 3.30 / 3.64 | 2.62 / 3.02 |
| large_1mib | large(>8KiB) | 1070954 | 1113032 | 512.46 / 610.92 | 298.04 / 319.01 | 80.61 / 84.93 |

**Overall (p50 of per-module p50):** instrument 3.90 ms, verify 2.65 ms, bound 2.39 ms over 26 modules

| bucket | modules | instrument p50 | verify p50 | bound p50 |
| --- | --- | --- | --- | --- |
| large(>8KiB) | 1 | 512.46 ms | 298.04 ms | 80.61 ms |
| medium(1-8KiB) | 4 | 4.17 ms | 2.77 ms | 2.43 ms |
| small(<1KiB) | 21 | 3.88 ms | 2.62 ms | 2.39 ms |

**Peak RSS** on largest module `large_1mib.wasm` (1070954 B):

- instrument: 78288 KiB
- verify: 124768 KiB
- bound: 57728 KiB

**Long-run stability** on the same module: 40 consecutive instrument runs, first-quarter p50 516.61 ms, last-quarter p50 507.39 ms, drift -1.8%

## 运行时开销（V8，Phase 3）

```
runtime overhead (V8, 1000000 calls, each doing 10 i32.add):
  original: 7.5 ms
  metered:  19.9 ms
  ratio:    2.65x
```
