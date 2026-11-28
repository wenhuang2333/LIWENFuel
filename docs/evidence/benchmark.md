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
| coverage_control | small(<1KiB) | 259 | 775 | 3.65 / 3.75 | 2.27 / 2.38 | 1.99 / 2.06 |
| coverage_memory | small(<1KiB) | 260 | 562 | 3.73 / 3.95 | 2.36 / 2.51 | 2.13 / 2.44 |
| coverage_numeric | medium(1-8KiB) | 1197 | 1491 | 3.63 / 3.94 | 2.59 / 2.82 | 2.07 / 2.16 |
| coverage_reference | small(<1KiB) | 128 | 456 | 3.28 / 3.41 | 2.24 / 2.46 | 1.99 / 2.05 |
| coverage_table | small(<1KiB) | 148 | 447 | 3.40 / 3.47 | 2.15 / 2.28 | 2.00 / 2.16 |
| global_counter | small(<1KiB) | 68 | 356 | 3.38 / 3.67 | 2.30 / 2.43 | 2.15 / 2.49 |
| memory_hello | small(<1KiB) | 60 | 351 | 3.38 / 5.01 | 2.34 / 2.45 | 2.29 / 2.44 |
| simple_add | small(<1KiB) | 56 | 347 | 3.32 / 3.51 | 2.34 / 2.53 | 2.15 / 2.42 |
| validate_smith_alpha | small(<1KiB) | 154 | 428 | 3.34 / 3.62 | 2.33 / 2.44 | 2.20 / 2.28 |
| validate_smith_bravo | small(<1KiB) | 169 | 447 | 3.29 / 3.59 | 2.29 / 2.51 | 2.11 / 2.25 |
| validate_smith_charlie | small(<1KiB) | 283 | 605 | 3.57 / 3.81 | 2.33 / 2.51 | 2.14 / 2.41 |
| validate_smith_delta | small(<1KiB) | 323 | 603 | 3.34 / 3.53 | 2.35 / 2.57 | 2.11 / 2.26 |
| validate_smith_echo | small(<1KiB) | 166 | 449 | 3.24 / 3.54 | 2.18 / 2.90 | 2.04 / 2.18 |
| validate_smith_foxtrot | small(<1KiB) | 463 | 743 | 3.11 / 3.54 | 2.14 / 2.41 | 1.88 / 2.16 |
| validate_smith_golf | small(<1KiB) | 516 | 796 | 3.14 / 3.46 | 2.15 / 2.16 | 1.94 / 2.04 |
| validate_smith_hotel | small(<1KiB) | 649 | 933 | 3.30 / 3.63 | 2.22 / 2.57 | 1.99 / 2.22 |
| validate_smith_india | small(<1KiB) | 685 | 965 | 3.33 / 3.59 | 2.30 / 2.77 | 1.99 / 2.21 |
| validate_smith_juliet | small(<1KiB) | 903 | 1186 | 3.41 / 3.97 | 2.58 / 3.24 | 2.06 / 3.17 |
| validate_smith_kilo | small(<1KiB) | 571 | 854 | 3.55 / 4.22 | 2.36 / 2.92 | 2.07 / 2.74 |
| validate_smith_lima | medium(1-8KiB) | 1158 | 1441 | 3.44 / 3.59 | 2.28 / 2.49 | 2.05 / 2.35 |
| add42 | small(<1KiB) | 80 | 365 | 3.41 / 3.68 | 2.30 / 2.42 | 2.17 / 2.43 |
| fib | small(<1KiB) | 141 | 494 | 3.68 / 3.87 | 2.32 / 2.44 | 2.22 / 2.30 |
| fib_slow | small(<1KiB) | 125 | 461 | 3.41 / 3.53 | 2.39 / 2.66 | 2.31 / 2.64 |
| import_side_effect | small(<1KiB) | 86 | 377 | 3.32 / 3.41 | 2.28 / 2.70 | 2.02 / 2.22 |
| print42 | medium(1-8KiB) | 7192 | 13276 | 14.74 / 14.84 | 4.38 / 4.50 | 2.61 / 2.90 |
| print_str | medium(1-8KiB) | 1693 | 3564 | 6.42 / 6.65 | 2.98 / 3.32 | 2.30 / 2.60 |
| large_1mib | large(>8KiB) | 1070954 | 1113032 | 440.59 / 455.19 | 251.59 / 266.41 | 66.62 / 72.52 |

**Overall (p50 of per-module p50):** instrument 3.40 ms, verify 2.32 ms, bound 2.11 ms over 27 modules

| bucket | modules | instrument p50 | verify p50 | bound p50 |
| --- | --- | --- | --- | --- |
| large(>8KiB) | 1 | 440.59 ms | 251.59 ms | 66.62 ms |
| medium(1-8KiB) | 4 | 3.63 ms | 2.59 ms | 2.07 ms |
| small(<1KiB) | 22 | 3.38 ms | 2.30 ms | 2.11 ms |

**Peak RSS** on largest module `large_1mib.wasm` (1070954 B):

- instrument: 76464 KiB
- verify: 123952 KiB
- bound: 56912 KiB

**Long-run stability** on the same module: 40 consecutive instrument runs, first-quarter p50 461.65 ms, last-quarter p50 412.62 ms, drift -10.6%

## 运行时开销（V8，Phase 3）

```
runtime overhead (V8, 1000000 calls, each doing 10 i32.add):
  original: 6.1 ms
  metered:  16.3 ms
  ratio:    2.69x
```
