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
| coverage_control | small(<1KiB) | 259 | 775 | 4.45 / 5.53 | 2.66 / 3.23 | 2.37 / 4.33 |
| coverage_memory | small(<1KiB) | 260 | 562 | 3.57 / 3.77 | 2.51 / 2.72 | 2.21 / 2.31 |
| coverage_numeric | medium(1-8KiB) | 1197 | 1491 | 3.84 / 4.71 | 2.61 / 2.66 | 2.27 / 2.36 |
| coverage_table | small(<1KiB) | 148 | 447 | 3.48 / 3.62 | 2.44 / 2.47 | 2.17 / 2.32 |
| global_counter | small(<1KiB) | 68 | 356 | 3.45 / 3.54 | 2.28 / 2.52 | 2.16 / 2.23 |
| memory_hello | small(<1KiB) | 60 | 351 | 3.45 / 3.53 | 2.33 / 2.39 | 2.10 / 2.29 |
| simple_add | small(<1KiB) | 56 | 347 | 3.46 / 3.64 | 2.31 / 2.50 | 2.14 / 2.22 |
| validate_smith_alpha | small(<1KiB) | 154 | 428 | 3.47 / 3.65 | 2.32 / 2.45 | 2.19 / 2.25 |
| validate_smith_bravo | small(<1KiB) | 169 | 447 | 3.41 / 3.51 | 2.25 / 2.56 | 2.06 / 2.22 |
| validate_smith_charlie | small(<1KiB) | 283 | 605 | 3.39 / 3.49 | 2.26 / 2.42 | 2.02 / 2.10 |
| validate_smith_delta | small(<1KiB) | 323 | 603 | 3.32 / 3.54 | 2.25 / 2.48 | 2.05 / 2.18 |
| validate_smith_echo | small(<1KiB) | 166 | 449 | 3.36 / 3.64 | 2.34 / 2.45 | 2.05 / 2.09 |
| validate_smith_foxtrot | small(<1KiB) | 463 | 743 | 3.40 / 5.23 | 2.28 / 2.34 | 2.01 / 2.11 |
| validate_smith_golf | small(<1KiB) | 516 | 796 | 3.41 / 3.63 | 2.25 / 2.44 | 2.08 / 2.12 |
| validate_smith_hotel | small(<1KiB) | 649 | 933 | 3.42 / 3.51 | 2.34 / 2.43 | 2.03 / 2.22 |
| validate_smith_india | small(<1KiB) | 685 | 965 | 3.42 / 3.52 | 2.24 / 2.34 | 1.98 / 2.08 |
| validate_smith_juliet | small(<1KiB) | 903 | 1186 | 3.39 / 3.64 | 2.30 / 2.49 | 2.04 / 2.10 |
| validate_smith_kilo | small(<1KiB) | 571 | 854 | 3.39 / 3.50 | 2.20 / 2.38 | 2.02 / 2.04 |
| validate_smith_lima | medium(1-8KiB) | 1158 | 1441 | 3.50 / 3.66 | 2.26 / 2.41 | 2.03 / 2.12 |
| add42 | small(<1KiB) | 80 | 365 | 3.38 / 3.65 | 2.29 / 2.33 | 2.06 / 2.17 |
| fib | small(<1KiB) | 141 | 494 | 3.48 / 3.60 | 2.32 / 2.51 | 2.07 / 2.15 |
| fib_slow | small(<1KiB) | 125 | 461 | 3.55 / 3.67 | 2.35 / 2.52 | 2.17 / 2.31 |
| import_side_effect | small(<1KiB) | 86 | 377 | 3.44 / 3.62 | 2.29 / 2.40 | 2.12 / 2.24 |
| print42 | medium(1-8KiB) | 7192 | 13276 | 14.66 / 15.03 | 4.19 / 4.28 | 2.54 / 2.64 |
| print_str | medium(1-8KiB) | 1693 | 3564 | 6.38 / 6.54 | 2.75 / 2.87 | 2.20 / 2.27 |
| large_1mib | large(>8KiB) | 1070954 | 1113032 | 416.51 / 422.48 | 243.84 / 253.37 | 64.27 / 65.49 |

**Overall (p50 of per-module p50):** instrument 3.45 ms, verify 2.32 ms, bound 2.10 ms over 26 modules

| bucket | modules | instrument p50 | verify p50 | bound p50 |
| --- | --- | --- | --- | --- |
| large(>8KiB) | 1 | 416.51 ms | 243.84 ms | 64.27 ms |
| medium(1-8KiB) | 4 | 3.84 ms | 2.61 ms | 2.20 ms |
| small(<1KiB) | 21 | 3.42 ms | 2.30 ms | 2.07 ms |

**Peak RSS** on largest module `large_1mib.wasm` (1070954 B):

- instrument: 78400 KiB
- verify: 124880 KiB
- bound: 57792 KiB

**Long-run stability** on the same module: 40 consecutive instrument runs, first-quarter p50 446.53 ms, last-quarter p50 456.36 ms, drift +2.2%

## 运行时开销（V8，Phase 3）

```
runtime overhead (V8, 1000000 calls, each doing 10 i32.add):
  original: 6.6 ms
  metered:  17.7 ms
  ratio:    2.67x
```
