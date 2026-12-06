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
| coverage_control | small(<1KiB) | 259 | 775 | 3.79 / 3.93 | 2.43 / 2.68 | 2.20 / 2.32 |
| coverage_memory | small(<1KiB) | 260 | 562 | 3.42 / 3.50 | 2.34 / 2.48 | 2.10 / 2.19 |
| coverage_numeric | medium(1-8KiB) | 1197 | 1491 | 3.62 / 3.71 | 2.49 / 2.58 | 2.14 / 2.17 |
| coverage_table | small(<1KiB) | 148 | 447 | 3.34 / 3.44 | 2.28 / 2.42 | 2.06 / 2.22 |
| global_counter | small(<1KiB) | 68 | 356 | 3.30 / 3.44 | 2.27 / 2.32 | 2.09 / 2.16 |
| memory_hello | small(<1KiB) | 60 | 351 | 3.30 / 3.34 | 2.21 / 2.31 | 2.07 / 2.14 |
| simple_add | small(<1KiB) | 56 | 347 | 3.26 / 3.32 | 2.24 / 2.33 | 2.06 / 2.22 |
| validate_smith_alpha | small(<1KiB) | 154 | 428 | 3.29 / 3.73 | 2.29 / 2.47 | 2.07 / 2.18 |
| validate_smith_bravo | small(<1KiB) | 169 | 447 | 3.21 / 3.27 | 2.20 / 2.34 | 2.05 / 2.11 |
| validate_smith_charlie | small(<1KiB) | 283 | 605 | 3.55 / 3.75 | 2.45 / 2.67 | 2.25 / 2.55 |
| validate_smith_delta | small(<1KiB) | 323 | 603 | 3.34 / 3.54 | 2.23 / 2.44 | 2.03 / 2.09 |
| validate_smith_echo | small(<1KiB) | 166 | 449 | 3.21 / 3.30 | 2.19 / 2.30 | 1.96 / 2.04 |
| validate_smith_foxtrot | small(<1KiB) | 463 | 743 | 3.29 / 3.40 | 2.23 / 2.33 | 2.01 / 2.20 |
| validate_smith_golf | small(<1KiB) | 516 | 796 | 3.27 / 3.36 | 2.22 / 2.43 | 2.01 / 2.04 |
| validate_smith_hotel | small(<1KiB) | 649 | 933 | 3.34 / 3.65 | 2.27 / 2.50 | 1.99 / 2.04 |
| validate_smith_india | small(<1KiB) | 685 | 965 | 3.33 / 3.44 | 2.23 / 2.28 | 1.97 / 2.10 |
| validate_smith_juliet | small(<1KiB) | 903 | 1186 | 3.29 / 3.44 | 2.23 / 2.34 | 1.98 / 2.07 |
| validate_smith_kilo | small(<1KiB) | 571 | 854 | 3.36 / 3.53 | 2.30 / 2.43 | 2.03 / 2.44 |
| validate_smith_lima | medium(1-8KiB) | 1158 | 1441 | 3.36 / 3.46 | 2.25 / 2.35 | 1.98 / 2.07 |
| add42 | small(<1KiB) | 80 | 365 | 3.33 / 3.46 | 2.29 / 2.34 | 2.09 / 2.14 |
| fib | small(<1KiB) | 141 | 494 | 3.48 / 14.85 | 2.36 / 2.58 | 2.08 / 2.30 |
| fib_slow | small(<1KiB) | 125 | 461 | 3.51 / 9.34 | 2.36 / 2.39 | 2.12 / 2.21 |
| import_side_effect | small(<1KiB) | 86 | 377 | 3.32 / 3.39 | 2.24 / 2.27 | 1.99 / 2.14 |
| print42 | medium(1-8KiB) | 7192 | 13276 | 13.94 / 14.28 | 4.14 / 4.84 | 2.54 / 2.70 |
| print_str | medium(1-8KiB) | 1693 | 3564 | 6.18 / 6.22 | 2.69 / 2.79 | 2.20 / 2.32 |
| large_1mib | large(>8KiB) | 1070954 | 1113032 | 410.18 / 414.66 | 238.89 / 258.58 | 63.36 / 72.31 |

**Overall (p50 of per-module p50):** instrument 3.34 ms, verify 2.28 ms, bound 2.07 ms over 26 modules

| bucket | modules | instrument p50 | verify p50 | bound p50 |
| --- | --- | --- | --- | --- |
| large(>8KiB) | 1 | 410.18 ms | 238.89 ms | 63.36 ms |
| medium(1-8KiB) | 4 | 3.62 ms | 2.49 ms | 2.14 ms |
| small(<1KiB) | 21 | 3.33 ms | 2.27 ms | 2.06 ms |

**Peak RSS** on largest module `large_1mib.wasm` (1070954 B):

- instrument: 78256 KiB
- verify: 124720 KiB
- bound: 57680 KiB

**Long-run stability** on the same module: 40 consecutive instrument runs, first-quarter p50 472.15 ms, last-quarter p50 423.26 ms, drift -10.4%

## 运行时开销（V8，Phase 3）

```
runtime overhead (V8, 1000000 calls, each doing 10 i32.add):
  original: 6.8 ms
  metered:  18.0 ms
  ratio:    2.65x
```
