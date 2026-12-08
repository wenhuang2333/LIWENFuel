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
| coverage_control | small(<1KiB) | 259 | 775 | 3.70 / 3.77 | 2.35 / 2.44 | 2.12 / 2.37 |
| coverage_memory | small(<1KiB) | 260 | 562 | 3.29 / 3.38 | 2.27 / 2.36 | 2.04 / 2.09 |
| coverage_numeric | medium(1-8KiB) | 1197 | 1491 | 3.51 / 3.56 | 2.38 / 2.48 | 2.07 / 2.16 |
| coverage_table | small(<1KiB) | 148 | 447 | 3.26 / 3.31 | 2.23 / 2.57 | 2.02 / 2.06 |
| global_counter | small(<1KiB) | 68 | 356 | 3.21 / 3.39 | 2.20 / 2.49 | 2.04 / 2.10 |
| memory_hello | small(<1KiB) | 60 | 351 | 3.24 / 3.33 | 2.23 / 2.44 | 2.03 / 2.11 |
| simple_add | small(<1KiB) | 56 | 347 | 3.21 / 3.30 | 2.21 / 2.30 | 2.03 / 2.11 |
| validate_smith_alpha | small(<1KiB) | 154 | 428 | 3.26 / 3.31 | 2.21 / 2.34 | 1.99 / 2.25 |
| validate_smith_bravo | small(<1KiB) | 169 | 447 | 3.12 / 3.28 | 2.13 / 2.34 | 1.90 / 2.00 |
| validate_smith_charlie | small(<1KiB) | 283 | 605 | 3.28 / 3.36 | 2.21 / 2.25 | 2.01 / 2.05 |
| validate_smith_delta | small(<1KiB) | 323 | 603 | 3.18 / 3.27 | 2.16 / 2.32 | 1.96 / 1.96 |
| validate_smith_echo | small(<1KiB) | 166 | 449 | 3.17 / 3.28 | 2.10 / 2.36 | 1.93 / 2.00 |
| validate_smith_foxtrot | small(<1KiB) | 463 | 743 | 3.15 / 3.26 | 2.17 / 2.20 | 1.91 / 1.99 |
| validate_smith_golf | small(<1KiB) | 516 | 796 | 3.17 / 3.26 | 2.12 / 2.18 | 1.92 / 1.99 |
| validate_smith_hotel | small(<1KiB) | 649 | 933 | 3.21 / 3.30 | 2.14 / 2.20 | 1.91 / 1.95 |
| validate_smith_india | small(<1KiB) | 685 | 965 | 3.23 / 3.32 | 2.18 / 2.26 | 1.92 / 1.96 |
| validate_smith_juliet | small(<1KiB) | 903 | 1186 | 3.27 / 3.47 | 2.16 / 2.35 | 1.92 / 1.99 |
| validate_smith_kilo | small(<1KiB) | 571 | 854 | 3.23 / 3.34 | 2.19 / 2.33 | 1.94 / 2.04 |
| validate_smith_lima | medium(1-8KiB) | 1158 | 1441 | 3.28 / 3.38 | 2.19 / 2.29 | 1.93 / 2.10 |
| add42 | small(<1KiB) | 80 | 365 | 3.25 / 3.38 | 2.20 / 2.34 | 2.02 / 2.22 |
| fib | small(<1KiB) | 141 | 494 | 3.34 / 3.41 | 2.22 / 2.33 | 2.05 / 2.09 |
| fib_slow | small(<1KiB) | 125 | 461 | 3.36 / 3.49 | 2.21 / 2.28 | 2.03 / 2.10 |
| import_side_effect | small(<1KiB) | 86 | 377 | 3.26 / 3.40 | 2.22 / 2.38 | 2.05 / 2.20 |
| print42 | medium(1-8KiB) | 7192 | 13276 | 13.93 / 14.33 | 4.01 / 4.15 | 2.45 / 2.51 |
| print_str | medium(1-8KiB) | 1693 | 3564 | 6.04 / 6.16 | 2.65 / 2.70 | 2.13 / 2.27 |
| large_1mib | large(>8KiB) | 1070954 | 1113032 | 408.49 / 416.20 | 238.43 / 240.84 | 63.57 / 63.91 |

**Overall (p50 of per-module p50):** instrument 3.26 ms, verify 2.21 ms, bound 2.02 ms over 26 modules

| bucket | modules | instrument p50 | verify p50 | bound p50 |
| --- | --- | --- | --- | --- |
| large(>8KiB) | 1 | 408.49 ms | 238.43 ms | 63.57 ms |
| medium(1-8KiB) | 4 | 3.51 ms | 2.38 ms | 2.07 ms |
| small(<1KiB) | 21 | 3.24 ms | 2.20 ms | 2.01 ms |

**Peak RSS** on largest module `large_1mib.wasm` (1070954 B):

- instrument: 78256 KiB
- verify: 124720 KiB
- bound: 57680 KiB

**Long-run stability** on the same module: 40 consecutive instrument runs, first-quarter p50 410.56 ms, last-quarter p50 409.91 ms, drift -0.2%

## 运行时开销（V8，Phase 3）

```
runtime overhead (V8, 1000000 calls, each doing 10 i32.add):
  original: 6.3 ms
  metered:  17.0 ms
  ratio:    2.68x
```
