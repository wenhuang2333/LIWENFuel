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
| coverage_control | small(<1KiB) | 259 | 775 | 3.76 / 4.09 | 2.33 / 2.66 | 2.04 / 2.22 |
| coverage_memory | small(<1KiB) | 260 | 562 | 3.34 / 3.42 | 2.30 / 2.34 | 2.01 / 2.12 |
| coverage_numeric | medium(1-8KiB) | 1197 | 1491 | 3.56 / 4.11 | 2.42 / 2.53 | 2.05 / 2.18 |
| coverage_table | small(<1KiB) | 148 | 447 | 3.29 / 3.52 | 2.22 / 2.36 | 2.02 / 2.21 |
| global_counter | small(<1KiB) | 68 | 356 | 3.23 / 3.35 | 2.24 / 2.34 | 2.08 / 2.11 |
| memory_hello | small(<1KiB) | 60 | 351 | 3.29 / 3.38 | 2.23 / 2.39 | 2.03 / 2.28 |
| simple_add | small(<1KiB) | 56 | 347 | 3.29 / 3.48 | 2.25 / 2.29 | 2.03 / 2.13 |
| validate_smith_alpha | small(<1KiB) | 154 | 428 | 3.32 / 3.48 | 2.22 / 2.37 | 2.00 / 2.09 |
| validate_smith_bravo | small(<1KiB) | 169 | 447 | 3.17 / 3.25 | 2.14 / 2.36 | 1.90 / 1.95 |
| validate_smith_charlie | small(<1KiB) | 283 | 605 | 3.35 / 3.54 | 2.28 / 2.44 | 2.02 / 2.34 |
| validate_smith_delta | small(<1KiB) | 323 | 603 | 3.23 / 3.38 | 2.17 / 2.26 | 1.94 / 1.96 |
| validate_smith_echo | small(<1KiB) | 166 | 449 | 3.17 / 3.32 | 2.17 / 2.24 | 1.94 / 2.07 |
| validate_smith_foxtrot | small(<1KiB) | 463 | 743 | 3.20 / 3.36 | 2.18 / 2.26 | 1.97 / 2.01 |
| validate_smith_golf | small(<1KiB) | 516 | 796 | 3.28 / 3.40 | 2.24 / 2.32 | 1.99 / 2.19 |
| validate_smith_hotel | small(<1KiB) | 649 | 933 | 3.23 / 3.48 | 2.17 / 2.48 | 1.97 / 2.04 |
| validate_smith_india | small(<1KiB) | 685 | 965 | 3.35 / 3.47 | 2.23 / 2.41 | 1.94 / 2.12 |
| validate_smith_juliet | small(<1KiB) | 903 | 1186 | 3.29 / 3.49 | 2.14 / 2.46 | 1.96 / 2.03 |
| validate_smith_kilo | small(<1KiB) | 571 | 854 | 3.26 / 3.40 | 2.15 / 2.47 | 1.97 / 2.12 |
| validate_smith_lima | medium(1-8KiB) | 1158 | 1441 | 3.27 / 3.38 | 2.20 / 2.31 | 1.92 / 2.03 |
| add42 | small(<1KiB) | 80 | 365 | 3.31 / 3.36 | 2.23 / 2.31 | 2.01 / 2.09 |
| fib | small(<1KiB) | 141 | 494 | 3.45 / 3.53 | 2.25 / 2.32 | 2.07 / 2.18 |
| fib_slow | small(<1KiB) | 125 | 461 | 3.39 / 3.53 | 2.29 / 2.46 | 2.05 / 2.18 |
| import_side_effect | small(<1KiB) | 86 | 377 | 3.28 / 3.47 | 2.27 / 2.35 | 2.05 / 2.17 |
| print42 | medium(1-8KiB) | 7192 | 13276 | 14.31 / 14.38 | 4.13 / 4.27 | 2.48 / 2.63 |
| print_str | medium(1-8KiB) | 1693 | 3564 | 6.29 / 6.35 | 2.77 / 2.90 | 2.18 / 2.33 |
| large_1mib | large(>8KiB) | 1070954 | 1113032 | 414.37 / 419.58 | 238.84 / 244.92 | 63.09 / 63.65 |

**Overall (p50 of per-module p50):** instrument 3.29 ms, verify 2.24 ms, bound 2.02 ms over 26 modules

| bucket | modules | instrument p50 | verify p50 | bound p50 |
| --- | --- | --- | --- | --- |
| large(>8KiB) | 1 | 414.37 ms | 238.84 ms | 63.09 ms |
| medium(1-8KiB) | 4 | 3.56 ms | 2.42 ms | 2.05 ms |
| small(<1KiB) | 21 | 3.29 ms | 2.23 ms | 2.01 ms |

**Peak RSS** on largest module `large_1mib.wasm` (1070954 B):

- instrument: 78224 KiB
- verify: 124736 KiB
- bound: 57680 KiB

**Long-run stability** on the same module: 40 consecutive instrument runs, first-quarter p50 417.80 ms, last-quarter p50 415.86 ms, drift -0.5%

## 运行时开销（V8，Phase 3）

```
runtime overhead (V8, 1000000 calls, each doing 10 i32.add):
  original: 5.9 ms
  metered:  16.3 ms
  ratio:    2.77x
```
