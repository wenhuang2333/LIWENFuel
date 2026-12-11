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
| coverage_control | small(<1KiB) | 259 | 775 | 3.87 / 4.22 | 2.45 / 2.71 | 2.21 / 2.62 |
| coverage_memory | small(<1KiB) | 260 | 562 | 3.39 / 3.48 | 2.35 / 2.43 | 2.08 / 2.12 |
| coverage_numeric | medium(1-8KiB) | 1197 | 1491 | 3.58 / 3.62 | 2.47 / 2.56 | 2.10 / 2.15 |
| coverage_table | small(<1KiB) | 148 | 447 | 3.28 / 3.43 | 2.25 / 2.32 | 2.08 / 2.21 |
| global_counter | small(<1KiB) | 68 | 356 | 3.40 / 3.56 | 2.30 / 2.51 | 2.06 / 2.18 |
| memory_hello | small(<1KiB) | 60 | 351 | 3.39 / 3.48 | 2.34 / 2.42 | 2.16 / 2.43 |
| simple_add | small(<1KiB) | 56 | 347 | 3.31 / 3.45 | 2.32 / 2.47 | 2.16 / 2.41 |
| validate_smith_alpha | small(<1KiB) | 154 | 428 | 3.37 / 3.47 | 2.37 / 2.45 | 2.10 / 2.30 |
| validate_smith_bravo | small(<1KiB) | 169 | 447 | 3.31 / 3.43 | 2.24 / 2.34 | 2.03 / 2.24 |
| validate_smith_charlie | small(<1KiB) | 283 | 605 | 3.42 / 3.59 | 2.35 / 2.40 | 2.14 / 2.20 |
| validate_smith_delta | small(<1KiB) | 323 | 603 | 3.30 / 3.41 | 2.27 / 2.35 | 2.02 / 2.10 |
| validate_smith_echo | small(<1KiB) | 166 | 449 | 3.27 / 3.42 | 2.31 / 2.54 | 2.02 / 2.13 |
| validate_smith_foxtrot | small(<1KiB) | 463 | 743 | 3.28 / 3.38 | 2.26 / 2.38 | 2.04 / 2.13 |
| validate_smith_golf | small(<1KiB) | 516 | 796 | 3.31 / 4.04 | 2.35 / 2.55 | 2.04 / 2.24 |
| validate_smith_hotel | small(<1KiB) | 649 | 933 | 3.31 / 3.42 | 2.31 / 2.38 | 2.02 / 2.08 |
| validate_smith_india | small(<1KiB) | 685 | 965 | 3.34 / 3.35 | 2.27 / 2.39 | 2.04 / 2.10 |
| validate_smith_juliet | small(<1KiB) | 903 | 1186 | 3.37 / 3.45 | 2.30 / 2.38 | 2.06 / 2.43 |
| validate_smith_kilo | small(<1KiB) | 571 | 854 | 3.31 / 3.44 | 2.29 / 2.45 | 2.06 / 2.14 |
| validate_smith_lima | medium(1-8KiB) | 1158 | 1441 | 3.39 / 3.63 | 2.28 / 2.36 | 2.03 / 2.07 |
| add42 | small(<1KiB) | 80 | 365 | 3.43 / 3.50 | 2.37 / 2.39 | 2.12 / 2.31 |
| fib | small(<1KiB) | 141 | 494 | 3.47 / 3.58 | 2.35 / 2.43 | 2.11 / 2.31 |
| fib_slow | small(<1KiB) | 125 | 461 | 3.44 / 3.58 | 2.36 / 2.46 | 2.12 / 2.20 |
| import_side_effect | small(<1KiB) | 86 | 377 | 3.32 / 3.45 | 2.34 / 2.41 | 2.13 / 2.16 |
| print42 | medium(1-8KiB) | 7192 | 13276 | 15.07 / 15.42 | 4.47 / 4.58 | 2.73 / 2.83 |
| print_str | medium(1-8KiB) | 1693 | 3564 | 6.52 / 8.26 | 2.85 / 3.27 | 2.32 / 2.46 |
| large_1mib | large(>8KiB) | 1070954 | 1113032 | 452.34 / 496.76 | 272.47 / 295.86 | 71.46 / 79.31 |

**Overall (p50 of per-module p50):** instrument 3.39 ms, verify 2.34 ms, bound 2.10 ms over 26 modules

| bucket | modules | instrument p50 | verify p50 | bound p50 |
| --- | --- | --- | --- | --- |
| large(>8KiB) | 1 | 452.34 ms | 272.47 ms | 71.46 ms |
| medium(1-8KiB) | 4 | 3.58 ms | 2.47 ms | 2.10 ms |
| small(<1KiB) | 21 | 3.34 ms | 2.32 ms | 2.08 ms |

**Peak RSS** on largest module `large_1mib.wasm` (1070954 B):

- instrument: 78416 KiB
- verify: 124880 KiB
- bound: 57808 KiB

**Long-run stability** on the same module: 40 consecutive instrument runs, first-quarter p50 448.59 ms, last-quarter p50 417.16 ms, drift -7.0%

## 运行时开销（V8，Phase 3）

```
runtime overhead (V8, 1000000 calls, each doing 10 i32.add):
  original: 6.5 ms
  metered:  18.0 ms
  ratio:    2.79x
```
