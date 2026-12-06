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
| coverage_control | small(<1KiB) | 259 | 775 | 5.48 / 6.03 | 3.57 / 3.92 | 3.10 / 3.26 |
| coverage_memory | small(<1KiB) | 260 | 562 | 4.88 / 5.06 | 3.41 / 3.77 | 3.06 / 3.14 |
| coverage_numeric | medium(1-8KiB) | 1197 | 1491 | 5.41 / 6.10 | 3.69 / 4.32 | 3.20 / 3.99 |
| coverage_table | small(<1KiB) | 148 | 447 | 5.81 / 6.00 | 4.36 / 5.14 | 3.60 / 4.44 |
| global_counter | small(<1KiB) | 68 | 356 | 5.07 / 5.40 | 3.54 / 3.93 | 3.11 / 3.44 |
| memory_hello | small(<1KiB) | 60 | 351 | 4.98 / 5.39 | 3.47 / 3.76 | 3.20 / 3.23 |
| simple_add | small(<1KiB) | 56 | 347 | 5.11 / 5.39 | 3.70 / 4.12 | 3.26 / 4.15 |
| validate_smith_alpha | small(<1KiB) | 154 | 428 | 5.69 / 6.06 | 4.29 / 4.36 | 3.74 / 4.01 |
| validate_smith_bravo | small(<1KiB) | 169 | 447 | 5.43 / 5.87 | 3.71 / 4.24 | 3.34 / 3.77 |
| validate_smith_charlie | small(<1KiB) | 283 | 605 | 5.70 / 5.96 | 3.91 / 4.43 | 3.51 / 3.75 |
| validate_smith_delta | small(<1KiB) | 323 | 603 | 5.57 / 5.92 | 3.76 / 4.14 | 3.32 / 3.78 |
| validate_smith_echo | small(<1KiB) | 166 | 449 | 5.52 / 11.86 | 3.76 / 4.23 | 3.41 / 3.58 |
| validate_smith_foxtrot | small(<1KiB) | 463 | 743 | 5.76 / 5.87 | 3.93 / 4.08 | 3.48 / 3.58 |
| validate_smith_golf | small(<1KiB) | 516 | 796 | 5.37 / 5.48 | 3.83 / 3.95 | 3.31 / 3.40 |
| validate_smith_hotel | small(<1KiB) | 649 | 933 | 5.56 / 5.77 | 3.79 / 4.50 | 3.39 / 4.43 |
| validate_smith_india | small(<1KiB) | 685 | 965 | 5.40 / 6.02 | 3.84 / 4.93 | 3.38 / 3.88 |
| validate_smith_juliet | small(<1KiB) | 903 | 1186 | 5.42 / 5.97 | 4.05 / 4.69 | 3.25 / 3.53 |
| validate_smith_kilo | small(<1KiB) | 571 | 854 | 5.28 / 5.85 | 3.50 / 4.16 | 3.23 / 3.57 |
| validate_smith_lima | medium(1-8KiB) | 1158 | 1441 | 5.40 / 6.58 | 3.60 / 4.31 | 3.16 / 3.89 |
| add42 | small(<1KiB) | 80 | 365 | 5.27 / 6.03 | 3.82 / 4.50 | 3.51 / 4.47 |
| fib | small(<1KiB) | 141 | 494 | 5.41 / 6.02 | 3.66 / 4.33 | 3.23 / 3.46 |
| fib_slow | small(<1KiB) | 125 | 461 | 5.47 / 6.27 | 3.56 / 4.20 | 3.30 / 3.87 |
| import_side_effect | small(<1KiB) | 86 | 377 | 5.40 / 6.39 | 3.56 / 3.93 | 3.22 / 3.93 |
| print42 | medium(1-8KiB) | 7192 | 13276 | 23.63 / 26.23 | 7.22 / 9.05 | 4.48 / 6.55 |
| print_str | medium(1-8KiB) | 1693 | 3564 | 11.63 / 12.77 | 5.56 / 6.29 | 4.55 / 6.77 |
| large_1mib | large(>8KiB) | 1070954 | 1113032 | 711.33 / 864.77 | 406.98 / 491.35 | 106.39 / 128.47 |

**Overall (p50 of per-module p50):** instrument 5.43 ms, verify 3.76 ms, bound 3.32 ms over 26 modules

| bucket | modules | instrument p50 | verify p50 | bound p50 |
| --- | --- | --- | --- | --- |
| large(>8KiB) | 1 | 711.33 ms | 406.98 ms | 106.39 ms |
| medium(1-8KiB) | 4 | 5.41 ms | 3.69 ms | 3.20 ms |
| small(<1KiB) | 21 | 5.42 ms | 3.76 ms | 3.31 ms |

**Peak RSS** on largest module `large_1mib.wasm` (1070954 B):

- instrument: 78240 KiB
- verify: 124736 KiB
- bound: 57696 KiB

**Long-run stability** on the same module: 40 consecutive instrument runs, first-quarter p50 855.12 ms, last-quarter p50 605.10 ms, drift -29.2%

## 运行时开销（V8，Phase 3）

```
runtime overhead (V8, 1000000 calls, each doing 10 i32.add):
  original: 13.4 ms
  metered:  46.1 ms
  ratio:    3.43x
```
