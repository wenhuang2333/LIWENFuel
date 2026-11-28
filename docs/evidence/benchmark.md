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
| coverage_control | small(<1KiB) | 259 | 775 | 3.70 / 3.99 | 2.37 / 2.76 | 2.18 / 2.42 |
| coverage_memory | small(<1KiB) | 260 | 562 | 3.58 / 3.69 | 2.29 / 2.38 | 2.02 / 2.14 |
| coverage_numeric | medium(1-8KiB) | 1197 | 1491 | 3.54 / 3.62 | 2.44 / 2.51 | 2.07 / 2.23 |
| coverage_reference | small(<1KiB) | 128 | 456 | 3.24 / 3.39 | 2.19 / 2.40 | 1.96 / 2.06 |
| coverage_table | small(<1KiB) | 148 | 447 | 3.43 / 3.57 | 2.21 / 2.38 | 1.99 / 2.06 |
| global_counter | small(<1KiB) | 68 | 356 | 3.16 / 3.46 | 2.20 / 2.27 | 1.96 / 2.11 |
| memory_hello | small(<1KiB) | 60 | 351 | 3.14 / 3.29 | 2.17 / 2.43 | 1.96 / 2.09 |
| simple_add | small(<1KiB) | 56 | 347 | 3.19 / 3.35 | 2.20 / 2.30 | 1.99 / 2.09 |
| validate_smith_alpha | small(<1KiB) | 154 | 428 | 3.12 / 3.25 | 2.16 / 2.33 | 2.02 / 2.26 |
| validate_smith_bravo | small(<1KiB) | 169 | 447 | 3.12 / 3.20 | 2.09 / 2.22 | 1.85 / 1.97 |
| validate_smith_charlie | small(<1KiB) | 283 | 605 | 3.20 / 3.38 | 2.18 / 2.30 | 1.97 / 2.06 |
| validate_smith_delta | small(<1KiB) | 323 | 603 | 3.09 / 3.26 | 2.10 / 2.19 | 1.93 / 1.99 |
| validate_smith_echo | small(<1KiB) | 166 | 449 | 3.12 / 3.15 | 2.12 / 2.23 | 1.93 / 2.07 |
| validate_smith_foxtrot | small(<1KiB) | 463 | 743 | 3.12 / 3.27 | 2.17 / 2.35 | 1.93 / 2.07 |
| validate_smith_golf | small(<1KiB) | 516 | 796 | 3.15 / 3.21 | 2.17 / 2.22 | 1.91 / 2.02 |
| validate_smith_hotel | small(<1KiB) | 649 | 933 | 3.13 / 3.33 | 2.14 / 2.31 | 1.94 / 2.08 |
| validate_smith_india | small(<1KiB) | 685 | 965 | 3.10 / 3.18 | 2.18 / 2.29 | 1.90 / 1.97 |
| validate_smith_juliet | small(<1KiB) | 903 | 1186 | 3.13 / 3.24 | 2.10 / 2.25 | 1.95 / 1.98 |
| validate_smith_kilo | small(<1KiB) | 571 | 854 | 3.07 / 3.23 | 2.14 / 2.35 | 1.92 / 1.95 |
| validate_smith_lima | medium(1-8KiB) | 1158 | 1441 | 3.19 / 3.52 | 2.19 / 2.31 | 1.90 / 2.07 |
| add42 | small(<1KiB) | 80 | 365 | 3.13 / 3.31 | 2.16 / 2.26 | 1.98 / 2.06 |
| fib | small(<1KiB) | 141 | 494 | 3.26 / 3.40 | 2.17 / 2.27 | 1.99 / 2.04 |
| fib_slow | small(<1KiB) | 125 | 461 | 3.53 / 5.88 | 2.31 / 2.72 | 2.17 / 3.28 |
| import_side_effect | small(<1KiB) | 86 | 377 | 3.26 / 3.38 | 2.22 / 2.35 | 2.00 / 2.21 |
| print42 | medium(1-8KiB) | 7192 | 13276 | 14.25 / 14.49 | 3.99 / 4.15 | 2.41 / 2.53 |
| print_str | medium(1-8KiB) | 1693 | 3564 | 6.13 / 6.22 | 2.66 / 2.80 | 2.12 / 2.30 |
| large_1mib | large(>8KiB) | 1070954 | 1113032 | 408.94 / 412.99 | 233.60 / 236.41 | 61.51 / 62.97 |

**Overall (p50 of per-module p50):** instrument 3.19 ms, verify 2.18 ms, bound 1.97 ms over 27 modules

| bucket | modules | instrument p50 | verify p50 | bound p50 |
| --- | --- | --- | --- | --- |
| large(>8KiB) | 1 | 408.94 ms | 233.60 ms | 61.51 ms |
| medium(1-8KiB) | 4 | 3.54 ms | 2.44 ms | 2.07 ms |
| small(<1KiB) | 22 | 3.15 ms | 2.17 ms | 1.96 ms |

**Peak RSS** on largest module `large_1mib.wasm` (1070954 B):

- instrument: 76496 KiB
- verify: 123968 KiB
- bound: 56912 KiB

**Long-run stability** on the same module: 40 consecutive instrument runs, first-quarter p50 407.20 ms, last-quarter p50 410.49 ms, drift +0.8%

## 运行时开销（V8，Phase 3）

```
runtime overhead (V8, 1000000 calls, each doing 10 i32.add):
  original: 6.4 ms
  metered:  21.1 ms
  ratio:    3.29x
```
