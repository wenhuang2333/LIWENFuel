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
| coverage_control | small(<1KiB) | 259 | 775 | 4.43 / 4.71 | 2.81 / 2.96 | 2.49 / 2.73 |
| coverage_memory | small(<1KiB) | 260 | 562 | 4.00 / 4.08 | 2.74 / 2.86 | 2.45 / 2.57 |
| coverage_numeric | medium(1-8KiB) | 1197 | 1491 | 4.22 / 4.32 | 2.84 / 2.93 | 2.48 / 2.53 |
| coverage_table | small(<1KiB) | 148 | 447 | 3.84 / 4.08 | 2.61 / 2.65 | 2.37 / 2.75 |
| global_counter | small(<1KiB) | 68 | 356 | 3.85 / 3.94 | 2.61 / 2.78 | 2.39 / 2.56 |
| memory_hello | small(<1KiB) | 60 | 351 | 3.83 / 3.92 | 2.65 / 2.69 | 2.41 / 2.52 |
| simple_add | small(<1KiB) | 56 | 347 | 3.88 / 3.97 | 2.60 / 2.91 | 2.40 / 2.47 |
| validate_smith_alpha | small(<1KiB) | 154 | 428 | 3.87 / 4.02 | 2.62 / 2.76 | 2.40 / 2.77 |
| validate_smith_bravo | small(<1KiB) | 169 | 447 | 3.75 / 3.81 | 2.53 / 2.60 | 2.29 / 2.40 |
| validate_smith_charlie | small(<1KiB) | 283 | 605 | 3.92 / 4.01 | 2.65 / 2.75 | 2.39 / 2.50 |
| validate_smith_delta | small(<1KiB) | 323 | 603 | 3.79 / 3.85 | 2.52 / 2.61 | 2.26 / 2.31 |
| validate_smith_echo | small(<1KiB) | 166 | 449 | 3.74 / 3.86 | 2.50 / 2.77 | 2.26 / 2.37 |
| validate_smith_foxtrot | small(<1KiB) | 463 | 743 | 3.87 / 4.01 | 2.62 / 2.73 | 2.30 / 2.51 |
| validate_smith_golf | small(<1KiB) | 516 | 796 | 3.88 / 4.03 | 2.58 / 2.79 | 2.31 / 2.47 |
| validate_smith_hotel | small(<1KiB) | 649 | 933 | 3.83 / 3.89 | 2.58 / 2.71 | 2.29 / 2.32 |
| validate_smith_india | small(<1KiB) | 685 | 965 | 3.88 / 4.01 | 2.62 / 2.76 | 2.29 / 2.43 |
| validate_smith_juliet | small(<1KiB) | 903 | 1186 | 3.87 / 3.97 | 2.56 / 2.63 | 2.30 / 2.40 |
| validate_smith_kilo | small(<1KiB) | 571 | 854 | 3.76 / 3.87 | 2.54 / 2.58 | 2.24 / 2.31 |
| validate_smith_lima | medium(1-8KiB) | 1158 | 1441 | 3.92 / 4.04 | 2.62 / 2.79 | 2.25 / 2.38 |
| add42 | small(<1KiB) | 80 | 365 | 3.89 / 4.05 | 2.64 / 2.98 | 2.43 / 2.64 |
| fib | small(<1KiB) | 141 | 494 | 3.99 / 4.13 | 2.67 / 2.72 | 2.43 / 2.46 |
| fib_slow | small(<1KiB) | 125 | 461 | 3.99 / 4.30 | 2.63 / 2.67 | 2.40 / 2.64 |
| import_side_effect | small(<1KiB) | 86 | 377 | 3.96 / 4.06 | 2.68 / 2.77 | 2.39 / 2.49 |
| print42 | medium(1-8KiB) | 7192 | 13276 | 17.00 / 17.24 | 4.89 / 5.31 | 3.00 / 3.06 |
| print_str | medium(1-8KiB) | 1693 | 3564 | 7.61 / 9.55 | 3.24 / 3.78 | 2.70 / 2.94 |
| large_1mib | large(>8KiB) | 1070954 | 1113032 | 513.45 / 540.11 | 297.72 / 303.32 | 78.68 / 81.16 |

**Overall (p50 of per-module p50):** instrument 3.88 ms, verify 2.62 ms, bound 2.39 ms over 26 modules

| bucket | modules | instrument p50 | verify p50 | bound p50 |
| --- | --- | --- | --- | --- |
| large(>8KiB) | 1 | 513.45 ms | 297.72 ms | 78.68 ms |
| medium(1-8KiB) | 4 | 4.22 ms | 2.84 ms | 2.48 ms |
| small(<1KiB) | 21 | 3.87 ms | 2.62 ms | 2.39 ms |

**Peak RSS** on largest module `large_1mib.wasm` (1070954 B):

- instrument: 78256 KiB
- verify: 124736 KiB
- bound: 57728 KiB

**Long-run stability** on the same module: 40 consecutive instrument runs, first-quarter p50 513.13 ms, last-quarter p50 507.66 ms, drift -1.1%

## 运行时开销（V8，Phase 3）

```
runtime overhead (V8, 1000000 calls, each doing 10 i32.add):
  original: 7.5 ms
  metered:  19.9 ms
  ratio:    2.65x
```
