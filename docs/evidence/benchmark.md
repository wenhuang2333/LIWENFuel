## 环境

```
os:   Darwin 25.5.0 arm64
cpu:  Apple M5
moon: moon 0.1.20261207 (454d7df 2026-12-07)
bin:  _build/native/debug/build/cmd/liwenfuel/liwenfuel.exe (debug target, native)
samples: 9 per stage, p50/p95
```

| module | bucket | in(B) | out(B) | instrument p50/p95 | verify p50/p95 | bound p50/p95 |
| --- | --- | --- | --- | --- | --- | --- |
| coverage_control | small(<1KiB) | 259 | 775 | 3.95 / 4.15 | 2.51 / 2.59 | 2.27 / 2.36 |
| coverage_memory | small(<1KiB) | 260 | 562 | 3.52 / 3.81 | 2.52 / 2.63 | 2.19 / 2.29 |
| coverage_numeric | medium(1-8KiB) | 1197 | 1491 | 3.68 / 3.87 | 2.57 / 2.96 | 2.22 / 2.52 |
| coverage_table | small(<1KiB) | 148 | 447 | 3.40 / 3.67 | 2.33 / 2.51 | 2.16 / 2.22 |
| global_counter | small(<1KiB) | 68 | 356 | 3.32 / 3.47 | 2.32 / 2.36 | 2.09 / 2.25 |
| memory_hello | small(<1KiB) | 60 | 351 | 3.33 / 3.52 | 2.32 / 2.38 | 2.09 / 2.17 |
| simple_add | small(<1KiB) | 56 | 347 | 3.32 / 3.60 | 2.32 / 2.43 | 2.11 / 2.20 |
| validate_smith_alpha | small(<1KiB) | 154 | 428 | 3.37 / 3.53 | 2.32 / 2.57 | 2.11 / 2.24 |
| validate_smith_bravo | small(<1KiB) | 169 | 447 | 3.30 / 3.43 | 2.25 / 2.48 | 2.04 / 2.23 |
| validate_smith_charlie | small(<1KiB) | 283 | 605 | 3.39 / 3.63 | 2.32 / 2.47 | 2.15 / 2.38 |
| validate_smith_delta | small(<1KiB) | 323 | 603 | 3.31 / 3.60 | 2.24 / 2.37 | 2.00 / 2.12 |
| validate_smith_echo | small(<1KiB) | 166 | 449 | 3.22 / 3.50 | 2.30 / 2.34 | 2.00 / 2.24 |
| validate_smith_foxtrot | small(<1KiB) | 463 | 743 | 3.31 / 3.38 | 2.23 / 2.27 | 2.02 / 2.13 |
| validate_smith_golf | small(<1KiB) | 516 | 796 | 3.28 / 3.53 | 2.28 / 2.34 | 2.00 / 2.06 |
| validate_smith_hotel | small(<1KiB) | 649 | 933 | 3.35 / 3.62 | 2.25 / 2.45 | 2.00 / 2.02 |
| validate_smith_india | small(<1KiB) | 685 | 965 | 3.35 / 3.62 | 2.31 / 2.95 | 2.03 / 2.89 |
| validate_smith_juliet | small(<1KiB) | 903 | 1186 | 3.36 / 3.53 | 2.28 / 2.42 | 2.00 / 2.31 |
| validate_smith_kilo | small(<1KiB) | 571 | 854 | 3.34 / 3.55 | 2.31 / 2.36 | 2.07 / 2.17 |
| validate_smith_lima | medium(1-8KiB) | 1158 | 1441 | 3.40 / 3.49 | 2.26 / 2.61 | 1.99 / 2.17 |
| add42 | small(<1KiB) | 80 | 365 | 3.35 / 3.44 | 2.27 / 2.54 | 2.13 / 2.29 |
| fib | small(<1KiB) | 141 | 494 | 3.44 / 3.62 | 2.36 / 2.50 | 2.13 / 2.41 |
| fib_slow | small(<1KiB) | 125 | 461 | 3.51 / 3.73 | 2.35 / 2.63 | 2.12 / 2.24 |
| import_side_effect | small(<1KiB) | 86 | 377 | 3.40 / 3.70 | 2.44 / 2.56 | 2.16 / 2.33 |
| print42 | medium(1-8KiB) | 7192 | 13276 | 14.32 / 14.48 | 4.41 / 4.73 | 2.64 / 2.88 |
| print_str | medium(1-8KiB) | 1693 | 3564 | 6.43 / 6.59 | 2.89 / 3.04 | 2.39 / 2.44 |
| large_1mib | large(>8KiB) | 1070954 | 1113032 | 414.77 / 419.48 | 244.54 / 245.39 | 65.54 / 65.88 |

**Overall (p50 of per-module p50):** instrument 3.37 ms, verify 2.32 ms, bound 2.11 ms over 26 modules

| bucket | modules | instrument p50 | verify p50 | bound p50 |
| --- | --- | --- | --- | --- |
| large(>8KiB) | 1 | 414.77 ms | 244.54 ms | 65.54 ms |
| medium(1-8KiB) | 4 | 3.68 ms | 2.57 ms | 2.22 ms |
| small(<1KiB) | 21 | 3.35 ms | 2.32 ms | 2.09 ms |

**Peak RSS** on largest module `large_1mib.wasm` (1070954 B):

- instrument: 78352 KiB
- verify: 124864 KiB
- bound: 57824 KiB

**Long-run stability** on the same module: 40 consecutive instrument runs, first-quarter p50 417.57 ms, last-quarter p50 418.17 ms, drift +0.1%

## 运行时开销（V8，Phase 3）

```
runtime overhead (V8, 1000000 calls, each doing 10 i32.add):
  original: 5.8 ms
  metered:  16.6 ms
  ratio:    2.83x
```
