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
| coverage_control | small(<1KiB) | 259 | 775 | 4.16 / 4.42 | 2.64 / 2.98 | 2.38 / 2.57 |
| coverage_memory | small(<1KiB) | 260 | 562 | 3.71 / 4.64 | 2.55 / 2.71 | 2.31 / 2.55 |
| coverage_numeric | medium(1-8KiB) | 1197 | 1491 | 3.81 / 3.97 | 2.62 / 2.75 | 2.26 / 2.37 |
| coverage_table | small(<1KiB) | 148 | 447 | 3.43 / 3.81 | 2.37 / 2.63 | 2.18 / 2.26 |
| global_counter | small(<1KiB) | 68 | 356 | 3.39 / 3.56 | 2.39 / 2.51 | 2.14 / 2.17 |
| memory_hello | small(<1KiB) | 60 | 351 | 3.48 / 3.63 | 2.39 / 2.49 | 2.20 / 2.29 |
| simple_add | small(<1KiB) | 56 | 347 | 3.48 / 3.58 | 2.36 / 2.48 | 2.13 / 2.29 |
| validate_smith_alpha | small(<1KiB) | 154 | 428 | 3.44 / 3.56 | 2.37 / 2.47 | 2.13 / 2.19 |
| validate_smith_bravo | small(<1KiB) | 169 | 447 | 3.35 / 3.48 | 2.29 / 2.42 | 2.15 / 2.19 |
| validate_smith_charlie | small(<1KiB) | 283 | 605 | 3.50 / 3.65 | 2.41 / 2.51 | 2.17 / 2.39 |
| validate_smith_delta | small(<1KiB) | 323 | 603 | 3.45 / 3.48 | 2.30 / 2.43 | 2.05 / 2.47 |
| validate_smith_echo | small(<1KiB) | 166 | 449 | 3.40 / 3.57 | 2.35 / 2.44 | 2.08 / 2.19 |
| validate_smith_foxtrot | small(<1KiB) | 463 | 743 | 3.42 / 3.54 | 2.33 / 2.38 | 2.09 / 2.17 |
| validate_smith_golf | small(<1KiB) | 516 | 796 | 3.42 / 3.51 | 2.30 / 2.40 | 2.04 / 2.11 |
| validate_smith_hotel | small(<1KiB) | 649 | 933 | 3.35 / 3.48 | 2.29 / 2.61 | 2.04 / 2.18 |
| validate_smith_india | small(<1KiB) | 685 | 965 | 3.41 / 3.58 | 2.31 / 2.38 | 2.07 / 2.28 |
| validate_smith_juliet | small(<1KiB) | 903 | 1186 | 3.43 / 3.58 | 2.27 / 2.47 | 2.04 / 2.11 |
| validate_smith_kilo | small(<1KiB) | 571 | 854 | 3.54 / 7.32 | 2.35 / 3.79 | 2.10 / 2.73 |
| validate_smith_lima | medium(1-8KiB) | 1158 | 1441 | 3.49 / 3.62 | 2.40 / 2.54 | 2.09 / 2.21 |
| add42 | small(<1KiB) | 80 | 365 | 3.46 / 3.56 | 2.32 / 2.68 | 2.10 / 2.18 |
| fib | small(<1KiB) | 141 | 494 | 3.54 / 3.64 | 2.38 / 2.51 | 2.15 / 2.24 |
| fib_slow | small(<1KiB) | 125 | 461 | 3.58 / 7.04 | 2.30 / 2.43 | 2.16 / 2.27 |
| import_side_effect | small(<1KiB) | 86 | 377 | 3.45 / 4.62 | 2.38 / 2.54 | 2.19 / 2.32 |
| print42 | medium(1-8KiB) | 7192 | 13276 | 14.64 / 14.83 | 4.28 / 4.40 | 2.64 / 2.80 |
| print_str | medium(1-8KiB) | 1693 | 3564 | 6.41 / 6.76 | 2.87 / 3.07 | 2.30 / 2.42 |
| large_1mib | large(>8KiB) | 1070954 | 1113032 | 426.71 / 450.11 | 246.01 / 274.33 | 65.96 / 73.22 |

**Overall (p50 of per-module p50):** instrument 3.48 ms, verify 2.37 ms, bound 2.15 ms over 26 modules

| bucket | modules | instrument p50 | verify p50 | bound p50 |
| --- | --- | --- | --- | --- |
| large(>8KiB) | 1 | 426.71 ms | 246.01 ms | 65.96 ms |
| medium(1-8KiB) | 4 | 3.81 ms | 2.62 ms | 2.26 ms |
| small(<1KiB) | 21 | 3.45 ms | 2.35 ms | 2.13 ms |

**Peak RSS** on largest module `large_1mib.wasm` (1070954 B):

- instrument: 78240 KiB
- verify: 124688 KiB
- bound: 57648 KiB

**Long-run stability** on the same module: 40 consecutive instrument runs, first-quarter p50 468.65 ms, last-quarter p50 457.88 ms, drift -2.3%

## 运行时开销（V8，Phase 3）

```
runtime overhead (V8, 1000000 calls, each doing 10 i32.add):
  original: 5.8 ms
  metered:  16.2 ms
  ratio:    2.78x
```
