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
| coverage_control | small(<1KiB) | 259 | 775 | 3.79 / 4.01 | 2.32 / 2.42 | 2.09 / 2.15 |
| coverage_memory | small(<1KiB) | 260 | 562 | 3.29 / 3.35 | 2.24 / 2.53 | 1.99 / 2.07 |
| coverage_numeric | medium(1-8KiB) | 1197 | 1491 | 3.48 / 3.56 | 2.39 / 2.45 | 2.06 / 2.12 |
| coverage_table | small(<1KiB) | 148 | 447 | 3.28 / 3.35 | 2.24 / 2.37 | 2.00 / 2.09 |
| global_counter | small(<1KiB) | 68 | 356 | 3.22 / 3.25 | 2.19 / 2.50 | 2.00 / 2.07 |
| memory_hello | small(<1KiB) | 60 | 351 | 3.18 / 3.34 | 2.21 / 2.25 | 1.99 / 2.13 |
| simple_add | small(<1KiB) | 56 | 347 | 3.23 / 3.37 | 2.21 / 2.31 | 2.04 / 2.17 |
| validate_smith_alpha | small(<1KiB) | 154 | 428 | 3.23 / 3.39 | 2.21 / 2.47 | 2.01 / 2.15 |
| validate_smith_bravo | small(<1KiB) | 169 | 447 | 3.19 / 3.22 | 2.11 / 2.16 | 1.91 / 2.04 |
| validate_smith_charlie | small(<1KiB) | 283 | 605 | 3.25 / 3.35 | 2.20 / 2.24 | 2.02 / 2.05 |
| validate_smith_delta | small(<1KiB) | 323 | 603 | 3.20 / 3.22 | 2.12 / 2.20 | 1.90 / 2.00 |
| validate_smith_echo | small(<1KiB) | 166 | 449 | 3.15 / 3.23 | 2.11 / 2.25 | 1.90 / 2.00 |
| validate_smith_foxtrot | small(<1KiB) | 463 | 743 | 3.19 / 3.22 | 2.16 / 2.18 | 1.94 / 2.00 |
| validate_smith_golf | small(<1KiB) | 516 | 796 | 3.20 / 3.25 | 2.16 / 2.27 | 1.93 / 1.99 |
| validate_smith_hotel | small(<1KiB) | 649 | 933 | 3.28 / 6.85 | 2.17 / 2.38 | 1.94 / 2.26 |
| validate_smith_india | small(<1KiB) | 685 | 965 | 3.22 / 3.33 | 2.17 / 2.25 | 1.92 / 2.01 |
| validate_smith_juliet | small(<1KiB) | 903 | 1186 | 3.24 / 3.28 | 2.17 / 2.27 | 1.92 / 1.97 |
| validate_smith_kilo | small(<1KiB) | 571 | 854 | 3.22 / 3.33 | 2.15 / 2.31 | 1.93 / 2.02 |
| validate_smith_lima | medium(1-8KiB) | 1158 | 1441 | 3.27 / 3.45 | 2.22 / 2.39 | 1.96 / 2.20 |
| add42 | small(<1KiB) | 80 | 365 | 3.25 / 3.40 | 2.19 / 2.26 | 2.00 / 2.06 |
| fib | small(<1KiB) | 141 | 494 | 3.34 / 3.51 | 2.25 / 2.35 | 2.06 / 2.09 |
| fib_slow | small(<1KiB) | 125 | 461 | 3.38 / 3.64 | 2.29 / 2.45 | 2.05 / 2.09 |
| import_side_effect | small(<1KiB) | 86 | 377 | 3.26 / 3.40 | 2.19 / 2.27 | 2.02 / 2.06 |
| print42 | medium(1-8KiB) | 7192 | 13276 | 14.00 / 14.66 | 4.04 / 4.51 | 2.49 / 2.71 |
| print_str | medium(1-8KiB) | 1693 | 3564 | 6.14 / 6.18 | 2.68 / 2.73 | 2.15 / 2.22 |
| large_1mib | large(>8KiB) | 1070954 | 1113032 | 410.56 / 448.07 | 238.19 / 242.83 | 63.37 / 63.71 |

**Overall (p50 of per-module p50):** instrument 3.25 ms, verify 2.21 ms, bound 2.00 ms over 26 modules

| bucket | modules | instrument p50 | verify p50 | bound p50 |
| --- | --- | --- | --- | --- |
| large(>8KiB) | 1 | 410.56 ms | 238.19 ms | 63.37 ms |
| medium(1-8KiB) | 4 | 3.48 ms | 2.39 ms | 2.06 ms |
| small(<1KiB) | 21 | 3.23 ms | 2.19 ms | 1.99 ms |

**Peak RSS** on largest module `large_1mib.wasm` (1070954 B):

- instrument: 78256 KiB
- verify: 124736 KiB
- bound: 57680 KiB

**Long-run stability** on the same module: 40 consecutive instrument runs, first-quarter p50 412.65 ms, last-quarter p50 411.98 ms, drift -0.2%

## 运行时开销（V8，Phase 3）

```
runtime overhead (V8, 1000000 calls, each doing 10 i32.add):
  original: 6.0 ms
  metered:  16.4 ms
  ratio:    2.75x
```
