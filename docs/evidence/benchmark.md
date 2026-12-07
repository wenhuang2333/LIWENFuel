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
| coverage_control | small(<1KiB) | 259 | 775 | 3.90 / 4.10 | 2.45 / 2.53 | 2.18 / 2.25 |
| coverage_memory | small(<1KiB) | 260 | 562 | 3.45 / 3.71 | 2.38 / 2.44 | 2.16 / 2.24 |
| coverage_numeric | medium(1-8KiB) | 1197 | 1491 | 3.64 / 3.70 | 2.46 / 2.55 | 2.14 / 2.22 |
| coverage_table | small(<1KiB) | 148 | 447 | 3.45 / 3.64 | 2.29 / 2.49 | 2.14 / 2.22 |
| global_counter | small(<1KiB) | 68 | 356 | 3.34 / 3.53 | 2.29 / 2.81 | 2.07 / 2.37 |
| memory_hello | small(<1KiB) | 60 | 351 | 3.40 / 3.57 | 2.32 / 2.44 | 2.12 / 2.31 |
| simple_add | small(<1KiB) | 56 | 347 | 3.37 / 3.47 | 2.31 / 2.42 | 2.08 / 2.20 |
| validate_smith_alpha | small(<1KiB) | 154 | 428 | 3.38 / 3.69 | 2.30 / 2.48 | 2.10 / 2.26 |
| validate_smith_bravo | small(<1KiB) | 169 | 447 | 3.31 / 3.56 | 2.23 / 2.42 | 2.08 / 2.34 |
| validate_smith_charlie | small(<1KiB) | 283 | 605 | 3.46 / 3.56 | 2.34 / 2.45 | 2.13 / 2.24 |
| validate_smith_delta | small(<1KiB) | 323 | 603 | 3.39 / 3.66 | 2.23 / 2.35 | 2.02 / 2.25 |
| validate_smith_echo | small(<1KiB) | 166 | 449 | 3.40 / 3.52 | 2.27 / 2.43 | 2.11 / 2.18 |
| validate_smith_foxtrot | small(<1KiB) | 463 | 743 | 3.39 / 3.52 | 2.25 / 2.36 | 2.06 / 2.11 |
| validate_smith_golf | small(<1KiB) | 516 | 796 | 3.30 / 3.51 | 2.23 / 2.26 | 1.98 / 2.07 |
| validate_smith_hotel | small(<1KiB) | 649 | 933 | 3.33 / 3.48 | 2.27 / 2.35 | 1.98 / 2.12 |
| validate_smith_india | small(<1KiB) | 685 | 965 | 3.41 / 3.56 | 2.27 / 2.67 | 1.97 / 2.24 |
| validate_smith_juliet | small(<1KiB) | 903 | 1186 | 3.51 / 3.77 | 2.31 / 2.41 | 2.08 / 2.21 |
| validate_smith_kilo | small(<1KiB) | 571 | 854 | 3.44 / 3.51 | 2.24 / 2.37 | 2.00 / 2.08 |
| validate_smith_lima | medium(1-8KiB) | 1158 | 1441 | 3.51 / 3.93 | 2.30 / 2.56 | 2.04 / 2.45 |
| add42 | small(<1KiB) | 80 | 365 | 3.42 / 3.52 | 2.35 / 2.43 | 2.14 / 2.28 |
| fib | small(<1KiB) | 141 | 494 | 3.53 / 3.92 | 2.33 / 2.96 | 2.16 / 2.36 |
| fib_slow | small(<1KiB) | 125 | 461 | 3.73 / 4.02 | 2.45 / 2.71 | 2.20 / 2.56 |
| import_side_effect | small(<1KiB) | 86 | 377 | 3.47 / 3.62 | 2.37 / 2.44 | 2.17 / 2.27 |
| print42 | medium(1-8KiB) | 7192 | 13276 | 14.99 / 15.34 | 4.34 / 4.56 | 2.63 / 2.71 |
| print_str | medium(1-8KiB) | 1693 | 3564 | 6.46 / 6.78 | 2.78 / 2.92 | 2.20 / 2.47 |
| large_1mib | large(>8KiB) | 1070954 | 1113032 | 450.73 / 464.26 | 261.05 / 270.50 | 68.46 / 72.60 |

**Overall (p50 of per-module p50):** instrument 3.45 ms, verify 2.31 ms, bound 2.12 ms over 26 modules

| bucket | modules | instrument p50 | verify p50 | bound p50 |
| --- | --- | --- | --- | --- |
| large(>8KiB) | 1 | 450.73 ms | 261.05 ms | 68.46 ms |
| medium(1-8KiB) | 4 | 3.64 ms | 2.46 ms | 2.14 ms |
| small(<1KiB) | 21 | 3.41 ms | 2.30 ms | 2.10 ms |

**Peak RSS** on largest module `large_1mib.wasm` (1070954 B):

- instrument: 78240 KiB
- verify: 124704 KiB
- bound: 57712 KiB

**Long-run stability** on the same module: 40 consecutive instrument runs, first-quarter p50 450.09 ms, last-quarter p50 446.55 ms, drift -0.8%

## 运行时开销（V8，Phase 3）

```
runtime overhead (V8, 1000000 calls, each doing 10 i32.add):
  original: 6.7 ms
  metered:  17.8 ms
  ratio:    2.65x
```
