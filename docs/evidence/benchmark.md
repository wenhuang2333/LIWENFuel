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
| coverage_control | small(<1KiB) | 259 | 775 | 3.74 / 3.90 | 2.34 / 2.45 | 2.09 / 2.29 |
| coverage_memory | small(<1KiB) | 260 | 562 | 3.33 / 3.40 | 2.29 / 2.36 | 2.06 / 2.12 |
| coverage_numeric | medium(1-8KiB) | 1197 | 1491 | 3.56 / 3.60 | 2.42 / 2.47 | 2.11 / 2.14 |
| coverage_table | small(<1KiB) | 148 | 447 | 3.32 / 3.39 | 2.25 / 2.35 | 2.07 / 2.14 |
| global_counter | small(<1KiB) | 68 | 356 | 3.26 / 3.30 | 2.26 / 2.32 | 2.05 / 2.10 |
| memory_hello | small(<1KiB) | 60 | 351 | 3.24 / 3.31 | 2.23 / 2.31 | 2.07 / 2.14 |
| simple_add | small(<1KiB) | 56 | 347 | 3.24 / 3.34 | 2.26 / 2.32 | 2.05 / 2.21 |
| validate_smith_alpha | small(<1KiB) | 154 | 428 | 3.27 / 3.36 | 2.28 / 2.29 | 2.02 / 2.09 |
| validate_smith_bravo | small(<1KiB) | 169 | 447 | 3.19 / 3.27 | 2.20 / 2.32 | 1.97 / 2.15 |
| validate_smith_charlie | small(<1KiB) | 283 | 605 | 3.35 / 3.40 | 2.28 / 2.30 | 2.03 / 2.11 |
| validate_smith_delta | small(<1KiB) | 323 | 603 | 3.23 / 3.33 | 2.18 / 2.27 | 1.97 / 2.08 |
| validate_smith_echo | small(<1KiB) | 166 | 449 | 3.49 / 5.25 | 2.44 / 3.45 | 2.21 / 4.39 |
| validate_smith_foxtrot | small(<1KiB) | 463 | 743 | 3.41 / 3.53 | 2.31 / 2.46 | 2.08 / 2.13 |
| validate_smith_golf | small(<1KiB) | 516 | 796 | 3.36 / 3.48 | 2.32 / 2.37 | 2.07 / 2.10 |
| validate_smith_hotel | small(<1KiB) | 649 | 933 | 3.54 / 4.62 | 2.45 / 2.91 | 2.22 / 2.41 |
| validate_smith_india | small(<1KiB) | 685 | 965 | 3.41 / 3.70 | 2.39 / 2.55 | 2.13 / 2.27 |
| validate_smith_juliet | small(<1KiB) | 903 | 1186 | 3.44 / 3.62 | 2.40 / 2.56 | 2.12 / 2.22 |
| validate_smith_kilo | small(<1KiB) | 571 | 854 | 3.50 / 4.24 | 2.43 / 4.15 | 2.18 / 3.18 |
| validate_smith_lima | medium(1-8KiB) | 1158 | 1441 | 3.47 / 3.58 | 2.35 / 2.42 | 2.10 / 2.15 |
| add42 | small(<1KiB) | 80 | 365 | 3.43 / 3.65 | 2.39 / 2.55 | 2.20 / 2.27 |
| fib | small(<1KiB) | 141 | 494 | 3.52 / 3.55 | 2.45 / 2.51 | 2.19 / 2.31 |
| fib_slow | small(<1KiB) | 125 | 461 | 3.55 / 3.62 | 2.42 / 2.47 | 2.21 / 2.25 |
| import_side_effect | small(<1KiB) | 86 | 377 | 3.45 / 3.60 | 2.39 / 2.44 | 2.17 / 2.30 |
| print42 | medium(1-8KiB) | 7192 | 13276 | 14.99 / 16.49 | 4.35 / 4.83 | 2.67 / 2.93 |
| print_str | medium(1-8KiB) | 1693 | 3564 | 6.50 / 6.74 | 2.91 / 3.02 | 2.38 / 2.48 |
| large_1mib | large(>8KiB) | 1070954 | 1113032 | 462.67 / 892.68 | 279.68 / 537.27 | 79.63 / 143.96 |

**Overall (p50 of per-module p50):** instrument 3.44 ms, verify 2.39 ms, bound 2.11 ms over 26 modules

| bucket | modules | instrument p50 | verify p50 | bound p50 |
| --- | --- | --- | --- | --- |
| large(>8KiB) | 1 | 462.67 ms | 279.68 ms | 79.63 ms |
| medium(1-8KiB) | 4 | 3.56 ms | 2.42 ms | 2.11 ms |
| small(<1KiB) | 21 | 3.41 ms | 2.32 ms | 2.08 ms |

**Peak RSS** on largest module `large_1mib.wasm` (1070954 B):

- instrument: 78400 KiB
- verify: 124880 KiB
- bound: 57808 KiB

**Long-run stability** on the same module: 40 consecutive instrument runs, first-quarter p50 779.88 ms, last-quarter p50 726.18 ms, drift -6.9%

## 运行时开销（V8，Phase 3）

```
runtime overhead (V8, 1000000 calls, each doing 10 i32.add):
  original: 10.5 ms
  metered:  35.8 ms
  ratio:    3.41x
```
