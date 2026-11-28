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
| coverage_control | small(<1KiB) | 259 | 775 | 3.65 / 3.77 | 2.26 / 2.42 | 2.03 / 2.13 |
| coverage_memory | small(<1KiB) | 260 | 562 | 3.50 / 3.64 | 2.22 / 2.42 | 2.00 / 2.13 |
| coverage_numeric | medium(1-8KiB) | 1197 | 1491 | 3.44 / 3.52 | 2.36 / 2.45 | 2.00 / 2.07 |
| coverage_reference | small(<1KiB) | 128 | 456 | 3.28 / 3.36 | 2.18 / 2.39 | 1.99 / 2.23 |
| coverage_table | small(<1KiB) | 148 | 447 | 3.38 / 3.56 | 2.16 / 2.29 | 1.95 / 2.07 |
| global_counter | small(<1KiB) | 68 | 356 | 3.14 / 3.27 | 2.18 / 2.30 | 1.94 / 2.05 |
| memory_hello | small(<1KiB) | 60 | 351 | 3.23 / 3.73 | 2.20 / 2.61 | 2.06 / 2.12 |
| simple_add | small(<1KiB) | 56 | 347 | 3.22 / 3.37 | 2.22 / 2.37 | 2.00 / 2.30 |
| validate_smith_alpha | small(<1KiB) | 154 | 428 | 3.10 / 3.19 | 2.14 / 2.25 | 1.95 / 2.12 |
| validate_smith_bravo | small(<1KiB) | 169 | 447 | 3.05 / 3.12 | 2.07 / 2.16 | 1.86 / 1.96 |
| validate_smith_charlie | small(<1KiB) | 283 | 605 | 3.17 / 3.26 | 2.19 / 2.37 | 1.96 / 2.10 |
| validate_smith_delta | small(<1KiB) | 323 | 603 | 3.05 / 3.20 | 2.12 / 2.16 | 1.85 / 1.98 |
| validate_smith_echo | small(<1KiB) | 166 | 449 | 3.02 / 3.13 | 2.06 / 2.13 | 1.88 / 2.05 |
| validate_smith_foxtrot | small(<1KiB) | 463 | 743 | 3.11 / 3.16 | 2.10 / 2.20 | 1.88 / 1.91 |
| validate_smith_golf | small(<1KiB) | 516 | 796 | 3.10 / 3.42 | 2.12 / 2.19 | 1.90 / 1.95 |
| validate_smith_hotel | small(<1KiB) | 649 | 933 | 3.09 / 3.30 | 2.14 / 2.23 | 1.86 / 1.97 |
| validate_smith_india | small(<1KiB) | 685 | 965 | 3.10 / 3.18 | 2.14 / 2.20 | 1.86 / 1.97 |
| validate_smith_juliet | small(<1KiB) | 903 | 1186 | 3.15 / 3.22 | 2.10 / 2.20 | 1.86 / 2.03 |
| validate_smith_kilo | small(<1KiB) | 571 | 854 | 3.04 / 3.11 | 2.09 / 2.19 | 1.87 / 1.92 |
| validate_smith_lima | medium(1-8KiB) | 1158 | 1441 | 3.16 / 3.27 | 2.13 / 2.19 | 1.86 / 1.96 |
| add42 | small(<1KiB) | 80 | 365 | 3.10 / 3.40 | 2.17 / 2.33 | 1.95 / 2.17 |
| fib | small(<1KiB) | 141 | 494 | 3.25 / 3.49 | 2.16 / 2.27 | 1.97 / 2.29 |
| fib_slow | small(<1KiB) | 125 | 461 | 3.30 / 3.38 | 2.16 / 2.27 | 1.97 / 2.07 |
| import_side_effect | small(<1KiB) | 86 | 377 | 3.14 / 3.37 | 2.13 / 2.19 | 1.99 / 2.06 |
| print42 | medium(1-8KiB) | 7192 | 13276 | 14.22 / 14.38 | 3.97 / 4.22 | 2.41 / 2.78 |
| print_str | medium(1-8KiB) | 1693 | 3564 | 6.06 / 6.43 | 2.63 / 2.86 | 2.11 / 2.29 |
| large_1mib | large(>8KiB) | 1070954 | 1113032 | 407.50 / 410.14 | 233.14 / 237.45 | 61.47 / 62.54 |

**Overall (p50 of per-module p50):** instrument 3.16 ms, verify 2.16 ms, bound 1.95 ms over 27 modules

| bucket | modules | instrument p50 | verify p50 | bound p50 |
| --- | --- | --- | --- | --- |
| large(>8KiB) | 1 | 407.50 ms | 233.14 ms | 61.47 ms |
| medium(1-8KiB) | 4 | 3.44 ms | 2.36 ms | 2.00 ms |
| small(<1KiB) | 22 | 3.14 ms | 2.16 ms | 1.95 ms |

**Peak RSS** on largest module `large_1mib.wasm` (1070954 B):

- instrument: 76496 KiB
- verify: 123968 KiB
- bound: 56912 KiB

**Long-run stability** on the same module: 40 consecutive instrument runs, first-quarter p50 410.67 ms, last-quarter p50 407.68 ms, drift -0.7%

## 运行时开销（V8，Phase 3）

```
runtime overhead (V8, 1000000 calls, each doing 10 i32.add):
  original: 6.4 ms
  metered:  16.2 ms
  ratio:    2.52x
```
