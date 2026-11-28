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
| coverage_control | small(<1KiB) | 259 | 775 | 3.55 / 3.65 | 2.20 / 2.26 | 2.01 / 2.13 |
| coverage_memory | small(<1KiB) | 260 | 562 | 3.41 / 3.60 | 2.20 / 2.27 | 1.97 / 2.02 |
| coverage_numeric | medium(1-8KiB) | 1197 | 1491 | 3.40 / 3.48 | 2.34 / 2.37 | 2.00 / 2.03 |
| coverage_reference | small(<1KiB) | 128 | 456 | 3.21 / 3.28 | 2.13 / 2.20 | 1.95 / 1.99 |
| coverage_table | small(<1KiB) | 148 | 447 | 3.35 / 3.50 | 2.13 / 2.19 | 1.92 / 2.07 |
| global_counter | small(<1KiB) | 68 | 356 | 3.15 / 3.24 | 2.12 / 2.23 | 1.95 / 1.99 |
| memory_hello | small(<1KiB) | 60 | 351 | 3.07 / 3.66 | 2.11 / 3.02 | 1.95 / 2.48 |
| simple_add | small(<1KiB) | 56 | 347 | 3.72 / 4.36 | 2.52 / 3.05 | 2.27 / 2.58 |
| validate_smith_alpha | small(<1KiB) | 154 | 428 | 3.37 / 3.83 | 2.43 / 2.71 | 2.21 / 3.18 |
| validate_smith_bravo | small(<1KiB) | 169 | 447 | 3.32 / 3.47 | 2.20 / 2.55 | 1.98 / 2.37 |
| validate_smith_charlie | small(<1KiB) | 283 | 605 | 3.44 / 3.86 | 2.27 / 3.07 | 2.10 / 2.57 |
| validate_smith_delta | small(<1KiB) | 323 | 603 | 3.39 / 3.68 | 2.37 / 2.79 | 2.17 / 2.65 |
| validate_smith_echo | small(<1KiB) | 166 | 449 | 3.43 / 3.83 | 2.42 / 2.93 | 2.15 / 2.51 |
| validate_smith_foxtrot | small(<1KiB) | 463 | 743 | 3.21 / 3.54 | 2.24 / 2.30 | 2.03 / 2.12 |
| validate_smith_golf | small(<1KiB) | 516 | 796 | 3.19 / 3.33 | 2.19 / 2.35 | 1.91 / 2.03 |
| validate_smith_hotel | small(<1KiB) | 649 | 933 | 3.11 / 3.15 | 2.08 / 2.23 | 1.88 / 1.92 |
| validate_smith_india | small(<1KiB) | 685 | 965 | 3.15 / 3.20 | 2.08 / 2.24 | 1.87 / 1.94 |
| validate_smith_juliet | small(<1KiB) | 903 | 1186 | 3.11 / 3.20 | 2.10 / 2.16 | 1.85 / 2.01 |
| validate_smith_kilo | small(<1KiB) | 571 | 854 | 3.10 / 3.18 | 2.11 / 2.18 | 1.84 / 1.97 |
| validate_smith_lima | medium(1-8KiB) | 1158 | 1441 | 3.20 / 3.30 | 2.13 / 2.22 | 1.91 / 1.95 |
| add42 | small(<1KiB) | 80 | 365 | 3.05 / 3.21 | 2.14 / 2.20 | 1.94 / 2.04 |
| fib | small(<1KiB) | 141 | 494 | 3.27 / 3.45 | 2.17 / 2.30 | 1.96 / 2.05 |
| fib_slow | small(<1KiB) | 125 | 461 | 3.22 / 3.29 | 2.18 / 2.41 | 1.98 / 2.05 |
| import_side_effect | small(<1KiB) | 86 | 377 | 3.13 / 3.26 | 2.15 / 2.28 | 1.95 / 2.11 |
| print42 | medium(1-8KiB) | 7192 | 13276 | 14.29 / 14.53 | 3.91 / 4.05 | 2.39 / 2.57 |
| print_str | medium(1-8KiB) | 1693 | 3564 | 6.01 / 6.13 | 2.62 / 2.78 | 2.08 / 2.40 |
| large_1mib | large(>8KiB) | 1070954 | 1113032 | 416.93 / 426.66 | 238.16 / 243.05 | 61.40 / 62.71 |

**Overall (p50 of per-module p50):** instrument 3.27 ms, verify 2.19 ms, bound 1.97 ms over 27 modules

| bucket | modules | instrument p50 | verify p50 | bound p50 |
| --- | --- | --- | --- | --- |
| large(>8KiB) | 1 | 416.93 ms | 238.16 ms | 61.40 ms |
| medium(1-8KiB) | 4 | 3.40 ms | 2.34 ms | 2.00 ms |
| small(<1KiB) | 22 | 3.22 ms | 2.18 ms | 1.96 ms |

**Peak RSS** on largest module `large_1mib.wasm` (1070954 B):

- instrument: 76496 KiB
- verify: 123968 KiB
- bound: 56912 KiB

**Long-run stability** on the same module: 40 consecutive instrument runs, first-quarter p50 414.08 ms, last-quarter p50 415.91 ms, drift +0.4%

## 运行时开销（V8，Phase 3）

```
runtime overhead (V8, 1000000 calls, each doing 10 i32.add):
  original: 6.3 ms
  metered:  16.5 ms
  ratio:    2.63x
```
