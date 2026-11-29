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
| coverage_control | small(<1KiB) | 259 | 775 | 3.60 / 3.80 | 2.28 / 2.44 | 2.06 / 2.15 |
| coverage_memory | small(<1KiB) | 260 | 562 | 3.54 / 3.65 | 2.21 / 2.35 | 2.00 / 2.08 |
| coverage_numeric | medium(1-8KiB) | 1197 | 1491 | 3.45 / 3.55 | 2.41 / 2.52 | 2.04 / 2.16 |
| coverage_reference | small(<1KiB) | 128 | 456 | 3.24 / 3.32 | 2.20 / 2.29 | 1.99 / 2.04 |
| coverage_table | small(<1KiB) | 148 | 447 | 3.42 / 3.68 | 2.21 / 2.24 | 2.00 / 2.05 |
| global_counter | small(<1KiB) | 68 | 356 | 3.23 / 3.29 | 2.18 / 2.29 | 1.99 / 2.04 |
| memory_hello | small(<1KiB) | 60 | 351 | 3.18 / 3.28 | 2.23 / 2.28 | 2.01 / 2.06 |
| simple_add | small(<1KiB) | 56 | 347 | 3.17 / 3.21 | 2.16 / 2.67 | 1.99 / 2.23 |
| validate_smith_alpha | small(<1KiB) | 154 | 428 | 3.10 / 3.28 | 2.17 / 2.35 | 1.97 / 2.08 |
| validate_smith_bravo | small(<1KiB) | 169 | 447 | 3.09 / 3.12 | 2.10 / 2.15 | 1.91 / 2.03 |
| validate_smith_charlie | small(<1KiB) | 283 | 605 | 3.24 / 3.32 | 2.18 / 2.32 | 2.03 / 2.07 |
| validate_smith_delta | small(<1KiB) | 323 | 603 | 3.07 / 3.56 | 2.11 / 2.37 | 1.94 / 2.09 |
| validate_smith_echo | small(<1KiB) | 166 | 449 | 3.06 / 3.17 | 2.10 / 2.20 | 1.90 / 2.07 |
| validate_smith_foxtrot | small(<1KiB) | 463 | 743 | 3.09 / 3.25 | 2.11 / 2.24 | 1.89 / 1.91 |
| validate_smith_golf | small(<1KiB) | 516 | 796 | 3.09 / 3.17 | 2.12 / 2.18 | 1.90 / 1.96 |
| validate_smith_hotel | small(<1KiB) | 649 | 933 | 3.14 / 3.39 | 2.11 / 2.24 | 1.91 / 2.07 |
| validate_smith_india | small(<1KiB) | 685 | 965 | 3.10 / 3.29 | 2.12 / 2.25 | 1.89 / 1.94 |
| validate_smith_juliet | small(<1KiB) | 903 | 1186 | 3.13 / 3.22 | 2.11 / 2.23 | 1.89 / 1.96 |
| validate_smith_kilo | small(<1KiB) | 571 | 854 | 3.10 / 3.19 | 2.10 / 2.14 | 1.89 / 1.95 |
| validate_smith_lima | medium(1-8KiB) | 1158 | 1441 | 3.14 / 3.27 | 2.15 / 2.25 | 1.87 / 1.99 |
| add42 | small(<1KiB) | 80 | 365 | 3.09 / 3.14 | 2.15 / 2.34 | 1.97 / 2.00 |
| fib | small(<1KiB) | 141 | 494 | 3.24 / 3.42 | 2.24 / 2.32 | 1.98 / 2.12 |
| fib_slow | small(<1KiB) | 125 | 461 | 3.27 / 3.49 | 2.19 / 2.58 | 2.01 / 2.23 |
| import_side_effect | small(<1KiB) | 86 | 377 | 3.14 / 3.26 | 2.16 / 2.20 | 1.98 / 2.06 |
| print42 | medium(1-8KiB) | 7192 | 13276 | 14.43 / 14.60 | 3.94 / 4.02 | 2.39 / 2.42 |
| print_str | medium(1-8KiB) | 1693 | 3564 | 6.04 / 6.13 | 2.65 / 2.86 | 2.11 / 2.14 |
| large_1mib | large(>8KiB) | 1070954 | 1113032 | 411.17 / 413.85 | 236.17 / 238.57 | 62.08 / 63.68 |

**Overall (p50 of per-module p50):** instrument 3.17 ms, verify 2.17 ms, bound 1.98 ms over 27 modules

| bucket | modules | instrument p50 | verify p50 | bound p50 |
| --- | --- | --- | --- | --- |
| large(>8KiB) | 1 | 411.17 ms | 236.17 ms | 62.08 ms |
| medium(1-8KiB) | 4 | 3.45 ms | 2.41 ms | 2.04 ms |
| small(<1KiB) | 22 | 3.14 ms | 2.16 ms | 1.98 ms |

**Peak RSS** on largest module `large_1mib.wasm` (1070954 B):

- instrument: 76560 KiB
- verify: 123936 KiB
- bound: 56944 KiB

**Long-run stability** on the same module: 40 consecutive instrument runs, first-quarter p50 414.26 ms, last-quarter p50 408.93 ms, drift -1.3%

## 运行时开销（V8，Phase 3）

```
runtime overhead (V8, 1000000 calls, each doing 10 i32.add):
  original: 6.2 ms
  metered:  16.4 ms
  ratio:    2.66x
```
