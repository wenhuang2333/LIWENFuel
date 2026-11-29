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
| coverage_control | small(<1KiB) | 259 | 775 | 3.62 / 3.77 | 2.28 / 2.45 | 2.04 / 2.12 |
| coverage_memory | small(<1KiB) | 260 | 562 | 3.53 / 3.63 | 2.25 / 2.31 | 2.04 / 2.13 |
| coverage_numeric | medium(1-8KiB) | 1197 | 1491 | 3.45 / 3.54 | 2.35 / 2.47 | 2.00 / 2.07 |
| coverage_reference | small(<1KiB) | 128 | 456 | 3.24 / 3.32 | 2.21 / 2.25 | 2.00 / 2.06 |
| coverage_table | small(<1KiB) | 148 | 447 | 3.40 / 3.44 | 2.15 / 2.20 | 1.97 / 2.06 |
| global_counter | small(<1KiB) | 68 | 356 | 3.22 / 3.43 | 2.21 / 2.30 | 1.98 / 2.10 |
| memory_hello | small(<1KiB) | 60 | 351 | 3.11 / 3.18 | 2.17 / 2.31 | 1.95 / 2.05 |
| simple_add | small(<1KiB) | 56 | 347 | 3.13 / 3.16 | 2.17 / 2.30 | 1.97 / 2.00 |
| validate_smith_alpha | small(<1KiB) | 154 | 428 | 3.08 / 3.16 | 2.16 / 2.20 | 1.96 / 2.02 |
| validate_smith_bravo | small(<1KiB) | 169 | 447 | 3.07 / 3.25 | 2.10 / 2.17 | 1.88 / 1.92 |
| validate_smith_charlie | small(<1KiB) | 283 | 605 | 3.20 / 3.27 | 2.17 / 2.27 | 1.97 / 2.00 |
| validate_smith_delta | small(<1KiB) | 323 | 603 | 3.07 / 3.11 | 2.09 / 2.20 | 1.90 / 1.95 |
| validate_smith_echo | small(<1KiB) | 166 | 449 | 3.06 / 3.16 | 2.11 / 2.17 | 1.94 / 1.98 |
| validate_smith_foxtrot | small(<1KiB) | 463 | 743 | 3.11 / 3.16 | 2.12 / 2.26 | 1.92 / 2.04 |
| validate_smith_golf | small(<1KiB) | 516 | 796 | 3.13 / 3.27 | 2.09 / 2.20 | 1.91 / 2.02 |
| validate_smith_hotel | small(<1KiB) | 649 | 933 | 3.13 / 3.19 | 2.11 / 2.14 | 1.91 / 1.96 |
| validate_smith_india | small(<1KiB) | 685 | 965 | 3.14 / 3.21 | 2.14 / 2.21 | 1.90 / 1.99 |
| validate_smith_juliet | small(<1KiB) | 903 | 1186 | 3.16 / 3.26 | 2.13 / 2.18 | 1.90 / 1.97 |
| validate_smith_kilo | small(<1KiB) | 571 | 854 | 3.18 / 3.39 | 2.18 / 2.74 | 1.94 / 2.53 |
| validate_smith_lima | medium(1-8KiB) | 1158 | 1441 | 3.23 / 3.37 | 2.17 / 2.44 | 1.90 / 2.02 |
| add42 | small(<1KiB) | 80 | 365 | 3.15 / 3.23 | 2.16 / 2.34 | 2.00 / 2.12 |
| fib | small(<1KiB) | 141 | 494 | 3.28 / 3.48 | 2.23 / 2.45 | 2.04 / 2.11 |
| fib_slow | small(<1KiB) | 125 | 461 | 3.39 / 3.45 | 2.29 / 2.55 | 2.02 / 2.16 |
| import_side_effect | small(<1KiB) | 86 | 377 | 3.25 / 3.42 | 2.25 / 2.39 | 2.06 / 2.16 |
| print42 | medium(1-8KiB) | 7192 | 13276 | 14.60 / 14.77 | 4.14 / 4.30 | 2.48 / 2.54 |
| print_str | medium(1-8KiB) | 1693 | 3564 | 6.13 / 6.22 | 2.62 / 2.76 | 2.14 / 2.22 |
| large_1mib | large(>8KiB) | 1070954 | 1113032 | 414.38 / 445.17 | 237.68 / 267.81 | 62.96 / 63.70 |

**Overall (p50 of per-module p50):** instrument 3.20 ms, verify 2.17 ms, bound 1.97 ms over 27 modules

| bucket | modules | instrument p50 | verify p50 | bound p50 |
| --- | --- | --- | --- | --- |
| large(>8KiB) | 1 | 414.38 ms | 237.68 ms | 62.96 ms |
| medium(1-8KiB) | 4 | 3.45 ms | 2.35 ms | 2.00 ms |
| small(<1KiB) | 22 | 3.16 ms | 2.17 ms | 1.97 ms |

**Peak RSS** on largest module `large_1mib.wasm` (1070954 B):

- instrument: 76512 KiB
- verify: 123936 KiB
- bound: 56928 KiB

**Long-run stability** on the same module: 40 consecutive instrument runs, first-quarter p50 410.24 ms, last-quarter p50 410.79 ms, drift +0.1%

## 运行时开销（V8，Phase 3）

```
runtime overhead (V8, 1000000 calls, each doing 10 i32.add):
  original: 6.2 ms
  metered:  16.4 ms
  ratio:    2.63x
```
